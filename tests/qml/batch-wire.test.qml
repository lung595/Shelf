import QtQuick
import qs.Services
import "core/Actions.js" as Actions
import "core/Catalogue.js" as Catalogue

// Lot actions11 wired in the daemon, with a fake DMSService, file system and tools: a drop on a
// tile waits for its rows, and a drop that never lands stops the wait (store.failed names it).
// Every process is written down by a fake runner and ended by hand. Made-up paths only.
// Run with tests/qml/run.sh.
Item {
    id: h

    property var ids: []

    function job(argv0) {
        return fake.calls.filter(c => c.argv[0] === argv0);
    }
    function rowOf(id) {
        return daemon.store.items.get(daemon.store.indexOf(id));
    }
    function convert() {
        return Actions.tiles("image")[0];
    }
    // A drop as the DropArea hands it, on the tile the fake face says
    function drop(urls) {
        daemon.dragDrop({
            "urls": urls,
            "accept": () => {}
        });
    }

    // Answers on the next turn, as the socket does
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method);
            Qt.callLater(() => callback(method === "clipboard.getState" ? {
                    "result": {
                        "revision": 1
                    }
                } : method === "clipboard.search" ? {
                    "result": {
                        "entries": [],
                        "total": 0,
                        "hasMore": false
                    }
                } : {
                    "result": "ok"
                }));
        }
    }
    // Made-up file system: a path with "gone" in it does not exist, every other is a 2 KiB file;
    // stat answers on the next turn, as a process does, so a drop is not on the shelf at once
    readonly property var disk: (argv, input, done) => {
        const gone = argv.some(a => String(a).includes("gone"));
        Qt.callLater(() => done(argv[0] === "realpath" ? 1 : argv[0] === "stat" && gone ? 1 : 0, argv[0] === "stat" && !gone ? "2048 regular file\n" : ""));
    }
    // Records every process asked for; a step ends one by hand
    QtObject {
        id: fake

        property var calls: []

        function spawn(argv, on) {
            const call = {
                argv,
                on,
                "killed": false
            };
            calls.push(call);
            return {
                "kill": () => call.killed = true
            };
        }
        function play(call, lines, code) {
            for (let i = 0; call.on.stdout && i < lines.length; i++)
                call.on.stdout(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }
    // The tile under the pointer, as ShelfFace.target() gives it
    QtObject {
        id: face

        property var aimed: null

        function target() {
            return aimed;
        }
        function land() {
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "ffmpeg": true,
                "python3": true
            };
            daemon.face = face;
            face.aimed = {
                "action": h.convert(),
                "choice": "PNG"
            };
            // One file that never lands: the wait ends with it, nothing starts, nothing is left
            h.drop(["file:///data/gone.png"]);
            tally.check("a drop on a tile waits for its row", daemon.waiting.length, 1);
        }, () => {
            tally.check("a drop that never lands stops the wait", [daemon.waiting, h.job("ffmpeg").length], [[], 0]);
        }]

    Timer {
        property int step: 0

        interval: 150
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length) {
                stop();
                return tally.finish();
            }
            try {
                h.steps[step++]();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
        }
    }
}
