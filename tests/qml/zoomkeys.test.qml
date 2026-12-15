import QtQuick
import QtTest
import qs.Common
import "ui"

// +, - and 0 reach the wide preview's picture (ui/Zoomable.qml) through the face's keys while
// the search field has the keyboard, as real key presses: they zoom, glide, and type nothing.
// Run with tests/qml/run.sh.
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
    // Only for its event helpers: it runs nothing of its own
    TestCase {
        id: qt

        name: "keys"
        when: false
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            face.previewing = true;
            face.wantSearch = true;
        }, () => {
            face.search.forceActiveFocus();
            const stage = face.paneOn.shown.stage;
            tally.check("the wide preview shows the picture, the search field has the keyboard", [stage !== null && stage.photo.status === Image.Ready, face.search.activeFocus], [true, true]);
            const walk = (node, seen) => {
                for (const kid of Array.from(node?.children ?? []).concat(Array.from(node?.data ?? []))) {
                    if (seen.has(kid))
                        continue;
                    seen.add(kid);
                    if (kid.itemAt !== undefined && kid.model?.length > 0 && Array.from(kid.model).some(x => x?.[0] === "F1"))
                        return kid;
                    const hit = walk(kid, seen);
                    if (hit)
                        return hit;
                }
                return null;
            };
            tally.check("the foot names its zoom keys", Array.from(walk(face, new Set())?.model ?? [])[1], [["+", "-"], "zoom"]);
            qt.keyClick(Qt.Key_Plus);
            qt.keyClick(Qt.Key_Plus);
        }, () => {
            tally.check("+ twice: in two notches, nothing typed", [Math.round(face.paneOn.shown.stage.zoom * 10000), face.search.text], [15625, ""]);
            qt.keyClick(Qt.Key_Minus);
        }, () => {
            tally.check("-: one out, nothing typed", [Math.round(face.paneOn.shown.stage.zoom * 100), face.search.text], [125, ""]);
            qt.keyClick(Qt.Key_0);
        }, () => {
            tally.check("0: the fit, nothing typed", [face.paneOn.shown.stage.zoom, face.search.text], [1, ""]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
