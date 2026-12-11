// core/Group.js: the connected button group of the Island's cards. Its members fill the room
// to the pixel, in equal parts when the labels allow; an icon-only member keeps its width; the
// pressed one widens at its neighbours' cost.
// Run from the plugin root: gjs tests/group.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const G = load("Group.js");

const sum = list => list.reduce((a, b) => a + b, 0);
const none = [false, false, false];

eq("three labels that fit: equal parts, the group as wide as the room", G.plan([80, 60, 100], none, 400, 2), { "widths": [132, 132, 132], "mode": "equal" });
eq("the rest of the division goes to the first: the right edge is exact", [G.plan([80, 60, 100], none, 401, 2).widths, sum(G.plan([80, 60, 100], none, 401, 2).widths) + 4], [[133, 132, 132], 401]);
eq("an icon-only member keeps its width, the labels share the rest", G.plan([80, 60, 52, 52], [false, false, true, true], 400, 2), { "widths": [145, 145, 52, 52], "mode": "equal" });
const weighted = G.plan([200, 60, 60], none, 400, 2);
eq("a label wider than its part: it keeps its width, the short ones share the rest as equals", [weighted.mode, weighted.widths, sum(weighted.widths) + 4], ["weighted", [200, 98, 98], 400]);
const french = G.plan([85, 61, 140], none, 362, 2);
eq("what is left goes to the narrowest first: the two short labels level, the long one as it is", [french.mode, french.widths, sum(french.widths) + 4], ["weighted", [109, 109, 140], 362]);
eq("not enough left to level them all: the narrowest reaches the next, no further", G.plan([100, 60, 200], none, 374, 2).widths, [100, 70, 200]);
eq("the rest of that division goes to the widest: the levelled ones stay equal", G.plan([200, 60, 60], none, 401, 2).widths, [201, 98, 98]);
eq("one pixel of label past its part changes one pixel, not the layout", [G.plan([80, 60, 132], none, 400, 2).widths, G.plan([80, 60, 133], none, 400, 2).widths], [[132, 132, 132], [131, 131, 134]]);
const cut = G.plan([200, 100, 100, 52], [false, false, false, true], 300, 2);
eq("less room than they need: the labels shrink in proportion, the icon does not", [cut.mode, cut.widths, sum(cut.widths) + 6, cut.widths.every(w => w >= 0)], ["cut", [122, 60, 60, 52], 300, true]);
eq("no room at all: nothing negative", G.plan([80, 80], [false, false], 0, 2).widths.every(w => w >= 0), true);
eq("one member alone takes the room; none gives none", [G.plan([80], [false], 300, 2).widths, G.plan([], [], 300, 2).widths], [[300], []]);
eq("only icons: the first takes what is left", G.plan([52, 52], [true, true], 200, 2).widths, [146, 52]);

eq("the pressed member widens, half from each neighbour, the sum kept", G.pressedWidths([100, 100, 100], 1, 12, 40), [94, 112, 94]);
eq("at an end the one neighbour gives it all", [G.pressedWidths([100, 100, 100], 0, 12, 40), G.pressedWidths([100, 100, 100], 2, 12, 40)], [[112, 88, 100], [100, 88, 112]]);
eq("a neighbour never goes under its floor", G.pressedWidths([100, 44, 100], 0, 12, 40), [104, 40, 100]);
eq("none pressed, no growth, or a member alone: as they were", [G.pressedWidths([100, 100], -1, 12, 40), G.pressedWidths([100, 100], 0, 0, 40), G.pressedWidths([300], 0, 12, 40)], [[100, 100], [100, 100], [300]]);
eq("where each starts", G.starts([112, 88, 100], 2), [0, 114, 204]);

eq("the card asks for equal parts as wide as the widest label", G.want([80, 60, 100, 52], [false, false, false, true], 2, 512), 358);
eq("equal parts would pass the most a card may be: the most, the card grows that far first", G.want([80, 60, 170, 52], [false, false, false, true], 2, 512), 512);
eq("past the most a card may be: what they need side by side", G.want([200, 60, 220, 52], [false, false, false, true], 2, 512), 538);
eq("no member asks for nothing", G.want([], [], 2, 512), 0);

done();
