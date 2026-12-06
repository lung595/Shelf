import QtQuick
import QtQuick.Window
import Quickshell.Io
import qs.Common
import "../../ui"
import "../../core/Edit.js" as Edit

// Offscreen pictures of the pane's editor (ui/Editor.qml) in Markdown's live preview, on
// mock/note.md, a made-up note with every element it draws, opened as a copied note is, in its
// folder (its pictures beside it, on the pretend disk the picture's quiet read looks at). bat's
// answer for its fenced block is made by markdown.sh ("ansi=FILE"); nothing else runs.
// Usage: qml -I imports markdown.qml -- <state> <out.png> [light] [ansi=FILE] [width=N] [height=N] [note=FILE]
// States: away (the editor without focus: every element drawn), table (the cursor in the table:
// its raw lines), callout (the cursor in the first callout: its source), open (the folded
// callout opened by its chevron).
// "light" is read by the stub Theme; markdown.sh sets QML_XHR_ALLOW_FILE_READ=1 for the files
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[0] ?? "away"
    readonly property string out: args[1] ?? ""
    readonly property string path: args.find(a => a.startsWith("note="))?.slice(5) ?? decodeURIComponent(String(Qt.resolvedUrl("mock/note.md")).slice(7))
    readonly property string note: read("file://" + path)
    readonly property string ansi: read("file://" + (args.find(a => a.startsWith("ansi=")) ?? "ansi=").slice(5))

    function read(url) {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", url, false);
        xhr.send();
        return xhr.status === 200 || xhr.status === 0 ? xhr.responseText : "";
    }

    width: Number((args.find(a => a.startsWith("width=")) ?? "width=560").slice(6))
    height: Number((args.find(a => a.startsWith("height=")) ?? "height=2700").slice(7))
    visible: true
    color: Theme.surfaceContainer

    QtObject {
        id: feed

        function fullText(id, done) {
            done(win.note);
        }
        function edit(id, text) {}
    }

    QtObject {
        id: tools

        function has(tool) {
            return tool === "bat" && win.ansi !== "";
        }
        function spawn(argv, on) {
            Qt.callLater(() => {
                on.stdout(win.ansi);
                on.exit(0);
            });
            return {
                "kill": () => {}
            };
        }
    }

    QtObject {
        id: face

        property var it: ({
                "kind": "markdown",
                "id": 1
            })
        readonly property var daemon: ({
                "mock": false,
                "feed": feed,
                "tools": tools
            })
        readonly property bool remote: true
        readonly property bool onShelf: false
        readonly property bool browsing: false
        readonly property color accent: Theme.primary
        function focusFace() {}
    }

    Editor {
        id: editor

        anchors.fill: parent
        anchors.margins: Theme.spacingM
        face: face
        peek: QtObject {
            property string form: ""
            property bool ready: false
            property var done: ({})
            property string path: ""
            function reread() {}
        }
    }

    function area() {
        const find = node => node.objectName === "editorArea" ? node : Array.from(node.children).map(find).find(n => n) ?? null;
        return find(editor);
    }

    Timer {
        property int step: 0

        interval: 400
        running: true
        repeat: true
        onTriggered: {
            const area = win.area();
            if (step++ === 0) {
                const base = win.path.slice(0, win.path.lastIndexOf("/"));
                for (const d of Edit.decor(win.note, { "from": -2, "to": -2 }, { "base": base }).filter(d => d.kind === "image"))
                    Disk.files[decodeURIComponent(d.url.slice(7))] = "";
                editor.open("c|1", win.note, win.path, 1, "md");
                if (win.scene === "table" || win.scene === "callout") {
                    win.requestActivate();
                    area.forceActiveFocus();
                    area.cursorPosition = win.note.indexOf(win.scene === "table" ? "| shelf" : "Its body") + 2;
                } else if (win.scene === "open")
                    editor.flip(win.note.split("\n").find(l => l.startsWith("> [!faq]")));
                return;
            }
            stop();
            win.contentItem.grabToImage(r => {
                r.saveToFile(win.out);
                Qt.quit();
            });
        }
    }
}
