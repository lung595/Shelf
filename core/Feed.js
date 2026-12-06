.pragma library

.import "Detect.js" as Detect
.import "Parse.js" as Parse
.import "Actions.js" as Actions
.import "Code.js" as Code
.import "Lang.js" as Lang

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
        "pinned": entry.pinned === true,
        // The language of a text that may be offered a translation (core/Lang.js), "" for none
        "lang": entry.isImage ? "" : Lang.tag(text, kind)
    };
}

// A whole row, for an insert: every role of the shape, so the ListModel's roles never change type
function row(entry) {
    return Object.assign({
        "src": "", "hue": "", "url": "", "label": "", "ttl": 0, "left": 0, "op": "", "progress": 0, "next": "",
        "nextOk": true, "done": "", "ok": true, "revealed": false, "missing": false, "from": ""
    }, fields(entry));
}

// Loaded entries, once per id (a later page can repeat one that moved), pinned first, each group
// in the backend's order
function order(entries) {
    const seen = new Set();
    const unique = entries.filter(e => !seen.has(e.id) && seen.add(e.id));
    return unique.filter(e => e.pinned).concat(unique.filter(e => !e.pinned));
}

// --- is:<type>, a leading token of the clipboard search -------------------------------------

// The types DMS's clipboard.search filters itself (its "type"), so paging stays right
const TYPES = { image: "image", text: "text", texte: "text", long: "long_text" };
// Shelf's own kinds, filtered on the loaded entries (row.kind, Code.detect for code)
const KINDS = { link: "link", lien: "link", color: "color", colour: "color", couleur: "color", code: "code", json: "json",
                path: "path", chemin: "path", email: "email", command: "command", commande: "command", md: "markdown", markdown: "markdown" };
const LABELS = { image: "Image", text: "Text", long_text: "Long text", link: "Link", color: "Color", code: "Code", json: "JSON",
                 path: "Path", email: "Email", command: "Command", markdown: "Markdown" };

// The search split into { type, kind, words, label }: a leading is:<name> Shelf knows becomes the
// backend's type or a kind, the rest are the words searched. Anything else (no token, an unknown
// name, `on` false) leaves the query whole, so a plain word never changes what it finds.
function filter(query, on) {
    const q = String(query ?? "").trim();
    const m = on === false ? null : /^is:(\S+)(?:\s+|$)/i.exec(q);
    const name = m ? m[1].toLowerCase() : "";
    const type = Object.prototype.hasOwnProperty.call(TYPES, name) ? TYPES[name] : "";
    const kind = Object.prototype.hasOwnProperty.call(KINDS, name) ? KINDS[name] : "";
    if (type === "" && kind === "")
        return { type: "", kind: "", words: q, label: "" };
    return { type, kind, words: q.slice(m[0].length).trim(), label: LABELS[type || kind] };
}

// A row's kind once its whole text is read: a preview (one line of 100 bytes, its whitespace
// joined) is too little to tell most notes by, the text's first 64 KiB, as the pane reads them, is not
function whole(kind, text) {
    return kind === "text" && Detect.kind(String(text ?? "").slice(0, 65536)) === "markdown" ? "markdown" : kind;
}

// Whether an entry of clipboard.search shows under a filter's kind (none: every entry). Code is
// a text the pane shows as code, as ui/Row.qml tells it, never a secret. note: its whole text
// made it a note (whole()), which it stays under every filter, whatever its preview says
function passes(entry, f, note) {
    if (!f || f.kind === "")
        return true;
    if (note === true)
        return f.kind === "markdown";
    const kind = fields(entry).kind;
    if (f.kind === "code")
        return kind === "text" && Detect.secret(entry.preview || "") === null && Code.detect(entry.preview || "") !== null;
    return kind === f.kind;
}

// getEntry's data as text: base64 of UTF-8 bytes (decoded by hand: Qt.atob(string) is
// deprecated on Qt 6.11 and prints a warning on every call). Not base64: the data as is.
function decodeText(data) {
    const text = Actions.fromBase64(data);
    return text === null ? String(data) : text;
}

// getEntry's text, "" for an entry that holds none: a picture, or a file DMS's copyFile keeps
// as the file's own bytes under text/uri-list (preview "[[ file NAME ]]"): a recording is tens of
// MB, and decoding then splitting it as text crashed the shell
function entryText(entry) {
    return !entry || entry.isImage || /^\[\[ file .* \]\]$/.test(entry.preview || "") ? "" : decodeText(entry.data);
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
