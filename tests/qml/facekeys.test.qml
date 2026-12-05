import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// The face's keys on ticked rows and on the clipboard tab: Ctrl+S
// with rows ticked pins them all, or unpins them all when every one is pinned already; Ctrl+C on
// a clipboard row puts that entry back on the clipboard and leaves the face open (not with words
// in the search). → widens the preview and ← narrows it, on both tabs; with words typed → is the
// field's, and an arrow the pane's editor let pass is the text's. Made-up rows and entries only,
// nothing runs.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var ids: ({})

    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function pins() {
        return Object.keys(h.ids).filter(n => daemon.store.items.get(daemon.store.indexOf(h.ids[n])).pinned).sort();
    }
    function key(k, modifiers) {
        const e = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(e);
        return e.accepted;
    }
    function ctrl(k) {
        return h.key(k, Qt.ControlModifier);
    }
    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
    }
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []
        readonly property var history: [["made up note", 12], ["#FDB975", 11]].map(([text, id]) => ({
                    "id": id,
                    "preview": text,
                    "isImage": false,
                    "mimeType": "text/plain",
                    "size": text.length,
                    "timestamp": Math.floor(Date.now() / 1000) - 300,
                    "pinned": false
                }))

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            if (method === "clipboard.getState")
                return callback({
                    "result": {
                        "revision": 1
                    }
                });
            if (method === "clipboard.search")
                return callback({
                    "result": {
                        "entries": history,
                        "total": history.length,
                        "hasMore": false
                    }
                });
            callback({
                "result": "ok"
            });
        }
    }
    QtObject {
        id: clipboard

        function pasteEntry(entry, close) {
            close();
        }
        function pasteClipboard(close) {
            close();
        }
    }
    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
        clipboard: clipboard
    }
    ShelfFace {
        id: face

        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = (argv, input, done) => done && done(0, argv[0] === "stat" ? "1000 regular file" : "");
            ["a.txt", "b.pdf", "c.png"].forEach(h.add);
            daemon.tab = "shelf";
        }, () => {
            face.select(0);
            daemon.ticks = [h.ids["a.txt"], h.ids["b.pdf"], h.ids["c.png"]];
            tally.check("Ctrl+S on 3 ticked rows is taken and pins them all", [h.ctrl(Qt.Key_S), h.pins()], [true, ["a.txt", "b.pdf", "c.png"]]);
            h.ctrl(Qt.Key_S);
            tally.check("again, every ticked row pinned: it unpins them all", h.pins(), []);
            daemon.store.pin(h.ids["a.txt"], true);
            daemon.ticks = [h.ids["a.txt"], h.ids["b.pdf"]];
            h.ctrl(Qt.Key_S);
            tally.check("one of them pinned: the other gets pinned, the pinned one stays", h.pins(), ["a.txt", "b.pdf"]);
            daemon.ticks = [];
            face.select(daemon.store.indexOf(h.ids["c.png"]));
            h.ctrl(Qt.Key_S);
            tally.check("no tick: the current row alone, as before", h.pins(), ["a.txt", "b.pdf", "c.png"]);
            daemon.store.pin(h.ids["c.png"], false);
            daemon.store.items.setProperty(daemon.store.indexOf(h.ids["c.png"]), "missing", true);
            daemon.ticks = [h.ids["a.txt"], h.ids["b.pdf"], h.ids["c.png"]];
            h.ctrl(Qt.Key_S);
            tally.check("a missing file ticked takes no pin and keeps none from unpinning", h.pins(), []);
            daemon.ticks = [];
            face.select(0);
            tally.check("→ widens the preview as Space does, ← narrows it", [h.key(Qt.Key_Right), face.previewing, h.key(Qt.Key_Left), face.previewing], [true, true, true, false]);
            const held = k => {
                const e = {
                    "key": k,
                    "modifiers": Qt.NoModifier,
                    "accepted": false,
                    "isAutoRepeat": true
                };
                face.key(e);
                return face.previewing;
            };
            tally.check("held, neither does it again", [held(Qt.Key_Right), (face.previewing = true, held(Qt.Key_Left))], [false, true]);
            face.previewing = false;
            tally.check("Shift+→ widens nothing", [h.key(Qt.Key_Right, Qt.ShiftModifier), face.previewing], [false, false]);
            // The caret at the text's end or start: the pane's editor lets the arrow pass to the face
            const area = h.find(face, "editorArea");
            let ed = area;
            while (ed.undos === undefined)
                ed = ed.parent;
            ed.visible = true;
            area.forceActiveFocus();
            h.key(Qt.Key_Right);
            tally.check("an → the pane's editor let pass stays the text's: nothing widens", [face.focused === area, face.previewing], [true, false]);
            face.previewing = true;
            h.key(Qt.Key_Left);
            tally.check("nor does an ← it let pass narrow the wide preview", face.previewing, true);
            face.previewing = false;
            ed.visible = false;
            face.focusFace();
            face.search.text = "a";
        }, () => {
            tally.check("with words typed → is the field's", [h.key(Qt.Key_Right), face.previewing], [false, false]);
            face.previewing = true;
            tally.check("but ← still narrows the wide preview", [h.key(Qt.Key_Left), face.previewing, face.search.text], [true, false, "a"]);
            face.search.text = "";
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the clipboard tab shows the history", face.found, 2);
            face.select(0);
            tally.check("on the clipboard tab too: → widens, ← narrows", [h.key(Qt.Key_Right), face.previewing, h.key(Qt.Key_Left), face.previewing], [true, true, true, false]);
            face.select(0);
            const id = face.it.id;
            dms.log = [];
            const closed = PopoutService.closed;
            tally.check("Ctrl+C on a clipboard row is taken", h.ctrl(Qt.Key_C), true);
            tally.check("it copies that entry back, copy only, and the face stays", [h.sent("clipboard.copyEntry"), PopoutService.closed - closed], [['clipboard.copyEntry {"id":' + id + ',"textOnly":false}'], 0]);
            face.search.text = "made";
        }, () => {
            dms.log = [];
            tally.check("words in the search: Ctrl+C is the field's", [h.ctrl(Qt.Key_C), h.sent("clipboard.copyEntry")], [false, []]);
            tally.check("plain words: no type pill", h.find(face, "filterPill"), null);
            face.search.text = "is:link made";
        }, () => {
            tally.check("a leading is:link shows its pill in the search field", h.find(face, "filterPill")?.text, "Link");
            face.search.text = "";
        }]
    // The first item under `item` named `name`, else null
    function find(item, name) {
        for (const child of item.children) {
            if (child.objectName === name)
                return child;
            const deeper = find(child, name);
            if (deeper)
                return deeper;
        }
        return null;
    }
    Timer {
        property int step: 0

        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
