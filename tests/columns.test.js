// Columns.js: the column view of a folder's wide preview (ui/Columns.qml): which entries a
// column shows, what each key does at rest, entered and with a file's preview open, the way
// back onto the folder left, the breadcrumb's jump, the row a preview gets and the widths.
// Every name here is made up.
// Run from the plugin root: gjs tests/columns.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const C = load("Columns.js");

const root = { name: "Musique", path: "/home/u/Musique" };
const list = [{ name: "Lives", folder: true, size: 0 }, { name: "Nuit Blanche", folder: true, size: 0 },
              { name: "notes.md", folder: false, size: 120 }, { name: "pochette.jpg", folder: false, size: 9000 }];
const rest = C.start(root);
const key = (s, k, rows) => C.press(s, rows ?? list, k, 3);
// The state after a run of keys, each on the same rows
const walk = (s, keys, rows) => keys.reduce((st, k) => key(st, k, rows).state, s);
const brief = s => [s.trail.map(t => t.name).join("/"), s.cursor, s.open];

// --- rows -------------------------------------------------------------------------
const mixed = { total: 3, entries: [{ name: "a" }, { name: ".env" }, { name: "b" }] };
eq("hidden names are not listed", C.rows(mixed, false).map(e => e.name), ["a", "b"]);
eq("a place showing hidden files lists them", C.rows(mixed, true).map(e => e.name), ["a", ".env", "b"]);
eq("no listing yet, or one that could not be read: no rows", [C.rows(null, false), C.rows({ error: "x" }, false)], [[], []]);

// --- child ------------------------------------------------------------------------
eq("a folder and a name", [C.child("/a/b", "c"), C.child("/a/b/", "c"), C.child("/", "c")], ["/a/b/c", "/a/b/c", "/c"]);

// --- at rest ----------------------------------------------------------------------
eq("at rest: no entry is chosen", brief(rest), ["Musique", -1, false]);
eq("at rest every key but → is the face's", ["up", "down", "home", "end", "pgup", "pgdn", "left", "space", "enter"].map(k => key(rest, k).does), Array(9).fill("pass"));
eq("→ enters: the first entry is chosen", [key(rest, "right").does, brief(key(rest, "right").state)], ["", ["Musique", 0, false]]);
eq("→ on a folder with nothing to choose stays the face's", key(rest, "right", []).does, "pass");

// --- entered ----------------------------------------------------------------------
const inside = key(rest, "right").state;
eq("↓ ↓ choose, and every key is taken", [brief(walk(inside, ["down", "down"])), key(inside, "down").does], [["Musique", 2, false], ""]);
eq("no wrap at either end", [walk(inside, ["up"]).cursor, walk(inside, ["end", "down"]).cursor], [0, 3]);
eq("Home, End and a page", [walk(inside, ["end", "home"]).cursor, walk(inside, ["end"]).cursor, walk(inside, ["pgdn"]).cursor, walk(inside, ["end", "pgup"]).cursor], [0, 3, 3, 0]);
const deep = walk(inside, ["down", "right"]);
eq("→ on a folder goes into it, its first entry chosen", [brief(deep), deep.trail[1].path], [["Musique/Nuit Blanche", 0, false], "/home/u/Musique/Nuit Blanche"]);
eq("Space does the same", brief(walk(inside, ["down", "space"])), brief(deep));
eq("a drive folder keeps its path as the drive names it", walk(C.start({ name: "Docs", path: "", where: ["Docs"] }), ["right", "right"]).trail[1].where, ["Docs", "Lives"]);
eq("→ or Space on a file opens its preview beside the list", [brief(walk(inside, ["end", "right"])), brief(walk(inside, ["end", "space"]))], [["Musique", 3, true], ["Musique", 3, true]]);
eq("a folder that may not be read is not entered", brief(walk(inside, ["right"], [{ name: "privé", folder: true, denied: true }])), ["Musique", 0, false]);
eq("↵ opens the chosen entry in its app, nothing in an empty folder", [key(inside, "enter").does, key(inside, "enter", []).does], ["launch", ""]);
eq("← from the first folder is the face's (it closes the wide preview), the choice kept", [key(walk(inside, ["down"]), "left").does, brief(key(walk(inside, ["down"]), "left").state)], ["pass", ["Musique", 1, false]]);
const back = key(deep, "left").state;
eq("← from a folder: up one column, the folder left remembered", [brief(back), back.from], [["Musique", 0, false], "Nuit Blanche"]);
eq("in an empty folder → does nothing and ← still goes back", [brief(walk(deep, ["right"], [])), brief(walk(deep, ["left"], []))], [["Musique/Nuit Blanche", 0, false], ["Musique", 0, false]]);

