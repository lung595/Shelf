.pragma library

.import "Detect.js" as Detect
.import "Parse.js" as Parse
.import "Actions.js" as Actions

// The clipboard feed's logic, kept out of store/ClipFeed.qml so gjs tests cover it: an entry of
// clipboard.search turned into a row, the order of the rows, the base64 of getEntry decoded, the
// names given to pinned entries, and the thumbnail queue that keeps at most two getEntry in flight while the list scrolls.

// The fields a row takes from its entry. Lazy fields (src, hue), its name (label) and the face's
// own (ttl, op...) are left out so a refetch never wipes them.
function fields(entry) {
    const image = Parse.parsePreviewImage(entry.preview);
    const text = entry.isImage ? "" : (entry.preview || "");
    const kind = entry.isImage ? "image" : Detect.kind(text);
    return {
        "id": entry.id,
        "kind": kind,
        "title": text,
        "sub": image ? [image.format.toUpperCase(), image.size, image.w + "×" + image.h].join(" · ") : "",
        "plain": text,
        // #RRGGBB only: QML reads 8 hex digits as #AARRGGBB, so a CSS alpha would shift the hue
        "tint": kind === "color" ? (Actions.convert(text, "HEX") || "").slice(0, 7) : "",
        "size": image ? image.size : Parse.size(entry.size),
        "pixels": image ? image.w + "×" + image.h : "",
        "mime": entry.mimeType || "",
        "time": entry.timestamp || 0,
        "pinned": entry.pinned === true
    };
}

// A whole row, for an insert: every role of the shape, so the ListModel's roles never change type
function row(entry) {
    return Object.assign({
        "src": "", "hue": "", "url": "", "label": "", "ttl": 0, "left": 0, "op": "", "progress": 0, "next": "",
        "nextOk": true, "done": "", "ok": true, "revealed": false, "missing": false
    }, fields(entry));
}

// Loaded entries, once per id (a later page can repeat one that moved), pinned first, each group
// in the backend's order
function order(entries) {
    const seen = new Set();
    const unique = entries.filter(e => !seen.has(e.id) && seen.add(e.id));
    return unique.filter(e => e.pinned).concat(unique.filter(e => !e.pinned));
}

// getEntry's data as text: base64 of UTF-8 bytes (decoded by hand: Qt.atob(string) is
// deprecated on Qt 6.11 and prints a warning on every call). Not base64: the data as is.
function decodeText(data) {
    const text = Actions.fromBase64(data);
    return text === null ? String(data) : text;
}

// --- names of pinned entries: { id: name }, all the state file gets of them --------------------

// A pinned entry of the history can be named; a held or masked secret never
function nameable(row) {
    return row.pinned === true && row.id >= 0 && row.kind !== "secret" && row.kind !== "otp";
}

// What the state file gave, kept only where it is an entry's id and a name
function names(saved) {
    const out = {};
    for (const id in (saved && typeof saved === "object" ? saved : {}))
        if (/^\d+$/.test(id) && typeof saved[id] === "string" && saved[id].trim() !== "")
            out[id] = saved[id];
    return out;
}

// The names with this entry named: one line, 60 characters at most; a blank name drops it.
// The same object when nothing changes.
function named(all, id, name) {
    const text = String(name ?? "").replace(/\s+/g, " ").trim().slice(0, 60);
    if ((all[id] ?? "") === text)
        return all;
    const next = Object.assign({}, all);
    if (text === "")
        delete next[id];
    else
        next[id] = text;
    return next;
}

// The ids whose name holds the query, case aside: the backend searches the contents only
function byName(all, query) {
    const q = String(query).trim().toLowerCase();
    return q === "" ? [] : Object.keys(all).filter(id => all[id].toLowerCase().includes(q)).map(Number);
}

// The names without those of entries no longer pinned and, when `whole` (every entry is in
// entries), of entries that left the history. The same object when nothing goes.
function pruned(all, entries, whole) {
    const pinned = {};
    entries.forEach(e => pinned[e.id] = e.pinned === true);
    const keep = Object.keys(all).filter(id => id in pinned ? pinned[id] : !whole);
    if (keep.length === Object.keys(all).length)
        return all;
    const next = {};
    keep.forEach(id => next[id] = all[id]);
    return next;
}

// --- thumbnail queue: {queue, flying, dropped}, changed in place -----------------------------
function queue() {
    return { "queue": [], "flying": [], "dropped": [] };
}

function request(q, id) {
    q.dropped = q.dropped.filter(d => d !== id);
    if (!q.queue.includes(id) && !q.flying.includes(id))
        q.queue.push(id);
}

// A queued id leaves the queue; a flying one keeps its slot until its answer comes, then is dropped
function cancel(q, id) {
    q.queue = q.queue.filter(d => d !== id);
    if (q.flying.includes(id) && !q.dropped.includes(id))
        q.dropped.push(id);
}

// The ids to send now, so that at most `max` are in flight
function take(q, max) {
    const start = q.queue.splice(0, Math.max(0, max - q.flying.length));
    q.flying = q.flying.concat(start);
    return start;
}

// An answer came: frees the slot; true when the result is still wanted
function land(q, id) {
    q.flying = q.flying.filter(d => d !== id);
    const wanted = !q.dropped.includes(id);
    q.dropped = q.dropped.filter(d => d !== id);
    return wanted;
}
