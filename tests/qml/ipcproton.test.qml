import QtQuick
import qs.Services

// The protonCheck IPC verb: a round trip with the Proton Drive remote for a check by hand. It is
// refused in mock mode and without a remote; with shelf-test already on the drive nothing is sent
// and nothing deleted; else it sends a file of random bytes to shelf-test/ through the cloud sends,
// fetches it back once, compares, deletes the file then the folder (rmdir: never a folder with
// something else in it), and the two local copies. A fake runner plays every process.
// Run with tests/qml/run.sh.
Item {
    id: h

    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = kid !== node && find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    Tally {
        id: tally
    }

    // Each process ends at once with the code play() gives its argv; the drive "has" shelf-test
    // when there is true
    property var argvs: []
    property bool there: false
    function play(argv) {
        if (argv[0] === "rclone" && argv[1] === "lsf")
            return h.there ? 0 : 3;
        return 0;
    }
    // realpath answers the paths it was given, as they are
    property string remotes: ""
    function said(argv) {
        if (argv[0] === "rclone" && argv[1] === "listremotes")
            return h.remotes;
        return argv[0] === "realpath" ? argv.slice(3).join("\n") : "";
    }

    Component.onCompleted: {
        try {
            const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.protonCheck === "function");
            daemon.tools.runner = {
                "spawn": (argv, on) => {
                    h.argvs = h.argvs.concat([argv]);
                    const code = h.play(argv);
                    const out = h.said(argv);
                    Qt.callLater(() => {
                        if (out !== "" && on.stdout)
                            on.stdout(out);
                        on.exit && on.exit(code);
                    });
                    return {
                        "kill": () => {}
                    };
                }
            };
            daemon.mock = true;
            tally.check("refused in mock mode", ipc.protonCheck(), "SHELF_UNAVAILABLE");
            daemon.mock = false;
            // The places have not looked yet: the verb asks rclone, which knows no Proton remote
            daemon.places.remote = "";
            ipc.protonCheck();
        } catch (e) {
            tally.check("no error", String(e), "");
            tally.finish();
        }
    }

    // Without a remote, then with one rclone names (the places still unaware of it)
    function second() {
        const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.protonCheck === "function");
        tally.check("refused without a Proton remote, once rclone was asked", ipc.protonCheck(), "SHELF_NO_REMOTE");
        h.remotes = "photos: drive\nproton: protondrive";
        h.there = true;
        try {
            tally.check("it starts", ipc.protonCheck().startsWith("SHELF_RUNNING"), true);
        } catch (e) {
            tally.check("no error", String(e), "");
            tally.finish();
        }
    }

    // Once the first run ends: nothing went to the drive, then a run on an empty drive
    Timer {
        interval: 200
        running: true
        property int step: 0
        property bool looked: false
        repeat: true
        onTriggered: {
            const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.protonCheck === "function");
            // (read, not asked: an ask once it ended starts it again)
            const state = h.find(daemon, o => typeof o.protonRun === "function").protonState;
            if (state.startsWith("SHELF_RUNNING") && step < 50) {
                step++;
                return;
            }
            if (!looked) {
                looked = true;
                h.second();
                return;
            }
            if (h.there) {
                const ran = h.argvs.map(a => a.slice(0, 2).join(" "));
                tally.check("shelf-test on the drive: refused, nothing sent nor deleted", [state, ran.filter(r => /copyto|deletefile|rmdir|purge/.test(r))], ["SHELF_FAILED: shelf-test is already on the drive", []]);
                h.there = false;
                h.argvs = [];
                tally.check("the word of the run that ended is given once, then an ask starts anew", [ipc.protonCheck(), ipc.protonCheck().startsWith("SHELF_RUNNING")], [state, true]);
                step = 0;
                return;
            }
            stop();
            const ran = h.argvs.map(a => a.join(" "));
            tally.check("an empty drive: sent, fetched back, the same bytes, all deleted", state, "SHELF_OK: sent, fetched back the same 262144 bytes, deleted");
            tally.check("sent to shelf-test, fetched from it once", [ran.filter(r => /^rclone copyto .* proton:shelf-test\/probe\.bin/.test(r)).length, ran.filter(r => /^rclone copyto proton:shelf-test\/probe\.bin /.test(r)).length], [1, 1]);
            tally.check("the file deleted, then the folder only when empty, never purged", [ran.some(r => r.includes("rclone deletefile proton:shelf-test/probe.bin")), ran.some(r => r.includes("rclone rmdir proton:shelf-test")), ran.some(r => r.includes("purge"))], [true, true, false]);
            const last = ran.map((r, i) => r.startsWith("realpath -e -- ") && r.includes("shelf-test-") ? i : -1).filter(i => i >= 0);
            tally.check("the local copies go last, after the folder, through the shelf's one delete", [last.length, last[0] > ran.findIndex(r => r.includes("rclone rmdir"))], [2, true]);
            tally.check("the send is gone from the cloud list", daemon.cloud.items.count, 0);
            tally.check("polled until it ended, it ran once", [ipc.protonCheck(), h.argvs.filter(a => a[0] === "dd").length], [state, 1]);
            tally.finish();
        }
    }
}
