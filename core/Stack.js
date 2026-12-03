.pragma library
.import "Catalogue.js" as Catalogue
.import "Drag.js" as Drag
.import "Peek.js" as Peek

// The selection stack: rows ticked by id, and what the ticked rows can do together (drag them all,
// ZIP them, merge PDFs, join texts, compare two texts, rename the files). Pure, so tests/stack.test.js pins every rule and command line.
// ZIP and merge are choices in Catalogue's shape: run/Jobs.qml runs them as they are, with
// start(job.choice, job.input, job.opts).
//
// A row is a shelf item (ShelfStore: id, kind, name, path, missing) or a clipboard row (ClipFeed:
// id, kind, title, plain). Only a shelf item has a file on disk.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// Tick or untick; the ticks keep the order they were made in, which is the order of a merge or a join
function toggle(ticks, id) {
    return ticks.includes(id) ? ticks.filter(t => t !== id) : ticks.concat([id]);
}

// A sweep (hold a row, then move) ticks every row from the one it started on to the one under the
// pointer, on top of the ticks it started from, so moving back unticks only what it added. ids are
// the rows' ids in list order, null for a row the search hides; new ticks follow the sweep's way.
function sweep(before, ids, anchor, pointer) {
    const to = Math.max(0, Math.min(ids.length - 1, pointer));
    const step = to < anchor ? -1 : 1;
    const out = before.slice();
    for (let i = anchor; ids.length && i !== to + step; i += step)
        if (ids[i] !== null && ids[i] !== undefined && !out.includes(ids[i]))
            out.push(ids[i]);
    return out;
}

// The rows a search keeps, by index, the one rule of the face's list (Row.shown), its count and
// its sweep: every row when the backend searched them (remote) or nothing is typed, else the
// titles that hold the words, case aside
function shows(title, q, remote) {
    return remote || q === "" || title.toLowerCase().includes(q.toLowerCase());
}

function kept(titles, q, remote) {
    return titles.map((t, i) => shows(t, q, remote) ? i : -1).filter(i => i >= 0);
}

// Where Up (way -1) or Down (way 1) goes from the current row: the nearest kept row that way, so
// the current row is never one the search hides; it stays put at the end
function step(keptRows, from, way) {
    const to = way > 0 ? keptRows.find(i => i > from) : keptRows.filter(i => i < from).pop();
    return to ?? from;
}

// Ctrl+A: ids are the rows shown (the search kept them). Ticks them all on top of the ticks there
// are, or unticks them when every one is ticked already
function tickAll(ticks, ids) {
    return ids.length > 0 && ids.every(id => ticks.includes(id)) ? ticks.filter(t => !ids.includes(t)) : ticks.concat(ids.filter(id => !ticks.includes(id)));
}

// Home, End (n Infinity), Page Up and Page Down: n kept rows away from the current one, way -1
// up or 1 down, never past the first or last kept row
function page(keptRows, from, way, n) {
    if (keptRows.length === 0)
        return from;
    const at = keptRows.indexOf(from);
    const here = at >= 0 ? at : way > 0 ? keptRows.filter(i => i < from).length - 1 : keptRows.filter(i => i < from).length;
    return keptRows[Math.max(0, Math.min(keptRows.length - 1, here + way * Math.min(n, keptRows.length)))];
}

// Ticks are ids, not indexes, so a reorder keeps them; an id no row has any more is dropped
function prune(ticks, rows) {
    return ticks.filter(id => rows.some(r => r.id === id));
}

// The ticked rows in tick order
function picked(ticks, rows) {
    return prune(ticks, rows).map(id => rows.find(r => r.id === id));
}

function onDisk(row) {
    return typeof row.path === "string" && row.path.startsWith("/") && row.missing !== true;
}

// A text row: not a file kind, and not a secret (a join would write it back into the history)
function isText(row) {
    return !Catalogue.quick[row.kind] && row.kind !== "folder" && row.kind !== "secret" && row.kind !== "otp" && row.masked === undefined;
}

