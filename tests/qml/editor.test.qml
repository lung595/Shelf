import QtQuick
import QtTest
import Quickshell.Io
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Edit.js" as Edit

// The pane's editor (ui/Editor.qml) on real store rows and the real feed: a Markdown file opens
// in live preview, every source character at its own position, its marks hidden off the cursor;
// a key is saved to the file 600 ms later through FileView (here Disk.js's pretend disk), an
// unchanged text is never written; undo and redo walk back and forth and are saved too; the find
// bar counts and selects matches; a plain .txt is plain text, flushed at once when the row
// changes; a binary file and a file over 1 MiB stay in the read-only preview; a copied text is
// edited through clipboard.editEntry, copied code keeps its coloured view, a copied note opens
// in live preview. A .py shows first in Source's coloured card (bat reading its path), a click
// or Ctrl+E turns it into the editor, numbered, and Esc, Ctrl+Enter or a click out saves it and
// gives the card back; a file whose name names no language is coloured in the one Code.detect finds.
// Made-up files and entries only. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string md: "# Title\n\nhello **bold** and more\n- [ ] buy milk\n"
    readonly property var texts: ({
            "1": "made up words for a test, nothing more",
            "2": "def add(a, b):\n    return a + b\n\nprint(add(1, 2))",
            "3": "# Made-up note\n\nA few words written for a test, **nothing** more.\n- [ ] one task"
        })

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var pending: []
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            pending.push({
                "method": method,
                "params": params,
                "callback": callback
            });
        }
        function answer(method) {
            const i = pending.findIndex(p => p.method === method);
            if (i < 0)
                return false;
            const p = pending.splice(i, 1)[0];
            p.callback(p.method === "clipboard.search" ? {
                "result": {
                    "entries": [1, 2, 3].map(id => ({
                                "id": id,
                                "preview": h.texts[id],
                                "isImage": false,
                                "mimeType": "text/plain",
                                "size": h.texts[id].length,
                                "timestamp": Math.floor(Date.now() / 1000) - 300,
                                "pinned": false
                            })),
                    "total": 3,
                    "hasMore": false
                }
            } : p.method === "clipboard.getEntry" ? {
                "result": {
                    "id": p.params.id,
                    "isImage": false,
                    "data": Actions.toBase64(h.texts[p.params.id])
                }
            } : {
                "result": "ok"
            });
            return true;
        }
        function edits() {
            return log.filter(l => l.startsWith("clipboard.editEntry"));
        }
    }

    // stat and head, as FilePreview starts them before the editor opens a file
    property var runs: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => {}
            };
        }
    }
    function peeked(size, head, stamp) {
        const stat = h.runs.find(r => r.argv[0] === "stat");
        h.runs = [];
        stat.on.stdout((stamp ?? "1700000000") + " " + size);
        stat.on.exit(0);
        const read = h.runs.find(r => r.argv[0] === "head");
        h.runs = [];
        read.on.stdout(head);
        read.on.exit(0);
        h.runs = [];
    }

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": "",
            "missing": false
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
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
    TestEvent {
        id: ev
    }
    readonly property string long: Array.from({
            "length": 400
        }, (_, i) => "echo " + (i + 1)).join("\n") + "\n"
    readonly property string py: "def add(a, b):\n    return a + b\n\nprint(add(1, 2))\n"
    // bat's run for a path, its argv; null when none
    function bat(path) {
        return h.runs.find(r => r.argv[0] === "bat" && r.argv[r.argv.length - 1] === path)?.argv ?? null;
    }

    function find(node, test, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return null;
        seen.add(node);
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = find(kid, test, seen);
            if (hit)
                return hit;
        }
        return null;
    }
    property var ed: null
    property var area: null
    property var peek: null
    property var hero: null
    property string edited: ""

    readonly property var steps: [() => {
            h.ed = find(face, o => o.undos !== undefined && o.want !== undefined);
            h.area = find(face, o => o.objectName === "editorArea");
            h.peek = find(face, o => o.counted !== undefined && o.want !== undefined);
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined);
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "bat": true
            };
            Disk.files["/made/up/notes.md"] = h.md;
            Disk.files["/made/up/todo.txt"] = "one two one";
            Disk.files["/made/up/blob.txt"] = "a\u0000b";
            Disk.files["/made/up/huge.txt"] = "x";
            Disk.files["/made/up/add.py"] = h.py;
            Disk.files["/made/up/helper.cfg"] = h.py;
            Disk.files["/made/up/long.sh"] = h.long;
            ["notes.md", "todo.txt", "blob.txt", "huge.txt", "photo.jpg", "add.py", "helper.cfg", "long.sh"].forEach(n => h.add(n));
            pick("notes.md");
        }, () => {
            h.peeked(h.md.length, h.md);
        }, () => {
            tally.check("a Markdown file opens in the editor, in live preview, the preview hidden", [ed.shows, ed.live, area.textFormat === TextEdit.RichText, peek.visible, hero.visible], [true, true, true, false, false]);
            tally.check("every source character at its own position", [area.length, Edit.plain(area.getText(0, area.length))], [h.md.length, h.md]);
            tally.check("off the cursor its marks are hidden, its task a box", [ed.drawn.includes("font-size:0.1pt"), ed.decor.some(d => d.kind === "box")], [true, true]);
            const at = h.md.indexOf("hello") + 5;
            area.cursorPosition = at;
            area.insert(at, "!");
            h.edited = h.md.slice(0, at) + "!" + h.md.slice(at);
            tally.check("a key changes the source, nothing written yet", [ed.src, Disk.writes], [h.edited, 0]);
        }, () => {
            tally.check("600 ms later the file holds it, written once", [Disk.files["/made/up/notes.md"], Disk.writes], [h.edited, 1]);
            tally.check("Shelf's own write: never offered back as a new file", daemon.arrivals._mine["/made/up/notes.md"], true);
            ed.save();
            tally.check("an unchanged text is not written again", Disk.writes, 1);
            ed.step(true);
            tally.check("undo takes the key back", ed.src, h.md);
        }, () => {
            tally.check("and saves that too", Disk.files["/made/up/notes.md"], h.md);
            ed.step(false);
            tally.check("redo puts it back", ed.src, h.edited);
            // A real key: Qt moves the cursor past it before it says the text changed
            area.forceActiveFocus();
            const at = h.edited.indexOf("and");
            area.cursorPosition = at;
            ev.keyClick(Qt.Key_Q, Qt.NoModifier, 0);
            tally.check("a key typed in live preview", ed.src, h.edited.slice(0, at) + "q" + h.edited.slice(at));
            ed.step(true);
            tally.check("undo puts the cursor back where the key was typed", [ed.src, area.cursorPosition], [h.edited, at]);
            ed.find();
            const field = find(face, o => o.placeholderText === "Find");
            field.text = "O";
            tally.check("find: every match, any case, counted", [ed.finding, ed.found.length, ed.match], [true, 3, 0]);
            ed.go(1);
            tally.check("next selects the second", [area.selectionStart, area.selectionEnd], [ed.found[1].from, ed.found[1].to]);
            ed.go(-1);
            ed.go(-1);
            tally.check("previous wraps round to the last", ed.match, 2);
            ed.finish();
            pick("todo.txt");
        }, () => {
            h.peeked(11, "one two one");
        }, () => {
            tally.check("the earlier file was flushed on leaving it", Disk.files["/made/up/notes.md"], h.edited);
            tally.check("a .txt is plain text in the theme's font", [ed.shows, ed.live, area.textFormat === TextEdit.PlainText, area.text], [true, false, true, "one two one"]);
            area.forceActiveFocus();
            area.cursorPosition = 4;
            ev.keyClick(Qt.Key_Q, Qt.NoModifier, 0);
            tally.check("a key typed in plain text", area.text, "one qtwo one");
            ed.step(true);
            tally.check("undo puts the cursor back where the key was typed, in plain text too", [area.text, area.cursorPosition], ["one two one", 4]);
            ev.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
            tally.check("Esc leaves the note's editor only: the keys go back to the face, the text stays", [area.activeFocus, ed.shows], [false, true]);
            area.insert(0, "zero ");
            pick("photo.jpg");
            tally.check("leaving the row writes at once, not 600 ms later", Disk.files["/made/up/todo.txt"], "zero one two one");
            pick("blob.txt");
        }, () => {
            h.peeked(3, "a\u0000b");
        }, () => {
            tally.check("a binary file is not edited, the preview stays", [ed.shows, peek.visible], [false, true]);
            pick("huge.txt");
        }, () => {
            h.peeked(Edit.most.bytes + 1, "x");
        }, () => {
            tally.check("past 1 MiB the read-only preview stays", [ed.want, ed.shows], ["", false]);
            pick("add.py");
        }, () => {
            h.peeked(h.py.length, h.py);
        }, () => {
            const argv = h.bat("/made/up/add.py");
            tally.check("a .py shows first in the coloured card, bat reading its path in Python", [ed.carded, ed.shows, peek.visible, argv !== null && argv.join(" ").includes("--language py --")], [true, false, true, true]);
            const card = find(face, o => o.objectName === "sourceEdit" && o.enabled);
            // On the third line: the caret lands there
            const line = area.positionToRectangle(0).height;
            ev.mouseClick(card, 30, line * 2.5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click on the card opens the editor, the keys in it, numbered, unwrapped", [ed.shows, peek.visible, area.activeFocus, area.text, ed.numbers, area.wrapMode === TextEdit.NoWrap], [true, false, true, h.py, "1\n2\n3\n4\n5", true]);
            tally.check("the caret where the card was clicked: its third line", area.cursorPosition >= h.py.indexOf("\n\n") + 1 && area.cursorPosition <= h.py.indexOf("print"), true);
            area.insert(0, "# hi\n");
            ev.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
        }, () => {
            tally.check("Esc saves it and gives the card back, the keys to the face", [ed.shows, peek.visible, area.activeFocus, Disk.files["/made/up/add.py"]], [false, true, false, "# hi\n" + h.py]);
            tally.check("the card reads the file again", h.runs.some(r => r.argv[0] === "stat" && r.argv.includes("/made/up/add.py")), true);
            h.peeked(("# hi\n" + h.py).length, "# hi\n" + h.py, "1700000100");
            tally.check("and shows the text saved, not the one from before", peek.done.text, "# hi\n" + h.py);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            tally.check("Ctrl+E opens the editor from the keyboard", [ed.shows, area.activeFocus], [true, true]);
            ev.keyClick(Qt.Key_Return, Qt.ControlModifier, 0);
        }, () => {
            tally.check("Ctrl+Enter gives the card back", [ed.shows, peek.visible], [false, true]);
            ed.begin();
            ev.mouseClick(face, 4, face.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click out of the editor gives the card back", [ed.asked, ed.shows], ["", false]);
            pick("helper.cfg");
        }, () => {
            h.peeked(h.py.length, h.py);
        }, () => {
            const argv = h.bat("/made/up/helper.cfg");
            tally.check("a name that says no language: the one Code.detect finds colours it", [ed.carded, ed.shows, argv !== null && argv.join(" ").includes("--language py --")], [true, false, true]);
            pick("long.sh");
        }, () => {
            h.peeked(h.long.length, h.long);
        }, () => {
            const card = find(face, o => o.objectName === "sourceCard" && o.visible);
            card.contentY = 3000;
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            const top = area.positionToRectangle(area.cursorPosition).y;
            tally.check("a long file edited where its card was scrolled, the caret on its first line shown", [ed.shows, area.parent.parent.contentY, top >= 3000 && top < 3000 + area.height], [true, 3000, true]);
            ev.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
            daemon.tab = "clipboard";
        }, () => {
            dms.answer("clipboard.search");
            face.show(daemon.feed.indexOf(1));
        }, () => {
            while (dms.answer("clipboard.getEntry")) {}
        }, () => {
            tally.check("a copied text opens in the editor", [ed.shows, area.text], [true, h.texts["1"]]);
            area.insert(0, "Some ");
        }, () => {
            tally.check("saved through clipboard.editEntry, same id", dms.edits(), ["clipboard.editEntry " + JSON.stringify({
                    "id": 1,
                    "text": "Some " + h.texts["1"]
                })]);
            face.show(daemon.feed.indexOf(2));
        }, () => {
            while (dms.answer("clipboard.getEntry")) {}
        }, () => {
            tally.check("copied code keeps its coloured view", ed.shows, false);
            face.show(daemon.feed.indexOf(3));
        }, () => {
            while (dms.answer("clipboard.getEntry")) {}
        }, () => {
            tally.check("a copied note is Markdown, edited in live preview with its marks hidden", [face.it.kind, ed.shows, ed.doc?.look, ed.live, area.textFormat === TextEdit.RichText, area.length, area.getText(0, 2)], ["markdown", true, "md", true, true, h.texts["3"].length, "# "]);
            // Ctrl+A loads the rest of the history first; the shelf's tab taken meanwhile
            daemon.feed.hasMore = true;
            face.focusFace();
            ev.keyClick(Qt.Key_A, Qt.ControlModifier, 0);
            daemon.tab = "shelf";
            dms.answer("clipboard.search");
            tally.check("the history's answer after a tab switch ticks none of the shelf's rows", daemon.ticks, []);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
