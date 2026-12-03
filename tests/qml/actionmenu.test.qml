import QtQuick
import QtTest
import qs.Common
import "ui"

// A right click on a pane action with several choices opens the row menu on that action's
// choices only, the one a plain click runs ticked; Esc closes it; a picked choice (FLAC) reaches
// daemon.run. A left click runs as before, and a one-choice action's right click does nothing.
// Made-up rows (their op says what daemon.run got). Real mouse events. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    TestEvent {
        id: ev
    }
    Tally {
        id: tally
    }

    function walk(node, test, out) {
        for (const kid of Array.from(node?.children ?? [])) {
            if (test(kid))
                out.push(kid);
            walk(kid, test, out);
        }
        return out;
    }
    function button(icon) {
        return walk(face, c => c.iconName === icon && c.visible && c.modelData !== undefined, [])[0] ?? null;
    }
    function row() {
        return daemon.shelfItems.get(daemon.indexOf(daemon.shelfItems, face.it.id));
    }
    function texts() {
        return face.menu.menuItems.filter(i => i.type !== "separator").map(i => i.text);
    }
    function entry(text) {
        return face.menu.menuItems.find(i => i.text === text);
    }
    // The made-up row's run ends at once: the next click finds its buttons enabled
    function settle() {
        daemon.shelfItems.setProperty(daemon.indexOf(daemon.shelfItems, face.it.id), "op", "");
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
        }, () => {
            const at = Array.from({
                "length": daemon.shelfItems.count
            }, (_, i) => i).find(i => daemon.shelfItems.get(i).kind === "video");
            face.show(at);
        }, () => {
            ev.mouseClick(h.button("music_note"), 5, 5, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a right click on Audio opens its choices, the back row first", [face.menu.renderActive, h.texts()], [true, ["Audio", "MP3", "FLAC", "OGG", "WAV", "M4A", "Opus"]]);
            tally.check("the one a plain click runs is ticked", face.menu.menuItems.filter(i => i.trailingIcon === "check").map(i => i.text), ["MP3"]);
            tally.check("nothing ran yet", h.row().op, "");
            face.key({
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
            tally.check("Esc closes it, not back to the whole menu", face.menu.renderActive, false);
            ev.mouseClick(h.button("music_note"), 5, 5, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            face.menu.activate(h.entry("FLAC"));
            tally.check("FLAC picked: the menu closes and daemon.run runs Audio with FLAC", [face.menu.renderActive, h.row().op], [false, "Audio · FLAC"]);
            h.settle();
            ev.mouseClick(h.button("music_note"), 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a left click runs as before, the menu closed", [face.menu.renderActive, h.row().op], [false, "Extracting the audio"]);
            h.settle();
            ev.mouseClick(h.button("compress"), 5, 5, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("Shrink offers the three sizes", h.texts(), ["Shrink", "Smaller files", "Balanced", "Better quality"]);
            tally.check("the Quality setting's one ticked", face.menu.menuItems.filter(i => i.trailingIcon === "check").map(i => i.text), ["Balanced"]);
            face.menu.hide();
            const at = Array.from({
                "length": daemon.shelfItems.count
            }, (_, i) => i).find(i => daemon.shelfItems.get(i).kind === "doc");
            face.show(at);
        }, () => {
            ev.mouseClick(h.button("picture_as_pdf"), 5, 5, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("one choice only: a right click does nothing", [face.menu.renderActive, h.row().op], [false, ""]);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
