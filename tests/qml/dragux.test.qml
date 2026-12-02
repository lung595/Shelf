import QtQuick
import qs.Common
import "ui"

// The drop pane (ui/DropPane.qml): a dragged shelf row gets it in the pane's place; a quick
// drop on a family applies its first choice, resting on it opens its choices, a choice under
// the pointer is the target, and the drop runs it on the dragged row; two ticked rows are
// dragged together and get Group; a row rested on joins the drag; Alt and a digit walk the
// same pane, on AZERTY too; the gauge stands still where motion is off.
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
    Tally {
        id: tally
    }

    function carry(index) {
        daemon.grabbed = {
            "model": daemon.shelfItems,
            "id": daemon.shelfItems.get(index).id
        };
        daemon.dragKind = daemon.shelfItems.get(index).kind;
        daemon.dragging = true;
    }
    function at(id) {
        return face.dropMap.findIndex(f => f.id === id);
    }
    function over(id, choice) {
        const p = face.dropPane.spot(at(id), choice ?? -1);
        face.dragAt(p.x, p.y);
    }
    function drop() {
        daemon.dragDrop({
            "accept": () => {}
        });
        daemon.grabbed = null;
    }
    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers,
            "accepted": false
        });
    }
    // The middle of list row i, left of the drop pane
    function rowAt(i) {
        return face.dropPane.parent.mapToItem(face, Theme.spacingM, (i + 0.5) * face.rowHeight);
    }
    function find(item, keep) {
        for (const child of item.children) {
            if (keep(child))
                return child;
            const hit = find(child, keep);
            if (hit)
                return hit;
        }
        return null;
    }

    // Each step waits for the spring (550 ms) and the layout
    readonly property var steps: [() => {
            tally.check("at rest: no drop pane", [face.mapOn, face.dropMap], [false, []]);
            carry(0);
        }, () => {
            tally.check("one picture: its families, every place once in Send to", [face.dropMap.map(f => f.id), face.mapOn], [["own", "image", "send"], true]);
            over("send");
            tally.check("a quick drop on a family applies its first choice, a copy by default", [face.mapTarget()?.family, face.mapSaid(face.mapTarget())], ["copyto", "Copy to Downloads"]);
        }, () => {
            tally.check("rested on, the family opened", face.mapOpen, at("send"));
            const verbs = find(face.dropPane, c => c.objectName === "verbs" && c.visible);
            const p = verbs.mapToItem(face, verbs.width * 0.9, verbs.height / 2);
            face.dragAt(p.x, p.y);
            tally.check("resting on Move flips the switch", [face.sendMove, face.mapTarget()?.family], [true, "move"]);
            const second = face.dropMap[at("send")].choices[1].label;
            over("send", 1);
            const said = face.mapSaid(face.mapTarget());
            const mapped = face.target()?.mapped;
            drop();
            tally.check("the choice under the pointer is what the drop takes, and the pane goes", [said, mapped?.ids, face.mapOn, face.mapOpen], ["Move to " + second, [daemon.shelfItems.get(0).id], false, -1]);
            // "Drag all" on two ticked rows (daemon.grabStack, without its carrier), files on disk
            [0, 1].forEach(i => daemon.shelfItems.setProperty(i, "path", "/d/made-up-" + i));
            daemon.grabbed = {
                "model": daemon.shelfItems,
                "id": null,
                "stack": [0, 1].map(i => daemon.shelfItems.get(i).id)
            };
            daemon.dragKind = daemon.shelfItems.get(0).kind;
            daemon.dragging = true;
        }, () => {
            tally.check("a ticked row dragged carries every ticked row, and they get Group", [face.mapWho.ids.length, at("group") >= 0, at("image")], [2, true, -1]);
            daemon.dragging = false;
            daemon.grabbed = null;
            daemon.ticks = [];
            carry(0);
        }, () => {
            const row = rowAt(1);
            face.dragAt(row.x, row.y);
            tally.check("over another file's row: it will join once rested on", [face.mapOver, face.mapMates, face.mapTarget()], [daemon.shelfItems.get(1).id, [], null]);
        }, () => {
            tally.check("rested on, the row joined: a drop on it groups the two", [face.mapMates, face.mapWho.ids.length, face.mapTarget()?.family, face.mapTarget()?.choice.stack], [[daemon.shelfItems.get(1).id], 2, "group", "zip"]);
            daemon.dragging = false;
            daemon.grabbed = null;
            tally.check("the drag ended: nothing joined is kept", [face.mapMates, face.mapOver], [[], null]);
            // The same pane from the keys
            face.show(2);
            key(Qt.Key_Alt, Qt.AltModifier);
            tally.check("Alt held: the pane of the current row", [face.mapByKey, face.mapOn], [true, true]);
            tally.check("its families", face.dropMap.map(f => f.id), ["own", "send"]);
            key(Qt.Key_M, Qt.AltModifier);
            tally.check("Alt+M flips Send to's switch back to Copy", face.sendMove, false);
            key(Qt.Key_Eacute, Qt.AltModifier);
            tally.check("Alt+2 (é on AZERTY) opens Send to", face.dropMap[face.mapOpen]?.id, "send");
            key(Qt.Key_1, Qt.AltModifier);
            tally.check("Alt+1 then runs its first choice, and the family closes", face.mapOpen, -1);
            face.keyUp({
                "key": Qt.Key_Alt
            });
            tally.check("Alt let go: the pane goes", face.mapOn, false);
            carry(0);
        }, () => {
            over("own");
            face.mapDwell = 0.5;
            const gauge = find(face.dropPane, c => c.objectName === "gauge" && c.width > 0);
            Theme.currentAnimationBaseDuration = 0;
            tally.check("the gauge fills while the pointer rests, and not where motion is off", [gauge !== null, gauge?.width], [true, 0]);
        }, () => {
            tally.check("motion off: the family opened all the same", face.mapOpen, at("own"));
            Theme.currentAnimationBaseDuration = 500;
            daemon.dragging = false;
            daemon.grabbed = null;
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
