// One action applied to several files (lot actions11): which file starts next, at most `cap`
// at once, the counter ("3 of 8"), the overall progress, cancel and the failures by name.
// Pure and immutable, so tests/batch.test.js covers it; not wired to the daemon yet.
.pragma library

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
