import QtQuick
import qs.Common
import "ui"

// Space's motion lays nothing out frame by frame: the body, the list and the pane take their
// new size once, as the wide preview opens or closes, and only the surface and the pane's
// drawing (its window, its scale) follow the header, the places and the edge on their way.
// The same with a tab switch, which moves the split and folds the places, and with the foot as
// the stack's bar comes and goes. Made-up rows,
// motion on. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // Every size change in the pane and in the list, by frame (0: the frame the switch came in)
    property var sizes: ({})
    property int frames: 0
    property bool counting: false
    property int armed: 0
    // What the surface and the pane's drawing did on the way
    property var edges: []
    property real least: 1
    property real most: 1
    property var bodySizes: []
    // How far above the surface's foot the pane and the list stop being drawn, at worst
    property real paneGap: 0
    // How far below the surface's top the pane starts being drawn, at worst
    property real paneTop: 0
    property real listGap: 0
    // How far the surface's tab strays from the row it joins, at worst
    property real tabOff: 0
    // The surface's inner corners traced again after the first frame (the rest of it is only moved,
    // sized or scaled)
    property int traced: 0
    property Item pane: null
    property Item list: null
    property Item body: null

    function walk(item, out) {
        out.push(item);
        for (const child of item.children)
            walk(child, out);
        return out;
    }
    function find(test) {
        return walk(face, []).find(test) ?? null;
    }
    // Starts counting, then switches
    function watch(go) {
        const gen = ++armed;
        for (const item of walk(h.pane, []).concat(walk(h.list, []))) {
            const bump = () => {
                if (h.counting && h.armed === gen)
                    h.sizes[h.frames] = (h.sizes[h.frames] ?? 0) + 1;
            };
            item.widthChanged.connect(bump);
            item.heightChanged.connect(bump);
        }
        // Every path of the surface: its corners' (Shape › ShapePath › PathSvg)
        for (const corner of walk(face, []).filter(o => o.objectName === "fillet"))
            corner.children[0].data[0].pathElements[0].pathChanged.connect(() => {
                if (h.counting && h.armed === gen && h.frames > 0)
                    h.traced++;
            });
        sizes = {};
        frames = 0;
        edges = [];
        bodySizes = [];
        paneGap = paneTop = listGap = tabOff = traced = 0;
        least = most = 1;
        counting = true;
        go();
    }
    // Where an item stops being drawn in the body: its foot, cut by every clipping item above it
    function drawnFoot(item) {
        let y = item.mapToItem(h.body, 0, item.height).y;
        for (let p = item.parent; p !== h.body; p = p.parent)
            if (p.clip)
                y = Math.min(y, p.mapToItem(h.body, 0, p.height).y);
        return y;
    }
    // Where an item starts being drawn in the body: its top, cut by every clipping item above it
    function drawnTop(item) {
        let y = item.mapToItem(h.body, 0, 0).y;
        for (let p = item.parent; p !== h.body; p = p.parent)
            if (p.clip)
                y = Math.max(y, p.mapToItem(h.body, 0, 0).y);
        return y;
    }
    // Size changes after the switch's own frame
    function later() {
        return Object.keys(sizes).filter(f => Number(f) > 0).reduce((n, f) => n + sizes[f], 0);
    }

    FrameAnimation {
        running: h.counting
        onTriggered: {
            h.frames++;
            h.edges.push(Math.round(h.body.edge));
            h.bodySizes.push(h.body.width + "x" + h.body.height);
            h.least = Math.min(h.least, h.body.zoom);
            h.most = Math.max(h.most, h.body.zoom);
            if (h.pane.visible) {
                h.paneGap = Math.max(h.paneGap, h.body.height - h.drawnFoot(h.pane));
                h.paneTop = Math.max(h.paneTop, h.drawnTop(h.pane) - h.body.lift);
            }
            if (h.list.visible)
                h.listGap = Math.max(h.listGap, h.body.height - h.drawnFoot(h.list));
            if (h.list.visible && h.list.currentItem)
                h.tabOff = Math.max(h.tabOff, Math.abs(h.body.tab - (h.list.currentItem.mapToItem(h.body, 0, 0).y - h.body.lift)));
        }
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

    readonly property var steps: [() => {
            face.show(0);
        }, () => {
            h.pane = h.find(o => o.objectName === "paneBack").parent;
            h.list = h.find(o => o.model === face.items && o.delegate !== undefined);
            h.body = h.find(o => o.objectName === "body");
            tally.check("motion is on, a picture is the current row", [face.moving, face.it.kind], [true, "image"]);
            h.watch(() => face.previewing = true);
        }, () => {
            h.counting = false;
            tally.check("Space: the pane's edge sweeps over many frames", new Set(h.edges).size > 3, true);
            tally.check("…the pane drawn smaller first, grown to its size", [h.least < 0.95, h.body.zoom, h.body.zooming], [true, 1, false]);
            tally.check("…the body keeps one size all the way", new Set(h.bodySizes).size, 1);
            tally.check("…nothing in the pane or the list changes size after the first frame", h.later(), 0);
            tally.check("…the surface is never traced again", h.traced, 0);
            tally.check("at rest, the wide pane fills the body and nothing is clipped", [h.pane.width, h.pane.height, h.body.still], [h.body.width, h.body.height, true]);
            h.watch(() => face.previewing = false);
        }, () => {
            h.counting = false;
            tally.check("Space again: the pane drawn larger first, shrunk to its size", [h.most > 1.05, h.body.zoom, h.body.zooming], [true, 1, false]);
            tally.check("…nothing in the pane or the list changes size after the first frame", h.later(), 0);
            tally.check("…the body keeps one size all the way", new Set(h.bodySizes).size, 1);
            // The header unfolds over it meanwhile: the list rests where it goes, its foot on the
            // surface's, and the pane, even drawn smaller as the edge overshoots, reaches the foot and the top too
            tally.check("…the list and the pane reach the surface's foot all the way", [h.listGap, h.paneGap < 0.5], [0, true]);
            tally.check("…the pane reaches the surface's top all the way", h.paneTop < 0.5, true);
            tally.check("…the surface's tab stays on its row", h.tabOff < 0.5, true);
            tally.check("…the surface is never traced again", h.traced, 0);
            h.watch(() => {
                daemon.tick(face.items.get(0).id);
                daemon.tick(face.items.get(1).id);
            });
        }, () => {
            h.counting = false;
            // The stack's bar grows the foot: the body is laid out over it at once, the surface's foot follows
            tally.check("two ticks: the foot grows, the body keeps one size all the way", [daemon.picked.length, new Set(h.bodySizes).size, h.body.sink, h.body.still], [2, 1, 0, true]);
            tally.check("…nothing in the pane or the list changes size after the first frame", h.later(), 0);
            h.watch(() => daemon.removeAll(face.items, daemon.picked.map(r => r.id)));
        }, () => {
            h.counting = false;
            tally.check("removed: the undo's hint shrinks the foot, the body keeps one size all the way", [face.undoing, new Set(h.bodySizes).size, h.body.sink, h.body.still], [true, 1, 0, true]);
            tally.check("…nothing in the pane or the list changes size after the first frame", h.later(), 0);
            h.watch(() => daemon.tab = "clipboard");
        }, () => {
            h.counting = false;
            tally.check("a tab switch: the split moves and the places fold over many frames", [new Set(h.edges).size > 3, h.body.edge, h.body.side], [true, h.body.split, h.body.split]);
            tally.check("…the pane is not scaled", [h.least, h.most], [1, 1]);
            tally.check("…the list is laid out at its new width at once", h.list.width, h.body.split);
            tally.check("…the surface is never traced again", h.traced, 0);
            tally.check("…the body keeps one size all the way", new Set(h.bodySizes).size, 1);
            Theme.currentAnimationBaseDuration = 0;
            face.previewing = true;
        }, () => {
            tally.check("motion off: Space opens at once, nothing scaled or clipped", [h.body.edge, h.body.zooming, h.body.zoom, h.body.still], [0, false, 1, true]);
            face.previewing = false;
            Theme.currentAnimationBaseDuration = 500;
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
