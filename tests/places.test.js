// core/Places.js: the row of places (which tiles, what each says), how wide each tile is and
// which keep their name, the breadcrumb and its fold, the order of a folder's rows, and what a
// row's state allows.
// Run from the plugin root: gjs tests/places.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Places = load("Places.js");
const ids = list => list.map(t => t.id);
const base = { recent: { name: "a.pdf" }, downloads: { today: 3, running: 0 }, shots: { src: "s", min: 5 }, proton: { state: "ok", used: 12.4e9, total: 200e9 }, usb: null, phone: null };
const of = more => Places.tiles(Object.assign({}, base, more));
const tile = (more, id) => of(more).find(t => t.id === id);

eq("a drive's room as its site says it", [Places.quota(12.4e9, 200e9), Places.quota(1.26e9, 5e9), Places.quota(0, 15e9)], [["%1 / %2 GB", "12", "200"], ["%1 / %2 GB", "1.3", "5"], ["%1 / %2 GB", "0", "15"]]);

eq("four places at rest, in their order", ids(of({})), ["recents", "downloads", "screenshots", "proton"]);
eq("a drive and a phone join while they are there", ids(of({ usb: { name: "SanDisk", size: 30.8e9 }, phone: { name: "Pixel 8" } })), ["recents", "downloads", "screenshots", "proton", "usb", "phone"]);
eq("no remote named Proton: no tile", ids(of({ proton: { state: "none" } })), ["recents", "downloads", "screenshots"]);
eq("Recents names the newest file, as it is", tile({}, "recents").detail, ["%1", "a.pdf"]);
eq("Downloads counts today's files", [tile({}, "downloads").detail, tile({}, "downloads").busy], [["%1 today", 3], false]);
eq("a download on its way comes first, with its ring", [tile({ downloads: { today: 3, running: 1, progress: 0.64 } }, "downloads").detail, tile({ downloads: { today: 3, running: 1, progress: 0.64 } }, "downloads").busy, tile({ downloads: { today: 3, running: 1, progress: 0.64 } }, "downloads").fill], [["%1 in progress", 1], true, 0.64]);
eq("Proton shows its quota and its ring; its drops are the Cloud tile's", [tile({}, "proton").detail, Math.round(tile({}, "proton").fill * 1000), tile({}, "proton").does, tile({}, "proton").drop], [["%1 / %2 GB", "12", "200"], 62, "open", false]);
eq("a session that ended: the tile reconnects, takes no drop", [tile({ proton: { state: "expired" } }, "proton").detail, tile({ proton: { state: "expired" } }, "proton").does, tile({ proton: { state: "expired" } }, "proton").tone, tile({ proton: { state: "expired" } }, "proton").drop], [["Reconnect"], "reconnect", "error", false]);
eq("offline: it still opens, on the last list read", [tile({ proton: { state: "offline", used: 1, total: 2 } }, "proton").detail, tile({ proton: { state: "offline", used: 1, total: 2 } }, "proton").does, tile({ proton: { state: "offline" } }, "proton").fill], [["Offline"], "open", -1]);
eq("asked again: the tile says so until rclone answers, a known quota stays shown", [tile({ proton: { state: "expired", asking: true } }, "proton").detail, tile({ proton: { state: "expired", asking: true } }, "proton").busy, tile({ proton: { state: "ok", asking: true } }, "proton").detail, tile({ proton: { state: "ok", used: 1e9, total: 2e9, asking: true } }, "proton").busy], [["Connecting…"], true, ["Connecting…"], false]);
eq("a drive wears its own name and can be ejected", [tile({ usb: { name: "SanDisk", size: 30.8e9 } }, "usb").label, tile({ usb: { name: "SanDisk", size: 30.8e9 } }, "usb").named, tile({ usb: { name: "SanDisk", size: 30.8e9 } }, "usb").eject], ["SanDisk", true, true]);
eq("a phone takes drops and has nothing to open", [tile({ phone: { name: "Pixel 8" } }, "phone").does, tile({ phone: { name: "Pixel 8" } }, "phone").drop], ["send", true]);
const bare = kind => tile({ usb: { name: "Kingston", size: 15e9, bare: kind } }, "usb");
eq("a drive with nothing to mount says so; no drop, no Eject, a click opens its menu", [bare("blank"), bare("locked")].map(t => [t.detail, t.does, t.drop, t.eject, t.label]), [[["Not formatted"], "menu", false, false, "Kingston"], [["Encrypted"], "menu", false, false, "Kingston"]]);
eq("and keeps saying so with the tiles' details off", tile({ usb: { name: "K", size: 1, bare: "blank" }, details: false }, "usb").detail, ["Not formatted"]);
eq("the chips of a drag: Downloads, the drive and the phone only", of({ usb: { name: "U", size: 1 }, phone: { name: "P" } }).filter(t => t.drop).map(t => t.id), ["downloads", "usb", "phone"]);
eq("a chip that left the row leaves no gap: the pointer finds the chips where they are drawn", [Places.hit(5, [0, 100, 0, 0, 100], 4), Places.hit(102, [0, 100, 0, 0, 100], 4), Places.hit(106, [0, 100, 0, 0, 100], 4), Places.hit(210, [0, 100, 0, 0, 100], 4)], [1, -1, 4, -1]);
eq("only a file can be dropped on a place", [Places.carries("pdf"), Places.carries("folder"), Places.carries("text"), Places.carries("link"), Places.carries("")], [true, true, false, false, false]);
eq("the settings' order, a tile it does not name last", ids(of({ usb: { name: "U", size: 1 }, order: ["proton", "usb", "recents"] })), ["proton", "usb", "recents", "downloads", "screenshots"]);
eq("a hidden tile leaves the row", ids(of({ hidden: ["screenshots", "recents"] })), ["downloads", "proton"]);
eq("details off: the resting lines go, the states stay", [tile({ details: false }, "proton").detail, tile({ details: false }, "recents").detail, tile({ details: false, proton: { state: "offline" } }, "proton").detail, tile({ details: false, sending: { proton: 0.4 } }, "proton").detail], [null, null, ["Offline"], ["Sending · %1 %", 40]]);
eq("a drop on its way shows on its tile", [tile({ sending: { proton: 0.4 } }, "proton").detail, tile({ sending: { proton: 0.4 } }, "proton").busy, tile({ sending: { proton: 0.4 } }, "downloads").busy], [["Sending · %1 %", 40], true, false]);
eq("a copy that cannot say how far it is: a ring, no figure", [tile({ sending: { downloads: -1 } }, "downloads").detail, tile({ sending: { downloads: -1 } }, "downloads").fill, tile({ sending: { proton: 0.4 } }, "proton").fill], [["Sending…"], -1, 0.4]);
eq("a quota not told yet: no figure, no ring", [tile({ proton: { state: "ok", used: 0, total: 0 } }, "proton").detail, tile({ proton: { state: "ok", used: 0, total: 0 } }, "proton").fill], [null, -1]);

