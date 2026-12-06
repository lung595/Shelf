// core/Zoom.js: how far a picture zooms, where it sits so the point under the pointer stays,
// and the loupe's slowed pointer. Run from the plugin root: gjs tests/zoom.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Zoom = load("Zoom.js");
const r = v => Math.round(v * 100) / 100;

eq("a picture zooms to 800 % of its own pixels, a tiny one to twice the fit at least", [Zoom.most(1248, 390), r(Zoom.most(300, 390)), Zoom.most(40, 390), Zoom.most(300, 0), Zoom.percent(Zoom.most(1030, 650), 1030, 650)], [25.6, 6.15, 2, 2, 800]);
eq("its pixels are drawn crisp past 400 % of them, smoothed up to it", [Zoom.crisp(4, 1000, 1000), Zoom.crisp(4.01, 1000, 1000), Zoom.crisp(8, 1248, 390), Zoom.crisp(2, 300, 390), Zoom.crisp(2, 0, 390)], [false, true, false, false, false]);
eq("one notch in, one notch out", [r(Zoom.step(1, 1, 4)), r(Zoom.step(2, -1, 4))], [1.25, 1.6]);
eq("never under the fit, never over the top; the last step lands on them", [Zoom.step(1, -3, 4), Zoom.step(3.9, 1, 4), Zoom.step(1.25, -0.9, 4), Zoom.step(3.5, 0.4, 4)], [1, 4, 1, 4]);
eq("the point under the pointer stays under it", (() => {
    const o = Zoom.about(1, 2, 300, 100, 0, 0, 400, 200);
    return [o, Zoom.under(300, 100, o.x, o.y, 2, 400, 200), Zoom.under(300, 100, 0, 0, 1, 400, 200)];
})(), [{ "x": -300, "y": -100 }, { "x": 0.75, "y": 0.5 }, { "x": 0.75, "y": 0.5 }]);
eq("no band beside the picture: a corner stays a corner, zooming out comes back to the fit", [Zoom.about(1, 2, 0, 0, 0, 0, 400, 200), Zoom.about(1, 2, 400, 200, 0, 0, 400, 200), Zoom.about(2, 1, 10, 10, -300, -100, 400, 200)],
   [{ "x": 0, "y": 0 }, { "x": -400, "y": -200 }, { "x": 0, "y": 0 }]);
eq("a move is held inside its bounds: an edge comes as far as the frame's middle, no further", [Zoom.hold(240, 2, 400), Zoom.hold(-700, 2, 400), Zoom.hold(-120, 2, 400), Zoom.hold(40, 1, 400)], [200, -600, -120, 0]);
eq("the loupe's pointer goes half as far", [Zoom.slow(100, 100), Zoom.slow(100, 140), Zoom.slow(100, 60)], [100, 120, 80]);
eq("the percent of its own pixels", [Zoom.percent(1, 1248, 390), Zoom.percent(3.2, 1248, 390), Zoom.percent(1, 0, 390)], [31, 100, 0]);

