import QtQuick
import qs.Common
import "ui"

// The diff view (ui/Compare.qml) on a made-up diff: its rows in both layouts, and the diff
// closing (diff = null) while it shows, in either layout, with no TypeError: a binding that
// still reads the old "ready" must not reach into the null diff.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function made() {
        const line = (type, old, now, text) => ({
                "type": type,
                "old": old,
                "new": now,
                "text": text,
                "spans": []
            });
        const side = (type, n, text) => ({
                "type": type,
                "n": n,
                "text": text,
                "spans": []
            });
        return {
            "unified": [line("same", 1, 1, "keep"), line("del", 2, 0, "one"), line("add", 0, 2, "two")],
            "split": [{
                    "left": side("same", 1, "keep"),
                    "right": side("same", 1, "keep")
                }, {
                    "left": side("del", 2, "one"),
                    "right": side("add", 2, "two")
                }],
            "removed": 1,
            "added": 1,
            "identical": false,
            "cut": false,
            "endings": false,
            "ids": [1, 2]
        };
    }

    QtObject {
        id: daemon
        property var diff: null
    }

    QtObject {
        id: face
        property var daemon: daemon
        property bool previewing: false
        property real rowHeight: 40
    }

    Compare {
        id: view
        anchors.fill: parent
        face: face
    }

    Tally {
        id: tally
    }

    property var steps: [() => {
            daemon.diff = h.made();
        }, () => {
            tally.check("unified: one row per line", view.ready ? 3 : -1, 3);
            daemon.diff = null;
        }, () => {
            tally.check("closed in the unified layout: hidden", view.visible, false);
            face.previewing = true;
            daemon.diff = h.made();
        }, () => {
            tally.check("wide: shows", [view.ready, view.wide], [true, true]);
            daemon.diff = null;
        }, () => {
            tally.check("closed in the wide layout: hidden", view.visible, false);
            daemon.diff = {
                "busy": true,
                "ids": [1, 2]
            };
        }, () => {
            tally.check("busy: not ready", view.ready, false);
            daemon.diff = h.made();
        }, () => {
            tally.check("its answer: ready", view.ready, true);
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
