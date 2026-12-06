import QtQuick
import qs.Common
import "ui"

// The glow behind the pane's preview (ui/Preview.qml) breathes twice after each row, then stops
// on a full or an empty breath (an idle face draws no more frames), and a new row wakes it.
// Run with tests/qml/run.sh glow.
Item {
    id: h
    width: 400
    height: 400

    function find(item, name) {
        for (const child of item.children) {
            const hit = child.objectName === name ? child : find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }

    // The FrameAnimation is no Item: it sits in the glow's data, not its children
    function breathing() {
        return Array.from(glow.data).find(o => o.objectName === "breath").running;
    }

    Tally {
        id: tally
    }
    Component {
        id: preview
        Preview {
            width: 300
            height: 320
            moving: true
            spatial: null
            accent: "#808080"
        }
    }

    property var p: null
    property var glow: null

    Timer {
        id: start
        interval: 300
        running: true
        onTriggered: {
            h.p = preview.createObject(h, {
                "it": {
                    "id": 1,
                    "kind": "text",
                    "title": "one"
                }
            });
            h.glow = find(h.p, "glow");
            tally.check("a row wakes two breaths", [h.glow.due >= Math.PI * 4, h.breathing()], [true, true]);
            // Almost breathed out
            h.glow.due = 0.02;
            settle.start();
        }
    }
    Timer {
        id: settle
        interval: 400
        onTriggered: {
            const b = h.glow.breath;
            tally.check("breathed out: still, on a full or an empty breath", [h.breathing(), h.glow.due, b === 0 || b === Math.PI], [false, 0, true]);
            h.p.it = {
                "id": 2,
                "kind": "text",
                "title": "two"
            };
            tally.check("another row wakes it again", [h.breathing(), h.glow.due >= Math.PI * 4], [true, true]);
            tally.finish();
        }
    }
}
