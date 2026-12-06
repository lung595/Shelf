import QtQuick
import QtTest
import qs.Common
import "ui"

// The sweep, with a real mouse: hold a row 400 ms and it lights up as ticked; moving then ticks
// every row from it to the pointer, on top of the rows ticked before, and moving back unticks
// only what the sweep added. Near the list's bottom edge the list scrolls on and the sweep goes
// with it. A plain click still selects and ticks nothing; a quick press and move still drags
// out. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    // Short enough for the list to scroll, the row of places included (64 px since it is there)
    height: 424

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function row(at) {
        return walk(face, c => c.entry !== undefined && c.at === at && c.ticked !== undefined, [])[0];
    }
    function list() {
        return walk(face, c => c.indexAt !== undefined && c.contentY !== undefined, [])[0];
    }
    // Where the pointer goes on a row: right of its check, which has a press area of its own
    function spot(at) {
        const r = row(at);
        return r.mapToItem(face, r.width * 0.6, r.height / 2);
    }
    function press(at) {
        const p = spot(at);
        mouse.mousePress(face, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
    }
    function move(at) {
        const p = spot(at);
        mouse.mouseMove(face, p.x, p.y, 0, Qt.LeftButton, Qt.NoModifier);
    }
    function release(at) {
        const p = spot(at);
        mouse.mouseRelease(face, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
    }
    function id(at) {
        return daemon.shelfItems.get(at).id;
    }

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    TestEvent {
        id: mouse
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
        }, () => {
            daemon.ticks = [h.id(4)];
            h.press(0);
        }, () => {
            tally.check("held 400 ms: the row is ticked, on top of the one before", daemon.ticks, [h.id(4), h.id(0)]);
            h.move(2);
            tally.check("moved down: every row on the way", daemon.ticks, [h.id(4), h.id(0), h.id(1), h.id(2)]);
            h.move(1);
            tally.check("moved back: only the sweep's own row goes", daemon.ticks, [h.id(4), h.id(0), h.id(1)]);
            h.release(1);
            tally.check("released: the sweep ends, its ticks stay, nothing selected", [face.sweep, daemon.ticks, face.pinned], [null, [h.id(4), h.id(0), h.id(1)], false]);
        }, () => {
            daemon.ticks = [];
            h.press(1);
        }, () => {
            tally.check("a hold alone ticks just that row", daemon.ticks, [h.id(1)]);
            const l = h.list();
            tally.check("the list is longer than it shows", l.contentHeight > l.height, true);
            const p = l.mapToItem(face, l.width * 0.6, l.height - 4);
            mouse.mouseMove(face, p.x, p.y, 0, Qt.LeftButton, Qt.NoModifier);
        }, () => {
            const l = h.list();
            const last = daemon.shelfItems.count - 1;
            tally.check("near the bottom edge: the list scrolls and the sweep reaches the last row", [l.contentY > l.originY, daemon.ticks.includes(h.id(last)), daemon.ticks.length], [true, true, last]);
            const p = l.mapToItem(face, l.width * 0.6, l.height - 4);
            mouse.mouseRelease(face, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
            h.list().contentY = h.list().originY;
            daemon.ticks = [];
        }, () => {
            h.press(0);
            h.release(0);
            tally.check("a click still selects, and ticks nothing", [face.pinned, h.list().currentIndex, daemon.ticks, face.sweep], [true, 0, [], null]);
        }, () => {
            // The press took the row's picture for a drag: on an opaque plate, put together unseen
            const r = h.row(0), lift = h.walk(r, c => c.objectName === "lift", [])[0];
            tally.check("pressed, the row's picture for a drag stands on an opaque plate; the row in the list wears none", [lift.opacity, lift.children[0].color.a, lift.children[0].radius > 0, String(lift.children[1].source) !== "", r.shot !== null && String(r.shot.url) !== String(lift.children[1].source)], [0, 1, true, true, true]);
            // A quick press and move, before the hold: the row leaves as a drag, as before
            const p = h.spot(1);
            mouse.mousePress(face, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
            for (let i = 1; i <= 4; i++)
                mouse.mouseMove(face, p.x + 15 * i, p.y + 10 * i, 0, Qt.LeftButton, Qt.NoModifier);
            tally.check("a quick move drags the row out, no sweep", [daemon.grabbed?.id, face.sweep, daemon.ticks], [h.id(1), null, []]);
            mouse.mouseRelease(face, p.x + 60, p.y + 40, Qt.LeftButton, Qt.NoModifier, 0);
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
