import QtQuick
import qs.Common
import "ui"

// proto(dragux): the drop map. Switched off, the face has none and the tiles answer a drag as
// before. Switched on ("ressort", "volet", "corolle"), a dragged shelf row gets the map instead:
// a quick drop on a family applies its first choice, resting on it opens its choices, a choice
// under the pointer is the target, and the drop runs it on the dragged row; two ticked rows are
// dragged together and get Group; a row rested on joins the drag; Alt+digit walks the same map.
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
        const p = face.mapView.spot(at(id), choice ?? -1);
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

    readonly property var looks: ["ressort", "volet", "corolle"]
    property int look: 0

    // One round per direction: each step waits for the rest (350 ms), the spring (550 ms) and the layout
    readonly property var round: [() => {
            face.proto = {
                "drag": h.looks[h.look],
                "digits": "pastille"
            };
            carry(0);
            // "corolle" opens where the pointer rests: over the pane, on no row
            face.dragAt(h.width * 0.56, h.height * 0.62);
        }, () => {
            tally.check(h.looks[h.look] + ": one picture, its map, and the tiles step back", [face.dropMap.map(f => f.id), face.mapOn, face.keyTiles.offering], [["own", "image", "move", "copyto", "share"], true, false]);
            over("move");
            tally.check("a quick drop on a family applies its first choice", [face.mapTarget()?.family.id, face.mapTarget()?.choice.label, face.mapSaid(face.mapTarget())], ["move", "Proton Drive", "Move to Proton Drive"]);
        }, () => {
            tally.check("rested on, the family opened", face.mapOpen, at("move"));
            over("move", 1);
            tally.check("the choice under the pointer is the target", [face.mapChoice, face.mapSaid(face.mapTarget())], [1, "Move to Downloads"]);
            const id = daemon.shelfItems.get(0).id;
            drop();
            tally.check("dropped: the row is on its way there, and the map is gone", [face.carried[id], face.mapOn, face.mapOpen], ["Downloads", false, -1]);
            [0, 1].forEach(i => daemon.tick(daemon.shelfItems.get(i).id));
            carry(1);
            face.dragAt(h.width * 0.56, h.height * 0.62);
        }, () => {
            tally.check("a ticked row dragged carries every ticked row, and they get Group", [face.mapWho.ids.length, face.dropMap.map(f => f.id).includes("group"), face.dropMap.map(f => f.id).includes("image")], [2, true, false]);
            daemon.dragging = false;
            daemon.grabbed = null;
            daemon.ticks = [];
            carry(3);
            const row = Qt.point(h.width * 0.2, Theme.spacingM + Theme.buttonHeightS + Theme.spacingS + 4.5 * Theme.listItemHeight);
            face.dragAt(row.x, row.y);
            tally.check("over another file's row: it will join once rested on", [face.mapOver, face.mapMates, face.mapTarget()], [daemon.shelfItems.get(4).id, [], null]);
        }, () => {
            tally.check("rested on, the row joined: a drop on it groups the two", [face.mapMates, face.mapWho.ids.length, face.mapTarget()?.family.id], [[daemon.shelfItems.get(4).id], 2, "group"]);
            daemon.dragging = false;
            daemon.grabbed = null;
            tally.check("the drag ended: nothing joined is kept", [face.mapMates, face.mapOver], [[], null]);
            // The same map from the keys
            face.show(2);
            key(Qt.Key_Alt, Qt.AltModifier);
            tally.check("Alt held: the map of the current row", [face.mapByKey, face.mapOn, face.dropMap.map(f => f.id)], [true, true, ["own", "move", "copyto", "share"]]);
            key(Qt.Key_2, Qt.AltModifier);
            tally.check("Alt+2 opens Move to", face.mapOpen, 1);
            const id = daemon.shelfItems.get(2).id;
            key(Qt.Key_3, Qt.AltModifier);
            tally.check("Alt+3 then moves the row to its third place", [face.carried[id], face.mapOn], ["Documents", false]);
            face.keyUp({
                "key": Qt.Key_Alt
            });
        }]

    readonly property var steps: [() => {
            carry(0);
            tally.check("switched off: no map, the tiles as before", [face.mapView, face.mapOn, face.dropMap, face.keyTiles.offering, face.mapTarget()], [null, false, [], true, null]);
            daemon.dragging = false;
            daemon.grabbed = null;
        }].concat(round, round, round)

    Timer {
        property int step: 0
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length)
                return stop(), tally.finish();
            h.look = Math.max(0, Math.floor((step - 1) / h.round.length));
            h.steps[step++]();
        }
    }
}
