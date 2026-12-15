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

eq("the shelf at rest: open, Tab names the clipboard, F1 (Ctrl+K has its own place)", at({}), [["↵", "open"], ["Tab", "Clipboard"], ["F1", "help"]]);
eq("the clipboard at rest: Tab names the shelf", at({ shelf: false }), [["↵", "paste"], ["Tab", "Shelf"], ["F1", "help"]]);
eq("renaming: Enter renames, Esc cancels, nothing else", at({ renaming: true }), [["↵", "rename"], ["Esc", "cancel"]]);
eq("a pinned clipboard row: F2 names it, in the palette's place", at({ shelf: false, nameable: true }), [["↵", "paste"], ["F2", "name"], ["Tab", "Shelf"], ["F1", "help"]]);
eq("no row: only Tab and F1", keys(at({ empty: true })), ["Tab", "F1"]);
eq("a missing file: Delete removes it", keys(at({ gone: true })), ["Del", "Tab", "F1"]);
eq("a QR code in the pane: Menu opens its actions, Esc gives the preview back", at({ shelf: false, qr: true }), [["Menu", "QR actions"], ["Esc", "back"], ["Tab", "Shelf"], ["F1", "help"]]);
eq("the paste queue: Enter says which entry it pastes", at({ shelf: false, queue: ["%1 of %2", 2, 3] })[0], ["↵", "paste 2 of 3"]);
eq("previewing: ← or Space back, next, open", keys(at({ previewing: true })), [["←", "Space"], "↑↓", "↵", "F1"]);
eq("a folder seen wide, at rest: → opens its columns, ← or Space still leaves the preview", at({ previewing: true, column: "rest" }), [[["←", "Space"], "back"], ["→", "open"], ["↑↓", "next"], ["↵", "open in app"]]);
eq("at rest on the clipboard tab ↵ still pastes", at({ previewing: true, column: "rest", shelf: false })[3], ["↵", "paste"]);
eq("in its columns, on a folder: → opens it, ← is the parent, Ctrl+S to the shelf", at({ previewing: true, column: "folder" }), [["→", "open"], ["←", "parent"], ["↑↓", "choose"], ["↵", "open in app"], ["Ctrl+S", "to the shelf"], ["F1", "help"]]);
eq("on a file: Space previews it beside the list, the other keys by the same words", at({ previewing: true, column: "file" }), [["Space", "preview"], ["←", "parent"], ["↑↓", "choose"], ["↵", "open in app"], ["Ctrl+S", "to the shelf"], ["F1", "help"]]);
eq("its preview open: ← or Space closes it, ↵ opens the file, on the clipboard tab's wording never", at({ previewing: true, column: "open", shelf: false }), [[["←", "Space"], "close file"], ["↑↓", "choose"], ["↵", "open in app"], ["Ctrl+S", "to the shelf"], ["F1", "help"]]);
eq("in an empty folder: only the way back", at({ previewing: true, column: "none" }), [["←", "parent"], ["F1", "help"]]);
eq("in the folder previewed itself there is no parent: ← leaves the preview, on a folder", at({ previewing: true, column: "folder", depth: 1 }).slice(0, 2), [["→", "open"], ["←", "back"]]);
eq("and on a file", at({ previewing: true, column: "file", depth: 1 }).slice(0, 2), [["Space", "preview"], ["←", "back"]]);
eq("a folder below it has its parent again", at({ previewing: true, column: "folder", depth: 2 })[1], ["←", "parent"]);
eq("the columns say nothing once the preview is closed", keys(at({ column: "folder" })), ["↵", "Tab", "F1"]);
eq("a removal held: the undo hint alone, no keycap before its word", at({ undo: true, renaming: true }), [["", "Removed ·"], ["Ctrl+Z", "undo"]]);
eq("a move to the Trash held: it says so", at({ undo: "trash" })[0], ["", "In the Trash ·"]);
eq("a Move to held: it says so", at({ undo: "moved" })[0], ["", "Moved ·"]);
eq("private mode: the foot says nothing copied is kept, whatever the row", [at({ shelf: false, private: true }), keys(at({ shelf: false, private: true, previewing: true, empty: true }))], [[["", "Private · nothing copied is kept"], ["Tab", "Shelf"], ["F1", "help"]], ["", "Tab", "F1"]]);
eq("private mode: a removal or a rename still comes first", [keys(at({ private: true, undo: true })), keys(at({ private: true, renaming: true }))], [["", "Ctrl+Z"], ["↵", "Esc"]]);
// The places (ui/Places.qml): the row of tiles under the keys, then a place being browsed
eq("the keys on the row of places", at({ tiles: true }), [["←→", "place"], ["↵", "open"], ["↓", "shelf"], ["F1", "help"]]);
const browse = more => at({ browse: Object.assign({ folder: false, offline: false, stuck: false, asking: false, typing: false }, more) });
eq("a file of a place: open, expand, to the shelf, back", browse({}), [["↵", "open"], ["Space", "expand"], ["Ctrl+S", "to the shelf"], ["←", "back"]]);
eq("a folder: → opens, Ctrl+S to the shelf too, ← back, F1", keys(browse({ folder: true })), ["→", "Ctrl+S", "←", "F1"]);
eq("a row that cannot be opened offers no Enter", keys(browse({ stuck: true })), ["←", "Tab", "F1"]);
eq("a filter typed: Backspace is the field's, Esc clears", browse({ typing: true })[3], ["Esc", "clear"]);
eq("a path typed: Tab completes, ↵ goes in or widens, Ctrl+S to the shelf, Esc clears", [browse({ typing: true, address: true, folder: true }), browse({ typing: true, address: true })[1]], [[["Tab", "complete"], ["↵", "open"], ["Ctrl+S", "to the shelf"], ["Esc", "clear"]], ["↵", "preview"]]);
eq("a path typed that lists nothing: Esc clears", keys(at({ empty: true, browse: { typing: true, address: true } })), ["Esc", "F5", "F1"]);
eq("offline says so first", browse({ offline: true }), [["", "Offline · downloaded files only"], ["←", "back"], ["F5", "retry"]]);
eq("a drive being formatted: back and help, no F5", keys(at({ empty: true, browse: { folder: false, formatting: true } })), ["←", "F1"]);
eq("an empty folder: back, read again", keys(at({ empty: true, browse: { folder: false } })), ["←", "F5", "F1"]);
eq("Send back waits for its yes: the question, Enter, Esc", browse({ asking: true }), [["", "Replace the online version?"], ["↵", "replace"], ["Esc", "cancel"]]);
eq("the wide preview keeps its own hints in a place", keys(at({ previewing: true, browse: { folder: false } })), [["←", "Space"], "↑↓", "↵", "F1"]);
eq("never more than four hints", [{}, { shelf: false }, { gone: true }, { previewing: true }, { shelf: false, queue: ["", 1, 2], nameable: true }, { shelf: false, private: true }].every(s => at(s).length <= 4), true);

