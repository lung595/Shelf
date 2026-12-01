// core/Help.js: the foot's key hints follow the face's state, and the F1 sheet lists every key of
// docs/GUIDE.md's keys table. Run from the plugin root: gjs tests/help.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const Help = load("Help.js");
const tr = s => s;
const keys = list => list.map(h => h[0]);
const base = { shelf: true, empty: false, previewing: false, renaming: false, gone: false, undo: false, queue: null, nameable: false, private: false };
const at = more => Help.hints(Object.assign({}, base, more), tr);

eq("the shelf at rest: open, expand, Tab names the clipboard, F1", at({}), [["↵", "open"], ["Space", "expand"], ["Tab", "Clipboard"], ["F1", "help"]]);
eq("the clipboard at rest: Tab names the shelf", at({ shelf: false }), [["↵", "paste"], ["Space", "expand"], ["Tab", "Shelf"], ["F1", "help"]]);
eq("renaming: Enter renames, Esc cancels, nothing else", at({ renaming: true }), [["↵", "rename"], ["Esc", "cancel"]]);
eq("a pinned clipboard row: F2 names it, in Space's place", at({ shelf: false, nameable: true }), [["↵", "paste"], ["F2", "name"], ["Tab", "Shelf"], ["F1", "help"]]);
eq("no row: only Tab and F1", keys(at({ empty: true })), ["Tab", "F1"]);
eq("a missing file: Delete removes it", keys(at({ gone: true })), ["Del", "Tab", "F1"]);
eq("the paste queue: Enter says which entry it pastes", at({ shelf: false, queue: ["%1 of %2", 2, 3] })[0], ["↵", "paste 2 of 3"]);
eq("previewing: back, next, open", keys(at({ previewing: true })), ["Space", "↑↓", "↵", "F1"]);
eq("a removal held: the undo hint alone, no keycap before its word", at({ undo: true, renaming: true }), [["", "Removed ·"], ["Ctrl+Z", "undo"]]);
eq("private mode: the foot says nothing copied is kept, whatever the row", [at({ shelf: false, private: true }), keys(at({ shelf: false, private: true, previewing: true, empty: true }))], [[["", "Private · nothing copied is kept"], ["Tab", "Shelf"], ["F1", "help"]], ["", "Tab", "F1"]]);
eq("private mode: a removal or a rename still comes first", [keys(at({ private: true, undo: true })), keys(at({ private: true, renaming: true }))], [["", "Ctrl+Z"], ["↵", "Esc"]]);
// The places (ui/Places.qml): the row of tiles under the keys, then a place being browsed
eq("the keys on the row of places", at({ tiles: true }), [["←→", "place"], ["↵", "open"], ["↓", "shelf"], ["F1", "help"]]);
const browse = more => at({ browse: Object.assign({ folder: false, offline: false, stuck: false, asking: false, typing: false }, more) });
eq("a file of a place: open, expand, keep, back", browse({}), [["↵", "open"], ["Space", "expand"], ["Ctrl+S", "keep"], ["⌫", "back"]]);
eq("a folder: open, back, Tab, F1", keys(browse({ folder: true })), ["↵", "⌫", "Tab", "F1"]);
eq("a row that cannot be opened offers no Enter", keys(browse({ stuck: true })), ["⌫", "Tab", "F1"]);
eq("a filter typed: Backspace is the field's, Esc clears", browse({ typing: true })[3], ["Esc", "clear"]);
eq("offline says so first", browse({ offline: true }), [["", "Offline · downloaded files only"], ["⌫", "back"], ["F5", "retry"]]);
eq("an empty folder: back, read again", keys(at({ empty: true, browse: { folder: false } })), ["⌫", "F5", "F1"]);
eq("Send back waits for its yes: the question, Enter, Esc", browse({ asking: true }), [["", "Replace the online version?"], ["↵", "replace"], ["Esc", "cancel"]]);
eq("the wide preview keeps its own hints in a place", keys(at({ previewing: true, browse: { folder: false } })), ["Space", "↑↓", "↵", "F1"]);
eq("never more than four hints", [{}, { shelf: false }, { gone: true }, { previewing: true }, { shelf: false, queue: ["", 1, 2], nameable: true }, { shelf: false, private: true }].every(s => at(s).length <= 4), true);

// Every key combination of docs/GUIDE.md's keys table is on the F1 sheet ("+click" is the mouse)
const guide = new TextDecoder().decode(GLib.file_get_contents(root + "/docs/GUIDE.md")[1]);
const table = guide.slice(guide.indexOf("## Keys and command line"));
const rows = table.slice(0, table.indexOf("```")).split("\n").filter(l => l.startsWith("| <kbd>"));
const wanted = new Set();
for (const line of rows)
    for (const m of line.split("|")[1].matchAll(/<kbd>[^<]+<\/kbd>(?:\+<kbd>[^<]+<\/kbd>)*(?!\+click)/g))
        wanted.add(m[0].replace(/<\/?kbd>/g, ""));
const named = { "↵": "Enter", "Del": "Delete" };
const listed = new Set(Help.sheet(tr).flatMap(e => e[0]).map(k => k.split("+").map(p => named[p] ?? p).join("+")));
eq("the guide's table has keys to check", wanted.size > 15, true);
eq("the F1 sheet lists every key of the guide", [...wanted].filter(k => !listed.has(k)), []);
eq("and only keys of the guide", [...listed].filter(k => !wanted.has(k)), []);
eq("every entry says what its key does", Help.sheet(tr).every(e => e[0].length > 0 && e[1] !== ""), true);

done();
