.pragma library
.import "Detect.js" as Detect

// The paste queue: copy several things, then each paste gives the next one, in the order they
// were copied. A queue is { on, items, at }, at being the index of the item the next paste gives;
// each function returns a new queue, so a QML property holding it updates its bindings.
// Pure, so tests/queue.test.js pins every rule.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

function off() {
    return { "on": false, "items": [], "at": 0 };
}

// What the queue keeps of a row: its id (what the daemon pastes), its kind, and a text safe to
// show. A secret keeps only its masked form, so no label built from the queue can hold it.
// A Secrets row brings its own mask; a clipboard row is checked with Detect, its kind never says "secret".
function item(row) {
    const text = String(row.plain || row.title || row.name || "");
    const hit = row.masked === undefined ? Detect.secret(text) : null;
    const otp = row.kind === "otp" || row.type === "otp" || (hit && hit.type === "otp");
    const secret = row.masked !== undefined || row.kind === "secret" || otp || !!hit;
    return {
        "id": row.id,
        "kind": row.kind ?? (secret ? (otp ? "otp" : "secret") : ""),
        "secret": secret,
        "text": row.masked !== undefined ? String(row.masked) : secret ? Detect.mask(text, otp ? "otp" : "secret") : text
    };
}

// The mode on, with rows already chosen (ticked rows, in tick order) or none yet
function start(rows) {
    return (rows || []).reduce(append, { "on": true, "items": [], "at": 0 });
}

function append(q, row) {
    return q.items.some(it => it.id === row.id) ? q : { "on": true, "items": q.items.concat([item(row)]), "at": q.at };
}

// A new copy: appended while the mode is on, ignored when it is off. An id already queued is not
// queued again, which also keeps out the copy the queue's own paste makes of the entry it gave.
// shortcut: same id means same entry; if the backend ever gives a re-copy a new id, the daemon skips its own paste
function add(q, row) {
    return q.on ? append(q, row) : q;
}

// The item the next paste gives, or null
function peek(q) {
    return q.on && q.at < q.items.length ? q.items[q.at] : null;
}

// A paste: { queue, item }. The last item given ends the mode. Nothing queued yet: item is null,
// the mode stays on and the caller pastes as usual.
function next(q) {
    const it = peek(q);
    if (!it)
        return { "queue": q, "item": null };
    return { "queue": q.at + 1 < q.items.length ? { "on": true, "items": q.items, "at": q.at + 1 } : off(), "item": it };
}

// An entry that left (deleted, or a secret whose time ran out) before its paste; one already given
// stays counted. Dropping the last one left to give ends the mode, as its paste would have.
function drop(q, id) {
    const i = q.items.findIndex(it => it.id === id);
    if (i < q.at)
        return q;
    const items = q.items.filter(it => it.id !== id);
    return q.at > 0 && q.at === items.length ? off() : { "on": q.on, "items": items, "at": q.at };
}

// A paste from the queue copies its entry again; when the backend gives that copy a new id, it
// comes back as a new entry that must not join the queue. mark() keeps what the item given looks
// like, echo() knows a new row as its copy for a few seconds after.
// shortcut: a picture's item has no text, so any picture copied within 5 s of a picture's paste is
// taken for its copy; compare the backend's hash if it ever gives one
function mark(it, now) {
    return { "key": it.kind + "\n" + it.text, "at": now };
}

function echo(given, row, now) {
    const it = item(row);
    return !!given && now - given.at < 5000 && it.kind + "\n" + it.text === given.key;
}

// Cancel: the mode ends and the queue forgets its items
function cancel() {
    return off();
}

// The visible counter, "2 of 5" for the next paste: [template, n, total] for the face to fill
// (I18n.trFor then .arg twice); null when the mode is off or nothing is queued yet
function counter(q) {
    return peek(q) ? [tr("%1 of %2"), q.at + 1, q.items.length] : null;
}
