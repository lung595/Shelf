import QtQuick
import qs.Common
import "ui"

// Space right after a drop widens what was dropped: the dropped row is the current one (the top
// one when several came), whatever hid it is closed (the wide preview, a search), and the face
// takes the keyboard the drag opened the sheet without. A file already on the shelf keeps its
// own rule (it is pointed at). Made-up disk: nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // What the Island was asked, as [activity, expand, keyboard]
    property var asked: []
    // The made-up file system: every path is a 7-byte file
    readonly property var disk: (argv, input, done) => done(0, argv[0] === "stat" ? "7 regular file\n" : "")

    QtObject {
        id: ctl

        property bool expanded: true
        property string activeActivity: "clipboard"
        property bool keyboardYielded: false
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            h.asked.push([id, expand, focus]);
            return true;
        }
        function requestCollapse() {}
        function setVisualsReady(id, ready) {}
    }

    ShelfDaemon {
        id: daemon

        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function drop(urls, text) {
        daemon.dragEnter({
            "urls": urls
        });
        daemon.dragDrop({
            "urls": urls,
            "hasText": text !== undefined,
            "text": text ?? "",
            "accept": () => {}
        });
    }
    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        });
    }
    function first() {
        return daemon.shelfItems.get(0).id;
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            drop(["file:///d/one.txt"]);
        }, () => {
            key(Qt.Key_Space);
            tally.check("an empty shelf: Space widens the dropped file", [face.previewing, face.it?.title], [true, "one.txt"]);
            drop(["file:///d/two.png"]);
        }, () => {
            tally.check("a drop while previewing closes the preview, the new row is current", [face.previewing, face.it?.title], [false, "two.png"]);
            key(Qt.Key_Space);
            tally.check("Space widens it, not the row that was current", [face.previewing, face.it?.title], [true, "two.png"]);
            key(Qt.Key_Space);
            key(Qt.Key_Down);
            tally.check("the older row is current", face.it?.title, "one.txt");
            drop(["file:///d/a.md", "file:///d/b.md", "file:///d/c.md"]);
        }, () => {
            key(Qt.Key_Space);
            tally.check("three files: the top one of them is widened", [face.previewing, face.it?.id === h.first(), ["a.md", "b.md", "c.md"].includes(face.it?.title)], [true, true, true]);
            key(Qt.Key_Space);
            face.search.text = "one";
        }, () => {
            tally.check("searching: only the match is listed", face.found, 1);
            drop([], "a few dropped words");
        }, () => {
            tally.check("a text dropped while searching: the search goes, the text is current", [face.search.text, face.it?.kind, face.it?.id === h.first()], ["", "text", true]);
            key(Qt.Key_Space);
            tally.check("and Space widens it", face.previewing, true);
            key(Qt.Key_Space);
            drop(["file:///d/one.txt"]);
        }, () => {
            tally.check("a file already on the shelf adds no row and is pointed at", [daemon.shelfItems.count, face.it?.title], [6, "one.txt"]);
            tally.check("in a window (no Island) nothing is asked of one", h.asked, []);
            face.held = ctl;
            face.search.focus = false;
            drop(["file:///d/last.pdf"]);
        }, () => {
            tally.check("on the Island: the sheet a drag opened is asked for the keyboard, once", h.asked, [["clipboard", true, true]]);
            tally.check("and the face has the keys", face.search.activeFocus, true);
            key(Qt.Key_Space);
            tally.check("so Space widens the dropped file", [face.previewing, face.it?.title], [true, "last.pdf"]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