eq("a file's age: minutes, hours, days, then months and years", [Places.when(0), Places.when(5), Places.when(180), Places.when(4320), Places.when(1440 * 45), Places.when(1440 * 800)], [["just now"], ["%1 min ago", 5], ["%1 h ago", 3], ["%1 d ago", 3], ["%1 mo ago", 1], ["%1 y ago", 2]]);

// Tiles: four of 100, 120, 130 and 110 wide with their names, 56 reduced, 4 between
const needs = [100, 120, 130, 110];
const ranks = [3, 2, 1, 6];
const sum = l => Math.round(l.widths.reduce((a, b) => a + b, 0));
const wide = Places.layout(needs, 56, ranks, 600, 4, -1);
eq("room for every name: all shown, the row filled", [wide.shown, sum(wide)], [[true, true, true, true], 588]);
eq("what is left is shared between them", wide.widths.map(Math.round), [132, 152, 162, 142]);
eq("a detail that is cut is served first, the rest shared", Places.layout(needs, 56, ranks, 600, 4, -1, [40, 0, 0, 0]).widths.map(Math.round), [162, 142, 152, 132]);
eq("no more than the room there is", Math.round(Places.layout(needs, 56, ranks, 600, 4, -1, [400, 400, 0, 0]).widths.reduce((a, b) => a + b, 0)), 588);
const tight = Places.layout(needs, 56, ranks, 420, 4, -1);
eq("a narrow row reduces the lowest rank to its icon", [tight.shown, tight.widths[2], sum(tight)], [[true, true, false, true], 56, 408]);
const tighter = Places.layout(needs, 56, ranks, 300, 4, -1);
eq("narrower still: the best rank keeps its name, and one that still fits", [tighter.shown, sum(tighter)], [[false, false, false, true], 288]);
const opened = Places.layout(needs, 56, ranks, 420, 4, 2);
eq("the reduced tile under the pointer opens, the lowest rank left gives way", [opened.shown, sum(opened)], [[true, false, true, true], 408]);
eq("an opened tile is at least its need wide", opened.widths[2] >= 130, true);
eq("no other tile grows when one opens: its edges only move outwards", opened.widths.every((w, i) => i === 2 || w <= tight.widths[i] + 0.01), true);
eq("a tile already named changes nothing when the pointer is on it", Places.layout(needs, 56, ranks, 420, 4, 0), tight);
eq("no tile: nothing to lay out", Places.layout([], 56, [], 400, 4, -1), { widths: [], shown: [] });
const none = Places.layout([200, 200], 56, [1, 2], 150, 4, -1);
eq("no room for any name: even icons", [none.shown, none.widths], [[false, false], [73, 73]]);
eq("too narrow even for the opened one: it stays an icon", Places.layout([200, 200], 56, [1, 2], 150, 4, 0).shown, [false, false]);

