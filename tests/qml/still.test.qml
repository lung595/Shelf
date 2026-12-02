import QtQuick
import qs.Common
import "ui"

// DMS's animation speed None (Theme.currentAnimationBaseDuration 0): the list's add, remove
// and displaced transitions go, as 0 ms ones never finish and every other removed row stayed
// drawn over the empty shelf. Run with tests/qml/run.sh.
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

    function walk(item) {
        for (const child of item.children) {
            if (child.displaced !== undefined && child.contentItem)
                return child;
            const hit = walk(child);
            if (hit)
                return hit;
        }
        return null;
    }
    // The rows still drawn in the list: delegates are the content's children with a height
    function drawn() {
        const list = walk(face);
        return list.contentItem.children.filter(c => c.visible && c.opacity > 0 && c.height > 0).length;
    }

    Component.onCompleted: Theme.currentAnimationBaseDuration = 0
    readonly property var steps: [() => {
            const list = walk(face);
            tally.check("motion off: no list transitions", [list.add, list.remove, list.displaced], [null, null, null]);
            tally.check("made-up rows on the shelf", daemon.shelfItems.count > 2, true);
            daemon.shelfItems.clear();
        }, () => {
            tally.check("cleared with motion off: no row left drawn", h.drawn(), 0);
            Theme.currentAnimationBaseDuration = 500;
            const list = walk(face);
            tally.check("motion on: the transitions are back", [list.add !== null, list.remove !== null, list.displaced !== null], [true, true, true]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
