// core/LyricsModel.js is a copy (pureLyricsPlus, itself from DMS): a small sample of what the
// music card calls, on lines core/Lyrics.js read, proves the copy loads and fits them.
// Run from the plugin root: gjs tests/lyricsmodel.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Model = load("LyricsModel.js");
const Lyrics = load("Lyrics.js");

const lines = Lyrics.read("[00:08.00]One two\n[00:10.00]<00:10.00>Three <00:11.00>four\n[00:12.00]\n[00:20.00]Five", 30).lines;
const items = Model.buildItems(Model.estimateWords(lines), 5);
eq("a silence longer than the gap, also before the first line, is a break", items.map(i => i.kind + "@" + i.t), ["break@0", "line@8", "line@10", "break@12", "line@20"]);
const guessed = items[1].group.parts[0];
eq("a line timed as a whole gets a cue per word, within its time", [guessed.estimated, guessed.w.map(c => c.x), guessed.w[0].t, guessed.w[1].e <= 10], [true, ["One ", "two"], 8, true]);
eq("a line with its own word stamps keeps them", items[2].group.parts[0].w.map(c => [c.x, c.t, c.e]), [["Three ", 10, 11], ["four", 11, 12]]);
eq("the item sung at a time: the break while it lasts, then the line", [0, 9, 10.5, 15, 25].map(t => Model.centreItem(items, t, -1)), [0, 1, 2, 3, 4]);
// Ten pixels a letter: the fill's edge sweeps each word over its own time
const measure = { "advanceWidth": text => text.length * 10, "lineHeight": 20, "font": null };
const layout = Model.partLayouts(items[2].group.parts, 500, measure, measure, 0)[0];
eq("one row, a stretch per word", [layout.rows.length, layout.rows[0].segments.map(s => [s.x0, s.x1])], [1, [[0, 60], [60, 100]]]);
eq("the fill's edge: before the line, half the first word, the whole line", [9, 10.5, 12].map(t => Model.fillEdge(layout.rows[0].segments, t, true, 0)), [0, 30, 100]);
eq("words too wide for the row wrap", Model.partLayouts(items[2].group.parts, 70, measure, measure, 0)[0].rows.map(r => r.text), ["Three", "four"]);
// "The harbour sleeps beneath the paling sky" is 410 px; 400 leaves "sky" alone on a second row
const long = [{ "x": "The harbour sleeps beneath the paling sky" }];
const rowsAt = w => Model.partLayouts(long, w, measure, measure, 0)[0].rows.map(r => r.text);
eq("a wrapped line is balanced: as many rows, about as long as each other, no word alone",
   [rowsAt(400), rowsAt(Model.balancedWidth(long, 400, measure)), Model.balancedWidth(long, 400, measure) <= 400],
   [["The harbour sleeps beneath the paling", "sky"], ["The harbour sleeps", "beneath the paling sky"], true]);
eq("a line that fits keeps the whole width; never narrower than the longest word", [Model.balancedWidth(long, 500, measure), Model.balancedWidth([{ "x": "a incomprehensibilities" }], 200, measure) >= 190], [500, true]);
eq("plain lines are items too", Model.plainItems(["a", "b"]).map(i => i.kind + i.line + i.text), ["plain0a", "plain1b"]);

done();
