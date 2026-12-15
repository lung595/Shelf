// The key hints at the foot of the panel, the ones a held modifier brings there, and the F1 sheet
// that lists every key of the panel.
// Pure, so tests/help.test.js covers them (against docs/GUIDE.md's keys table too);
// ui/ShelfFace.qml draws the hints and ui/KeySheet.qml the sheet. Each takes tr, the face's
// translator, so every word comes back in the user's language.
.pragma library

// The hint line for the face's state s: { shelf, empty, previewing, video (a video or a song, wide: its keys), paged (a page, wide), zooms (a picture, wide), column, depth, renaming, gone, undo, queue,
// nameable, tiles, browse, cut, qr }. qr: the pane shows a QR code that has a menu. undo is "trash" when the removal waiting is a move to the Trash,
// "moved" when it is a "Move to" (the palette, the drop pane). queue
// is core/Queue.js's counter ([text, n, total]) or null; nameable, a pinned
// clipboard row F2 can name. A hint is [key, word]; key "" draws no keycap, a list of keys one
// keycap each (two keys that do the same). At most four hints:
// the French words fill the narrowest panel (500 px) with four (a folder's columns have five:
// the face leaves out, from the right, those that do not fit). The batch rename's field has its
// own line (ui/BatchName.qml), so the face shows none of these meanwhile.
function hints(s, tr) {
    if (s.undo)
        return [["", s.undo === "trash" ? tr("In the Trash ·") : s.undo === "moved" ? tr("Moved ·") : tr("Removed ·")], ["Ctrl+Z", tr("undo")]];
    if (s.renaming)
        return [["↵", tr("rename")], [tr("Esc"), tr("cancel")]];
    // Cut rows wait for a paste in a file manager (nothing cuts yet: ShelfFace.cuts)
    if (s.cut)
        return [["", tr("Cut ·")], ["Ctrl+V", tr("in Files moves it")], [tr("Esc"), tr("cancel")]];
    const tab = ["Tab", s.shelf ? tr("Clipboard") : tr("Shelf")];
    const help = ["F1", tr("help")];
    // The row of places has the keys (↑ from the first row of the shelf)
    if (s.tiles)
        return [["←→", tr("place")], ["↵", tr("open")], ["↓", tr("shelf")], help];
    // A place is browsed (s.browse: { folder, offline, stuck, asking, typing, address }): ← goes up a
    // folder, then back to the shelf, → opens a folder; while a filter is typed the arrows are the
    // field's, so Esc is shown.
    // stuck: a row that cannot be opened now. asking: "Send back" waits for its yes. address: the
    // words typed are a path (ShelfFace.address): Tab completes, ↵ goes in or widens, Ctrl+S keeps
    // (Ctrl+↵ too, which F1 tells).
    if (s.browse && !s.previewing) {
        if (s.browse.asking)
            return [["", tr("Replace the online version?")], ["↵", tr("replace")], [tr("Esc"), tr("cancel")]];
        const back = s.browse.typing ? [tr("Esc"), tr("clear")] : ["←", tr("back")];
        // The drive is formatted (ui/FormatCard.qml): F5 reads nothing then
        if (s.browse.formatting)
            return [back, help];
        if (s.browse.offline)
            return [["", tr("Offline · downloaded files only")], back, ["F5", tr("retry")]];
        if (s.empty)
            return [back, ["F5", tr("refresh")], help];
        if (s.browse.address)
            return [["Tab", tr("complete")], ["↵", s.browse.folder ? tr("open") : tr("preview")], ["Ctrl+S", tr("to the shelf")], back];
        if (s.browse.stuck)
            return [back, tab, help];
        // A folder goes on the shelf too (Ctrl+S); the Tab hint gives it its room
        const keep = ["Ctrl+S", tr("to the shelf")];
        return s.browse.folder ? [["→", tr("open")], keep, back, help] : [["↵", tr("open")], [tr("Space"), tr("expand")], keep, back];
    }
    // Private mode on the Clipboard tab: the foot says nothing copied is kept, until it ends
    if (s.private)
        return [["", tr("Private · nothing copied is kept")], tab, help];
    // No row to open or widen: the empty state says how to fill the tab
    if (s.empty)
        return [tab, help];
    if (s.gone)
        return [[tr("Del"), tr("remove")], tab, help];
    // The QR code in the pane: its menu, and Esc gives the preview back
    if (s.qr && !s.previewing)
        return [["Menu", tr("QR actions")], [tr("Esc"), tr("back")], tab, help];
    const done = s.shelf ? tr("open") : tr("paste");
    // A folder seen wide has columns (ui/Columns.qml, s.column): "rest" before → went in,
    // then the entry chosen is a "folder" or a "file" ("none" in a folder with nothing to choose),
    // or a file's preview is "open" beside the list. One word for one deed in all of them: →
    // "open", ← "parent", ↑↓ "choose", ↵ "open in app" (never the tab's "paste": the entry is
    // a file of the folder). ← and Space say "back" where they leave the wide preview, as for
    // any other row; beside the list Space says "preview", then "close file" (Esc closes the whole preview). Ctrl+S puts the
    // entry on the shelf. Up to six hints here: the foot leaves out, from the right, those that do not fit.
    // In the folder previewed itself (s.depth 1) there is no parent: ← leaves the wide preview
    const parent = ["←", s.depth === 1 ? tr("back") : tr("parent")], choose = ["↑↓", tr("choose")], app = ["↵", tr("open in app")], keep = ["Ctrl+S", tr("to the shelf")];
    const leave = [["←", tr("Space")], tr("back")];
    if (s.previewing && s.column === "rest")
        return [leave, ["→", tr("open")], ["↑↓", tr("next")], ["↵", s.shelf ? tr("open in app") : done]];
    // An empty folder, or one that could not be read: only the way back
    if (s.previewing && s.column === "none")
        return [parent, help];
    if (s.previewing && s.column === "folder")
        return [["→", tr("open")], parent, choose, app, keep, help];
    if (s.previewing && s.column === "file")
        return [[tr("Space"), tr("preview")], parent, choose, app, keep, help];
    // ← closes the file's preview as Space does: the list is its parent
    if (s.previewing && s.column === "open")
        return [[["←", tr("Space")], tr("close file")], choose, app, keep, help];
    // A video or a song seen wide: its own keys (ui/peek/MediaPeek.qml, AudioPeek.qml), as a player's;
    // ↑↓ are its volume there (Ctrl+↑↓ the rows, which F1 tells), F or Esc leaves
    if (s.previewing && s.video)
        return [["K", tr("play")], [["J", "L"], "10 s"], ["↑↓", tr("volume")], [["F", tr("Esc")], tr("back")], help];
    // A PDF or office page seen wide: PgUp PgDn turn it
    if (s.previewing && s.paged)
        return [leave, [[tr("PgUp"), tr("PgDn")], tr("page")], ["↑↓", tr("next")], help];
    // A picture (or a frame) seen wide: + and - zoom it (0 fits it again, which F1 tells)
    if (s.previewing && s.zooms)
        return [leave, [["+", "-"], tr("zoom")], ["↑↓", tr("next")], help];
    if (s.previewing)
        return [leave, ["↑↓", tr("next")], ["↵", done], help];
    const enter = s.queue ? ["↵", tr("paste %1 of %2").replace("%1", s.queue[1]).replace("%2", s.queue[2])] : ["↵", done];
    // A pinned entry: naming it says more than widening it. The palette's Ctrl+K has its own
    // place at the right of the foot (ui/ShelfFace.qml), whatever this line says.
    return s.nameable ? [enter, ["F2", tr("name")], tab, help] : [enter, tab, help];
}