eq("the tile under x, a gap, outside", [Places.hit(10, [50, 60], 4), Places.hit(52, [50, 60], 4), Places.hit(60, [50, 60], 4), Places.hit(200, [50, 60], 4), Places.hit(-1, [50, 60], 4)], [0, -1, 1, -1, -1]);
eq("where a tile starts", [Places.leftOf(0, [50, 60, 70], 4), Places.leftOf(2, [50, 60, 70], 4)], [0, 118]);

const labels = list => list.map(c => c.label);
eq("the place alone at its root", Places.crumbs("Proton", [], () => true), [{ label: "Proton", depth: 0 }]);
eq("every folder when they fit", Places.crumbs("Proton", ["Documents", "Factures"], () => true), [{ label: "Proton", depth: 0 }, { label: "Documents", depth: 1 }, { label: "Factures", depth: 2 }]);
eq("too long: the middle folds, the place and the current folder stay", labels(Places.crumbs("Proton", ["a", "b", "c", "d"], l => l.length <= 3)), ["Proton", "…", "d"]);
eq("it folds no more than it must", labels(Places.crumbs("Proton", ["a", "b", "c", "d"], l => l.length <= 4)), ["Proton", "…", "c", "d"]);
eq("the fold leads to the last folder it hides", Places.crumbs("Proton", ["a", "b", "c", "d"], l => l.length <= 4)[1].depth, 2);
eq("nothing fits: the place, the fold and the current folder all the same", labels(Places.crumbs("Proton", ["a", "b", "c"], () => false)), ["Proton", "…", "c"]);
eq("one folder never folds", labels(Places.crumbs("Proton", ["a"], () => false)), ["Proton", "a"]);

const files = [{ name: "b.txt", time: 1 }, { name: "Zoo", folder: true, time: 5 }, { name: "a10.txt", time: 3 }, { name: "a2.txt", time: 2 }, { name: ".hidden", time: 9 }, { name: "alpha", folder: true, time: 0 }];
const names = l => l.map(e => e.name);
eq("by name: folders first, numbers as a person counts, dot files left out", names(Places.sorted(files.slice(), "name", false)), ["alpha", "Zoo", "a2.txt", "a10.txt", "b.txt"]);
eq("the newest first, whatever it is", names(Places.sorted(files.slice(), "new", false)), ["Zoo", "a10.txt", "a2.txt", "b.txt", "alpha"]);
eq("Ctrl+H shows dot files", names(Places.sorted(files.slice(), "new", true))[0], ".hidden");

eq("a download still on its way", ["a.iso.part", "b.zip.crdownload", "c.PART", "part.txt", "a.partial"].map(Places.partial), [true, true, true, false, false]);


const can = row => Places.can(row);
eq("a local file: open, drag, keep", can({}), { open: true, drag: true, keep: true, fetch: false, dim: false });
eq("a folder opens and is dragged, is not kept", [can({ folder: true }).open, can({ folder: true }).drag, can({ folder: true }).keep], [true, true, false]);
eq("offline: a folder of the drive is not dragged (it would come down first)", can({ folder: true, offline: true }).drag, false);
eq("a cloud file downloads first", [can({ cloud: "online" }).fetch, can({ cloud: "online" }).drag, can({ cloud: "local" }).fetch], [true, true, false]);
eq("a download on its way stays put", can({ partial: true }), { open: false, drag: false, keep: false, fetch: false, dim: false });
eq("a file being moved stays put", can({ busy: true, cloud: "online" }).drag, false);
eq("gone or forbidden: greyed, nothing to do", [can({ missing: true }), can({ denied: true, folder: true })], [{ open: false, drag: false, keep: false, fetch: false, dim: true }, { open: false, drag: false, keep: false, fetch: false, dim: true }]);
eq("offline: a file on the drive only is greyed and stays there", can({ cloud: "online", offline: true }), { open: false, drag: false, keep: false, fetch: false, dim: true });
eq("offline: what was downloaded still opens", [can({ cloud: "local", offline: true }).open, can({ cloud: "local", offline: true }).dim, can({ cloud: "changed", offline: true }).dim], [true, false, false]);
eq("offline: a folder is greyed but still opens on what is known", [can({ folder: true, offline: true }).open, can({ folder: true, offline: true }).dim], [true, true]);

eq("what a row has to say", [Places.note({ missing: true }), Places.note({ denied: true }), Places.note({ cloud: "changed" }), Places.note({ cloud: "online" })], [["Not found", "error"], ["No permission", ""], ["Changed here", "warn"], null]);

done();