// A modifier held alone: the state the face keeps, and what the foot then says
const press = (h, keys) => keys.reduce((s, k) => Help.hold(s, k.replace(/^[+-]/, ""), k[0] !== "-"), h);
const chordOf = keys => Help.chord(press(Help.idle, keys));
eq("Shift, Ctrl, or Ctrl and Alt held alone are a chord, in either order", [["+shift"], ["+ctrl"], ["+ctrl", "+alt"], ["+alt", "+ctrl"]].map(chordOf), ["shift", "ctrl", "alt+ctrl", "alt+ctrl"]);
eq("no chord for nothing held, Alt or Meta alone, or modifiers that mean nothing together", [[], ["+alt"], ["+meta"], ["+ctrl", "+shift"], ["+shift", "+meta"]].map(chordOf), ["", "", "", "", ""]);
eq("letting go ends it; letting Alt go leaves Ctrl", [chordOf(["+shift", "-shift"]), chordOf(["+ctrl", "+alt", "-alt"])], ["", "ctrl"]);
eq("any other key ends it, until every modifier is let go", [chordOf(["+shift", "+"]), chordOf(["+shift", "+", "-"]), chordOf(["+ctrl", "+", "+alt"]), chordOf(["+ctrl", "+", "-ctrl", "+ctrl"])], ["", "", "", "ctrl"]);
eq("a key typed with nothing held spends nothing", chordOf(["+", "-", "+shift"]), "shift");
eq("a second press of a held modifier does not double it", press(Help.idle, ["+ctrl", "+ctrl"]).mods, ["ctrl"]);
const row = { shelf: true, row: true, file: true, own: true, typed: false, undo: false, queue: null, copyFirst: false, pinned: false, ticked: false };
const heldAt = (chord, more) => Help.held(chord, Object.assign({}, row, more), tr);
eq("Shift on a file of the user's: Del moves it to the Trash, marked", heldAt("shift", {}), [["Del", "to the Trash", "warn"]]);
eq("Shift says nothing for Shelf's own copy, no row, or words in the search", [heldAt("shift", { own: false }), heldAt("shift", { row: false }), heldAt("shift", { typed: true })], [[], [], []]);
eq("Shift on the clipboard: Enter copies only, or pastes when a click copies; nothing while the queue has Enter", [heldAt("shift", { shelf: false }), heldAt("shift", { shelf: false, copyFirst: true }), heldAt("shift", { shelf: false, queue: ["", 1, 2] }), heldAt("shift", { shelf: false, row: false })], [[["↵", "copy only"]], [["↵", "paste"]], [], []]);
eq("Shift on a video the pane can play: Space plays it, after the Trash; not with words in the search", [heldAt("shift", { video: true }), heldAt("shift", { video: true, own: false }), heldAt("shift", { video: true, typed: true })],
   [[["Del", "to the Trash", "warn"], ["Space", "play"]], [["Space", "play"]], []]);
