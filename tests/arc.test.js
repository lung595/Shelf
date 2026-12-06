// core/Arc.js: the way of a kept file's icon from its row to the Shelf pill, how long it takes
// and how the icon looks on it. Run from the plugin root: gjs tests/arc.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Arc = load("Arc.js");
const r = v => Math.round(v * 100) / 100;
const row = { "x": 40, "y": 300 }, pill = { "x": 500, "y": 32 };

// --- at -----------------------------------------------------------------------------
eq("it starts on the row and ends on the pill", [Arc.at(row, pill, 0), Arc.at(row, pill, 1)], [row, pill]);
eq("halfway it has risen more than it has crossed: an arc, not a line", (() => {
    const p = Arc.at(row, pill, 0.5);
    return [(row.y - p.y) / (row.y - pill.y) > 0.7, (p.x - row.x) / (pill.x - row.x) < 0.45];
})(), [true, true]);
eq("it never rises above the pill on the way", Array.from({ "length": 11 }, (_, i) => Arc.at(row, pill, i / 10).y >= pill.y).every(ok => ok), true);
eq("it comes in level: the last tenth hardly rises", r(Arc.at(row, pill, 0.9).y - pill.y) < 4, true);
eq("a pill to the left of the row is reached the same way", Arc.at(pill, { "x": 100, "y": 10 }, 1), { "x": 100, "y": 10 });

// --- pace ---------------------------------------------------------------------------
eq("a short hop is quicker, a long way never drags", [Arc.pace(row, { "x": 60, "y": 250 }), r(Arc.pace(row, { "x": 340, "y": 100 })), Arc.pace(row, { "x": 2000, "y": 0 })], [0.7, 0.86, 1.15]);

// --- look ---------------------------------------------------------------------------
eq("whole on its row, a little larger once lifted, small and gone on the pill", [Arc.look(0, 0.5), r(Arc.look(0.18, 0.5).scale), Arc.look(1, 0.5)], [{ "scale": 1, "opacity": 1 }, 1.12, { "scale": 0.5, "opacity": 0 }]);
eq("it stays whole and large for half the way, and is seen nearly to the end", [Arc.look(0.5, 0.5), r(Arc.look(0.85, 0.5).opacity)], [{ "scale": 1.12, "opacity": 1 }, 1]);

done();
