// core/Batch.js: one action over several files. At most two run at once and the rest wait, the
// counter and overall progress, a failure that stops no other file, cancel that drops the queue
// and keeps done files, the failures by name; what "Apply to all…" offers for the ticked kinds.
// Run from the plugin root: gjs tests/batch.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Batch = load("Batch.js");
const files = n => Array.from({ "length": n }, (_, i) => ({ "id": i + 1, "name": "f" + (i + 1) + ".png" }));
const ids = list => list.map(f => f.id);
const start = b => Batch.next(b).reduce((x, f) => Batch.started(x, f.id), b);

// --- the cap of 2
let b = Batch.make(files(8));
eq("default cap is 2", b.cap, 2);
eq("two start first", ids(Batch.next(b)), [1, 2]);
b = start(b);
eq("none more while two run", ids(Batch.next(b)), []);
eq("counter while the first runs", Batch.counter(b), ["%1 of %2", 1, 8]);
eq("current is the first running", Batch.current(b), "f1.png");
b = Batch.moved(b, 1, 0.5);
eq("overall progress counts the running share", Batch.progress(b), 0.5 / 8);
b = Batch.ended(b, 1, true);
eq("one ends: one more starts", ids(Batch.next(b)), [3]);
b = start(b);
eq("still two running", ids(Batch.running(b)), [2, 3]);

// --- a failure stops no other file
b = Batch.ended(b, 2, false);
eq("after a failure the next still starts", ids(Batch.next(b)), [4]);
b = start(b);
b = Batch.ended(b, 3, true);
b = start(b);
eq("4 of 8 once three ended", Batch.counter(b), ["%1 of %2", 4, 8]);
eq("failures by name", Batch.failures(b), ["f2.png"]);

// --- cancel
let c = Batch.cancel(b);
eq("cancel returns the running jobs to stop", c.stop, [4, 5]);
eq("cancel drops the waiting files", c.batch.files.filter(f => f.state === "dropped").map(f => f.id), [6, 7, 8]);
eq("done files stay done", c.batch.files.filter(f => f.state === "done").map(f => f.id), [1, 3]);
eq("nothing starts once cancelled", Batch.next(c.batch), []);
eq("not over while the killed jobs report", Batch.over(c.batch), false);
let k = Batch.ended(Batch.ended(c.batch, 4, false), 5, false);
eq("over once they reported", Batch.over(k), true);
eq("all failures listed", Batch.failures(k), ["f2.png", "f4.png", "f5.png"]);

// --- a whole run
let w = Batch.make(files(3), 2);
while (!Batch.over(w)) {
    w = start(w);
    const first = Batch.running(w)[0];
    w = Batch.ended(w, first.id, first.id !== 2);
}
eq("whole run: over, progress full", [Batch.over(w), Batch.progress(w)], [true, 1]);
eq("whole run: counter ends at the total", Batch.counter(w), ["%1 of %2", 3, 3]);
eq("whole run: one failure", Batch.failures(w), ["f2.png"]);
eq("empty batch is over", Batch.over(Batch.make([])), true);

// --- what "Apply to all…" offers: actions every ticked kind has that make one result each
const names = kinds => Batch.offer(kinds, { "choices": ["Send to gdrive"], "note": "" }).map(a => a.label + (a.choices.length ? " " + a.choices.join("/") : ""));
eq("pictures: what makes a file or sends it; Text makes none", names(["image", "image"]),
   ["Convert WebP/PNG/JPG/AVIF", "Shrink", "Cloud Send to gdrive", "Clean metadata", "Resize", "Ready to share"]);
eq("mixed kinds: only what both have, in the first kind's order", [names(["image", "pdf"]), names(["image", "video"]), names(["audio", "doc"])],
   [["Shrink", "Cloud Send to gdrive", "Clean metadata"], ["Shrink", "Cloud Send to gdrive"], ["ZIP", "Checksum SHA-256/SHA-1/MD5", "Cloud Send to gdrive"]]);
eq("a Convert of pictures and of sounds shares no format: it goes", names(["image", "audio"]).some(n => n.startsWith("Convert")), false);
eq("an ISO: Checksum and Cloud; Mount, Folder and Flash make nothing", names(["iso"]), ["Checksum SHA-256/SHA-1/MD5", "Cloud Send to gdrive"]);
eq("an archive: Extract, not Contents", names(["archive"]).slice(0, 2), ["Extract", "Checksum SHA-256/SHA-1/MD5"]);
eq("Merge needs the other files: never offered", names(["pdf"]).includes("Merge"), false);
eq("folders: ZIP and Cloud, as one folder's tiles; Open makes nothing", names(["folder", "folder"]), ["ZIP", "Cloud Send to gdrive"]);
eq("a text or nothing: none", [names(["image", "text"]), names([])], [[], []]);
eq("an offered action is face-shaped, the menu's too", Batch.offer(["image"]).filter(a => a.label === "Ready to share" || a.label === "Shrink").map(a => [a.icon, a.choices]),
   [["compress", []], ["ios_share", []]]);

done();
