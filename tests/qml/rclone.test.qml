import QtQuick
import qs.Common
import "run"
import "scripts/preview"
import "core/Drive.js" as Drive

// The drive's asks through one rclone rcd (run/Rclone.qml), on the places' real source
// (store/PlaceStore.qml) and FakePlaces: nothing runs at the shell's start; the first Proton
// call runs as plain rclone and starts rcd (its private folder, no stale socket, its unix
// socket, the password in its environment only, no --rc-no-auth); once its socket answers,
// the quota, a listing, a new folder and a file's move go through rclone rc, a folder's move
// stays plain moveto; a missing folder is still "missing"; the socket gone: the same ask runs
// again as plain rclone and the next one starts rcd anew; Reconnect lets go of the session it
// held; its end with the daemon kills it. Nothing real runs. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property var places: daemon.places
    // Every command asked for through the wrapper, and the environment it was given
    property var calls: []
    property int killed: 0
    // rcd's socket went: every rclone rc fails to dial it
    property bool gone: false
    // ...and says so only a moment later, as a real rclone rc does
    property bool late: false
    property var got: undefined
    // rcd's jobs, by number: { status, stats } as job/status and core/stats answer them
    property var jobs: ({})
    property int nextJob: 0
    property var prog: []

    FakePlaces {
        id: fake
    }
    ShelfDaemon {
        id: daemon
    }
    Tally {
        id: tally
    }
    // rclone rc and rcd played over FakePlaces' plain rclone, the rest handed to it
    QtObject {
        id: wrap

        function spawn(argv, on) {
            h.calls.push({
                "argv": argv,
                "env": on.env ?? null
            });
            const a = argv[0] === "timeout" ? argv.slice(2) : argv;
            const handle = {
                "kill": () => {
                    h.killed++;
                    Qt.callLater(() => on.exit?.(143));
                }
            };
            if (a[0] === "setpriv")
                return handle;
            if (a[0] === "chmod" || a[0] === "mkdir" && a[1] === "-p")
                return Qt.callLater(() => on.exit?.(0)), handle;
            if (a[0] !== "rclone" || a[1] !== "rc")
                return fake.spawn(argv, on);
            if (h.gone) {
                const fail = () => {
                    on.stderr?.("NOTICE: Failed to rc: connection failed: Post \"http://localhost:5572/" + a[4] + "\": dial unix " + a[3] + ": connect: no such file or directory");
                    on.exit?.(1);
                };
                h.late ? Qt.callLater(fail) : fail();
                return handle;
            }
            const p = JSON.parse(a[6]);
            const job = h.jobs[p.jobid] ?? h.jobs[String(p.group ?? "").replace("job/", "")];
            const said = text => (on.stdout?.(JSON.stringify(text)), on.exit?.(0), handle);
            if (p._async) {
                h.jobs[++h.nextJob] = {
                    "status": {
                        "finished": false,
                        "success": false,
                        "error": ""
                    },
                    "stats": {
                        "bytes": 0,
                        "totalBytes": 0,
                        "transfers": 0
                    }
                };
                return said({
                    "jobid": h.nextJob
                });
            }
            if (a[4] === "job/stop" && job)
                job.status = {
                    "finished": true,
                    "success": false,
                    "error": "context canceled"
                };
            if (a[4] === "job/status" || a[4] === "core/stats")
                return job ? said(a[4] === "job/status" ? job.status : job.stats) : (on.stderr?.("NOTICE: Failed to rc: operation \"" + a[4] + "\" failed: job not found"), on.exit?.(1), handle);
            const plain = {
                "operations/about": () => ["rclone", "about", p.fs, "--json"],
                "operations/list": () => ["rclone", "lsjson", p.fs + p.remote],
                "operations/mkdir": () => ["rclone", "mkdir", p.fs + p.remote],
                "operations/movefile": () => ["rclone", "moveto", p.srcFs + p.srcRemote, p.dstFs + p.dstRemote]
            }[a[4]];
            if (!plain) {
                on.stdout?.("{}");
                on.exit?.(0);
                return handle;
            }
            // rcd's list is lsjson's array inside { list }
            const lines = [];
            fake.spawn(plain(), {
                "stdout": line => lines.push(line),
                "stderr": line => on.stderr?.("NOTICE: Failed to rc: operation \"" + a[4] + "\" failed: " + line),
                "exit": code => {
                    if (code === 0)
                        on.stdout?.(a[4] === "operations/list" ? JSON.stringify({
                            "list": JSON.parse(lines.join("\n"))
                        }) : lines.join("\n"));
                    on.exit?.(code);
                }
            });
            return handle;
        }
    }
    Rclone {
        id: rcd

        tools: wrap
        runtime: "/r/"
    }
    Component {
        id: maker

        Rclone {
            tools: wrap
            runtime: "/r"
        }
    }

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
    function take(word) {
        const out = h.calls.filter(c => c.argv.includes(word));
        return out;
    }
    function line(c) {
        return c.argv.join(" ");
    }
    function rc(method) {
        return h.calls.filter(c => c.argv.includes("rc") && c.argv.includes(method));
    }

    Component.onCompleted: {
        fake.wire(daemon);
        places.runner = wrap;
        places.remote = "Proton";
        places.proton = "ok";
    }

    readonly property var steps: [() => {
            tally.check("nothing runs at the shell's start; a test's runner plays plain rclone only", [daemon.rcd.state, daemon.rcd.process, h.places.rcd], ["off", null, null]);
            tally.check("the shell's status says rcd's state", JSON.parse(h.find(daemon, o => o.target === "shelf" && typeof o.status === "function").status()).rcd, "off");
            h.places.rcd = rcd;
            h.calls = [];
            h.places.room(true);
            tally.check("the first Proton call runs as plain rclone", h.take("about").map(h.line), ["timeout 30 rclone about Proton: --json --contimeout 10s --timeout 30s --retries 1 --low-level-retries 2"]);
            tally.check("and starts rcd: its folder for the user alone, under the runtime folder", [rcd.state, h.calls.find(c => c.argv[0] === "mkdir")?.argv], ["starting", ["mkdir", "-p", "-m", "700", "--", "/r/dms-shelf"]]);
            tally.check("the quota came all the same", h.places.quota, {
                "used": 12400000000,
                "total": 200000000000
            });
        }, () => {
            tally.check("narrowed if it was there", h.calls.find(c => c.argv[0] === "chmod")?.argv, ["chmod", "700", "--", "/r/dms-shelf"]);
            tally.check("a socket left by a dead run goes", h.calls.find(c => c.argv[0] === "rm")?.argv, ["rm", "-f", "--", "/r/dms-shelf/rclone.sock"]);
            const up = h.take("rcd");
            tally.check("rcd once, on its unix socket, without --rc-no-auth", [up.length, up[0]?.argv.slice(0, 8), up[0]?.argv.includes("--rc-no-auth")], [1, ["setpriv", "--pdeathsig", "TERM", "--", "rclone", "rcd", "--rc-addr", "unix:///r/dms-shelf/rclone.sock"], false]);
            tally.check("its password in its environment only, never in argv", [rcd.pass.length, up[0]?.env.RCLONE_RC_PASS === rcd.pass, up[0]?.env.RCLONE_PROTONDRIVE_REPLACE_EXISTING_DRAFT, up[0]?.argv.some(w => w.includes(rcd.pass))], [32, true, "true", false]);
            tally.check("its socket answered: up", [rcd.state, h.rc("rc/noop").length > 0, h.rc("rc/noop")[0]?.env], ["up", true, Drive.rcEnv(rcd.pass, false)]);
            h.calls = [];
            h.places.room(true);
            tally.check("the quota now through rc, with the login", [h.take("about").length, h.rc("operations/about").map(c => c.argv.slice(2, 7)), h.rc("operations/about")[0]?.env.RCLONE_PASS === rcd.pass, h.places.proton], [0, [["rclone", "rc", "--unix-socket", "/r/dms-shelf/rclone.sock", "operations/about"]], true, "ok"]);
            h.places.readCloud(["Documents"], list => h.got = list);
            tally.check("a listing through rc, read as lsjson's", [h.take("lsjson").length, h.rc("operations/list").length, (h.got ?? []).map(e => e.name).slice(0, 3)], [0, 1, ["Contrats", "Factures", "Impôts"]]);
            h.places.readCloud(["Nope"], list => h.got = list);
            tally.check("a folder gone through rc: missing, the drive still answers", [h.got, h.places.proton, rcd.state], [null, "ok", "up"]);
            h.calls = [];
            h.places.rclone(Drive.mkdirAsk("Proton", ["Documents", "-x=y"]), Drive.mkdir("Proton", ["Documents", "-x=y"]), code => h.got = code);
            tally.check("a new folder through rc, its odd name whole", [h.got, h.take("mkdir").filter(c => c.argv[0] !== "rclone").length, JSON.parse(h.rc("operations/mkdir")[0]?.argv[8] ?? "null")], [0, 0, {
                    "fs": "Proton:",
                    "remote": "Documents/-x=y"
                }]);
            h.places.rclone(Drive.moveAsk("Proton", ["Passeport.pdf"], ["Documents", "Passeport.pdf"], false), Drive.move("Proton", ["Passeport.pdf"], ["Documents", "Passeport.pdf"]), code => h.got = code);
            tally.check("a file's move through rc, never over another", [h.got, h.rc("operations/movefile")[0] ? JSON.parse(h.rc("operations/movefile")[0].argv[8])._config : null, h.take("moveto").length], [0, {
                    "IgnoreExisting": true
                }, 0]);
            h.places.rclone(Drive.moveAsk("Proton", ["Photos"], ["Documents", "Photos"], true), Drive.move("Proton", ["Photos"], ["Documents", "Photos"]), code => h.got = code);
            tally.check("a folder's move stays plain moveto", [h.got, h.take("moveto").map(c => c.argv[3])], [0, ["moveto"]]);
        }, () => {
            h.calls = [];
            h.gone = true;
            h.places.readCloud([], list => h.got = list);
            tally.check("the socket gone: the same listing runs again as plain rclone", [h.rc("operations/list").length, h.take("lsjson").map(c => c.argv[4]), (h.got ?? []).length > 0], [1, ["Proton:"], true]);
            tally.check("and rcd is let go", [rcd.state, rcd.process, h.killed], ["off", null, 1]);
            h.gone = false;
            h.calls = [];
            h.places.room(true);
            tally.check("the next ask runs plain and starts rcd anew", [h.take("about").length, rcd.state, rcd.starts], [1, "starting", 2]);
        }, () => {
            tally.check("up again", rcd.state, "up");
            h.calls = [];
            h.places.reconnect();
            tally.check("Reconnect lets go of the session rcd held, then asks the drive", [h.calls.filter(c => c.argv[3] === "rc").map(c => c.argv[6]), h.rc("fscache/clear")[0]?.env.RCLONE_PASS === rcd.pass], [["fscache/clear", "operations/about"], true]);
            const one = maker.createObject(h);
            h.killed = 0;
            tally.check("another one starts only when asked", [h.take("rcd").length, one.argv(Drive.aboutAsk("Proton"))], [0, null]);
            h.got = one;
        }, () => {
            tally.check("it started", [h.take("rcd").length, h.got.state], [1, "up"]);
            h.got.destroy();
        }, () => {
            tally.check("its end kills rcd", h.killed, 1);
            // The transfers: rcd jobs, polled
            h.calls = [];
            h.prog = [];
            h.got = undefined;
            const ask = Drive.downloadAsk("Proton", ["Documents", "a.pdf"], "/c/drive/x/a.pdf");
            h.places.transfer(ask, Drive.download("Proton", ["Documents", "a.pdf"], "/c/drive/x/a.pdf"), (code, out, err) => h.got = [code, err], {
                "progress": f => h.prog.push(f)
            });
            const start = h.rc("operations/copyfile");
            tally.check("a download starts as an rcd job, no plain copyto", [rcd.state, start.length, JSON.parse(start[0]?.argv[8] ?? "{}")._async, start[0]?.env.RCLONE_PASS === rcd.pass, h.take("copyto").length], ["up", 1, true, true, 0]);
            tally.check("and is polled each second while it runs", [Object.keys(rcd.jobs), rcd.poller.running], [[String(h.nextJob)], true]);
            const id = h.nextJob;
            rcd.poll(id);
            tally.check("no size yet: the ring waits", h.prog, []);
            h.jobs[id].stats = {
                "bytes": 512,
                "totalBytes": 2048,
                "transfers": 0
            };
            rcd.poll(id);
            tally.check("its stats move the ring, from its own group", [h.prog, JSON.parse(h.rc("core/stats")[0]?.argv[8] ?? "{}")], [[0.25], {
                    "group": "job/" + id
                }]);
            h.jobs[id].status = {
                "finished": true,
                "success": true,
                "error": ""
            };
            rcd.poll(id);
            tally.check("done: the transfer ends, nothing left to poll", [h.got, Object.keys(rcd.jobs).length, rcd.poller.running], [[0, ""], 0, false]);
            h.places.transfer(Drive.pullAsk("Proton", ["Nope"], "/c/drive/x/Nope"), Drive.pull("Proton", ["Nope"], "/c/drive/x/Nope"), (code, out, err) => h.got = [code, err]);
            h.jobs[h.nextJob].status = {
                "finished": true,
                "success": false,
                "error": "error reading source root directory: directory not found"
            };
            rcd.poll(h.nextJob);
            tally.check("a pull that failed says why, read as plain rclone's", [h.got[0], Drive.failure(h.got[0], h.got[1]), JSON.parse(h.rc("sync/sync")[0]?.argv[8] ?? "{}").createEmptySrcDirs], [1, "missing", true]);
            const send = h.places.transfer(Drive.sendBackAsk("/c/drive/x/a.pdf", "Proton", ["a.pdf"]), Drive.sendBack("/c/drive/x/a.pdf", "Proton", ["a.pdf"]), (code, out, err) => h.got = [code, err]);
            send.kill();
            tally.check("Esc stops the job by its number", JSON.parse(h.rc("job/stop")[0]?.argv[8] ?? "{}"), {
                "jobid": h.nextJob
            });
            rcd.poll(h.nextJob);
            tally.check("then it ends as stopped", h.got[0], 1);
            h.calls = [];
            h.got = undefined;
            const lost = h.places.transfer(ask, Drive.download("Proton", ["Documents", "a.pdf"], "/c/drive/x/a.pdf"), (code, out, err) => h.got = [code, err]);
            h.gone = true;
            rcd.poll(h.nextJob);
            tally.check("rcd gone mid-way: the download runs again as plain rclone, rcd let go", [h.take("copyto").map(c => c.argv[2]), rcd.state, Object.keys(rcd.jobs).length], [["Proton:Documents/a.pdf"], "off", 0]);
            h.gone = false;
            lost.kill();
        }, () => {
            tally.check("and Esc stops that plain one", h.got?.[0], 143);
            h.calls = [];
            h.places.transfer(Drive.downloadAsk("Proton", ["b.pdf"], "/c/drive/x/b.pdf"), Drive.download("Proton", ["b.pdf"], "/c/drive/x/b.pdf"), () => {});
            tally.check("rcd not up: plain rclone, and rcd starts", [h.take("copyto").length, h.rc("operations/copyfile").length, rcd.state], [1, 0, "starting"]);
        }, () => {
            tally.check("rcd answers again", rcd.state, "up");
            h.calls = [];
            h.got = undefined;
            h.gone = h.late = true;
            h.places.transfer(Drive.downloadAsk("Proton", ["c.pdf"], "/c/drive/x/c.pdf"), Drive.download("Proton", ["c.pdf"], "/c/drive/x/c.pdf"), (code, out, err) => h.got = [code, err]).kill();
        }, () => {
            tally.check("Esc before rcd took the job, rcd gone: it ends stopped, nothing runs plain in its place", [h.take("copyto").length, h.got?.[0], rcd.state], [0, 1, "off"]);
            h.gone = h.late = false;
        }]

    Timer {
        property int step: 0
        interval: 500
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
