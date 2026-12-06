import QtQuick
import qs.Common
import "ui"

// The zooming stage's gestures (ui/Zoomable.qml), on numbers from a recorded touchpad and
// touchscreen: a pinch zooms about the fingers and gives past the top, then springs back; two
// fingers on a pad move a zoomed picture the way the fingers go and glide on; fitted, they move
// a picture nothing and slide a PDF's page, which turns as they let go (resting fingers wait for
// their end); Ctrl and the wheel, a double tap and +, - and 0 zoom. The same through real
// events: gesture-real.test.qml. Run with tests/qml/run.sh.
Item {
    id: h
    width: 400
    height: 300

    // A touchpad's wheel event as Qt gives it (phase 2: an update, 3: the end)
    function pad(dy, phase) {
        return {
            "angleDelta": Qt.point(0, dy),
            "pixelDelta": Qt.point(0, Math.round(dy / 12)),
            "phase": phase ?? Qt.ScrollUpdate,
            "inverted": true,
            "modifiers": Qt.NoModifier
        };
    }
    function mouse(dy, modifiers) {
        return {
            "angleDelta": Qt.point(0, dy),
            "pixelDelta": Qt.point(0, 0),
            "phase": Qt.NoScrollPhase,
            "inverted": false,
            "modifiers": modifiers
        };
    }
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
    property var frame: null
    property int turns: 0
    property int way: 0

    Zoomable {
        id: stage

        anchors.fill: parent
        moving: true
        source: "file://" + Theme.wallpaperPath
        onTurnPage: w => {
            h.turns++;
            h.way = w;
        }
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            const f = h.frame = find(stage, o => o.objectName === "stageBack").parent;
            tally.check("the picture is read and fitted", [stage.photo.status === Image.Ready, stage.zoom, f.width > 0], [true, 1, true]);
            for (let i = 0; i < 5; i++)
                stage.scroll(h.pad(-43), 100, 100);
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("fitted, two fingers on a pad move nothing and turn no page", [stage.zoom, stage.ox, stage.oy, h.turns], [1, 0, 0, 0]);
            stage.scroll(h.mouse(120, Qt.ControlModifier), 100, 100);
            tally.check("Ctrl and a notch of the wheel zoom in", stage.zoom, 1.25);
            stage.zoomTo(1, 0, 0, false);
            for (let i = 0; i < 6; i++)
                stage.scroll(Object.assign(h.pad(40), {
                    "modifiers": Qt.ControlModifier
                }), 100, 100);
            tally.check("Ctrl and a pad zoom in by small steps, not stuck at the fit", [stage.zoom > 1.05, stage.zoom < 1.5], [true, true]);
            stage.zoomTo(1, 0, 0, false);

            // --- a pad's pinch: the centroid stays, the point under it too
            const c = Qt.point(f.width * 0.6, f.height * 0.4);
            const under = () => [Math.round((c.x - stage.ox) / stage.zoom), Math.round((c.y - stage.oy) / stage.zoom)];
            const was = under();
            stage.pinchStart(c.x, c.y, true);
            stage.pinchMove(1.1211, c.x, c.y);
            stage.pinchMove(1.8141, c.x, c.y);
            tally.check("a pad's pinch zooms at once (no dead zone), what is under the pointer stays", [Math.round(stage.zoom * 100), under()], [181, was]);
            stage.pinchMove(stage.most * 3, c.x, c.y);
            tally.check("past the top it gives, never far", [stage.zoom > stage.most, stage.zoom < stage.most * Math.exp(0.4)], [true, true]);
            stage.release(c.x, c.y);
        }, () => {
            tally.check("let go: it springs back to the top, inside its bounds (an edge no further than the middle)", [Math.round(stage.zoom * 1000) === Math.round(stage.most * 1000), stage.ox <= h.frame.width / 2, stage.oy <= h.frame.height / 2, stage.ox >= h.frame.width / 2 - h.frame.width * stage.zoom], [true, true, true, true]);

            // --- two fingers on the pad move it, the way they go, and it glides on
            const oy = stage.oy;
            for (let i = 0; i < 4; i++)
                stage.scroll(h.pad(-43), 100, 100);
            tally.check("fingers up (natural scrolling): the picture goes up with them", Math.round((stage.oy - oy) * 10), Math.round(-43 / 12 * 4 * 10));
            const t = Date.now();
            stage.trail = Array.from({
                "length": 10
            }, (_, i) => ({
                        "t": t - 70 + i * 7,
                        "dx": 0,
                        "dy": -5
                    }));
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            h.way = stage.oy;
            tally.check("let go while moving: it glides on", find(stage, o => o.frameTime !== undefined).running, true);
        }, () => {
            // Free to go as far as an edge in the middle, it glides on a little longer
        }, () => {
            tally.check("…and comes to rest further on, inside its bounds", [stage.oy < h.way, find(stage, o => o.frameTime !== undefined).running, stage.oy >= h.frame.height / 2 - h.frame.height * stage.zoom], [true, false, true]);
            h.way = 0;

            // --- past the edge it gives, then springs back
            stage.zoomTo(2, 0, 0, false);
            const y1 = stage.oy;
            for (let i = 0; i < 200; i++)
                stage.scroll(h.pad(43), 100, 100);
            tally.check("pulled past the top edge (its top in the middle): it gives, less than the fingers went", [stage.oy > h.frame.height / 2, stage.oy < y1 + 200 * 43 / 12], [true, true]);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
        }, () => {
            // Zoomed in, the picture's top may come down to the middle of the frame, no further
            tally.check("…and springs back to that edge", Math.round(stage.oy - h.frame.height / 2), 0);

            // --- a touchscreen: a wobble is no zoom, the centroid moves the picture
            const o = Qt.point(stage.ox, stage.oy);
            stage.pinchStart(200, 150, false);
            stage.pinchMove(1.05, 180, 120);
            tally.check("a screen's two fingers that move: no zoom, the picture follows", [stage.zoom, Math.round(stage.ox - o.x), Math.round(stage.oy - o.y)], [2, -20, -30]);
            stage.release(180, 120);
            stage.zoomTo(1, 0, 0, false);
            stage.pinchStart(200, 150, false);
            stage.pinchMove(1.05, 120, 40);
            tally.check("fitted, they move nothing", [stage.zoom, stage.ox, stage.oy], [1, 0, 0]);
            stage.release(0, 0);

            // --- a double click, the keys
            stage.toggleAt(100, 100);
        }, () => {
            const natural = stage.photo.sourceSize.width / h.frame.width;
            tally.check("a double click: its own pixels, or twice the fit", Math.round(stage.zoom * 100), Math.round(Math.min(stage.most, natural > 1.1 ? natural : 2) * 100));
            stage.toggleAt(100, 100);
        }, () => {
            tally.check("again: the fit", [stage.zoom, stage.ox, stage.oy], [1, 0, 0]);
            stage.key(Qt.Key_Plus);
            stage.key(Qt.Key_Plus);
        }, () => {
            tally.check("+ glides in, and a second + while it glides steps on from where it goes", Math.round(stage.zoom * 10000), 15625);
            stage.key(Qt.Key_Minus);
        }, () => {
            tally.check("- glides out", Math.round(stage.zoom * 100), 125);
            stage.key(Qt.Key_0);
        }, () => {
            tally.check("0 fits", stage.zoom, 1);

            // --- a PDF's page: two fingers slide it, it turns once they let go far enough
            stage.paged = true;
            for (let i = 0; i < 40; i++)
                stage.scroll(h.pad(-43), 100, 100);
            tally.check("a long swipe up on a fitted page (143 px): it slides up with the fingers, then gives, nothing turned yet", [stage.oy < -h.frame.height / 4, stage.oy > -h.frame.height / 2, stage.ox, h.turns], [true, true, 0, 0]);
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("…let go: one page on, however far", [h.turns, h.way], [1, 1]);
            for (let i = 0; i < 40; i++)
                stage.scroll(h.pad(43), 100, 100);
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            stage.scroll(h.mouse(-120, Qt.NoModifier), 100, 100);
            tally.check("a swipe down: one back; a notch down: the next", [h.turns, h.way], [3, 1]);
            for (let i = 0; i < 8; i++)
                stage.scroll(h.mouse(-15, Qt.NoModifier), 100, 100);
            tally.check("a fine wheel's notch in eight events: one page, not eight", [h.turns, h.way], [4, 1]);
            // The recorded swipe of 340 units in 36 events, and a pinch's drift of 92 in 4
            for (let i = 0; i < 34; i++)
                stage.scroll(h.pad(10), 100, 100);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            for (let i = 0; i < 4; i++)
                stage.scroll(h.pad(23), 100, 100);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("the recorded short swipe (28 px) turns one back, a pinch's drift (8 px) none", [h.turns, h.way], [5, -1]);
            // Still springing back from the last swipe: at rest first
            stage.zoomTo(1, 0, 0, false);
            stage.pinchStart(200, 100, false);
            stage.pinchMove(1, 200, 140);
            tally.check("a screen's two fingers slide a fitted page too, as far as they go", [stage.zoom, Math.round(stage.oy)], [1, 40]);
            stage.pinchMove(1, 200, 180);
            stage.trail = [];
            stage.release(200, 180);
            tally.check("two fingers down 80 px on a screen: the one before", [h.turns, h.way], [6, -1]);
            stage.pinchStart(200, 250, false);
            stage.pinchMove(1, 200, 30);
            stage.trail = [];
            stage.release(200, 30);
            tally.check("up 220 px: one on, not two", [h.turns, h.way], [7, 1]);

            // --- fingers that rest on a pad mid-swipe: the move waits for its end
            for (let i = 0; i < 4; i++)
                stage.scroll(h.pad(-43), 100, 100);
            h.way = Math.round(stage.oy);
        }, () => {
            tally.check("a page slid, the fingers resting past the lapse: it stays under them", [stage.from !== null, Math.round(stage.oy), h.turns], [true, h.way, 7]);
            for (let i = 0; i < 4; i++)
                stage.scroll(h.pad(-43), 100, 100);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("…on again and let go: what both parts went turns the page", [h.turns, h.way], [8, 1]);
            stage.zoomTo(2, 0, 0, false);
            stage.drag(0, 1000);
            // past the largest recorded swipe (73 px): a zoomed page turns only then
            for (let i = 0; i < 30; i++)
                stage.scroll(h.pad(43), 100, 100);
            h.way = Math.round(stage.oy);
        }, () => {
            tally.check("zoomed, pulled past the top edge and resting: it stays pulled", [stage.from !== null, Math.round(stage.oy), stage.oy > 0], [true, h.way, true]);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("…let go that far past the edge: the page before", [h.turns, h.way], [9, -1]);

            // --- a zoomed page's height stays covered: its edge stops at the frame's, a pull turns
            stage.zoomTo(1.5, 0, 0, false);
            stage.drag(0, 1000);
            tally.check("zoomed 150 %, a page's top comes down to the frame's top, no further", Math.round(stage.oy), 0);
            // 15 events of 4 px: 60 px past it
            for (let i = 0; i < 15; i++)
                stage.scroll(h.pad(48), 100, 100);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("pulled 60 px past it and let go: no page turns", h.turns, 9);
        }, () => {
            // 20 events of 4.25 px: 85 px past it
            for (let i = 0; i < 20; i++)
                stage.scroll(h.pad(51), 100, 100);
            stage.trail = [];
            stage.scroll(h.pad(0, Qt.ScrollEnd), 100, 100);
            tally.check("85 px past it: the page before", [h.turns, h.way], [10, -1]);
            stage.paged = false;
            stage.zoomTo(1, 0, 0, false);

            // --- double taps, counted by the stage
            stage.tapped = null;
            stage.tap(100, 100);
            stage.tap(300, 100);
            tally.check("two taps far apart are no double one", stage.zoom, 1);
            stage.tap(320, 110);
        }, () => {
            tally.check("two taps a finger's width apart are", stage.zoom > 1, true);
            stage.fit();

            // --- an end that comes with Ctrl held still ends the move
            stage.zoomTo(2, 0, 0, false);
            stage.scroll(h.pad(-43), 100, 100);
            stage.scroll(Object.assign(h.pad(0, Qt.ScrollEnd), {
                "modifiers": Qt.ControlModifier
            }), 100, 100);
            tally.check("an end with Ctrl held closes the move", stage.from, null);
            stage.zoomTo(2, 0, 0, false);
            stage.drag(0, -500);
            stage.scroll(h.pad(8), 100, 100);
            tally.check("a drag between two moves: the next one starts where the picture is", Math.round(stage.oy - (h.frame.height / 2 - 2 * h.frame.height)), 1);
        }, () => {
            tally.check("no end at all: the move is over once the fingers are quiet", stage.from, null);

            // --- + during a glide stops it; back to the fit the zoom never passes it
            stage.trail = [];
            stage.vy = -2000;
            stage.rx = stage.ox;
            stage.ry = stage.oy;
            find(stage, o => o.frameTime !== undefined).start();
            stage.key(Qt.Key_Plus);
            tally.check("+ stops the glide", find(stage, o => o.frameTime !== undefined).running, false);
            stage.zoomTo(3, 100, 100, false);
            h.low = 9;
            stage.fit();
        }, () => {
            tally.check("the fit is reached from above, never under it", [stage.zoom, stage.ox, stage.oy, h.low], [1, 0, 0, 1]);
            stage.pinchStart(100, 100, true);
            stage.pinchMove(0.5, 100, 100);
            h.high = 0;
            stage.release(100, 100);
        }, () => {
            tally.check("pinched under the fit: back to it, never past (no pill blinks)", [stage.zoom, h.high], [1, 1]);
        }]

    // The zoom's lowest and highest on its way
    property real low: 9
    property real high: 0
    Connections {
        target: stage
        function onZoomChanged() {
            h.low = Math.min(h.low, stage.zoom);
            h.high = Math.max(h.high, stage.zoom);
        }
    }

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