// Gestures, on numbers from the recorded touchpad and touchscreen (~/.cache/shelf-gestures)
eq("rubber: nothing inside, less and less past an edge, never more than its size", [Zoom.stretch(-50, -400, 0, 400), r(Zoom.stretch(40, -400, 0, 400)), r(Zoom.stretch(-440, -400, 0, 400)), Zoom.stretch(1e9, -400, 0, 400) < 400], [-50, 20.85, -420.85, true]);
eq("bounds: from twice the fit, any point (its edges too) comes to the frame's middle; just past the fit a little; at the fit or under it is centred", [Zoom.bounds(2, 400), Zoom.bounds(1.25, 400), Zoom.bounds(1, 400), Zoom.bounds(0.5, 400)], [{ "lo": -600, "hi": 200 }, { "lo": -150, "hi": 50 }, { "lo": 0, "hi": 0 }, { "lo": 100, "hi": 100 }]);
eq("bounds grow with the zoom from the fit's, never in a jump", (() => {
    const b = Zoom.bounds(1.0001, 400), zooms = [1.01, 1.1, 1.3, 1.6, 1.9, 2, 3].map(z => Zoom.bounds(z, 400)), slack = z => { const c = Zoom.bounds(z, 400); return [c.hi, c.lo + 400 * z - 400]; };
    return [r(b.lo), r(b.hi), zooms.every((c, i) => i === 0 || c.hi >= zooms[i - 1].hi && c.lo <= zooms[i - 1].lo), slack(1.5), slack(4)];
})(), [-0.06, 0.02, true, [100, -100], [200, -200]]);
eq("a side that is not free (a PDF page's height) stays covered at any zoom: its edges stop at the frame's", [Zoom.bounds(1.5, { "size": 400, "free": false }), Zoom.bounds(3, { "size": 400, "free": false }), Zoom.hold(9999, 3, { "size": 400, "free": false })], [{ "lo": -200, "hi": 0 }, { "lo": -800, "hi": 0 }, 0]);
// A tall page in a 300 px stage under bars of 56 px, scrolled to its top: the page starts 56 px
// down its window (sy -56), what is seen runs from 56 to 244
eq("a tall page: its edges stop at the bars, not at the stage's edges; free, they come to the middle between them", (() => {
    const tall = { "size": 300, "view": 300, "at": 0, "a": 56, "b": 244, "start": 56, "end": 300 };
    const held = Zoom.bounds(1.5, Object.assign({ "free": false }, tall)), free = Zoom.bounds(2, tall);
    return [held, held.hi + 56 * 1.5, held.lo + 300 * 1.5, free, Zoom.bounds(1, tall)];
})(), [{ "lo": -206, "hi": -28 }, 56, 244, { "lo": -450, "hi": 38 }, { "lo": 0, "hi": 0 }]);
eq("free pan: the left edge, the right edge and a corner of a zoomed picture reach the middle of a 400 px frame", (() => {
    const b = Zoom.bounds(3, 400), mid = 200;
    return [b.hi, b.lo + 400 * 3, Zoom.under(mid, mid, Zoom.hold(9999, 3, 400), Zoom.hold(9999, 3, 400), 3, 400, 400)];
})(), [200, 200, { "x": 0, "y": 0 }]);
eq("a pinch past the top or under the fit gives, and comes back between them", [r(Zoom.band(2, 4)), Zoom.band(8, 4) > 4 && Zoom.band(8, 4) < 4 * Math.exp(0.4), Zoom.band(0.5, 4) < 1 && Zoom.band(0.5, 4) > Math.exp(-0.4)], [2, true, true]);
eq("the screen's dead zone: a wobble of 5 % zooms nothing, past 10 % the zoom goes on from there", [Zoom.pinchScale(1.05, Zoom.dead), Zoom.pinchScale(0.95, Zoom.dead), r(Zoom.pinchScale(1.21, Zoom.dead)), r(Zoom.pinchScale(1 / 1.21, Zoom.dead)), Zoom.pinchScale(2.6137, 0)], [1, 1, 1.1, 0.91, 2.6137]);
eq("a pad's pinch (centroid still, 268.7 252.6, scale 1 to 2.61): the point under the pointer stays", (() => {
    const from = { "zoom": 1, "ox": 0, "oy": 0, "cx": 268.7, "cy": 252.6 };
    const p = Zoom.pinched(from, 2, 268.7, 252.6, 4, 600, 500, 0);
    return [p.zoom, r(p.x), r(p.y), Zoom.under(268.7, 252.6, p.x, p.y, p.zoom, 600, 500).x === Zoom.under(268.7, 252.6, 0, 0, 1, 600, 500).x];
})(), [2, -268.7, -252.6, true]);
eq("a screen's pinch that moves: what was under the fingers follows them", (() => {
    const from = { "zoom": 2, "ox": -200, "oy": -100, "cx": 300, "cy": 200 };
    const p = Zoom.pinched(from, 1.02, 280, 170, 4, 600, 500, Zoom.dead);
    return [p.zoom, p.x, p.y];
})(), [2, -220, -130]);
eq("two fingers that only move a fitted picture move nothing; where they ask stays known (a page slides)", Zoom.pinched({ "zoom": 1, "ox": 0, "oy": 0, "cx": 300, "cy": 200 }, 1.05, 150, 400, 4, 600, 500, Zoom.dead), { "zoom": 1, "x": 0, "y": 0, "rx": -150, "ry": 200 });
eq("a pan past the edge gives, it does not go as far as the fingers", (() => {
    const p = Zoom.pinched({ "zoom": 2, "ox": 300, "oy": 0, "cx": 300, "cy": 200 }, 1, 400, 200, 4, 600, 500, Zoom.dead);
    return [p.x > 300 && p.x < 400, p.y];
})(), [true, 0]);
eq("settle: back between the fit and the top, inside the bounds", [Zoom.settle(0.7, 50, 40, 300, 200, 4, 600, 500), Zoom.settle(5, -100, -100, 0, 0, 4, 600, 500), Zoom.settle(2, 400, -900, 0, 0, 4, 600, 500), Zoom.settle(2, 30, -600, 0, 0, 4, 600, 500)],
   [{ "zoom": 1, "x": 0, "y": 0 }, { "zoom": 4, "x": -80, "y": -80 }, { "zoom": 2, "x": 300, "y": -750 }, { "zoom": 2, "x": 30, "y": -600 }]);