// A modifier held alone (Shift, Ctrl, Ctrl+Alt): after a short hold the foot says what the next
// key would do. h is { mods, spent }: the modifiers down, oldest first, and whether another key
// was pressed since (the hint is then over until every modifier is let go).
const idle = { "mods": [], "spent": false };

// h after a key went down or up. mod: "shift", "ctrl", "alt" or "meta", "" for any other key
function hold(h, mod, down) {
    if (mod === "")
        return down ? { "mods": h.mods, "spent": h.mods.length > 0 } : h;
    const mods = h.mods.filter(m => m !== mod).concat(down ? [mod] : []);
    return { mods, "spent": h.spent && mods.length > 0 };
}

// The chord whose hints the foot may show: "shift", "ctrl", "alt+ctrl", or "" (none held, another
// key pressed, or modifiers that mean nothing together)
function chord(h) {
    const name = h.spent ? "" : h.mods.slice().sort().join("+");
    return ["shift", "ctrl", "alt+ctrl"].includes(name) ? name : "";
}

// What the chord's next key does for the face's state s: { shelf, row (a current row), file (a
// file that is still there), own (a file of the user's), path (a copied path on the clipboard),
// typed (words in the search), searching (the search field is open), undo, queue, copyFirst, pinned, ticked,
// video (a video or a song the pane can play) }. Only what ShelfFace.key() would do now, the row's own
// keys first; a hint is [key, word, tone], tone "warn" for the key that takes the file away. At
// most four, as hints(); none leaves the foot as it is.
function held(chord, s, tr) {
    const out = [];
    if (chord === "shift" && s.shelf && s.row && s.own && !s.typed)
        out.push([tr("Del"), tr("to the Trash"), "warn"]);
    if (chord === "shift" && !s.shelf && s.row && !s.queue)
        out.push(["↵", s.copyFirst ? tr("paste") : tr("copy only")]);
    if (chord === "shift" && s.video && !s.typed)
        out.push([tr("Space"), tr("play")]);
    if (chord === "alt+ctrl" && s.shelf && s.file)
        out.push(["C", tr("copy path")]);
    if (chord !== "ctrl")
        return out;
    if (s.undo)
        out.push(["Z", tr("undo")]);
    if (s.shelf && s.file || !s.shelf && s.path)
        out.push(["↵", tr("folder")]);
    if (s.shelf && s.row && !s.typed)
        out.push(["C", tr("copy")]);
    // From either tab; an opened search keeps the key for itself. Two or three short words, so the
    // narrowest panel (500 px) keeps them in French too. It stands before the pin and the tick on
    // both tabs: the foot cuts from the right, so what goes is the tick, which F1 teaches, never
    // this key
    if (!s.typed && !s.searching)
        out.push(["V", s.shelf ? tr("paste here") : tr("to the shelf")]);
    if (s.row)
        out.push(["S", s.pinned ? tr("unpin") : tr("pin")], [tr("Space"), s.ticked ? tr("untick") : tr("tick")]);
    return out.slice(0, 4);
}

