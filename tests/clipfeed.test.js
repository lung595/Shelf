// Pure logic of core/Feed.js: entries turned into rows, pinned first, the names given to pinned
// entries, base64 decoding, and the
// thumbnail queue that keeps at most two getEntry in flight. Every entry is made up.
// Run from the plugin root: gjs tests/clipfeed.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Feed = load("Feed.js");

// --- rows ---------------------------------------------------------------------------
const text = { id: 1, isImage: false, mimeType: "text/plain", pinned: false, preview: "https://example.org", size: 19, timestamp: 5 };
const image = { id: 2, isImage: true, mimeType: "image/png", pinned: true, preview: "[[ image 2 MiB png 1920x1080 ]]", size: 2097152 };
eq("a text row takes its kind from the preview", [Feed.fields(text).kind, Feed.fields(text).title, Feed.fields(text).size], ["link", "https://example.org", "19 B"]);
eq("an image row reads size and pixels from its preview", [Feed.fields(image).kind, Feed.fields(image).title, Feed.fields(image).size, Feed.fields(image).pixels, Feed.fields(image).sub],
   ["image", "", "2 MiB", "1920×1080", "PNG · 2 MiB · 1920×1080"]);
eq("a text is tagged with its language; a link, code, a few words and a picture are not", [
    Feed.fields({ id: 7, preview: "Please restart the service before you apply the update, otherwise nothing changes." }).lang,
    Feed.fields({ id: 7, preview: "Merci de redémarrer le service avant d'appliquer la mise à jour." }).lang,
    Feed.fields(text).lang, Feed.fields(image).lang, Feed.fields({ id: 7, preview: "just three words" }).lang,
    Feed.fields({ id: 7, preview: "ghp_abcdefghijklmnopqrstuvwxyzABCDEFGHIJ is the token you asked for yesterday" }).lang,
    Feed.row({ id: 7, preview: "" }).lang], ["en", "fr", "", "", "", "", ""]);
eq("a hex colour tints its row", Feed.fields({ id: 3, preview: "#FDB975" }).tint, "#FDB975");
eq("an rgb() colour tints as hex", Feed.fields({ id: 3, preview: "rgb(1, 2, 3)" }).tint, "#010203");
eq("an hsl() colour tints as hex", Feed.fields({ id: 3, preview: "hsl(0, 100%, 50%)" }).tint, "#FF0000");
eq("a CSS alpha is dropped (QML reads 8 digits as #AARRGGBB)", [Feed.fields({ id: 3, preview: "#11223380" }).tint, Feed.fields({ id: 3, preview: "rgba(1, 2, 3, 0.5)" }).tint], ["#112233", "#010203"]);
eq("a full row carries every role and no lazy field", [Feed.row(text).src, Feed.row(text).hue, Feed.row(text).pinned, "missing" in Feed.row(text)], ["", "", false, true]);
eq("a refetch leaves the lazy fields alone", ["src", "hue"].filter(k => k in Feed.fields(image)), []);
const e = (id, pinned) => ({ id, pinned });
eq("pinned first, each group in the backend's order, once per id",
   Feed.order([e(1), e(2, true), e(3), e(4, true), e(3), e(2, true)]).map(x => x.id), [2, 4, 1, 3]);

// --- is:<type> -----------------------------------------------------------------------------
const f = Feed.filter;
eq("a plain search is left whole", [f("note 1"), f("  this is:link  ")], [{ type: "", kind: "", words: "note 1", label: "" }, { type: "", kind: "", words: "this is:link", label: "" }]);
eq("the backend's types", [f("is:image"), f("IS:Long  foo bar"), f("is:texte x")],
   [{ type: "image", kind: "", words: "", label: "Image" }, { type: "long_text", kind: "", words: "foo bar", label: "Long text" }, { type: "text", kind: "", words: "x", label: "Text" }]);
eq("Shelf's kinds, French names too", [f("is:link github").kind, f("is:lien").kind, f("is:couleur").kind, f("is:code").kind, f("is:chemin").label], ["link", "link", "color", "code", "Path"]);
eq("an unknown name, a glued word or the switch off: no filter", [f("is:nope x").words, f("is:linkx").kind, f("is:constructor").label, f("is:link x", false).words], ["is:nope x", "", "", "is:link x"]);
const said = preview => ({ id: 9, preview });
eq("a kind keeps its rows only; no kind keeps all", [Feed.passes(said("https://a.org"), f("is:link")), Feed.passes(said("hello"), f("is:link")), Feed.passes(said("hello"), f("hello")), Feed.passes(said("#fff"), f("is:color"))], [true, false, true, true]);
eq("is:code: a text shown as code, not a plain sentence", [Feed.passes(said("def f():\n    pass"), f("is:code")), Feed.passes(said("hello there"), f("is:code"))], [true, false]);
eq("a text's whole text makes it a note; a note, another kind or plain prose stay", [Feed.whole("text", "# Notes\n\nWe moved the **release** to Friday.\n- review"), Feed.whole("markdown", "x"), Feed.whole("command", "# a\n- b **c**\n\nsome words here now"), Feed.whole("text", "hello there"), Feed.whole("text", undefined)],
   ["markdown", "markdown", "command", "text", "text"]);
eq("is:md and is:markdown keep the notes", [f("is:md").kind, f("is:markdown").label, Feed.passes(said("- [ ] buy milk\n- [x] call"), f("is:md")), Feed.passes(said("hello there"), f("is:md"))], ["markdown", "Markdown", true, false]);
eq("a row its whole text made a note shows under is:md, never under is:code, as Clear N matching counts it", [Feed.passes(said("hello there"), f("is:md"), true), Feed.passes(said("def f():\n    pass"), f("is:code"), true), Feed.passes(said("def f():\n    pass"), f(""), true)], [true, false, true]);

