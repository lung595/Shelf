import QtQuick
import qs.Common
import "ui"

// The face loads with the daemon's made-up rows and no QML warning, takes its
// place on the daemon, switches tabs, and answers a faked drag: no target at
// rest, the tile under the pointer, the first choice of a tile on a quick drop,
// the made-up accounts on Cloud, nothing once the drag ends. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }

    // The tiles' band, as the face lays it out: under the header, inside its margins
    readonly property real bandY: Theme.spacingM + Theme.buttonHeightS + Theme.spacingS + Theme.buttonHeightM / 2
    function overTile(i, n) {
        face.dragAt(Theme.spacingM + (width - Theme.spacingM * 2) / n * (i + 0.5), bandY);
    }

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

    // Each step runs, then waits for the face's motion (500 ms at the stub's speed) to settle
    readonly property var steps: [() => {
            tally.check("the daemon holds the face", daemon.face === face, true);
            tally.check("made-up rows on both tabs", [daemon.shelfItems.count, daemon.clipItems.count], [6, 7]);
            tally.check("the shelf tab shows the shelf rows", face.items === daemon.shelfItems, true);
            tally.check("no drag, no target", face.target(), null);
            daemon.tab = "clipboard";
            tally.check("the clipboard tab shows the clipboard rows", face.items === daemon.clipItems, true);
            daemon.tab = "shelf";
            daemon.dragKind = "image";
            daemon.dragging = true;
        }, () => {
            overTile(1, 4);
            tally.check("the tile under the pointer is the target", face.target()?.action.icon, "document_scanner");
            overTile(0, 4);
            tally.check("a quick drop on a tile applies its first choice", face.target()?.choice, "WebP");
            overTile(3, 4);
            tally.check("the Cloud tile offers the made-up accounts, never listed", [face.target()?.choice, daemon.cloud.loading], ["Send to Proton Drive", false]);
            daemon.dragging = false;
            tally.check("the drag ended: no target", face.target(), null);
            // The stack from the keyboard: Ctrl+Space ticks the current row, Esc lets the stack go
            // and leaves the face open
            daemon.tab = "clipboard";
            face.key(h.ev(Qt.Key_Space, Qt.ControlModifier));
            tally.check("Ctrl+Space ticks the current row", daemon.ticks, [face.it.id]);
            tally.check("the stack's bar is offered what one row can do", daemon.stackActions.map(a => a.id), ["drag"]);
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc unticks", daemon.ticks, []);
            daemon.tab = "shelf";
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
