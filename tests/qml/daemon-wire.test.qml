import QtQuick
import qs.Common
import qs.Services
import "core/Actions.js" as Actions

// Lots 2 and 3 wired in the daemon, with a fake DMSService, ClipboardService, PluginService, file
// system and tools: a new secret leaves DMS's history for the top of the clipboard tab (masked,
// counting down, shown only while revealed), an entry present at load or pinned stays, a held
// secret pastes as text, comes back and is caught again, "not sensitive" puts it back for good;
// the shelf is the store's, newest first, a secret text dropped on it is held instead, an action
// runs a real job (the remembered choice, the copied hash compared), a drag out empties the shelf
// only when asked; and no secret reaches the plugin's state. Made-up samples only.
// Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string token: "ghp_" + "Ab1".repeat(12)
    readonly property string oldToken: "ghp_" + "Cd2".repeat(12)
    readonly property string token2: "ghp_" + "Ef3".repeat(12)
    readonly property string password: "made-up pass phrase 7"
    readonly property string sha: "ab".repeat(32)
    property string isoId: ""
    property string textId: ""
    // Texts the store wrote into its cache, by path: they read back with cat
    property var written: ({})
    property var opens: []
    // Every row the clipboard tab was handed, as it was painted first
    property var painted: []
    property var queued: []
    property bool stall: false

    function entry(id, text, more) {
        return Object.assign({
            "id": id,
            "preview": text,
            "isImage": false,
            "mimeType": "text/plain",
            "size": text.length,
            "timestamp": Math.floor(Date.now() / 1000) - 300,
            "pinned": false
        }, more ?? {});
    }
    // A new entry reaches the history, as DMS announces it
    function copied(e) {
        dms.history.unshift(e);
        dms.revision++;
        dms.clipboardStateUpdate({
            "revision": dms.revision
        });
    }
    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
    }

    // Answers on the next turn, as the socket does; the history is newest first
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property int revision: 5
        property var history: [h.entry(4, h.sha), h.entry(3, h.oldToken, {
                "timestamp": Math.floor(Date.now() / 1000) - 600
            })]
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
            // DMS announces the change, as after any write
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
            log.push("pasteEntry");
            close();
        }
        function pasteClipboard(close) {
            log.push("pasteClipboard");
            close();
        }
    }
    // The plugin's state, as PluginService keeps it; every save is logged as text
    QtObject {
        id: plugins

        property var state: ({
                "lastChoices": {
                    "iso/checksum": "md5"
                }
            })
        property var saved: []

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            saved.push(key + " " + JSON.stringify(value));
            state[key] = value;
        }
    }
    // Made-up file system: every path is a 2 KiB file, every write works, nothing is deleted, a
    // text written into the cache reads back
    readonly property var disk: (argv, input, done) => {
        if (argv[0] === "sh" && input !== null)
            h.written[argv[2] + "/" + argv[3]] = input;
        done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "2048 regular file\n" : argv[0] === "cat" ? h.written[argv[2]] ?? "" : "");
    }
    // What gio is asked to open
    readonly property var opener: (argv, done) => {
        h.opens.push(argv);
        done(0, "");
    }
    // Made-up tools: the hash helper prints the three hashes; every tool succeeds on the next turn
    QtObject {
        id: bench

        function spawn(argv, on) {
            // A mount that never ends, to watch it run
            if (argv[0] === "udisksctl" && h.stall)
                return {
                    "kill": () => {}
                };
            Qt.callLater(() => {
                if (argv[0] === "python3")
                    ["P 50", "sha256 " + h.sha, "sha1 " + "cd".repeat(20), "md5 " + "ef".repeat(16)].forEach(line => on.stdout(line));
                on.exit(argv[0] === "realpath" ? 1 : 0);
            });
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
    // What the daemon needs of a face here: that there is one, and where a QR code goes
    Item {
        id: faceStub
        property var qr: null
        function showQr(id, text) {
            qr = [id, text];
        }
    }
    // As the face listens (ui/ShelfFace.qml): the daemon's newest face hears the ask
    Connections {
        target: daemon
        function onQrAsked(id, text) {
            daemon.face?.showQr(id, text);
        }
    }
    Connections {
        target: daemon.feed.rows
        function onRowsInserted(parent, first, last) {
            for (let i = first; i <= last; i++)
                h.painted.push(daemon.feed.rows.get(i).title);
        }
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            tally.check("at load the daemon reads the history's revision and its newest entry", dms.log.map(s => s.split(" ")[0]), ["clipboard.getState", "clipboard.search"]);
            tally.check("the load revision is kept", daemon.secrets.loadRevision, 5);
            // The store and the tools get their fakes before the plugin's state arrives
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = bench;
            daemon.tools.present = {
                "python3": true,
                "7z": true
            };
            daemon.pluginService = plugins;
            tally.check("the remembered choices and the saved items come back", [daemon.jobs.lastChoice("iso", "checksum"), daemon.store.loaded, daemon.shelfItems === daemon.store.items], ["md5", true, true]);
            h.copied(h.entry(8, h.token));
        }, () => {
            tally.check("a new secret leaves DMS's history", [h.sent("clipboard.deleteEntry"), dms.history.map(e => e.id)], [['clipboard.deleteEntry {"id":8}'], [4, 3]]);
            const row = daemon.feed.rows.get(0);
            tally.check("it sits on top of the clipboard tab, masked", [daemon.feed.top, row.id, row.kind, row.title, row.plain, row.sub, row.ttl], [1, -1, "secret", daemon.secrets.items.get(0).masked, daemon.secrets.items.get(0).masked, "GitHub token", 300]);
            tally.check("the mask is not the secret", row.plain === h.token || row.plain.includes("Ab1Ab1"), false);
            daemon.feed.rows.setProperty(0, "revealed", true);
            tally.check("revealed, it shows its text", daemon.feed.rows.get(0).plain, h.token);
            daemon.feed.rows.setProperty(0, "revealed", false);
            tally.check("let go, the mask again", daemon.feed.rows.get(0).plain, daemon.secrets.items.get(0).masked);
            // The face arrives
            daemon.face = faceStub;
        }, () => {
            const ids = Array.from({
                "length": daemon.feed.rows.count
            }, (_, i) => daemon.feed.rows.get(i).id);
            tally.check("the open face lists the history under the held secret", ids, [-1, 4, 3]);
            tally.check("an entry present at load is never deleted", h.sent("clipboard.deleteEntry").length, 1);
            const left = daemon.feed.rows.get(0).left;
            tally.check("the countdown runs while the face is open", left > 290 && left <= 300, true);
            tally.check("the copied hash is the newest entry's text", daemon.clipText(), h.sha);
            // The shelf: a file, a secret text, a plain text
            h.isoId = daemon.accept({
                "urls": ["file:///data/disk.iso"]
            })[0];
            tally.check("a secret dropped on the shelf is held, not kept", [daemon.accept({
                    "text": h.token2,
                    "hasText": true
                }), daemon.feed.top, daemon.feed.rows.get(0).sub], [[], 2, "GitHub token"]);
            h.textId = daemon.accept({
                "text": "made up words",
                "hasText": true
            })[0];
            const shelf = daemon.shelfItems;
            tally.check("the shelf lists the store's rows, newest first", [shelf.count, shelf.get(0).id, shelf.get(1).id, shelf.get(1).title, shelf.get(1).kind, shelf.get(1).url], [2, h.textId, h.isoId, "disk.iso", "iso", "file:///data/disk.iso"]);
            // A dropped link is its text, not its cache file: Enter opens it, Ctrl+C and Clean copy it
            daemon.files.runner = Qt.binding(() => h.opener);
            const link = daemon.accept({
                "urls": ["https://example.org/made-up?utm_source=x"]
            })[0];
            const at = daemon.store.indexOf(link);
            tally.check("a dropped link is kept as a link", shelf.get(at).kind, "link");
            daemon.launch(shelf, at);
            tally.check("Enter opens the link, not its cache file", h.opens, [["gio", "open", "https://example.org/made-up?utm_source=x"]]);
            daemon.copy(shelf, at);
            daemon.run(shelf, at, Actions.quick.link[1], "");
            tally.check("Ctrl+C copies its text, Clean copies it without trackers", [h.sent("clipboard.copy").slice(-2), h.sent("clipboard.copyFile").length], [['clipboard.copy {"text":"https://example.org/made-up?utm_source=x"}', 'clipboard.copy {"text":"https://example.org/made-up"}'], 0]);
            daemon.run(shelf, daemon.store.indexOf(h.textId), Actions.quick.text[0], "");
            tally.check("Plain text on a dropped text pastes its words", h.sent("clipboard.copy").pop(), 'clipboard.copy {"text":"made up words"}');
            daemon.remove(shelf, daemon.store.indexOf(link));
            // The checks below count the copies from here
            dms.log = dms.log.filter(s => !s.startsWith("clipboard.copy "));
            daemon.run(shelf, daemon.store.indexOf(h.isoId), Actions.quick.iso[0], "");
            tally.check("an action runs a real job on the row", [shelf.get(1).op, daemon.working, daemon.jobs.items.count], ["Checksum", true, 1]);
        }, () => {
            tally.check("the words went to the app below; the cleaned link only to the clipboard", clipboard.log, ["pasteClipboard"]);
            clipboard.log = [];
            const iso = daemon.shelfItems.get(daemon.store.indexOf(h.isoId));
            tally.check("the checksum is compared with the copied hash", [iso.op, iso.done, iso.ok, daemon.jobs.items.count], ["", "Checksum verified", true, 0]);
            tally.check("no file came of it: no new item", daemon.shelfItems.count, 2);
            tally.check("the choice used is saved for next time", plugins.state.lastChoices, {
                "iso/checksum": "md5"
            });
            // Drags out: back on the Island, then into an app; the shelf keeps its items by default
            daemon.grabbed = {
                "model": daemon.store.items,
                "id": h.isoId,
                "home": true
            };
            daemon.release(Qt.CopyAction);
            tally.check("a drag back onto the Island is no drop", daemon.shelfItems.get(1).done, "Checksum verified");
            daemon.grabbed = {
                "model": daemon.store.items,
                "id": h.isoId
            };
            daemon.release(Qt.CopyAction);
            tally.check("a drag into an app keeps the item by default", [daemon.shelfItems.count, daemon.shelfItems.get(1).done], [2, "Dropped"]);
            daemon.store.emptyAfterDrop = true;
            daemon.togglePin(daemon.shelfItems, 1);
            daemon.grabbed = {
                "model": daemon.store.items,
                "id": h.isoId
            };
            daemon.release(Qt.CopyAction);
            tally.check("emptying after a drop spares a pinned item", daemon.shelfItems.count, 2);
            daemon.grabbed = {
                "model": daemon.store.items,
                "id": h.textId
            };
            daemon.release(Qt.CopyAction);
            tally.check("and takes an unpinned one", [daemon.shelfItems.count, daemon.shelfItems.get(0).id], [1, h.isoId]);
            // Back to the clipboard tab: the dropped secret goes, the first one pastes
            daemon.remove(daemon.feed.rows, 0);
            tally.check("a held secret removed leaves the tab at once, kept for undo", [daemon.feed.top, daemon.secrets.items.count, daemon.feed.rows.get(0).id], [1, 2, -1]);
            daemon.commit();
            tally.check("once the undo time is over, it is forgotten", [daemon.feed.top, daemon.secrets.items.count, daemon.feed.rows.get(0).id], [1, 1, -1]);
            const before = dms.log.length;
            daemon.togglePin(daemon.feed.rows, 0);
            tally.check("a held secret has no pin", dms.log.length, before);
            daemon.paste(daemon.feed.rows, 0, false);
        }, () => {
            tally.check("a held secret pastes as a new text", [h.sent("clipboard.copy"), clipboard.log], [['clipboard.copy {"text":"' + h.token + '"}'], ["pasteClipboard"]]);
            // The paste came back as a new history entry
            h.copied(h.entry(11, h.token));
        }, () => {
            tally.check("pasted back, it leaves the history again and is held once", [h.sent("clipboard.deleteEntry").pop(), daemon.secrets.items.count, daemon.feed.top], ['clipboard.deleteEntry {"id":11}', 1, 1]);
            tally.check("with the face open, it was never painted in the clear", h.painted.some(t => t.includes(h.token)), false);
            daemon.run(daemon.feed.rows, 0, {
                "icon": "lock_open",
                "label": "Not sensitive"
            }, "");
        }, () => {
            tally.check("not sensitive: back into the history", h.sent("clipboard.store").length, 1);
            tally.check("and off the top of the tab", [daemon.secrets.items.count, daemon.feed.top, daemon.feed.rows.get(0).id], [0, 0, 4]);
            // The pane's QR button: the code of the row's whole text, drawn by the face
            daemon.run(daemon.feed.rows, 0, {
                "key": "qr",
                "icon": "qr_code_2",
                "label": "QR code",
                "choices": []
            }, "");
            // The stored text comes back, and a pinned secret is copied
            dms.history.unshift(h.entry(12, h.token));
            h.copied(h.entry(13, h.token2, {
                "pinned": true
            }));
        }, () => {
            tally.check("the pane's QR code is drawn by the face, never DMS's window", faceStub.qr, [4, h.sha]);
            tally.check("neither the trusted text nor a pinned entry is caught", [h.sent("clipboard.deleteEntry").length, daemon.secrets.items.count], [2, 0]);
            // A password manager's copy, then the face closes while it is shown
            daemon.secrets.hold(h.password);
            tally.check("a held password is on top too", [daemon.feed.top, daemon.feed.rows.get(0).kind, daemon.feed.rows.get(0).sub], [1, "secret", "Password"]);
            daemon.feed.rows.setProperty(0, "revealed", true);
            daemon.face = null;
            tally.check("closing the face masks it again", [daemon.feed.rows.get(0).revealed, daemon.feed.rows.get(0).plain === h.password], [false, false]);
            const leaked = plugins.saved.filter(s => [h.token, h.oldToken, h.token2, h.password, "made up words"].some(t => s.includes(t)));
            tally.check("the plugin's state got no secret and no dropped text", [plugins.saved.length > 0, leaked.length], [true, 0]);
            // A search filters the held secrets as it filters the history; the queue keeps what it hides
            daemon.secrets.items.setProperty(0, "added", Date.now() - 60000);
            daemon.startQueue();
            daemon.secrets.hold(h.token2);
        }, () => {
            h.queued = daemon.queue.items.map(it => it.id);
            tally.check("a secret held after the queue started joins it", h.queued, [daemon.feed.rows.get(0).id]);
            daemon.feed.query = "PASS phrase";
            tally.check("a search keeps only the held secret it matches, case aside", [daemon.feed.top, daemon.feed.rows.get(0).sub], [1, "Password"]);
            tally.check("the queue keeps the one it hides", daemon.queue.items.map(it => it.id), h.queued);
            daemon.feed.query = "";
        }, () => {
            tally.check("cleared, both are back, newest first", [daemon.feed.top, daemon.feed.rows.get(0).sub, daemon.feed.rows.get(1).sub], [2, "GitHub token", "Password"]);
            tally.check("the secret held before the queue does not join it", daemon.queue.items.map(it => it.id), h.queued);
            daemon.stopQueue();
            // A job whose tool tells no progress (a mount), started from its tile
            h.stall = true;
            daemon.tools.present = Object.assign({
                "udisksctl": true
            }, daemon.tools.present);
            daemon.run(daemon.shelfItems, daemon.store.indexOf(h.isoId), Actions.quick.iso[1], "", true);
        }, () => {
            const iso = daemon.shelfItems.get(daemon.store.indexOf(h.isoId));
            tally.check("a job that tells no progress stays indeterminate on its row and its tile", [iso.op, iso.progress, daemon.actedProgress], ["Mount", -1, -1]);
            // The tick copies a real job's progress only onto rows a face shows
            const tick = daemon.data.find(o => o.objectName === "tick");
            const face = daemon.face;
            daemon.face = null;
            const closed = tick.running;
            daemon.face = face ?? faceStub;
            const open = tick.running;
            daemon.working = false;
            tally.check("the tick runs for a real job only while a face is open, and not with no work", [closed, open, tick.running, daemon.ticking], [false, true, false, false]);
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
