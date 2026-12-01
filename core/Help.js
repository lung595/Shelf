// The key hints at the foot of the panel, and the F1 sheet that lists every key of the panel.
// Pure, so tests/help.test.js covers them (against docs/GUIDE.md's keys table too);
// ui/ShelfFace.qml draws the hints and ui/KeySheet.qml the sheet. Each takes tr, the face's
// translator, so every word comes back in the user's language.
.pragma library

// The hint line for the face's state s: { shelf, empty, previewing, renaming, gone, undo, queue,
// nameable, tiles, browse }. queue is core/Queue.js's counter ([text, n, total]) or null; nameable, a pinned
// clipboard row F2 can name. A hint is [key, word]; key "" draws no keycap. At most four hints:
// the French words fill the narrowest panel (500 px) with four. The batch rename's field has its
// own line (ui/BatchName.qml), so the face shows none of these meanwhile.
function hints(s, tr) {
    if (s.undo)
        return [["", tr("Removed ·")], ["Ctrl+Z", tr("undo")]];
    if (s.renaming)
        return [["↵", tr("rename")], [tr("Esc"), tr("cancel")]];
    const tab = ["Tab", s.shelf ? tr("Clipboard") : tr("Shelf")];
    const help = ["F1", tr("help")];
    // The row of places has the keys (↑ from the first row of the shelf)
    if (s.tiles)
        return [["←→", tr("place")], ["↵", tr("open")], ["↓", tr("shelf")], help];
    // A place is browsed (s.browse: { folder, offline, stuck, asking, typing }): ⌫ goes up a
    // folder, then back to the shelf; while a filter is typed it is the field's, so Esc is shown.
    // stuck: a row that cannot be opened now. asking: "Send back" waits for its yes.
    if (s.browse && !s.previewing) {
        if (s.browse.asking)
            return [["", tr("Replace the online version?")], ["↵", tr("replace")], [tr("Esc"), tr("cancel")]];
        const back = s.browse.typing ? [tr("Esc"), tr("clear")] : ["⌫", tr("back")];
        if (s.browse.offline)
            return [["", tr("Offline · downloaded files only")], back, ["F5", tr("retry")]];
        if (s.empty)
            return [back, ["F5", tr("refresh")], help];
        if (s.browse.stuck)
            return [back, tab, help];
        return s.browse.folder ? [["↵", tr("open")], back, tab, help] : [["↵", tr("open")], [tr("Space"), tr("expand")], ["Ctrl+S", tr("keep")], back];
    }
    // Private mode on the Clipboard tab: the foot says nothing copied is kept, until it ends
    if (s.private)
        return [["", tr("Private · nothing copied is kept")], tab, help];
    // No row to open or widen: the empty state says how to fill the tab
    if (s.empty)
        return [tab, help];
    if (s.gone)
        return [[tr("Del"), tr("remove")], tab, help];
    const done = s.shelf ? tr("open") : tr("paste");
    if (s.previewing)
        return [[tr("Space"), tr("back")], ["↑↓", tr("next")], ["↵", done], help];
    const enter = s.queue ? ["↵", tr("paste %1 of %2").replace("%1", s.queue[1]).replace("%2", s.queue[2])] : ["↵", done];
    // A pinned entry: naming it says more than widening it
    return [enter, s.nameable ? ["F2", tr("name")] : [tr("Space"), tr("expand")], tab, help];
}

// The F1 sheet: every key of the panel, in docs/GUIDE.md's order. [keycaps, what it does]
function sheet(tr) {
    return [
        [["↑", "↓"], tr("Move between rows")],
        [["↵"], tr("Shelf: open the file · Clipboard: paste, or the paste queue's next entry")],
        [[tr("Shift+↵")], tr("Clipboard: copy only")],
        [["Ctrl+↵"], tr("Shelf: show the file in its folder")],
        [["Ctrl+C"], tr("Shelf: copy the file · Text selected on a picture: copy it")],
        // The mouse's ways to select a picture's text ride on Ctrl+A's line: the sheet lists keys
        [["Ctrl+A"], tr("A picture's text, search empty: select it all. Drag, double, triple or Shift+click select part of it")],
        [["F2"], tr("Shelf: rename the file, or the ticked files at once · Clipboard: name a pinned entry")],
        [["Ctrl+Alt+C"], tr("Shelf: copy the file's path as text")],
        [["Ctrl+V"], tr("Shelf, search empty: put the newest clipboard entry on the shelf")],
        [[tr("Space")], tr("Widen or narrow the preview")],
        [[tr("Ctrl+Space")], tr("Tick or untick the row (or Ctrl+click)")],
        [["Menu", tr("Shift+F10")], tr("Open the row menu")],
        [["Tab"], tr("Switch tabs")],
        [[tr("Del")], tr("Remove the row")],
        [[tr("Shift+Del")], tr("Shelf: move the file itself to the Trash, after a confirmation")],
        [["Ctrl+Z"], tr("Bring back what was just removed (5 s)")],
        [["Ctrl+S"], tr("Pin or unpin the row")],
        [[tr("Esc")], tr("Close the menu, the picture's selection, the QR code, the preview, the search, the ticks, then the panel")],
        [["F1"], tr("Show or hide these keys")],
        [["Mod+S", "Mod+V"], tr("Open the Shelf or Clipboard tab, once bound in niri")]
    ];
}
