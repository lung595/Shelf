// core/Zoom.js: how far a picture zooms, where it sits so the point under the pointer stays,
// and the loupe's slowed pointer. Run from the plugin root: gjs tests/zoom.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Zoom = load("Zoom.js");
const r = v => Math.round(v * 100) / 100;

eq("a large picture zooms to its own pixels, a small one to twice the fit", [Zoom.most(1248, 390), Zoom.most(300, 390), Zoom.most(300, 0)], [3.2, 2, 2]);
eq("one notch in, one notch out", [r(Zoom.step(1, 1, 4)), r(Zoom.step(2, -1, 4))], [1.25, 1.6]);
eq("never under the fit, never over the top; the last step lands on them", [Zoom.step(1, -3, 4), Zoom.step(3.9, 1, 4), Zoom.step(1.25, -0.9, 4), Zoom.step(3.5, 0.4, 4)], [1, 4, 1, 4]);
eq("the point under the pointer stays under it", (() => {
    const o = Zoom.about(1, 2, 300, 100, 0, 0, 400, 200);
    return [o, Zoom.under(300, 100, o.x, o.y, 2, 400, 200), Zoom.under(300, 100, 0, 0, 1, 400, 200)];
})(), [{ "x": -300, "y": -100 }, { "x": 0.75, "y": 0.5 }, { "x": 0.75, "y": 0.5 }]);
eq("no band beside the picture: a corner stays a corner, zooming out comes back to the fit", [Zoom.about(1, 2, 0, 0, 0, 0, 400, 200), Zoom.about(1, 2, 400, 200, 0, 0, 400, 200), Zoom.about(2, 1, 10, 10, -300, -100, 400, 200)],
   [{ "x": 0, "y": 0 }, { "x": -400, "y": -200 }, { "x": 0, "y": 0 }]);
eq("a move is held inside the frame", [Zoom.hold(40, 2, 400), Zoom.hold(-500, 2, 400), Zoom.hold(-120, 2, 400)], [0, -400, -120]);
eq("the loupe's pointer goes half as far", [Zoom.slow(100, 100), Zoom.slow(100, 140), Zoom.slow(100, 60)], [100, 120, 80]);
eq("the percent of its own pixels", [Zoom.percent(1, 1248, 390), Zoom.percent(3.2, 1248, 390), Zoom.percent(1, 0, 390)], [31, 100, 0]);

done();
