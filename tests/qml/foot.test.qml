import QtQuick
import qs.Common
import "ui"

// The foot's "Ctrl K Actions" at its right: there whatever the hints say, a click opens the
// palette as Ctrl+K does, gone while the F1 sheet has the keys; a held modifier still swaps the
// hints on its left, which give way to it on a narrow face. Run with tests/qml/run.sh.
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
    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    // The words of a row of hints, keys first
    function words(item) {
        const out = [];
        for (const child of item.children)
            if (child.text !== undefined && child.visible)
                out.push(child.text);
            else
                out.push(...h.words(child));
        return out;
    }
    readonly property Item actions: find(face, "actionsHint")
    readonly property Item open: find(face, "actionsOpen")
    readonly property Item kbar: find(face, "palette")
    readonly property Item rest: find(face, "restHint")
    readonly property Item held: find(face, "heldHint")

    // 700 ms apart, counted from the end of the step before: every fade has ended before the
    // next step looks
    readonly property var steps: [() => {
            daemon.tab = "shelf";
            face.select(0);
        }, () => {
            const right = h.actions.mapToItem(face, h.actions.width, 0).x;
            tally.check("at rest: Ctrl, K, Actions at the right of the foot, and Ctrl+K no more among the hints", [h.actions.visible, h.words(h.actions), right === face.width - Theme.spacingM, h.words(h.rest).includes("Ctrl+K")], [true, ["Ctrl", "K", "Actions"], true, false]);
            tally.check("its keys are lower than DMS's own", h.actions.children[0].height < Theme.fontSizeSmall * 2, true);
            h.open.clicked(null);
            tally.check("a click opens the palette, on everything, as Ctrl+K does", [h.kbar.shown, h.kbar.scope], [true, ""]);
            face.key(h.ev(Qt.Key_Escape));
        }, () => {
            tally.check("Esc closes it", h.kbar.shown, false);
            face.key(h.ev(Qt.Key_Control, Qt.ControlModifier));
        }, () => {
            tally.check("Ctrl held: its keys in place of the hints, Actions still there", [face.hinted, h.held.on, h.rest.visible, h.actions.visible], ["ctrl", true, false, true]);
            h.width = 360;
        }, () => {
            const fits = h.held.x + h.held.width <= h.actions.x;
            const whole = h.actions.mapToItem(face, h.actions.width, 0).x === face.width - Theme.spacingM;
            tally.check("narrow: the held keys give way, Actions stays whole", [fits, whole, h.held.width < h.held.implicitWidth], [true, true, true]);
            face.keyUp(h.ev(Qt.Key_Control));
        }, () => {
            tally.check("let go: the hints are back, cut before Actions", [face.hinted, h.rest.visible, h.rest.x + h.rest.width <= h.actions.x], ["", true, true]);
            h.width = 650;
            face.key(h.ev(Qt.Key_F1));
        }, () => {
            tally.check("the F1 sheet has the keys: no Actions, and a click would open nothing", [face.keysShown, h.actions.visible, h.open.enabled], [true, false, false]);
            const list = h.find(face, "keySheetList");
            face.key(h.ev(Qt.Key_PageDown));
            const page = list.contentY - list.originY;
            face.key(h.ev(Qt.Key_End));
            const end = list.contentY - list.originY;
            face.key(h.ev(Qt.Key_Home));
            tally.check("PgDn scrolls the sheet a page, End to its end, Home back to its top", [page > Theme.buttonHeightS, end > page, list.contentY === list.originY, face.keysShown], [true, true, true, true]);
            face.key(h.ev(Qt.Key_F1));
        }, () => {
            h.open.clicked(null);
        }, () => {
            h.kbar.key(h.ev(Qt.Key_Down));
            daemon.shelfItems.setProperty(0, "progress", 0.5);
            daemon.shelfItems.setProperty(0, "left", 30);
            tally.check("the row's progress or countdown ticks: the palette keeps its choice", h.kbar.at, 1);
            face.key(h.ev(Qt.Key_Escape));
        }]

    // Armed again once a step is done: a repeating Timer catches up after a slow step (opening
    // the palette takes seconds offscreen) and fires the next two at once, sooner than hintMs
    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
