import QtQuick
import qs.Common
import qs.Services
import "core/Actions.js" as Actions

// Compare wired in the daemon, with a fake DMSService, file system and python3: two ticked texts
// go to the script on stdin (never in argv), in tick order, and its answer becomes the diff the
// face draws; the ticks stay, another tick or the face closing closes it and stops a run still
// going; a secret, a missing python3 or a failed run each say so and show nothing; two shelf
// text files are read from disk, 4 MB at most. Made-up samples only. Run with tests/qml/run.sh.
Item {
    id: h

    // A made-up token that the secret detector knows
    readonly property string token: "ghp_" + "Qw7".repeat(12)
    property var files: []

    function entry(id, text) {
        return {
            "id": id,
            "preview": text,
            "isImage": false,
            "mimeType": "text/plain",
            "size": text.length,
            "timestamp": Math.floor(Date.now() / 1000) - 60,
            "pinned": false
        };
    }

    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var history: [h.entry(4, "one\ntwo\n"), h.entry(3, "one\nthree\n")]

        function sendRequest(method, params, callback) {
            Qt.callLater(() => callback && callback(reply(method, params)));
        }
        function reply(method, p) {
            if (method === "clipboard.getState")
                return {
                    "result": {
                        "revision": 1
                    }
                };
            if (method === "clipboard.search")
                return {
                    "result": {
                        "entries": history.slice(p.offset, p.offset + p.limit),
                        "total": history.length,
                        "hasMore": false
                    }
                };
            if (method === "clipboard.getEntry")
                return {
                    "result": {
                        "id": p.id,
                        "isImage": false,
                        "data": Actions.toBase64(history.find(e => e.id === p.id)?.preview ?? "")
                    }
                };
            return {
                "result": "ok"
            };
        }
    }
    QtObject {
        id: plugins

        function loadPluginState(id, key, fallback) {
            return fallback;
        }
        function savePluginState(id, key, value) {}
    }
    // Made-up file system: each path a small file; head gives the two text files' words
    readonly property var disk: (argv, input, done) => {
        if (argv[0] === "head") {
            bench.heads.push(argv);
            return done(0, argv[4] === "/data/a.txt" ? "same\nold\n" : argv[4] === "/data/b.md" ? "same\nnew\n" : "key " + h.token + "\n");
        }
        done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "64 regular file\n" : "");
    }
    // Made-up python3: answers what difflib would for the texts it is given, or fails, or hangs
    QtObject {
        id: bench

        property var runs: []
        property var heads: []
        property string mode: "answer"
        property int kills: 0

        function spawn(argv, on) {
            runs.push({
                argv,
                "input": on.input
            });
            const d = JSON.parse(on.input);
            const answer = d.a === "one\ntwo\n" ? {
                "ops": [["e", 0, 1, 0, 1], ["r", 1, 2, 1, 2]],
                "marks": []
            } : {
                "ops": [["e", 0, 1, 0, 1], ["r", 1, 2, 1, 2]],
                "marks": [[1, 1, [[0, 3]], [[0, 3]]]]
            };
            if (mode === "answer")
                Qt.callLater(() => {
                    on.stdout(JSON.stringify(answer));
                    on.exit(0);
                });
            else if (mode === "fail")
                Qt.callLater(() => on.exit(1));
            return {
                "kill": () => kills++
            };
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
    }
    Item {
        id: faceStub
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = bench;
            daemon.tools.present = {
                "python3": true
            };
            daemon.pluginService = plugins;
            daemon.face = faceStub;
            daemon.tab = "clipboard";
        }, () => {
            daemon.tick(4);
            daemon.tick(3);
            tally.check("two texts ticked: Compare is offered", daemon.stackActions.map(a => a.id).includes("compare"), true);
            daemon.stack("compare");
            tally.check("busy while the texts are read", daemon.diff?.busy, true);
        }, () => {
            const run = bench.runs[0];
            tally.check("isolated python3 runs the fixed script, no text in its argv", [run.argv.length, run.argv[0], run.argv[1], run.argv[2], run.argv.some(a => a.includes("three"))], [4, "python3", "-I", "-c", false]);
            tally.check("both texts on stdin, the first ticked the old one", JSON.parse(run.input), {
                "a": "one\ntwo\n",
                "b": "one\nthree\n"
            });
            tally.check("the diff: −1 +1, kept lines and changes in order", [daemon.diff.removed, daemon.diff.added, daemon.diff.unified.map(r => r.type)], [1, 1, ["same", "del", "add"]]);
            tally.check("neither text was cut; the ticks stay", [daemon.diff.cut, daemon.ticks], [false, [4, 3]]);
            daemon.tick(3);
            tally.check("another tick closes it", daemon.diff, null);
            // A run still going stops when the diff closes
            daemon.tick(3);
            bench.mode = "hang";
            daemon.stack("compare");
        }, () => {
            tally.check("a run going", [bench.runs.length, daemon.diff?.busy], [2, true]);
            daemon.face = null;
            tally.check("the face closing closes the diff and stops the run", [daemon.diff, bench.kills], [null, 1]);
            daemon.face = faceStub;
            bench.mode = "fail";
            daemon.stack("compare");
        }, () => {
            tally.check("a failed run shows nothing and says so", [daemon.diff, ToastService.said[ToastService.said.length - 1].trim()], [null, "Could not compare the texts"]);
            bench.mode = "answer";
            daemon.tools.present = {};
            daemon.stack("compare");
        }, () => {
            tally.check("without python3: says so, nothing runs", [daemon.diff, ToastService.said[ToastService.said.length - 1].trim(), bench.runs.length], [null, "Compare needs python3", 3]);
            daemon.tools.present = {
                "python3": true
            };
            // The shelf: two text files, and one that holds a secret
            daemon.tab = "shelf";
            h.files = daemon.accept({
                "urls": ["file:///data/a.txt", "file:///data/b.md", "file:///data/c.txt"]
            });
        }, () => {
            daemon.tick(h.files[0]);
            daemon.tick(h.files[1]);
            tally.check("two shelf text files: Compare is offered", daemon.stackActions.map(a => a.id).includes("compare"), true);
            daemon.stack("compare");
        }, () => {
            tally.check("each file read from disk, 4 MB at most", bench.heads.slice(0, 2), [["head", "-c", "4000000", "--", "/data/a.txt"], ["head", "-c", "4000000", "--", "/data/b.md"]]);
            tally.check("their diff", [daemon.diff?.removed, daemon.diff?.added, daemon.diff?.unified[1].spans], [1, 1, [[0, 3]]]);
            daemon.tick(h.files[1]);
            daemon.tick(h.files[2]);
            daemon.stack("compare");
        }, () => {
            tally.check("a secret stops it before python3 sees it", [daemon.diff, ToastService.said[ToastService.said.length - 1].trim(), bench.runs.length], [null, "Compare is off for secrets", 4]);
            tally.check("no toast holds a text", ToastService.said.some(s => s.includes("ghp_") || s.includes("same")), false);
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
