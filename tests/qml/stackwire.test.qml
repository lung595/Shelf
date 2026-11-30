import QtQuick
import qs.Common
import qs.Services
import "core/Actions.js" as Actions

// Lot 6 wired in the daemon, with a fake DMSService, ClipboardService, file system and tools: ticks
// belong to one tab (a switch clears them, a row that leaves drops its tick), the stack's actions
// fit its rows, "Join texts" puts the full texts together on the clipboard, ZIP runs one job whose
// result lands on the shelf and remembers no choice; the paste queue takes new copies in order but
// not the copy its own paste makes, pastes its next entry, lets a deleted one go, and answers the
// command line. Made-up samples only. Run with tests/qml/run.sh.
Item {
    id: h

    property var files: []

    function entry(id, text, ago) {
        return {
            "id": id,
            "preview": text,
            "isImage": false,
            "mimeType": "text/plain",
            "size": text.length,
            "timestamp": Math.floor(Date.now() / 1000) - (ago ?? 0),
            "pinned": false
        };
    }
    // A new entry reaches the history, as DMS announces it
    function copied(e) {
        dms.history.unshift(e);
        dms.clipboardStateUpdate({
            "revision": ++dms.revision
        });
    }
    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
    }
    function ids(model) {
        return Array.from({
            "length": model.count
        }, (_, i) => model.get(i).id);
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

    // Answers on the next turn, as the socket does; the history is newest first
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property int revision: 5
        property var history: [h.entry(4, "first line\n", 300), h.entry(3, "second line", 600)]
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            Qt.callLater(() => callback(reply(method, params)));
        }
        function reply(method, p) {
            if (method === "clipboard.getState")
                return {
                    "result": {
                        "revision": revision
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
            if (method === "clipboard.deleteEntry") {
                history = history.filter(e => e.id !== p.id);
                Qt.callLater(() => clipboardStateUpdate({
                        "revision": ++revision
                    }));
            }
            return {
                "result": "ok"
            };
        }
    }
    QtObject {
        id: clipboard

        property var log: []

        function pasteEntry(entry, close) {
            log.push(entry.id);
            close();
        }
        function pasteClipboard(close) {
            log.push("clipboard");
            close();
        }
    }
    QtObject {
        id: plugins

        property var state: ({})

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            state[key] = value;
        }
    }
    // Made-up file system: every path is a 2 KiB file, every write works, nothing is deleted
    readonly property var disk: (argv, input, done) => done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "2048 regular file\n" : "")
    // Made-up tools: each one logged and done on the next turn
    QtObject {
        id: bench

        property var log: []

        function spawn(argv, on) {
            log.push(argv[0]);
            Qt.callLater(() => on.exit(argv[0] === "realpath" ? 1 : 0));
            return {
                "kill": () => {}
            };
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
        clipboard: clipboard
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
                "7z": true
            };
            daemon.pluginService = plugins;
            h.files = daemon.accept({
                "urls": ["file:///data/a.pdf", "file:///data/b.pdf"]
            });
            daemon.face = faceStub;
        }, () => {
            // The shelf: two PDFs ticked
            h.files.forEach(id => daemon.tick(id));
            tally.check("two shelf files ticked, in tick order", daemon.picked.map(r => r.id), h.files);
            tally.check("two PDFs can be dragged, zipped, merged, renamed or share an action", daemon.stackActions.map(a => a.id), ["drag", "zip", "merge", "rename", "all"]);
            daemon.tick(h.files[0]);
            tally.check("a second tick unticks", daemon.ticks, [h.files[1]]);
            daemon.tab = "clipboard";
            tally.check("a tab switch clears the ticks", daemon.ticks, []);
            tally.check("the clipboard rows", h.ids(daemon.clipItems), [4, 3]);
            daemon.tick(4);
            daemon.tick(3);
            tally.check("two texts can be dragged, joined or compared", daemon.stackActions.map(a => a.id), ["drag", "join", "compare"]);
            daemon.stack("join");
            tally.check("the join clears the ticks", daemon.ticks, []);
        }, () => {
            tally.check("the full texts were read, in tick order", h.sent("clipboard.getEntry"), ['clipboard.getEntry {"id":4}', 'clipboard.getEntry {"id":3}']);
            tally.check("joined on the clipboard, one line each", h.sent("clipboard.copy"), ['clipboard.copy {"text":"first line\\nsecond line"}']);
            // ZIP on the shelf
            daemon.tab = "shelf";
            h.files.forEach(id => daemon.tick(id));
            daemon.stack("zip");
            tally.check("ZIP starts one job and clears the ticks", [daemon.jobs.items.count, daemon.ticks, daemon.store.items.get(daemon.store.indexOf(h.files[0])).op], [1, [], "ZIP"]);
        }, () => {
            tally.check("7z ran", bench.log.includes("7z"), true);
            tally.check("its result is on the shelf, the job forgotten", [daemon.store.items.count, daemon.jobs.items.count], [3, 0]);
            tally.check("no choice remembered for a stack", daemon.jobs.remembered(), ({}));
            // The queue starts with the ticked clipboard row
            daemon.tab = "clipboard";
            daemon.tick(3);
            daemon.startQueue();
            tally.check("the queue starts with the ticked row, the ticks cleared", [daemon.queue.items.map(it => it.id), daemon.ticks], [[3], []]);
            h.copied(h.entry(8, "third"));
            h.copied(h.entry(9, "fourth"));
        }, () => {
            tally.check("new copies join the queue in the order they were copied", daemon.queue.items.map(it => it.id), [3, 8, 9]);
            tally.check("a copy older than the queue stays out", daemon.queue.items.some(it => it.id === 4), false);
            tally.check("the next paste gives the first", daemon.queueNext(), true);
            tally.check("pasted by its id", clipboard.log, [3]);
            // Its paste copies it again, under a new id here
            h.copied(h.entry(10, "second line"));
            h.copied(h.entry(11, "fifth"));
        }, () => {
            tally.check("the queue's own copy stays out, the next copy joins", daemon.queue.items.map(it => it.id), [3, 8, 9, 11]);
            daemon.tick(9);
            dms.reply("clipboard.deleteEntry", {
                "id": 9
            });
        }, () => {
            tally.check("a deleted entry leaves the queue", daemon.queue.items.map(it => it.id), [3, 8, 11]);
            tally.check("and its tick", daemon.ticks, []);
            const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.queue === "function");
            tally.check("the command line sees the queue", JSON.parse(ipc.queue("status")), {
                "on": true,
                "next": 2,
                "total": 3
            });
            tally.check("next from the command line", [ipc.queue("next"), ipc.queue("next")], ["SHELF_OK", "SHELF_OK"]);
            tally.check("pasted in order", clipboard.log, [3, 8, 11]);
            tally.check("the last paste ends the queue", [daemon.queue.on, ipc.queue("next"), JSON.parse(ipc.queue("status")).on], [false, "SHELF_QUEUE_EMPTY", false]);
            tally.check("start, stop", [ipc.queue("start"), daemon.queue.on, ipc.queue("stop"), daemon.queue.on], ["SHELF_OK", true, "SHELF_OK", false]);
            tally.check("anything else says how", ipc.queue("pause"), "SHELF_USAGE: queue start|stop|next|status");
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
