// core/Hover.js: where the row's tab aims while the pointer moves, the spring of its edges and
// the cap on its stretch. Run from the plugin root: gjs tests/hover.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Hover = load("Hover.js");
const r = v => Math.round(v * 100) / 100;

// --- magnet: a row of 56 px whose top is at 112 -------------------------------------
eq("a pointer at rest leaves the tab on the row, wherever it is in it", [Hover.magnet(115, 112, 56, 0), Hover.magnet(165, 112, 56, 0)], [112, 112]);
eq("a fast pointer has the tab centred on it", [Hover.magnet(120, 112, 56, 0.6), Hover.magnet(160, 112, 56, 2)], [92, 132]);
eq("in between the row pulls it back, more than in proportion", r(Hover.magnet(160, 112, 56, 0.3)), 117);
eq("never more than half a row from the row", [Hover.magnet(400, 112, 56, 5), Hover.magnet(0, 112, 56, 5)], [140, 84]);
eq("the pointer in the middle of the row: the tab is the row at any speed", Hover.magnet(140, 112, 56, 5), 112);

// --- pace ---------------------------------------------------------------------------
eq("the speed is evened with the one before; no time, no news", [Hover.pace(0, 8, 8), Hover.pace(1, -8, 8), Hover.pace(0.4, 5, 0)], [0.5, 1, 0.4]);

// --- spring: DMS's fastSpatial preset, [800, 33.9] ----------------------------------
const fly = (x, v, to, frames) => {
    for (let i = 0; i < frames; i++)
        [x, v] = Hover.spring(x, v, to, 800, 33.9, 1 / 60);
    return [x, v];
};
eq("most of the way after five frames", fly(0, 0, 56, 5)[0] > 40, true);
eq("it overshoots a little, then lands exactly and stops", [Math.max(...Array.from({ "length": 30 }, (_, i) => fly(0, 0, 56, i)[0])) > 57, fly(0, 0, 56, 90)], [true, [56, 0]]);
eq("a new target mid-flight keeps the speed: no restart from zero", (() => {
    const [x, v] = fly(0, 0, 56, 3);
    return [v > 300, Hover.spring(x, v, 112, 800, 33.9, 1 / 60)[1] > v];
})(), [true, true]);
eq("a long frame on the stiffest spring stays finite and lands", (() => {
    let s = [0, 0];
    for (let i = 0; i < 40; i++)
        s = Hover.spring(s[0], s[1], 100, 95000, 616, 0.05);
    return s;
})(), [100, 0]);
eq("already there: nothing moves", Hover.spring(56, 0, 56, 800, 33.9, 1 / 60), [56, 0]);

// --- stretch: rows of 56 px, at most a row and a half -------------------------------
eq("at rest the tab is exactly the row", Hover.stretch(112, 168, 112, 56, 1.5), [112, 168]);
eq("going down the bottom leads and the tab is longer", Hover.stretch(120, 200, 168, 56, 1.5), [120, 200]);
eq("no longer than a row and a half: the trailing top is brought along", Hover.stretch(0, 220, 168, 56, 1.5), [136, 220]);
eq("going up it is the bottom that is brought along", Hover.stretch(10, 300, 0, 56, 1.5), [10, 94]);
eq("never shorter than a row, when an edge overshoots", Hover.stretch(118, 168, 112, 56, 1.5), [112, 168]);

eq("a livelier spring: stiffer, damped to the ratio asked", (() => { const s = Hover.lively({ "stiffness": 100, "damping": 20 }, 4, 0.5); return [s.stiffness, s.damping]; })(), [400, 20]);

done();
