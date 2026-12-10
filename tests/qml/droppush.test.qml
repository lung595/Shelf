import QtQuick
import qs.Common
import "ui"
import "window"
import "scripts/preview"

// The drop pane opens under the pane's header and its content makes room (Pane.push,
// PlacePane.push): the header (icon, name, pill, actions), the families' cards and the content
// never draw over each other. A family opening or closing moves the content's top with the cards,
// frame by frame, and leaves its bottom where it was; with reduced motion both jump. The same on
// the shelf's pane, wide (Space) under Alt, and on a place's pane, narrow and wide. Alt and a drag
// coming in unfold the cards with the content following; a picture keeps its bottom; wide, Alt
// leaves the foot bar and the stage's fit alone; at the Island's smallest Send to shows two places
// and stays inside the face; a translation's card comes under the cards whole. Let go, the cards
// fold away with the content, not gone in the first frame. The same in the shelf's own window.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var closed: null
    property var open: null
    property var mid: null
    property var pic: null
    property var wideAt: null
    property var early: null
    property var late: null
    property var flash: null
    // Frames where open Send to, closing as another family opens, lost its Copy | Move while
    // more than a pixel of it still showed above the card's edge, and how many frames were seen
    property int pops: 0
    property int folds: 0
    // The face under test: the Island's here, then the window's
    property Item face: island

    FakePlaces {
        id: fake
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: island
        anchors.fill: parent
        daemon: daemon
    }
    ShelfWindow {
        id: win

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
        // What shows of them: a family taller than the frame scrolls inside the cards' view
        const view = find(face.dropPane, o => o.contentHeight !== undefined && o.interactive !== undefined);
        const bottom = cards.length ? Math.min(Math.max(...cards.map(c => c.mapToItem(face, 0, c.height).y)), view.mapToItem(face, 0, view.height).y) : NaN;
        // A picture or a page wide runs under the top bar: its content starts under roomTop
        const stage = p.stage;
        const shown = stage ? stage.mapToItem(face, 0, stage.roomTop) : p.shown.mapToItem(face, 0, 0);
        return {
            "head": Math.max(p.mapToItem(face, 0, p.head).y, p.more ? p.more.mapToItem(face, 0, p.more.height).y : 0),
            "headIn": p.head,
            "cardsTop": top,
            "cardsBottom": bottom,
            "top": shown.y,
            "bottom": p.shown.mapToItem(face, 0, p.shown.height).y,
            // What the content gave up: the cards' room, at most all of it
            "room": p.push,
            "paneTop": p.mapToItem(face, 0, 0).y,
            "opacity": p.opacity,
            // The content had to give all it had: the cards run over the pane's foot, faded
            "over": face.dropPane.over
        };
    }
    // Nothing over anything, and the content's top just under the cards' room
    function apart(what, l) {
        tally.check(what + ": header, cards, content apart; the content's top under the room", [l.head <= l.cardsTop + 0.5, l.cardsBottom <= l.top + 0.5 || l.over && l.bottom - l.top < 1, Math.abs(l.top - (l.paneTop + l.headIn + l.room)) < 1, l.room > 0, l.opacity], [true, true, true, true, 1]);
    }
    // The fitted picture's top and bottom in the face (the stage of the pane shown), null without one
    function framed() {
        const stage = face.zoomer(pane().shown);
        if (!stage || stage.pixels.width <= 0)
            return null;
        const f = stage.fitFrame;
        return {
            "top": f.mapToItem(face, 0, 0).y,
            "bottom": f.mapToItem(face, 0, f.height).y,
            "roomTop": stage.roomTop,
            "fill": stage.fill,
            "sy": stage.sy
        };
    }
    function alt(down) {
        if (down)
            key(Qt.Key_Alt, Qt.AltModifier);
        else
            face.keyUp({
                "key": Qt.Key_Alt
            });
    }
    function carry() {
        daemon.grabbed = {
            "model": face.items,
            "id": face.it.id
        };
        daemon.dragKind = face.it.kind;
        daemon.dragging = true;
    }
    function sendCard() {
        return find(face.dropPane, o => o.lineHeight !== undefined && o.open !== undefined && o.index === at("send"));
    }
    // A family not Send to
    function other() {
        return face.dropMap.findIndex(f => f.id !== "send");
    }
    function letGo() {
        daemon.dragging = false;
        daemon.grabbed = null;
    }

    // A frame-time look just after Alt: the cards unfold with the content, they do not jump
    Timer {
        id: soon

        interval: 60
        onTriggered: h.early = h.layout()
    }

    // A frame-time look just after Alt is let go: the cards fold away with the content
    Timer {
        id: going

        interval: 60
        onTriggered: h.late = h.layout()
    }

    // A frame-time look just after another family opened over a closed Send to: its line
    // shrinks, its Copy | Move never shows
    Timer {
        id: blink

        interval: 40
        onTriggered: {
            const send = h.sendCard();
            const verbs = h.find(send, o => o.objectName === "verbs");
            h.flash = {
                "folding": send.height !== send.lineHeight,
                "verbs": verbs.visible,
                "verbsHeight": send.verbsHeight,
                "shows": send.shows
            };
        }
    }

    // Every frame while open Send to folds away under another family: its Copy | Move folds
    // under the card's edge, never gone in one frame while it still shows
    FrameAnimation {
        id: folding

        running: false
        onTriggered: {
            const send = h.sendCard();
            const verbs = h.find(send, o => o.objectName === "verbs");
            h.folds++;
            if (!verbs.visible && send.height - verbs.y > 1)
                h.pops++;
        }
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
            // Another family opens: the drag over Send to's folding Copy | Move switches nothing
            const send = sendCard();
            const verbs = find(send, o => o.objectName === "verbs");
            face.sendMove = false;
            const p = verbs.mapToItem(face, verbs.width - 1, verbs.height / 2);
            h.pops = 0;
            h.folds = 0;
            folding.start();
            face.mapOpen = other();
            face.dragPos = p;
            face.dropPane.aim();
            tally.check("another family opens: Send to's folding Copy | Move takes no drag", [send.open, send.height > send.lineHeight, send.verbAt(verbs.x + verbs.width - 1, verbs.y + 1), face.sendMove], [false, true, -1, false]);
            face.mapAim(-1, -1);
        }, () => {
            folding.stop();
            tally.check("open Send to folding under another family: its Copy | Move folds under its edge, never gone at once", [h.folds > 2, h.pops], [true, 0]);
            face.mapOpen = -1;
        }, () => {
            face.mapOpen = other();
            blink.start();
        }, () => {
            const f = h.flash;
            tally.check("another family opens over a closed Send to: its Copy | Move and choices never show", [f !== null && f.folding, f?.verbs, f?.verbsHeight, f?.shows], [true, false, 0, false]);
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
        }, () => {
            face.closePlace();
        }, () => {
            daemon.tab = "shelf";
            face.select(0);
            h.pic = framed();
            h.closed = layout();
            alt(true);
            soon.start();
        }, () => {
            const e = h.early;
            const l = layout();
            tally.check("Alt: the room grows with the cards, the content following, nothing over it", [e !== null && e.room > 1 && e.room < l.room - 1, e !== null && Math.abs(e.top - (e.paneTop + e.headIn + e.room)) < 1], [true, true]);
            tally.check("Alt: the content's bottom stayed", Math.abs(l.bottom - h.closed.bottom) < 1, true);
            key(Qt.Key_1 + at("send"), Qt.AltModifier);
        }, () => {
            apart("Alt, Send to open on the picture", layout());
            const f = framed();
            const l = layout();
            // Where it no longer fits above its old bottom it takes the frame down to the content's
            // own bottom (never a sliver over an empty band), its top at the content's
            tally.check("a picture keeps its bottom where it fits above it, else sits at the content's top, inside the content", [h.pic !== null && f !== null, f !== null && h.pic !== null && (Math.abs(f.bottom - h.pic.bottom) < 1 || Math.abs(f.top - l.top) < 1 && f.bottom > h.pic.bottom), f !== null && f.top >= l.top - 0.5 && f.bottom <= l.bottom + 0.5, f !== null && (l.over || f.bottom - f.top > 1)], [true, true, true, true]);
            h.open = layout();
            alt(false);
            going.start();
        }, () => {
            const g = h.late;
            tally.check("Alt let go: the cards fold away with the content, still there midway", [g !== null && g.room > 1 && g.room < h.open.room - 1, g !== null && !isNaN(g.cardsTop), g !== null && g.cardsBottom <= g.top + 0.5], [true, true, true]);
            const f = framed();
            tally.check("Alt let go: the picture is back where it was", f !== null && Math.abs(f.top - h.pic.top) < 1 && Math.abs(f.bottom - h.pic.bottom) < 1, true);
            face.previewing = true;
        }, () => {
            h.wideAt = framed();
            h.closed = layout();
            alt(true);
        }, () => {
            const f = framed();
            const bar = h.find(face, o => o.objectName === "zoomButton");
            tally.check("wide, Alt alone: the foot bar stays, the stage keeps its fit, its bar room and its scroll", [f !== null, f?.roomTop, f?.fill, f?.sy, bar !== null && bar.visible], [true, h.wideAt?.roomTop, h.wideAt?.fill, h.wideAt?.sy, true]);
            key(Qt.Key_1 + at("send"), Qt.AltModifier);
        }, () => {
            const l = layout();
            const f = framed();
            apart("wide picture, Send to open", l);
            tally.check("wide picture: its bottom stays where it fits above it, else its top at the content's; under the cards", [f !== null && (Math.abs(f.bottom - h.wideAt.bottom) < 1 || Math.abs(f.top - l.top) < 1 && f.bottom > h.wideAt.bottom), f !== null && f.top >= l.cardsBottom - 0.5, Math.abs(l.bottom - h.closed.bottom) < 1, f !== null && (l.over || f.bottom - f.top > 1)], [true, true, true, true]);
            alt(false);
        }, () => {
            const f = framed();
            tally.check("wide, Alt let go: the stage as it was", [f?.roomTop, f?.sy, f !== null && Math.abs(f.top - h.wideAt.top) < 1 && Math.abs(f.bottom - h.wideAt.bottom) < 1], [h.wideAt?.roomTop, h.wideAt?.sy, true]);
            face.openPlace(1);
        }, () => {
            fake.step();
            const rows = daemon.places.rows;
            for (let i = 0; i < rows.count; i++)
                if (rows.get(i).title === "facture-0412.pdf")
                    face.select(i);
            face.previewing = true;
        }, () => {
            h.closed = layout();
            carry();
        }, () => {
            const l = layout();
            tally.check("a place's pane wide, a file dragged", [face.previewing, face.browsing, face.mapOn], [true, true, true]);
            apart("a place's pane wide", l);
            tally.check("a place's pane wide: the content's bottom stayed", Math.abs(l.bottom - h.closed.bottom) < 1, true);
            letGo();
            face.previewing = false;
            face.closePlace();
        }, () => {
            h.width = 500;
            h.height = 480;
            daemon.tab = "shelf";
            face.select(0);
        }, () => {
            const shown = find(face, o => o.squeezed !== undefined && o.visible);
            tally.check("the Island's smallest at rest: the preview is not squeezed", [shown !== null, shown?.squeezed], [true, false]);
            // Reduced motion: the preview squeezed by the cards is gone at once, not faded
            SettingsData.reduceMotion = true;
            alt(true);
            key(Qt.Key_1 + at("send"), Qt.AltModifier);
            layout();
            const forms = shown ? shown.children.find(c => c.sourceComponent !== undefined) : null;
            const glow = shown ? find(shown, o => o.objectName === "glow") : null;
            tally.check("reduced motion: the squeezed preview and its glow are gone at once", [shown?.squeezed, forms?.opacity, glow?.opacity], [true, 0, 0]);
            SettingsData.reduceMotion = false;
        }, () => {
            const l = layout();
            tally.check("the Island's smallest, the places row shown: two places, the cards inside the face", [face.dropMap[face.mapOpen]?.id, face.dropPane.most, l.cardsBottom <= face.height + 0.5], ["send", 2, true]);
            apart("the Island's smallest, Send to open", l);
            alt(false);
            h.width = 650;
            h.height = 550;
        }, () => {
            daemon.tab = "clipboard";
            for (let i = 0; i < face.items.count; i++)
                if (face.items.get(i).kind === "text") {
                    face.select(i);
                    break;
                }
        }, () => {
            key(Qt.Key_T, Qt.ControlModifier);
        }, () => {
            h.closed = layout();
            alt(true);
        }, () => {
            const card = find(face, o => o.heads !== undefined && o.shows !== undefined);
            const l = layout();
            tally.check("a translation's card with the families open: its header and texts under the cards", [card !== null && card.visible, face.mapOn, card !== null && card.mapToItem(face, 0, 0).y >= l.cardsBottom - 0.5, Math.abs(l.bottom - h.closed.bottom) < 1], [true, true, true, true]);
            alt(false);
        }, () => {
            island.visible = false;
            win.openOn(null);
        }, () => {
            h.face = win.contentLoader.item;
            tally.check("the shelf's own window hosts a face", face !== null && face !== island, true);
            daemon.tab = "shelf";
            face.select(0);
        }, () => {
            h.closed = layout();
            carry();
        }, () => {
            apart("the window, dragged, every family closed", layout());
            face.mapOpen = at("send");
        }, () => {
            const l = layout();
            apart("the window, Send to open", l);
            tally.check("the window, Send to open: the content's bottom stayed", Math.abs(l.bottom - h.closed.bottom) < 1, true);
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
