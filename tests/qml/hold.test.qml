import QtQuick
import "ui"

// A modifier held alone: after hintMs (280 ms) the foot says what the next key would do for the
// current row and tab, in the place of its own hints, and stops at the release or at any other
// key. A tap shows nothing; the row menu, where Shift fills the file's card, shows none; a
// modifier whose keys do nothing for the row leaves the foot as it is. Run with tests/qml/run.sh.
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
    Tally {
        id: tally
    }

    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const hit = find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }
    // Every item under `item` of that objectName
    function all(item, name, out) {
        if (item.objectName === name)
            out.push(item);
        for (const child of item.children)
            all(child, name, out);
        return out;
    }
    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    function down(k, modifiers) {
        face.key(h.ev(k, modifiers));
    }
    function up(k, modifiers) {
        face.keyUp(h.ev(k, modifiers));
    }
    function keys() {
        return face.heldHints.map(hint => hint[0]);
    }
    readonly property Item foot: find(face, "heldHint")

    // 700 ms apart, counted from the end of the step before: a step sees what the step before
    // left held for longer than hintMs
    readonly property var steps: [() => {
            daemon.tab = "shelf";
            face.select(0);
        }, () => {
            h.down(Qt.Key_Shift, Qt.ShiftModifier);
            tally.check("Shift just pressed: a chord, nothing said before 280 ms", [face.hintMs, face.chord, face.hinted, foot.on], [280, "shift", "", false]);
        }, () => {
            tally.check("held on a made-up row, no file of the user's: Shift's keys do nothing, the foot stays as it is", [face.hinted, face.heldHints, foot.on, foot.visible], ["shift", [], false, false]);
            h.up(Qt.Key_Shift);
            tally.check("let go: over", [face.chord, face.hinted], ["", ""]);
            h.down(Qt.Key_Control, Qt.ControlModifier);
        }, () => {
            const rest = find(face, "restHint");
            tally.check("Ctrl held on a shelf file: folder, copy, Ctrl+V, pin, where the foot's hints were", [face.hinted, h.keys(), foot.on, foot.chord, foot.y === rest.y, foot.height === rest.height], ["ctrl", ["↵", "C", "V", "S"], true, "ctrl", true, true]);
            h.down(Qt.Key_Alt, Qt.ControlModifier | Qt.AltModifier);
            const joined = [face.hinted, face.heldHints];
            h.up(Qt.Key_Alt, Qt.ControlModifier);
            tally.check("Alt joins Ctrl: the path's key at once; Alt let go: Ctrl's keys again", [joined, face.hinted, h.keys().length], [["alt+ctrl", [["C", "copy path"]]], "ctrl", 4]);
            const was = face.it.id;
            h.down(Qt.Key_Down, Qt.ControlModifier);
            const spent = [face.chord, face.hinted, foot.on, face.it.id === daemon.shelfItems.get(1).id && was === daemon.shelfItems.get(0).id];
            h.up(Qt.Key_Down, Qt.ControlModifier);
            tally.check("another key: over at once, and the key did its work; its release brings nothing back", [spent, face.hinted, foot.keys.length], [["", "", false, true], "", 4]);
        }, () => {
            tally.check("Ctrl still down after that key: nothing until it is let go", face.hinted, "");
            h.up(Qt.Key_Control);
            h.down(Qt.Key_Control, Qt.ControlModifier);
            h.up(Qt.Key_Control);
        }, () => {
            tally.check("a tap of Ctrl shows nothing", [face.chord, face.hinted], ["", ""]);
            daemon.tab = "clipboard";
        }, () => {
            face.select(0);
            h.down(Qt.Key_Shift, Qt.ShiftModifier);
        }, () => {
            tally.check("Shift held on the clipboard: Enter copies only", [face.hinted, face.heldHints, foot.on], ["shift", [["↵", "copy only"]], true]);
            h.up(Qt.Key_Shift);
            h.down(Qt.Key_Control, Qt.ControlModifier);
        }, () => {
            tally.check("Ctrl held on the clipboard: Ctrl+V that puts the clipboard on the shelf, first, then pin and tick", h.keys(), ["V", "S", "Space"]);
            h.up(Qt.Key_Control);
            h.down(Qt.Key_Menu);
            h.down(Qt.Key_Shift, Qt.ShiftModifier);
        }, () => {
            tally.check("in the row menu Shift is the card's: no hint at the foot", [face.menu.renderActive, face.menu.shift, face.chord, face.hinted, foot.on], [true, true, "", "", false]);
            h.up(Qt.Key_Shift);
            h.down(Qt.Key_Menu);
            daemon.tab = "shelf";
        }, () => {
            // A file of the user's on the real shelf
            daemon.mock = false;
            const store = daemon.store;
            store.items.insert(0, Object.assign(store.row("mine", "pdf", "devis.pdf", "/made/up/devis.pdf", 1000, Date.now(), false, ""), {
                "src": ""
            }));
        }, () => {
            face.select(0);
            h.down(Qt.Key_Shift, Qt.ShiftModifier);
        }, () => {
            const washes = () => h.all(face, "warnWash", []).map(w => w.opacity > 0);
            tally.check("Shift held on a file of the user's: Del moves it to the Trash, marked, and its row alone is tinted", [face.heldHints, foot.on, face.heldWarn, washes().filter(on => on).length, washes()[0]], [[["Del", "to the Trash", "warn"]], true, true, 1, true]);
            face.search.text = "dev";
            const typed = [face.heldHints, foot.on, face.heldWarn];
            face.search.text = "";
            tally.check("with words in the search Shift+Del is the search's: no hint, no tint", [typed, face.heldWarn], [[[], false, false], true]);
            // The Island closed with Shift down: its release never came
            h.down(Qt.Key_Down);
            tally.check("a plain key with no modifier: none is held any more", [face.holding.mods, face.hinted], [[], ""]);
        }]

    // Armed again once a step is done: a repeating Timer catches up after a slow step (a file
    // shelved loads its preview) and fires the next two at once, sooner than hintMs
    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
