import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// Ctrl+V where wl-paste is missing (the fake runner answers -1): DMS's newest history entry lands
// on the shelf, as a drop of it would: a text or a picture lands in the cache, a secret is held
// in memory and never written, a held secret coming back is not added twice, an entry deleted
// and held for undo is skipped, and the history is only read. With words in the search, the key
// is left to the search field. The live clipboard's own path is clippaste.test.qml's.
// Made-up entries only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string token: "ghp_" + "Kq4".repeat(12)
    // A made-up 1×1 picture
    readonly property string png: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
    // DMS's newest entry, as getEntry gives it
    property var newest: text(7, "made up note for the shelf")
    // The history clipboard.search lists, newest first; just the newest entry when empty
    property var history: []
    // What the store wrote to its cache, in order: the input of each write
    property var written: []

    function text(id, words) {
        return {
            "id": id,
            "isImage": false,
            "mimeType": "text/plain",
            "data": Actions.toBase64(words)
        };
    }

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method);
            if (method === "clipboard.search")
                return callback({
                    "result": {
                        "entries": (h.history.length > 0 ? h.history : [h.newest]).map(e => ({
                                    "id": e.id,
                                    "preview": "",
                                    "isImage": e.isImage,
                                    "mimeType": e.mimeType,
                                    "size": 30,
                                    "pinned": false
                                })),
                        "total": 1,
                        "hasMore": false
                    }
                });
            if (method === "clipboard.getEntry")
                return callback({
                    "result": [h.newest].concat(h.history).find(e => e.id === params.id) ?? null
                });
            callback({
                "result": {}
            });
        }
        function sent() {
            const out = log;
            log = [];
            return out;
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        tab: "shelf"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    // Ctrl+V; whether the face took it
    function paste() {
        const event = {
            "key": Qt.Key_V,
            "modifiers": Qt.ControlModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }

    readonly property var steps: [() => {
            // Every write succeeds, and stat says 30 bytes
            daemon.store.runner = (argv, input, done) => {
                if (input !== null)
                    h.written.push(input);
                done(0, argv[0] === "stat" ? "30 regular file" : "");
            };
            // No wl-paste on this machine
            daemon.files.runner = (argv, done) => done(-1, "");
            dms.sent();
            tally.check("Ctrl+V on the Shelf tab is taken", paste(), true);
            tally.check("the history is only read", dms.sent().filter(m => !["clipboard.search", "clipboard.getEntry"].includes(m)), []);
            tally.check("the newest text lands on the shelf, written to the cache", [daemon.store.items.count, h.written], [1, ["made up note for the shelf"]]);
            // wl-paste is there but cannot work here: the watcher gave up, the list fails
            h.newest = text(7, "made up second note");
            daemon.selection._fails = 99;
            daemon.files.runner = (argv, done) => done(1, "");
            const toasts = ToastService.shown;
            paste();
            tally.check("a wl-paste that cannot work here: DMS's newest entry lands, nothing says the clipboard is empty", [daemon.selection.available, daemon.store.items.count, h.written.slice(-1), ToastService.shown - toasts], [false, 2, ["made up second note"], 0]);
            daemon.store.remove(daemon.store.items.get(0).id);
            h.written.pop();
            daemon.files.runner = (argv, done) => done(-1, "");
        }, () => {
            h.newest = text(8, h.token);
            paste();
            tally.check("a secret is held, never written nor shelved", [daemon.store.items.count, h.written.length, daemon.secrets.items.count], [1, 1, 1]);
            paste();
            tally.check("the same secret again is held once", [daemon.store.items.count, daemon.secrets.items.count], [1, 1]);
        }, () => {
            // A password manager's copy: no pattern knows it, only the held secrets do
            daemon.secrets.hold("made up pass phrase");
            h.newest = text(9, "made up pass phrase");
            paste();
            tally.check("a held secret that no pattern knows is not shelved either", [daemon.store.items.count, h.written.length, daemon.secrets.items.count], [1, 1, 2]);
        }, () => {
            h.newest = {
                "id": 10,
                "isImage": true,
                "mimeType": "image/png",
                "data": h.png
            };
            // The write is left unanswered: a row would load a picture that is not on disk
            const argvs = [];
            daemon.store.runner = (argv, input, done) => argv[0] === "install" ? done(0, "") : argvs.push(argv);
            paste();
            tally.check("a picture is written as a picture, from its data", [argvs.map(a => a[a.length - 1]), argvs[0]?.[3].endsWith(".png")], [["base64"], true]);
        }, () => {
            // A file manager's copy: the files land as a drop of them would, not their URIs as a text
            h.newest = {
                "id": 11,
                "isImage": false,
                "mimeType": "text/uri-list",
                "data": Actions.toBase64("file:///d/made%20up.txt\r\nfile:///d/other.pdf\r\n")
            };
            h.written = [];
            daemon.store.runner = (argv, input, done) => done(0, argv[0] === "stat" ? "30 regular file" : "");
            paste();
            tally.check("a copied file lands as itself, each one, no text written", [daemon.store.items.count, daemon.store.items.get(0).path, daemon.store.items.get(1).path, h.written], [3, "/d/other.pdf", "/d/made up.txt", []]);
        }, () => {
            face.search.text = "made";
            dms.sent();
            tally.check("words in the search: the key is the search field's", [paste(), dms.sent()], [false, []]);
            face.search.text = "";
            daemon.tab = "clipboard";
        }, () => {
            dms.sent();
            tally.check("on the Clipboard tab the key is taken too: the files already there are not added twice", [paste(), dms.sent().filter(m => m === "clipboard.getEntry"), daemon.store.items.count], [true, ["clipboard.getEntry"], 3]);
        }, () => {
            // The newest entry was just deleted and waits for undo: the next one lands, not it
            daemon.tab = "shelf";
            h.history = [text(13, "made up deleted note"), text(12, "made up older note")];
            daemon.hold("clipboard", [{
                    "model": daemon.feed.rows,
                    "row": {
                        "id": 13
                    }
                }]);
            h.written = [];
            daemon.store.runner = (argv, input, done) => {
                if (input !== null)
                    h.written.push(input);
                done(0, argv[0] === "stat" ? "30 regular file" : "");
            };
            paste();
            tally.check("an entry held for undo is skipped: the next newest lands", [daemon.store.items.count, h.written], [4, ["made up older note"]]);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