// The F1 sheet: every key of the panel, in docs/GUIDE.md's order. [keycaps, what it does]
function sheet(tr) {
    return [
        [["↑", "↓"], tr("Move between rows")],
        [[tr("Home"), tr("End"), tr("PgUp"), tr("PgDn")], tr("First or last row (search empty), a page up or down")],
        [[tr("Shift+↑"), tr("Shift+↓")], tr("Tick on from the current row")],
        [["↵"], tr("Shelf: open the file · Clipboard: paste, or the paste queue's next entry · A path typed in the search: go into the folder (after a /, the one typed), or widen the file's preview")],
        [[tr("Shift+↵")], tr("Clipboard: copy only")],
        [["Ctrl+↵"], tr("Shelf: show the file in its folder · Clipboard: a copied path's folder · A file waiting for a folder of the drive: put it in the folder shown · A path typed in the search: put the entry on the shelf")],
        [["Ctrl+C"], tr("Shelf: copy the file, or the ticked files · Clipboard: copy the entry again · Text selected on a picture: copy it")],
        [["Ctrl+V"], tr("Search closed: put the clipboard on the shelf (files, a picture or a text)")],
        [["Ctrl+E"], tr("Clipboard: edit a copied command in its terminal card (Ctrl+↵ keeps it, Esc puts it back, Tab reaches its Copy button)")],
        [["Ctrl+T"], tr("Translate a text in another language · Once translated: Enter and Ctrl+C take the translation")],
        // The mouse's ways to select a picture's text ride on Ctrl+A's line: the sheet lists keys
        [["Ctrl+A"], tr("Tick every row shown, again to untick them · A picture's text shown or selected, search empty: select it all. Click a block, again for all; drag, Shift+click or Shift and an arrow for part of it")],
        [["Ctrl+D"], tr("Shelf: duplicate the file beside it, as “name (copy)”")],
        [["Ctrl+O"], tr("Shelf: add a file")],
        [["F2"], tr("Shelf: rename the file, or the ticked files at once · Clipboard: name a pinned entry")],
        [["Ctrl+Alt+C"], tr("Shelf: copy the file's path as text")],
        [[tr("Space"), "→", "←"], tr("Widen or narrow the preview: → widens it as Space does, ← narrows it, as the mouse's back button does; its forward button widens it again on the same row. Space held: a peek, until it is let go")],
        [["→", "←"], tr("In a folder's wide preview: → enters it, ↑ ↓ choose, → or Space opens the entry beside it, ← goes back, and from the first column narrows the preview")],
        [[tr("Shift+←"), tr("Shift+→")], tr("A video or a song seen wide: 5 s back or on")],
        [[tr("Shift+Space")], tr("A video or a song: play or pause it (or click a video's picture)")],
        [["F"], tr("A video, a picture or a page: widen the preview as Space does; F again, or Esc, narrows it (on any other row F types)")],
        [["K"], tr("A video or a song seen wide: play or pause it")],
        [["J", "L"], tr("A video or a song seen wide: 10 s back or on")],
        [["M"], tr("A video or a song seen wide: mute or unmute it")],
        [["↑", "↓", "Ctrl+↑", "Ctrl+↓"], tr("A video or a song seen wide: louder or quieter · Ctrl+↑ Ctrl+↓: move between rows")],
        [[",", "."], tr("A video seen wide: pause, then one frame back or on")],
        [["<", ">"], tr("A video seen wide: slower or faster (0.25× to 2×)")],
        [["1", "9"], tr("A video or a song seen wide: jump to 10 % … 90 % of it")],
        [[tr("PgUp"), tr("PgDn"), tr("Home"), tr("End")], tr("A PDF or office page seen wide: the page before or after, the first or the last")],
        [["+", "-", "0"], tr("A picture or a page seen wide: zoom in or out; 0 fits it again")],
        [["↵", "F2"], tr("In a folder's wide preview: ↵ opens the chosen entry in its app, F2 renames it")],
        [[tr("Ctrl+Space")], tr("Tick or untick the row (or Ctrl+click)")],
        [["Ctrl+K"], tr("Open the palette: every action of the row, or of the ticked rows, and the panel's own")],
        [["Ctrl+M", "Ctrl+Shift+M"], tr("Shelf: the palette on Move to, or on Copy to")],
        [["Alt+1", "Alt+9"], tr("Alt held: the drop pane of the row or the ticked rows; a digit runs a line, or opens it and then picks its choice")],
        [["Menu", tr("Shift+F10")], tr("Open the row menu, or the QR code's while it shows")],
        [["/", "Ctrl+F"], tr("Search (or just type; in a video or a song seen wide, only / or Ctrl+F)")],
        [["Tab"], tr("Switch tabs · A path typed in the search: complete the chosen name (a folder's ends in /, to type on inside it) · In a Markdown note's table: the next cell (Shift+Tab, the one before), a new row after the last; ↵ adds a row")],
        [["Ctrl+1", "Ctrl+2"], tr("Go to the Shelf or Clipboard tab")],
        [[tr("Del"), "⌫"], tr("Remove the row, or the ticked rows (⌫ with the search closed)")],
        [[tr("Shift+Del")], tr("Shelf: move the file itself, or the ticked files, to the Trash, after one confirmation · Clipboard: as Del")],
        [["Ctrl+Z"], tr("Bring back what was just removed, moved to the Trash or moved elsewhere (5 s)")],
        [["Ctrl+S"], tr("Pin or unpin the row, or the ticked rows · In a place, or in a folder's wide preview: put the file or folder, or the ticked ones, on the shelf")],
        [[tr("Esc")], tr("Close the menu, the palette, the picture's selection, then its text, the QR code, the preview, the comparison, the search, the ticks, then the panel · In a note's editor: first give the keys back to the list · In a place or a folder's columns: first stop the row's or the entry's download")],
        [["←", "→"], tr("On the row of places (↑ from the first row): the next place; ↵ opens it, ↓ or Esc leaves it")],
        [["←", "⌫"], tr("In a place: up one folder, onto the one just left; from its root, back to the shelf")],
        [["→"], tr("In a place: open the folder, or widen the file's preview as Space does")],
        [["Alt+←"], tr("In a place: up one folder; from its root, back to the shelf")],
        [["Alt+→"], tr("In a place: forward again, down the folders just left (or the mouse's side buttons)")],
        [[tr("Shift+Del"), "F2"], tr("In a place: move the file or folder, or the ticked ones, to the Trash after one confirmation (Del alone keeps them), or rename it")],
        [["Ctrl+Shift+N"], tr("In a place: make a new folder")],
        [["Ctrl+X", "Ctrl+V"], tr("In a place: cut the file, then move it into another folder")],
        [["F5"], tr("In a place: read the folder again · On the shelf: read the places again")],
        [["Ctrl+H"], tr("In a place: show or hide hidden files")],
        [["F1"], tr("Show or hide these keys")],
        [["Mod+S", "Mod+V"], tr("Open the Shelf or Clipboard tab, once bound (Settings, General)")]
    ];
}
