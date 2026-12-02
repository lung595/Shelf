import QtQuick
import qs.Services

// The add and paste IPC verbs. add shelves an absolute path as a drop of it would, once; anything
// else is refused and nothing runs. paste N pastes the Nth newest (held secrets first,
// then the history, an entry held for undo skipped); paste NAME pastes the pinned entry so named,
// the exact name before a partial one, and refuses an unknown or ambiguous one.
// A fake DMS and clipboard record what would be pasted. Made-up entries only. Run with tests/qml/run.sh.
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

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var copied: []
        function sendRequest(method, params, callback) {
            if (method === "clipboard.search")
                return callback({
                    "result": {
                        "entries": [23, 22, 21].map(id => ({
                                    "id": id,
                                    "preview": "",
                                    "isImage": false,
                                    "mimeType": "text/plain",
                                    "size": 5,
                                    "pinned": false
                                })),
                        "total": 3,
                        "hasMore": false
                    }
                });
            if (method === "clipboard.copy")
                copied = copied.concat([params.text]);
            callback({
                "result": {}
            });
        }
    }

    QtObject {
        id: clip
        property var pasted: []
        property int delivered: 0
        function pasteEntry(entry, done) {
            pasted = pasted.concat([entry.id]);
            done?.();
        }
        function pasteClipboard(done) {
            delivered++;
            done?.();
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        clipboard: clip
    }
    Tally {
        id: tally
    }

    Component.onCompleted: {
        try {
            const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.queue === "function");
            const argvs = [];
            daemon.store.runner = (argv, input, done) => {
                argvs.push(argv);
                done(0, argv[0] === "stat" ? "30 regular file" : "");
            };

            tally.check("a relative path, a newline or nothing is refused, nothing run", ["d/x.txt", "../x", "", "/d/a\n/etc/b"].map(p => ipc.add(p)).concat([argvs.length]), new Array(4).fill("SHELF_USAGE: add /absolute/path").concat([0]));
            tally.check("an absolute path is shelved, its stat an argv", [ipc.add("/d/made up.txt"), daemon.store.items.count, argvs[0]], ["SHELF_OK", 1, ["stat", "-L", "-c", "%s %F", "--", "/d/made up.txt"]]);
            ipc.add("/d/made up.txt");
            tally.check("the same path again is not added twice", daemon.store.items.count, 1);
            daemon.store.runner = (argv, input, done) => done(1, "");
            const shown = ToastService.shown;
            ipc.add("/d/gone.txt");
            tally.check("a path that does not exist is not shelved, and says so", [daemon.store.items.count, ToastService.shown - shown], [1, 1]);

            tally.check("paste with nothing is refused", ipc.paste(" "), "SHELF_USAGE: paste N|NAME");
            tally.check("paste 2 with no held secret: the second newest entry", [ipc.paste("2"), clip.pasted], ["SHELF_OK", [22]]);
            tally.check("past the history: nothing pasted", [ipc.paste("9"), clip.pasted], ["SHELF_OK", [22]]);

            daemon.secrets.hold("made up pass phrase one");
            daemon.secrets.hold("made up pass phrase two");
            ipc.paste("1");
            tally.check("paste 1 with held secrets: the newest secret, as a new text, then the paste key", [dms.copied, clip.delivered, clip.pasted], [["made up pass phrase two"], 1, [22]]);
            ipc.paste("3");
            tally.check("paste 3: past both secrets, the newest history entry", clip.pasted, [22, 23]);
            daemon.undo = {
                "ids": [23],
                "floor": 0
            };
            ipc.paste("3");
            tally.check("an entry held for undo is skipped", clip.pasted, [22, 23, 22]);
            daemon.undo = null;

            daemon.feed.names = {
                "21": "sig",
                "22": "signature long",
                "30": "addr home",
                "31": "addr work"
            };
            tally.check("an exact name before a partial one", [ipc.paste("SIG"), clip.pasted.slice(-1)], ["SHELF_OK", [21]]);
            tally.check("the only name that holds it", [ipc.paste("long"), clip.pasted.slice(-1)], ["SHELF_OK", [22]]);
            daemon.undo = {
                "ids": [21],
                "floor": 0
            };
            tally.check("a named entry held for undo is gone: the partial one is the only one left", [ipc.paste("sig"), clip.pasted.slice(-1)], ["SHELF_OK", [22]]);
            daemon.undo = null;
            tally.check("an ambiguous or unknown name pastes nothing", [ipc.paste("addr"), ipc.paste("nope"), clip.pasted.length], ["SHELF_NOT_FOUND", "SHELF_NOT_FOUND", 6]);
            daemon.clipboard = null;
            tally.check("no clipboard service: unavailable", ipc.paste("1"), "SHELF_UNAVAILABLE");
        } catch (e) {
            tally.check("no error", String(e), "");
        }
        tally.finish();
    }
}