eq("Ctrl on a shelf file: folder, copy, Ctrl+V, pin; the tick has no room", heldAt("ctrl", {}), [["↵", "folder"], ["C", "copy"], ["V", "paste here"], ["S", "pin"]]);
eq("Ctrl on a shelf text: no folder, so the tick shows too; a pinned, ticked row says unpin and untick", [keys(heldAt("ctrl", { file: false })), heldAt("ctrl", { file: false, pinned: true, ticked: true }).slice(2)], [["C", "V", "S", "Space"], [["S", "unpin"], ["Space", "untick"]]]);
eq("Ctrl on any shelf row with the search closed names Ctrl+V, a removal waiting or not", [{}, { file: false }, { own: false }, { pinned: true, ticked: true }, { undo: true }].map(m => keys(heldAt("ctrl", m)).includes("V")), [true, true, true, true, true]);
eq("Ctrl with words in the search: no copy and no Ctrl+V, they go to the search", keys(heldAt("ctrl", { typed: true })), ["↵", "S", "Space"]);
eq("Ctrl on the clipboard: Ctrl+V, pin and tick; on an empty shelf or an empty clipboard: Ctrl+V alone", [keys(heldAt("ctrl", { shelf: false, file: false })), heldAt("ctrl", { row: false, file: false }), heldAt("ctrl", { shelf: false, row: false, file: false })], [["V", "S", "Space"], [["V", "paste here"]], [["V", "to the shelf"]]]);
eq("Ctrl with the search open, even empty: Ctrl+V is the field's", keys(heldAt("ctrl", { file: false, searching: true })), ["C", "S", "Space"]);
eq("Ctrl on a copied path on the clipboard: its folder, first", keys(heldAt("ctrl", { shelf: false, file: false, path: true })), ["↵", "V", "S", "Space"]);
// The narrowest panel (500 px) cuts the foot from the right: Ctrl+V stands before the pin and the
// tick on both tabs, so it is never what goes, and its words stay as short as "coller ici" allows
const fr = JSON.parse(new TextDecoder().decode(GLib.file_get_contents(root + "/translations/fr.json")[1]));
const cases = [{}, { file: false }, { undo: true }, { shelf: false, file: false }, { shelf: false, file: false, path: true }, { shelf: false, file: false, pinned: true, ticked: true }];
eq("Ctrl+V survives the narrow foot on both tabs: before the pin and the tick, in short words", cases.map(m => {
    const ks = keys(heldAt("ctrl", m));
    return ks.includes("V") && !ks.slice(0, ks.indexOf("V")).some(k => k === "S" || k === "Space");
}).concat(["paste here", "to the shelf"].map(w => fr[w][w].length <= 13)), cases.map(() => true).concat([true, true]));
eq("Ctrl while a removal waits: Z undoes it, first", heldAt("ctrl", { undo: true })[0], ["Z", "undo"]);
eq("Ctrl+Alt on a shelf file: C copies its path; nothing for a text or on the clipboard", [heldAt("alt+ctrl", {}), heldAt("alt+ctrl", { file: false }), heldAt("alt+ctrl", { shelf: false })], [[["C", "copy path"]], [], []]);
eq("never more than four, and none without a chord", [["shift", "ctrl", "alt+ctrl"].every(c => [{}, { undo: true }, { shelf: false }, { file: false }].every(m => heldAt(c, m).length <= 4)), heldAt("", {})], [true, []]);