// A shelf file the code view reads as text (.txt, .md, .py...): Compare reads it from disk
function textFile(row) {
    return onDisk(row) && row.kind !== "folder" && ["md"].concat(Peek.texts).includes(Peek.form(nameOf(row.path)));
}

function nameOf(path) {
    return path.slice(path.lastIndexOf("/") + 1);
}

// 7z stores each file under its own name: two with the same name stop it with "Duplicate filename on disk"
function clash(rows) {
    const names = rows.map(r => nameOf(r.path));
    return names.some((n, i) => names.indexOf(n) !== i);
}

const all = [
    { "id": "drag", "icon": "drag_pan", "label": tr("Drag all") },
    { "id": "zip", "icon": "folder_zip", "label": tr("ZIP") },
    { "id": "merge", "icon": "merge", "label": tr("Merge PDFs") },
    { "id": "join", "icon": "join", "label": tr("Join texts") },
    { "id": "compare", "icon": "difference", "label": tr("Compare") },
    { "id": "rename", "icon": "edit", "label": tr("Rename…") }
];

// One action over each ticked file (core/Batch.js): the daemon offers it when every ticked row is
// a file on disk and their kinds share an action (Batch.offer), so it is not in `all`
const apply = { "id": "all", "icon": "playlist_play", "label": tr("Apply to all…") };

function allowed(id, rows) {
    const files = rows.length > 0 && rows.every(onDisk);
    if (id === "drag")
        return rows.length > 0;
    if (id === "zip")
        return files && !clash(rows);
    if (id === "merge")
        return rows.length >= 2 && files && rows.every(r => r.kind === "pdf");
    if (id === "join")
        return rows.length >= 2 && rows.every(isText);
    // Two texts, the first ticked the old one (core/Diff.js); a secret's content is refused later
    if (id === "compare")
        return rows.length === 2 && rows.every(r => isText(r) || textFile(r));
    // One name for all, numbered (core/Rename.js): those without a file are skipped
    if (id === "rename")
        return rows.length >= 2 && rows.some(onDisk);
    return false;
}

// The actions offered for these rows (picked() output), in a fixed order
function actions(rows) {
    return all.filter(a => allowed(a.id, rows));
}

// Files and folders in one archive. "--" ends 7z's switches and its @listfile reading, -spd its
// wildcards; one item keeps its own name, several make Shelf.zip in the job's fresh folder.
const zip = Catalogue.choice("zip", "ZIP", "7z",
    (i, d, o) => (o.with || []).length ? d + "/Shelf.zip" : Catalogue.named(i, d, "zip"),
    (i, out, o) => ["a", "-bsp1", "-bso0", "-tzip", "-spd", "--", Catalogue.safe(out)].concat([i].concat(o.with || []).map(Catalogue.safe)), "7z");

// Catalogue's own: qpdf --empty --pages A B -- OUT, the first PDF then opts.with in order
const merge = Catalogue.menu("pdf").find(a => a.id === "merge").choices[0];

// What run/Jobs.qml starts for "zip" or "merge": { choice, input, opts }; null when not allowed
function job(id, rows) {
    if ((id !== "zip" && id !== "merge") || !allowed(id, rows))
        return null;
    const paths = rows.map(r => r.path);
    return { "choice": id === "zip" ? zip : merge, "input": paths[0], "opts": { "with": paths.slice(1) } };
}

// texts are the full texts of the rows, in tick order (a clipboard row holds only a preview).
// One trailing line break per text goes, so a copied line does not leave an empty line behind.
function join(texts) {
    return texts.map(t => String(t).replace(/\r?\n$/, "")).join("\n");
}

// What a dragged stack carries: its files as Drag.mime's lists, its texts (full, in tick order) as one text
function mime(rows, texts, portalKey) {
    const urls = rows.filter(onDisk).map(r => Drag.uri(r.path));
    const data = urls.length ? Drag.mime(urls, portalKey) : {};
    if (texts.length)
        data["text/plain"] = join(texts);
    return data;
}
