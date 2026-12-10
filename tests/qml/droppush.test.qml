import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// The drop pane opens under the pane's header and its content makes room (Pane.push,
// PlacePane.push): the header (icon, name, pill, actions), the families' cards and the content
// never draw over each other. A family opening or closing moves the content's top with the cards,
// frame by frame, and leaves its bottom where it was; with reduced motion both jump. The same on
// the shelf's pane, wide (Space) under Alt, and on a place's pane.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var closed: null
    property var open: null
    property var mid: null

    FakePlaces {
        id: fake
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
    Component.onCompleted: fake.wire(daemon)

    function find(item, test) {
        if (test(item))
            return item;
        for (const child of item.children ?? []) {
            const hit = find(child, test);
            if (hit)
                return hit;
        }
        return null;
    }
    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers,
            "accepted": false
        });
    }
    function at(id) {
        return face.dropMap.findIndex(f => f.id === id);
    }
    // The pane shown, the shelf's or the place's
    function pane() {
        return find(face, o => o.push !== undefined && o.head !== undefined && o.visible);
    }
    // In the face: the header's bottom, the cards' top and bottom, the content's top and bottom
    function layout() {
        // The chips' grids and the cards' column place them at the next polish: now, inner ones
        // first, as a frame would
        const placers = [];
        find(face.dropPane, o => {
            if (o.forceLayout !== undefined && o.spacing !== undefined)
                placers.unshift(o);
            return false;
        });
        placers.forEach(o => o.forceLayout());
        const p = pane();
        const cards = [];
        find(face.dropPane, o => {
            if (o.lineHeight !== undefined && o.open !== undefined)
                cards.push(o);
            return false;
        });
        const top = cards.length ? Math.min(...cards.map(c => c.mapToItem(face, 0, 0).y)) : NaN;
        const bottom = cards.length ? Math.max(...cards.map(c => c.mapToItem(face, 0, c.height).y)) : NaN;
        const shown = p.shown.mapToItem(face, 0, 0);
        return {
            "head": Math.max(p.mapToItem(face, 0, p.head).y, p.more ? p.more.mapToItem(face, 0, p.more.height).y : 0),
            "headIn": p.head,
            "cardsTop": top,
            "cardsBottom": bottom,
            "top": shown.y,
            "bottom": shown.y + p.shown.height,
            "room": face.dropPane.room,
            "paneTop": p.mapToItem(face, 0, 0).y,
            "opacity": p.opacity
        };
    }
    // Nothing over anything, and the content's top just under the cards' room
    function apart(what, l) {
        tally.check(what + ": header, cards, content apart; the content's top under the room", [l.head <= l.cardsTop + 0.5, l.cardsBottom <= l.top + 0.5, Math.abs(l.top - (l.paneTop + l.headIn + l.room)) < 1, l.room > 0, l.opacity], [true, true, true, true, 1]);
    }
    function carry() {
        daemon.grabbed = {
            "model": face.items,
            "id": face.it.id
        };
        daemon.dragKind = face.it.kind;
        daemon.dragging = true;
    }
    function letGo() {
        daemon.dragging = false;
        daemon.grabbed = null;
    }

    // A frame-time look while Send to opens: the room and the content's top move together
    Timer {
        id: sample

        interval: 120
        onTriggered: h.mid = h.layout()
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            face.select(0);
            carry();
        }, () => {
            h.closed = layout();
            apart("dragged, every family closed", h.closed);
            face.mapOpen = at("send");
            sample.start();
        }, () => {
            h.open = layout();
            const m = h.mid;
            tally.check("midway the content's top follows the cards' room, frame by frame", [m !== null && m.room > h.closed.room + 1 && m.room < h.open.room - 1, m !== null && Math.abs(m.top - (m.paneTop + m.headIn + m.room)) < 1, m !== null && m.cardsBottom <= m.top + 0.5], [true, true, true]);
            apart("Send to open", h.open);
            tally.check("opened: the content's top came down by what the cards grew, its bottom stayed", [Math.round(h.open.top - h.closed.top) === Math.round(h.open.room - h.closed.room), Math.abs(h.open.bottom - h.closed.bottom) < 1], [true, true]);
            face.mapOpen = -1;
        }, () => {
            const l = layout();
            tally.check("closed again: the content is back where it was", [Math.abs(l.top - h.closed.top) < 1, Math.abs(l.bottom - h.closed.bottom) < 1, Math.abs(l.room - h.closed.room) < 1], [true, true, true]);
            SettingsData.reduceMotion = true;
            face.mapOpen = at("send");
            const now = layout();
            tally.check("reduced motion: opened, the cards and the content are there at once", [Math.abs(now.room - h.open.room) < 1, Math.abs(now.top - h.open.top) < 1, Math.abs(now.bottom - h.closed.bottom) < 1], [true, true, true]);
            face.mapOpen = -1;
            const back = layout();
            tally.check("reduced motion: closed, back at once", [Math.abs(back.room - h.closed.room) < 1, Math.abs(back.top - h.closed.top) < 1], [true, true]);
            SettingsData.reduceMotion = false;
            letGo();
        }, () => {
            const l = layout();
            tally.check("the drag over: no room taken, the content's top back under the header", [face.mapOn, l.room, Math.abs(l.top - (l.paneTop + l.headIn)) < 1], [false, 0, true]);
            face.previewing = true;
        }, () => {
            key(Qt.Key_Alt, Qt.AltModifier);
            key(Qt.Key_1 + at("send"), Qt.AltModifier);
        }, () => {
            tally.check("wide, Alt and its digit opened Send to", [face.mapByKey, face.dropMap[face.mapOpen]?.id], [true, "send"]);
            apart("wide, Send to open under Alt", layout());
            face.keyUp({
                "key": Qt.Key_Alt
            });
            face.previewing = false;
            face.openPlace(1);
        }, () => {
            fake.step();
            const rows = daemon.places.rows;
            for (let i = 0; i < rows.count; i++)
                if (rows.get(i).title === "facture-0412.pdf")
                    face.select(i);
        }, () => {
            carry();
        }, () => {
            tally.check("a place's file dragged: Send to, its other places", [face.browsing, face.dropMap.map(f => f.id)], [true, ["send"]]);
            apart("a place's pane", layout());
            letGo();
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