eq("a video seen wide: its player's keys, ↑↓ its volume, F or Esc back; not narrow", [at({ previewing: true, video: true }), keys(at({ video: true }))],
   [[["K", "play"], [["J", "L"], "10 s"], ["↑↓", "volume"], [["F", "Esc"], "back"], ["F1", "help"]], keys(at({}))]);
eq("a PDF or office page seen wide: PgUp PgDn turn it, ↑↓ still the next row; not narrow", [at({ previewing: true, paged: true }), keys(at({ paged: true }))],
   [[[["←", "Space"], "back"], [["PgUp", "PgDn"], "page"], ["↑↓", "next"], ["F1", "help"]], keys(at({}))]);
eq("a picture seen wide: + - zoom, ↑↓ the next row; a page or a video keeps its own", [at({ previewing: true, zooms: true }), keys(at({ previewing: true, zooms: true, paged: true }))[1], keys(at({ previewing: true, zooms: true, video: true }))[0]],
   [[[["←", "Space"], "back"], [["+", "-"], "zoom"], ["↑↓", "next"], ["F1", "help"]], ["PgUp", "PgDn"], "K"]);
eq("the F1 sheet has each of the video's keys", ["F", "K", "J", "L", "M", "Ctrl+↑", ",", ".", "<", ">", "1", "9"].every(k => Help.sheet(tr).some(e => e[0].includes(k))), true);

// Every key combination of docs/GUIDE.md's keys table is on the F1 sheet ("+click" is the mouse)
const guide = new TextDecoder().decode(GLib.file_get_contents(root + "/docs/GUIDE.md")[1]);
const table = guide.slice(guide.indexOf("## Keys and command line"));
const rows = table.slice(0, table.indexOf("```")).split("\n").filter(l => l.startsWith("| <kbd>"));
const wanted = new Set();
for (const line of rows)
    for (const m of line.split("|")[1].matchAll(/<kbd>[^<]+<\/kbd>(?:\+<kbd>[^<]+<\/kbd>)*(?!\+click)/g))
        wanted.add(m[0].replace(/<\/?kbd>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">"));
const named = { "↵": "Enter", "Del": "Delete", "⌫": "Backspace" };
const listed = new Set(Help.sheet(tr).flatMap(e => e[0]).map(k => k.split("+").map(p => named[p] ?? p).join("+")));
eq("the guide's table has keys to check", wanted.size > 15, true);
eq("the F1 sheet lists every key of the guide", [...wanted].filter(k => !listed.has(k)), []);
eq("and only keys of the guide", [...listed].filter(k => !wanted.has(k)), []);
eq("the sheet has the keys of a place and of the row of places", ["←", "→", "⌫", "Alt+←", "Alt+→", "F5", "Ctrl+H"].every(k => listed.has(k) || listed.has(named[k])), true);
eq("the sheet tells ←, → and ⌫ in a place", ["←", "→", "⌫"].every(k => Help.sheet(tr).some(e => e[0].includes(k) && e[1].startsWith("In a place"))), true);
eq("the sheet tells the keys of a folder's columns", Help.sheet(tr).filter(e => e[1].startsWith("In a folder's wide preview")).map(e => e[0]), [["→", "←"], ["↵", "F2"]]);
eq("no double or triple click left on the sheet (gone in 1.1.0), and no niri-only binding", Help.sheet(tr).some(e => /double|triple|in niri/.test(e[1])), false);
eq("every entry says what its key does", Help.sheet(tr).every(e => e[0].length > 0 && e[1] !== ""), true);

done();
