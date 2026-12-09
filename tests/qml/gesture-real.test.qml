import QtQuick
import QtTest
import qs.Common
import "ui"

// The zooming stage (ui/Zoomable.qml) under real events, through Qt's own delivery: touch
// points, mouse clicks and the wheel go into the window, not into the stage's functions. The
// stage lies inside a Flickable, the worst case (in the face the list is beside the pane, not
// around it): a touchscreen's pinch zooms about the fingers and the list stays put, two fingers
// move the zoomed picture and it glides on, one finger moves a zoomed picture (on a fitted one
// it scrolls the list), a first finger that slid on a zoomed picture before the second landed
// still pinches (on a fitted one inside a Flickable, the Flickable keeps it), a double
// tap 153 ms and ~20 px apart (as recorded, with a finger's wobble) toggles the zoom, so does a
// double click, Ctrl and the wheel zoom. Run with tests/qml/run.sh. A touchpad's pinch (a
// native gesture) cannot be sent from QML.
Item {
    id: h
    width: 400
    height: 400

    // A plain Flickable: the test is about Qt's own flick grabbing the events, not a DMS wrapper's
    Flickable {
        id: list

        anchors.fill: parent
        contentHeight: 1200

        Zoomable {
            id: stage

            width: 400
            height: 300
            moving: true
            source: "file://" + Theme.wallpaperPath
        }
    }
    // Only for its event helpers: it runs nothing of its own
    TestCase {
        id: qt

        name: "events"
        when: false
    }
    Tally {
        id: tally
    }

    property var frame: null
    property var at: null

    function find(o, test) {
        if (test(o))
            return o;
        for (const child of o.data ?? []) {
            const hit = find(child, test);
            if (hit)
                return hit;
        }
        return null;
    }
    // Two fingers from (a, b) to (c, d), in `n` moves 8 ms apart, on the stage
    function fingers(a, b, c, d, n, lift) {
        const s = qt.touchEvent(stage);
        s.press(0, stage, a.x, a.y).press(1, stage, b.x, b.y).commit();
        for (let i = 1; i <= n; i++) {
            const f = i / n;
            s.move(0, stage, a.x + (c.x - a.x) * f, a.y + (c.y - a.y) * f).move(1, stage, b.x + (d.x - b.x) * f, b.y + (d.y - b.y) * f).commit();
            qt.wait(8);
        }
        if (lift !== false)
            s.release(0, stage, c.x, c.y).release(1, stage, d.x, d.y).commit();
    }
    function tap(x, y) {
        qt.touchEvent(stage).press(0, stage, x, y).commit().release(0, stage, x, y).commit();
    }
    // What of the fitted picture lies under a point of the stage, in px of the fitted picture
    function under(x, y) {
        const p = stage.mapToItem(h.frame, x, y);
        return [Math.round((p.x - stage.ox) / stage.zoom), Math.round((p.y - stage.oy) / stage.zoom)];
    }
    property var coaster: null

    readonly property var steps: [() => {
            h.frame = find(stage, o => o.objectName === "stageBack").parent;
            h.coaster = find(stage, o => o.frameTime !== undefined);
            tally.check("the picture is read and fitted", [stage.photo.status === Image.Ready, stage.zoom], [true, 1]);
            const was = under(200, 150);
            // The recorded screen pinch: scale 1 to ~1.9 in ~20 events, the centroid still
            fingers(Qt.point(160, 150), Qt.point(240, 150), Qt.point(100, 150), Qt.point(300, 150), 20, false);
            tally.check("a touchscreen's pinch zooms about the fingers; the list behind stays", [stage.zoom > 1.5, Math.abs(under(200, 150)[0] - was[0]) <= 1, Math.abs(under(200, 150)[1] - was[1]) <= 1, list.contentY], [true, true, true, 0]);
            qt.touchEvent(stage).release(0, stage, 100, 150).release(1, stage, 300, 150).commit();
            h.at = stage.zoom;
        }, () => {
            tally.check("let go: it stays zoomed, inside its bounds", [stage.zoom === h.at, stage.ox <= h.frame.width / 2, stage.oy <= h.frame.height / 2], [true, true, true]);
            // Two fingers move it up-left 60 px, fast, and lift while moving
            const o = Qt.point(stage.ox, stage.oy);
            fingers(Qt.point(170, 170), Qt.point(250, 170), Qt.point(110, 130), Qt.point(190, 130), 8);
            tally.check("two fingers on a screen move the zoomed picture with them, and it glides on", [stage.ox < o.x - 30, stage.oy < o.y - 20, h.coaster.running, list.contentY], [true, true, true, 0]);
            h.at = Qt.point(stage.ox, stage.oy);
        }, () => {
            // Free to go as far as an edge in the middle, it glides on a little longer
        }, () => {
            tally.check("…and comes to rest further on, inside its bounds", [stage.ox < h.at.x, h.coaster.running, stage.ox >= h.frame.width / 2 - h.frame.width * stage.zoom], [true, false, true]);
            // The recorded double tap: 153 ms apart, here 20 px apart
            tap(150, 120);
            qt.wait(153);
            tap(170, 130);
        }, () => {
            tally.check("a double tap a finger's width apart fits the picture again", stage.zoom, 1);
            qt.mouseDoubleClickSequence(stage, 200, 150);
        }, () => {
            tally.check("a double click zooms in", stage.zoom > 1, true);
            qt.mouseDoubleClickSequence(stage, 200, 150);
        }, () => {
            tally.check("again: the fit", stage.zoom, 1);
            qt.mouseWheel(stage, 200, 150, 0, 120, Qt.NoButton, Qt.ControlModifier);
            tally.check("Ctrl and the wheel zoom, the list does not scroll", [stage.zoom, list.contentY], [1.25, 0]);
            stage.fit();
        }, () => {
            // One finger up on the fitted picture: the list scrolls, nothing zooms
            const s = qt.touchEvent(stage);
            s.press(0, stage, 200, 250).commit();
            for (let i = 1; i <= 10; i++) {
                s.move(0, stage, 200, 250 - i * 15).commit();
                qt.wait(8);
            }
            s.release(0, stage, 200, 100).commit();
            tally.check("one finger on a fitted picture scrolls the list behind", [list.contentY > 50, stage.zoom], [true, 1]);
        }, () => {
            list.contentY = 0;
            qt.mouseWheel(stage, 200, 150, 0, 240, Qt.NoButton, Qt.ControlModifier);
            // One finger on the zoomed picture moves it, not the list
            const o = stage.oy;
            const s = qt.touchEvent(stage);
            s.press(0, stage, 200, 200).commit();
            for (let i = 1; i <= 10; i++) {
                s.move(0, stage, 200, 200 - i * 2).commit();
                qt.wait(8);
            }
            s.release(0, stage, 200, 180).commit();
            tally.check("one finger on the zoomed picture moves it as far, not the list", [Math.round(stage.oy - o), list.contentY], [-20, 0]);
            // A first finger that slides a little before the second lands: still a pinch
            const z = stage.zoom;
            const t = qt.touchEvent(stage);
            t.press(0, stage, 180, 150).commit();
            for (let i = 1; i <= 5; i++) {
                t.move(0, stage, 180, 150 - i * 6).commit();
                qt.wait(8);
            }
            t.stationary(0).press(1, stage, 240, 120).commit();
            for (let i = 1; i <= 15; i++) {
                t.move(0, stage, 180 - i * 4, 120).move(1, stage, 240 + i * 4, 120).commit();
                qt.wait(8);
            }
            t.release(0, stage, 120, 120).release(1, stage, 300, 120).commit();
            tally.check("a first finger that slid before the second landed: still a pinch, the list stays", [stage.zoom > z * 1.3, list.contentY], [true, 0]);
            stage.zoomTo(1, 0, 0, false);
        }, () => {
            // A double tap whose fingers wobble a few px, as a finger does
            const s = qt.touchEvent(stage);
            s.press(0, stage, 150, 120).commit().move(0, stage, 152, 121).commit().release(0, stage, 152, 121).commit();
            qt.wait(150);
            s.press(0, stage, 165, 128).commit().move(0, stage, 163, 130).commit().release(0, stage, 163, 130).commit();
        }, () => {
            tally.check("a double tap with a finger's wobble zooms in", stage.zoom > 1, true);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
