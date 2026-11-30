// One action applied to several files (lot actions11): which file starts next, at most `cap`
// at once, the counter ("3 of 8"), the overall progress, cancel and the failures by name, and what
// "Apply to all…" offers for the ticked kinds. Pure and immutable, so tests/batch.test.js covers
// it; the daemon keeps one batch and starts its files (ShelfDaemon.batchStart).
.pragma library

.import "Actions.js" as Actions
.import "Catalogue.js" as Catalogue

// A kind's actions face-shaped ({ icon, label, run, choices: labels }): its tiles, then its
// menu-only ones, whose single choice is no choice
function shaped(kind, clouds) {
    return Actions.tiles(kind, false, clouds).concat(Catalogue.menu(kind).map(a => ({
            "icon": a.icon,
            "label": a.label,
            "run": "",
            "choices": a.choices.length > 1 ? a.choices.map(c => c.label) : []
        })));
}

// One result per file, or the file sent (Cloud) or checked (Checksum). Open, Mount, Text and the
// like put nothing on the shelf; Merge needs the other files, the stack's "Merge PDFs" does it.
function makes(kind, action) {
    const found = Catalogue.tiles(kind).concat(Catalogue.menu(kind)).find(c => c.icon === action.icon && c.label === action.label);
    if (!found || found.id === "merge")
        return false;
    return found.id === "cloud" || found.id === "checksum" || (found.choices.length > 0 && found.choices.every(c => c.out("/x/a.b", "/d", {}) !== ""));
}

// What "Apply to all…" offers for the ticked rows' kinds: the actions every kind has (by icon and
// label) that make something, in the first kind's order. A multi-choice action keeps the choices
// every kind shares, and goes when none is left (a picture's Convert and a sound's).
function offer(kinds, clouds) {
    const list = kinds ?? [];
    if (list.length === 0)
        return [];
    const same = (a, b) => a.icon === b.icon && a.label === b.label;
    return shaped(list[0], clouds).filter(a => list.every(k => makes(k, a) && shaped(k, clouds).some(b => same(a, b)))).map(a => Object.assign({}, a, {
            "choices": a.choices.filter(c => list.every(k => shaped(k, clouds).find(b => same(a, b)).choices.includes(c)))
        })).filter(a => a.choices.length > 0 || shaped(list[0], clouds).find(b => same(a, b)).choices.length === 0);
}

// files: [{ id, name }]; every file waits until next() starts it
function make(files, cap) {
    return {
        "cap": cap > 0 ? cap : 2,
        "cancelled": false,
        "files": (files ?? []).map(f => ({
            "id": f.id,
            "name": String(f.name ?? ""),
            "state": "waiting",
            "progress": 0
        }))
    };
}

function with_(batch, id, change) {
    return Object.assign({}, batch, {
        "files": batch.files.map(f => f.id === id ? Object.assign({}, f, change) : f)
    });
}

function running(batch) {
    return batch.files.filter(f => f.state === "running");
}

// The files to start now: none once cancelled, never more than cap running
function next(batch) {
    if (batch.cancelled)
        return [];
    const room = batch.cap - running(batch).length;
    return room > 0 ? batch.files.filter(f => f.state === "waiting").slice(0, room) : [];
}

function started(batch, id) {
    return with_(batch, id, {
        "state": "running",
        "progress": 0
    });
}

// A running file's own progress, 0 to 1
function moved(batch, id, progress) {
    return with_(batch, id, {
        "progress": Math.max(0, Math.min(1, progress))
    });
}

// A failure stops only its own file
function ended(batch, id, ok) {
    return with_(batch, id, {
        "state": ok ? "done" : "failed",
        "progress": 1
    });
}

// Cancel drops the waiting files; done files stay done. The caller kills the running ones
// (returned) and then ends each as failed or done, as its job reports.
function cancel(batch) {
    return {
        "batch": Object.assign({}, batch, {
            "cancelled": true,
            "files": batch.files.map(f => f.state === "waiting" ? Object.assign({}, f, {
                    "state": "dropped"
                }) : f)
        }),
        "stop": running(batch).map(f => f.id)
    };
}

function over(batch) {
    return batch.files.every(f => f.state !== "waiting" && f.state !== "running");
}

// "%1 of %2": the file being worked on counts, so the first one shows "1 of 8"
function counter(batch) {
    const gone = batch.files.filter(f => f.state === "done" || f.state === "failed").length;
    return ["%1 of %2", Math.min(batch.files.length, gone + (over(batch) ? 0 : 1)), batch.files.length];
}

// Overall, 0 to 1: ended files count whole, running ones by their own progress
function progress(batch) {
    const n = batch.files.length;
    return n === 0 ? 1 : batch.files.reduce((s, f) => s + (f.state === "running" ? f.progress : f.state === "waiting" ? 0 : 1), 0) / n;
}

// The name the card shows: the first running file's
function current(batch) {
    return running(batch)[0]?.name ?? "";
}

function failures(batch) {
    return batch.files.filter(f => f.state === "failed").map(f => f.name);
}