eq("pace: the last 100 ms of a pad's swipe (an event each 7 ms, 5 px each)", (() => {
    const trail = Array.from({ "length": 30 }, (_, i) => ({ "t": i * 7, "dx": 0, "dy": -5 }));
    return [Math.round(Zoom.pace(trail, 203 + 20).y), Zoom.pace(trail, 203 + 61), Zoom.pace([], 0), Zoom.pace(trail.slice(0, 1), 0)];
})(), [-714, { "x": 0, "y": 0 }, { "x": 0, "y": 0 }, { "x": 0, "y": 0 }]);
eq("a glide fades, much faster past an edge", [r(Zoom.coast(700, 0.325, false)), r(Zoom.coast(700, 0.04, true)), Zoom.coast(-700, 0, false)], [257.52, 257.52, -700]);
eq("the pad moves as far as the fingers (12 units a pixel), natural scrolling or not; a mouse's notch moves 60 px", [Zoom.wheelPan(-48, true, true), Zoom.wheelPan(48, true, false), Zoom.wheelPan(-120, false, false)], [-4, -4, -60]);
eq("Ctrl and the pad zoom without snapping to the fit", [r(Zoom.scaled(1, 1.02, 4)), Zoom.scaled(3.9, 1.1, 4), Zoom.scaled(1.01, 0.9, 4)], [1.02, 4, 1]);
eq("a double click: fitted to its own pixels, or to twice when those are about the fit; zoomed back to the fit", [Zoom.toggle(1, 3.2, 3.2), Zoom.toggle(1, 0.8, 2), Zoom.toggle(1, 1.05, 2), Zoom.toggle(2.5, 3.2, 3.2)], [3.2, 2, 2, 1]);

eq("in a wider stage: zoomed, an edge still comes to the frame's middle, which is the stage's; fitted, it stays centred", [Zoom.bounds(5, { "size": 100, "view": 400, "at": 150 }), Zoom.bounds(2, { "size": 100, "view": 400, "at": 150 }), Zoom.bounds(1, { "size": 100, "view": 400, "at": 150 }), Zoom.hold(-1000, 5, { "size": 100, "view": 400, "at": 150 })], [{ "lo": -450, "hi": 50 }, { "lo": -150, "hi": 50 }, { "lo": 0, "hi": 0 }, -450]);
eq("past: 0 inside its bounds, signed beyond", [Zoom.past(-50, { "lo": -400, "hi": 0 }), Zoom.past(30, { "lo": -400, "hi": 0 }), Zoom.past(-430, { "lo": -400, "hi": 0 })], [0, 30, -30]);
// The recorded pad swipes, summed up to their end (units), at 1/12 px: 38, 70, 92 come with a
// pinch; 340, -446, -879 and -835 are swipes. The screen's two-finger swipes go 60 to 120 px
eq("pages: the recorded pad swipes turn one, the pinches' drift none, a long swipe still one", [38, 70, 92, 340, -446, -879, -835].map(u => Zoom.pages(Zoom.wheelPan(u, true, true), 300)).concat([Zoom.pages(-60, 0), Zoom.pages(-400, 0), Zoom.pages(200, 0)]), [0, 0, 0, -1, 1, 1, 1, 1, 1, -1]);
eq("pages: a quick short flick turns one, a slow or backward one none", [Zoom.pages(-15, -900), Zoom.pages(-15, -200), Zoom.pages(-15, 900), Zoom.pages(-3, -2000)], [1, 0, 0, 0]);
eq("pages: a zoomed page read to its edge turns only past the largest swipe, never on a flick", [Zoom.pages(-73, 0, true), Zoom.pages(-15, -900, true), Zoom.pages(-80, 0, true), Zoom.pages(120, 0, true)], [0, 0, 1, -1]);
eq("a fitted page's slide follows the fingers for a quarter of its height, then gives", [Zoom.swiped(-30, 400), Zoom.swiped(100, 400), Zoom.swiped(200, 400) > 100 && Zoom.swiped(200, 400) < 200], [-30, 100, true]);
eq("a double tap: within the interval and a finger's width (the recorded taps, 153 ms apart)", [Zoom.twice({ "t": 41390, "x": 100, "y": 100 }, { "t": 41543, "x": 120, "y": 125 }, 400), Zoom.twice({ "t": 0, "x": 100, "y": 100 }, { "t": 500, "x": 100, "y": 100 }, 400), Zoom.twice({ "t": 0, "x": 100, "y": 100 }, { "t": 100, "x": 200, "y": 100 }, 400), Zoom.twice(null, { "t": 0, "x": 0, "y": 0 }, 400)], [true, false, false, false]);

done();
