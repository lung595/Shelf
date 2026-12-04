.pragma library

.import "Actions.js" as Actions
.import "Drag.js" as Drag

// The columns of a folder's wide preview (ui/Columns.qml), as a file manager's column view: the
// folder's entries, then what the chosen entry holds or is, one level to the right at a time.
// Pure, so tests/columns.test.js pins every key; ui/Columns.qml draws the state and reads the
// folders (run/Files.qml, store/PlaceStore.qml for the drive).
//
// The state is replaced, never changed in place: { trail, cursor, open, from }.
// trail: the folders walked, [{ name, path, where }], the first being the folder previewed
// (where: a drive folder's path as an array; unused on this computer). cursor: the entry chosen
// in the last folder of the trail, -1 "at rest" (no entry chosen: every key is the face's, as
// before there were columns). open: the chosen file's preview shows beside the list. from: the
// folder just left with ←, chosen again once its parent is listed (landed).

function start(root) {
    return { "trail": [root], "cursor": -1, "open": false, "from": "" };
}

// The entries a column shows of a listing ({ total, entries } or { error }, null while it is
// read): hidden names left out unless `hidden`, in the order they came (sorted by who read them)
function rows(listing, hidden) {
    return (listing?.entries ?? []).filter(e => hidden || !/(^|\/)\./.test(e.name));
}

// How many entries a column has to show of a listing, those past what is listed included (the
// "%1 more" line): the hidden ones are out of the count as they are out of the rows, so the
// number said under the preview is the number of rows. 0 for a folder that could not be read.
function count(listing, hidden) {
    if (!listing || listing.error !== undefined)
        return 0;
    const entries = listing.entries ?? [];
    const total = listing.total ?? entries.length;
    return hidden ? total : total - (listing.hidden ?? entries.length - rows(listing, false).length);
}

// A folder's path and an entry's name, never with two slashes ("/" is a folder too)
function child(dir, name) {
    return String(dir).replace(/\/+$/, "") + "/" + name;
}

function at(state, values) {
    return Object.assign({}, state, values);
}

// A plain key on the columns. k: "up", "down", "home", "end", "pgup", "pgdn", "right", "left",
// "space", "enter" or "delete"; rows: the last folder's entries (rows()); page: how many rows a page is.
// Gives { state, does }: "" when the key was the columns', "pass" when it is the face's (at
// rest, all but → on a folder that holds something; ← in the first folder, which closes the
// wide preview), "launch" when the chosen entry is to be opened in its app.
function press(state, rows, k, page) {
    const took = values => ({ "state": values ? at(state, values) : state, "does": "" });
    if (state.cursor < 0)
        return k === "right" && rows.length > 0 ? took({ "cursor": 0 }) : { "state": state, "does": "pass" };
    const last = rows.length - 1;
    const row = rows[state.cursor] ?? null;
    const to = { "up": state.cursor - 1, "down": state.cursor + 1, "home": 0, "end": last,
                 "pgup": state.cursor - page, "pgdn": state.cursor + page }[k];
    // No wrap: the list ends where the folder does
    if (to !== undefined)
        return took({ "cursor": Math.max(0, Math.min(last, to)) });
    if (k === "enter")
        return { "state": state, "does": row ? "launch" : "" };
    // Delete is the face's, and removes the row previewed: only while that row is what the
    // preview still shows. Below it, or beside an open file, the key would not say what it removes
    if (k === "delete")
        return state.trail.length > 1 || state.open ? took(null) : { "state": state, "does": "pass" };
    // A file's preview is open: ← or Space closes it, → has nowhere to go. On a folder (the
    // arrows went on to one), → and Space go into it as below
    if (state.open && !row?.folder)
        return took(k === "left" || k === "space" ? { "open": false } : null);
    if (state.open && k === "left")
        return took({ "open": false });
    if (k === "right" || k === "space") {
        if (!row || row.denied)
            return took(null);
        const here = state.trail[state.trail.length - 1];
        return took(row.folder ? {
            "trail": state.trail.concat([{ "name": row.name, "path": child(here.path, row.name), "where": (here.where ?? []).concat([row.name]) }]),
            "cursor": 0, "open": false
        } : { "open": true });
    }
    // ← goes back a column; from the first one it is the face's, and the wide preview closes
    if (k === "left")
        return state.trail.length > 1 ? took({ "trail": state.trail.slice(0, -1), "cursor": 0, "from": state.trail[state.trail.length - 1].name }) : { "state": state, "does": "pass" };
    return { "state": state, "does": "pass" };
}

// The last folder's entries are known (never called while they are read): back from a folder,
// it is the chosen one again (the first entry when it went meanwhile); a list that shrank
// keeps the chosen entry within it
function landed(state, rows) {
    if (state.cursor < 0)
        return state;
    if (state.from !== "")
        return at(state, { "cursor": Math.max(0, rows.findIndex(e => e.name === state.from)), "from": "" });
    const most = Math.max(0, rows.length - 1);
    return state.cursor <= most ? state : at(state, { "cursor": most });
}

// A click on the breadcrumb: back to that folder of the trail, its first entry chosen
function jump(state, depth) {
    return depth >= state.trail.length - 1 ? state : at(state, { "trail": state.trail.slice(0, depth + 1), "cursor": 0, "open": false, "from": state.trail[depth + 1].name });
}

// The row a preview needs of one entry of folder `dir`: what a shelf row has, as far as
// ui/Preview.qml and ui/FilePreview.qml read it. id: the previewed row's own, so what a preview
// keeps on disk lands in that row's folder and leaves with it (the entry's path is hashed into
// each file's name there, so two entries never share one). file: the entry's file on this
// computer when it is not dir/name (a drive file's downloaded copy), "" for none.
function row(entry, dir, id, file) {
    const path = file ?? child(dir, entry.name);
    const kind = entry.folder ? "folder" : Actions.kindOf(entry.name);
    const url = path === "" ? "" : Drag.uri(path);
    return { "id": id, "kind": kind, "title": entry.name, "name": entry.name, "path": path, "url": url,
             "src": kind === "image" ? url : "", "size": entry.size ?? 0, "folder": entry.folder === true,
             "missing": false, "op": "", "pinned": false };
}

// How wide the list and the chosen file's preview are in `room`, `gap` between them: the list
// alone while no preview is open, else a good third, never wider than a name needs nor
// narrower than a track's name: 220, or 45 % of a card too small to give that much
function widths(room, open, gap) {
    if (!open)
        return [room, 0];
    const least = Math.min(220, Math.round(room * 0.45));
    const list = Math.min(Math.max(least, Math.min(320, Math.round(room * 0.38))), room);
    return [list, Math.max(0, room - list - gap)];
}