// --- a file's preview open --------------------------------------------------------
const open = walk(inside, ["end", "right"]);
eq("↑ chooses another entry, the preview stays open", brief(walk(open, ["up"])), ["Musique", 2, true]);
eq("→ is taken and changes nothing: it never reaches the preview's own keys", [key(open, "right").does, brief(key(open, "right").state)], ["", ["Musique", 3, true]]);
eq("← or Space closes the preview, the entry stays chosen", [brief(walk(open, ["left"])), brief(walk(open, ["space"]))], [["Musique", 3, false], ["Musique", 3, false]]);
eq("↵ opens the file in its app", key(open, "enter").does, "launch");
const onFolder = walk(open, ["home"]);
eq("the arrows went on to a folder: → goes into it, ← closes the preview", [brief(walk(onFolder, ["right"])), brief(walk(onFolder, ["left"]))], [["Musique/Lives", 0, false], ["Musique", 0, false]]);

// --- landed -----------------------------------------------------------------------
eq("back in the parent: the folder left is chosen again", [C.landed(back, list).cursor, C.landed(back, list).from], [1, ""]);
eq("a folder that went meanwhile: the first entry", C.landed(back, list.slice(2)).cursor, 0);
eq("a list that shrank keeps the choice within it", C.landed(walk(inside, ["end"]), list.slice(0, 2)).cursor, 1);
eq("at rest, or with the choice still there: the same state", [C.landed(rest, list) === rest, C.landed(inside, list) === inside], [true, true]);

// --- jump -------------------------------------------------------------------------
const deeper = walk(deep, ["right"]);
eq("a click on a crumb: back to that folder, onto the one it led to", [brief(C.jump(deeper, 0)), C.jump(deeper, 0).from, brief(C.jump(deeper, 1))], [["Musique", 0, false], "Nuit Blanche", ["Musique/Nuit Blanche", 0, false]]);
eq("the last crumb is where we are", C.jump(deeper, 2) === deeper, true);

// --- row --------------------------------------------------------------------------
const pic = C.row(list[3], "/home/u/Musique", "s7");
eq("a picture: its kind, its path, itself as its picture, the previewed row's id", [pic.id, pic.kind, pic.path, pic.src, pic.size, pic.folder], ["s7", "image", "/home/u/Musique/pochette.jpg", "file:///home/u/Musique/pochette.jpg", 9000, false]);
eq("any other file has no picture", [C.row(list[2], "/d", "s7").kind, C.row(list[2], "/d", "s7").src], ["doc", ""]);
eq("a folder", [C.row(list[0], "/d", "s7").kind, C.row(list[0], "/d", "s7").folder], ["folder", true]);
eq("a name with a space, a # and an accent keeps its file", C.row({ name: "été #1.flac" }, "/d", "s7").url, "file:///d/%C3%A9t%C3%A9%20%231.flac");
eq("a drive file: its downloaded copy, or no file at all", [C.row(list[3], "", "s7", "/cache/pochette.jpg").path, C.row(list[3], "", "s7", "").url, C.row(list[3], "", "s7", "").src], ["/cache/pochette.jpg", "", ""]);

// --- widths -----------------------------------------------------------------------
eq("no preview open: the list has the whole card", C.widths(600, false, 12), [600, 0]);
eq("open: a good third for the list, the rest for the preview", C.widths(700, true, 12), [266, 422]);
eq("never under 220 nor over 320", [C.widths(520, true, 12), C.widths(1200, true, 12)], [[220, 288], [320, 868]]);
eq("a small card: 45 % of it, so the preview keeps the larger half", C.widths(428, true, 8), [193, 227]);

// --- count ------------------------------------------------------------------------
const counted = { total: 6, hidden: 1, entries: [{ name: "a" }, { name: "b" }, { name: ".directory" }] };
eq("the count leaves the hidden entries out, as the rows do", [C.count(counted, false), C.count(counted, true)], [5, 6]);
eq("a listing that does not say how many are hidden: counted from its entries", C.count({ total: 3, entries: counted.entries }, false), 2);
eq("a folder being read or not readable counts nothing", [C.count(null, false), C.count({ error: "no" }, false)], [0, 0]);

// --- delete -----------------------------------------------------------------------
eq("Delete is the face's on the folder previewed, nobody's below it or beside an open file",
   [C.press(rest, list, "delete", 5).does, C.press(inside, list, "delete", 5).does, C.press(deep, list, "delete", 5).does, C.press(Object.assign({}, inside, { open: true }), list, "delete", 5).does], ["pass", "pass", "", ""]);

done();
