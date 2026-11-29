.pragma library

.import "Detect.js" as Detect
.import "Parse.js" as Parse
.import "Actions.js" as Actions

// The clipboard feed's logic, kept out of store/ClipFeed.qml so gjs tests cover it: an entry of
// clipboard.search turned into a row, the order of the rows, the base64 of getEntry decoded, and
// the thumbnail queue that keeps at most two getEntry in flight while the list scrolls.

// The fields a row takes from its entry. Lazy fields (src, hue) and the face's own (ttl, op...)
// are left out so a refetch never wipes them.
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
        // shortcut: only #hex is a QML colour; Actions.convert(text, "HEX") would tint rgb() and hsl() once tests/clipfeed.test.js expects it
        "tint": kind === "color" && text.trim()[0] === "#" ? text.trim() : "",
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
        "src": "", "hue": "", "url": "", "ttl": 0, "left": 0, "op": "", "progress": 0, "next": "",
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