// --- names of pinned entries ------------------------------------------------------------
eq("a pinned entry can be named; one not pinned, a held secret, a masked one cannot",
   [{ id: 1, kind: "text", pinned: true }, { id: 1, kind: "text", pinned: false }, { id: -1, kind: "text", pinned: true }, { id: 1, kind: "secret", pinned: true }, { id: 1, kind: "otp", pinned: true }].map(Feed.nameable),
   [true, false, false, false, false]);
const one = Feed.named({}, 7, "  adresse\n ");
eq("a name is one trimmed line", one, { "7": "adresse" });
eq("60 characters at most", Feed.named({}, 7, "n".repeat(80))[7].length, 60);
eq("the same name changes nothing; a blank one drops it", [Feed.named(one, 7, "adresse") === one, Feed.named(one, 7, "  "), Feed.named(one, 8, "") === one], [true, {}, true]);
eq("a new name leaves the old object alone", [Feed.named(one, 8, "signature"), one], [{ "7": "adresse", "8": "signature" }, { "7": "adresse" }]);
eq("the search finds a name, case aside; no query, no id", [Feed.byName({ "7": "Adresse", "8": "signature" }, " adr "), Feed.byName({ "7": "Adresse" }, ""), Feed.byName({ "7": "Adresse" }, "zz")], [[7], [], []]);
const both = { "7": "adresse", "8": "signature" };
eq("an entry no longer pinned loses its name", Feed.pruned(both, [{ id: 7, pinned: true }, { id: 8, pinned: false }], false), { "7": "adresse" });
eq("an entry not loaded keeps its name, unless every entry is loaded", [Feed.pruned(both, [{ id: 7, pinned: true }], false) === both, Feed.pruned(both, [{ id: 7, pinned: true }], true)], [true, { "7": "adresse" }]);
eq("the state file's names: ids and non-blank strings only", [Feed.names({ "7": "adresse", "x": "y", "8": 3, "9": " " }), Feed.names(null), Feed.names("text")], [{ "7": "adresse" }, {}, {}]);
eq("a row starts without a name", Feed.row(text).label, "");

// --- base64 -------------------------------------------------------------------------
eq("ascii", Feed.decodeText("aGVsbG8gd29ybGQ="), "hello world");
eq("UTF-8 with accents", Feed.decodeText("aMOpbGzDtA=="), "héllô");
eq("line breaks in the base64 are skipped", Feed.decodeText("aGVs\nbG8="), "hello");
eq("not base64: given back as is", Feed.decodeText("not*base64"), "not*base64");
eq("empty", Feed.decodeText(""), "");
eq("an entry's text: decoded", Feed.entryText({ "data": "aGVsbG8=", "preview": "hello", "isImage": false }), "hello");
eq("a picture, a file DMS keeps as its bytes, no entry: no text", [Feed.entryText({ "data": "aGVsbG8=", "isImage": true }),
   Feed.entryText({ "data": "AAAAJGZ0eXA=", "preview": "[[ file clip.mp4 ]]", "mimeType": "text/uri-list", "isImage": false }), Feed.entryText(null)], ["", "", ""]);
eq("latin-1 bytes stay as bytes", Feed.decodeText("6Q=="), "é");
const big = "x".repeat(20000);
eq("long text decodes in chunks", Feed.decodeText(imports.gi.GLib.base64_encode(new TextEncoder().encode(big))), big);

// --- thumbnail queue --------------------------------------------------------------------
let q = Feed.queue();
[1, 2, 3].forEach(id => Feed.request(q, id));
eq("two start at once", Feed.take(q, 2), [1, 2]);
eq("the third waits", [Feed.take(q, 2), q.queue], [[], [3]]);
Feed.request(q, 1);
eq("asking again for a flying id adds nothing", q.queue, [3]);
Feed.cancel(q, 3);
Feed.cancel(q, 1);
eq("a queued cancel leaves the queue; a flying one keeps its slot", [q.queue, q.flying], [[], [1, 2]]);
eq("the cancelled answer is dropped", Feed.land(q, 1), false);
eq("a wanted answer is kept", Feed.land(q, 2), true);
Feed.request(q, 5);
eq("a freed slot takes the next", Feed.take(q, 2), [5]);
Feed.cancel(q, 5);
Feed.request(q, 5);
eq("asked again before its answer: wanted again", Feed.land(q, 5), true);

// Scrolling through 100 image rows: each row asks when it shows, cancels when it hides,
// answers come back a few ticks later. Never more than 2 in flight.
q = Feed.queue();
let flying = [], most = 0, sent = 0, kept = 0, shown = new Set();
for (let tick = 0; tick < 300; tick++) {
    const top = Math.min(92, Math.floor(tick / 2));
    for (let id = 0; id < 100; id++) {
        const visible = id >= top && id < top + 8;
        if (visible !== shown.has(id))
            visible ? (shown.add(id), Feed.request(q, id)) : (shown.delete(id), Feed.cancel(q, id));
    }
    const start = Feed.take(q, 2);
    sent += start.length;
    flying = flying.concat(start.map(id => ({ id, at: tick + 3 })));
    most = Math.max(most, q.flying.length);
    flying.filter(f => f.at === tick).forEach(f => kept += Feed.land(q, f.id) ? 1 : 0);
    flying = flying.filter(f => f.at !== tick);
}
eq("scrolling 100 image rows keeps at most 2 in flight", most, 2);
eq("every row on screen at the end got its picture", [q.flying.length, q.queue.length, kept >= 8, sent < 200], [0, 0, true, true]);

done();
