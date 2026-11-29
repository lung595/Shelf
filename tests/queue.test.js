// core/Queue.js: the paste queue mode. Pastes give the copies in order, the counter, the end of the
// mode, a copy while it is on, cancel, an entry that leaves, and secrets kept masked. The "secrets"
// are made-up strings shaped like tokens, built at run time.
// Run from the plugin root: gjs tests/queue.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Queue = load("Queue.js");
const clip = (id, title, kind) => ({ id, "kind": kind || "text", title, "plain": title });
const texts = q => q.items.map(it => it.text);

// --- the mode
let q = Queue.off();
eq("off: nothing to paste, no counter", [q.on, Queue.peek(q), Queue.counter(q)], [false, null, null]);
eq("off: a copy is not queued", Queue.add(q, clip(1, "a")), q);
q = Queue.start();
eq("on with nothing yet: no counter, a paste gives nothing and keeps the mode",
   [q.on, Queue.counter(q), Queue.next(q).item, Queue.next(q).queue.on], [true, null, null, true]);
q = Queue.add(q, clip(1, "first"));
q = Queue.add(q, clip(2, "second"));
q = Queue.add(q, clip(3, "third"));
eq("copies are appended in order", texts(q), ["first", "second", "third"]);
eq("counter before the first paste", Queue.counter(q), ["%1 of %2", 1, 3]);
let r = Queue.next(q);
eq("each paste gives the next one", [r.item.id, Queue.counter(r.queue)], [1, ["%1 of %2", 2, 3]]);
eq("next does not change the queue it was given", Queue.counter(q), ["%1 of %2", 1, 3]);
r = Queue.next(r.queue);
r.queue = Queue.add(r.queue, clip(4, "fourth"));
eq("a copy while on goes to the end", [texts(r.queue), Queue.counter(r.queue)], [["first", "second", "third", "fourth"], ["%1 of %2", 3, 4]]);
r = Queue.next(r.queue);
r = Queue.next(r.queue);
eq("the last paste gives the last copy and ends the mode", [r.item.id, r.queue.on, r.queue.items, Queue.counter(r.queue)], [4, false, [], null]);
eq("after the end, a paste gives nothing", Queue.next(r.queue).item, null);
eq("after the end, a copy is not queued", Queue.add(r.queue, clip(5, "e")).items, []);

// --- starting from ticked rows, repeats, cancel
q = Queue.start([clip(7, "b"), clip(5, "a"), clip(7, "b")]);
eq("start: ticked rows in tick order, once each", [q.on, q.items.map(it => it.id)], [true, [7, 5]]);
eq("a copy of an entry already queued is not queued again (the queue's own paste)", Queue.add(Queue.next(q).queue, clip(7, "b")).items.length, 2);
eq("cancel: the mode ends and forgets its items", Queue.cancel(q), { "on": false, "items": [], "at": 0 });

// --- an entry that leaves before its paste
q = Queue.start([clip(1, "a"), clip(2, "b"), clip(3, "c")]);
eq("drop: a waiting entry goes", texts(Queue.drop(q, 2)), ["a", "c"]);
eq("drop: an unknown id changes nothing", Queue.drop(q, 9), q);
r = Queue.next(q);
eq("drop: one already given stays counted", Queue.drop(r.queue, 1), r.queue);
eq("drop: the next one goes, the counter follows", Queue.counter(Queue.drop(r.queue, 2)), ["%1 of %2", 2, 2]);
eq("drop: the last one left to give ends the mode", Queue.drop(Queue.next(r.queue).queue, 3).on, false);
eq("drop: the only entry of a fresh queue keeps the mode on", Queue.drop(Queue.start([clip(1, "a")]), 1), { "on": true, "items": [], "at": 0 });

// --- secrets stay masked
const token = "ghp_" + "a1B2c3D4e5F6g7H8i9J0".repeat(2);
const otp = String(400000 + 82916);
q = Queue.start([clip(1, token), clip(2, otp, "otp"), clip(3, "plain note"), clip(4, "ghp_x", "secret"),
                 { "id": "s0", "type": "github", "label": "GitHub token", "masked": "gh********3f" }]);
eq("a token copied as text is masked", q.items[0], { "id": 1, "kind": "text", "secret": true, "text": "gh********" + token.slice(-2) });
eq("a 2FA code is hidden whole", [q.items[1].secret, q.items[1].text], [true, "******"]);
eq("a plain text shows as it is", [q.items[2].secret, q.items[2].text], [false, "plain note"]);
eq("a secret row is masked", [q.items[3].secret, q.items[3].text], [true, "********"]);
eq("a Secrets row keeps its own mask", q.items[4], { "id": "s0", "kind": "secret", "secret": true, "text": "gh********3f" });
eq("no item holds a secret's text", JSON.stringify(q).includes(token) || JSON.stringify(q).includes(otp) || JSON.stringify(q).includes("ghp_x"), false);
eq("a 6-digit 2FA code copied as text is hidden", Queue.item(clip(9, "193746")).text, "******");
eq("a shelf item shows its name", Queue.item({ "id": "i1", "kind": "pdf", "name": "devis.pdf", "path": "/x/devis.pdf" }).text, "devis.pdf");

// --- the queue's own paste coming back as a new entry
const given = Queue.mark(Queue.item(clip(7, "b")), 1000);
eq("echo: the copy of the item just given, under a new id", Queue.echo(given, clip(12, "b"), 3000), true);
eq("echo: another text is a new copy", Queue.echo(given, clip(12, "c"), 3000), false);
eq("echo: the same text 5 s later is a new copy", Queue.echo(given, clip(12, "b"), 6000), false);
eq("echo: nothing given, nothing echoed", Queue.echo(null, clip(12, "b"), 3000), false);
eq("echo: a secret's copy is known by its mask", Queue.echo(Queue.mark(Queue.item(clip(1, token)), 0), clip(2, token), 10), true);
eq("echo: the mark holds no secret", JSON.stringify(Queue.mark(Queue.item(clip(1, token)), 0)).includes(token), false);

done();
