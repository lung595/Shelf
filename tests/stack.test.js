// core/Stack.js: ticks by id across reorders and removals, the sweep over a run of rows, what a
// stack of kinds can do together, the ZIP and PDF merge command lines, the join and the drag
// data. Made-up paths only.
// Run from the plugin root: gjs tests/stack.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Stack = load("Stack.js");
const file = (id, kind, path, more) => Object.assign({ id, kind, "name": path.slice(path.lastIndexOf("/") + 1), path, "missing": false }, more || {});
const clip = (id, kind, title) => ({ id, kind, title, "plain": title });
const ids = rows => Stack.actions(rows).map(a => a.id);

// --- ticks
let t = [];
t = Stack.toggle(t, "b");
t = Stack.toggle(t, "a");
t = Stack.toggle(t, "c");
eq("toggle: ticks keep their order", t, ["b", "a", "c"]);
eq("toggle: a second tick unticks", Stack.toggle(t, "a"), ["b", "c"]);
eq("toggle: does not change the list it was given", t, ["b", "a", "c"]);
const rows = [file("a", "pdf", "/x/a.pdf"), file("b", "pdf", "/x/b.pdf"), file("c", "pdf", "/x/c.pdf")];
eq("picked: tick order, not list order", Stack.picked(t, rows).map(r => r.id), ["b", "a", "c"]);
eq("reorder: the same ticks", Stack.picked(t, rows.slice().reverse()).map(r => r.id), ["b", "a", "c"]);
eq("prune: an id that left is dropped", Stack.prune(t, rows.filter(r => r.id !== "a")), ["b", "c"]);
eq("prune: nothing left", Stack.prune(t, []), []);
eq("ids: numbers (clipboard) and strings (shelf) are not mixed up", Stack.prune([1, "1"], [{ "id": 1 }]), [1]);

// --- sweep: hold a row, then move over the others
const five = ["a", "b", "c", "d", "e"];
eq("sweep: held still, the row it started on", Stack.sweep([], five, 2, 2), ["c"]);
eq("sweep: down, every row on the way", Stack.sweep([], five, 1, 3), ["b", "c", "d"]);
eq("sweep: up, in the order it went", Stack.sweep([], five, 3, 1), ["d", "c", "b"]);
eq("sweep: on top of the rows ticked before", Stack.sweep(["e"], five, 1, 2), ["e", "b", "c"]);
eq("sweep: a row ticked before is not ticked twice", Stack.sweep(["c"], five, 1, 3), ["c", "b", "d"]);
eq("sweep: moving back unticks only what it added", Stack.sweep(["c"], five, 1, 1), ["c", "b"]);
eq("sweep: back past the start, the other way", Stack.sweep(["e"], five, 2, 0), ["e", "c", "b", "a"]);
eq("sweep: a row the search hides is left out", Stack.sweep([], ["a", null, "c"], 0, 2), ["a", "c"]);
eq("sweep: past the last row stops at it", Stack.sweep([], five, 3, 99), ["d", "e"]);
eq("sweep: above the first row stops at it", Stack.sweep([], five, 1, -1), ["b", "a"]);
eq("sweep: no rows, the ticks before", Stack.sweep(["x"], [], 0, 0), ["x"]);
const before = ["e"];
Stack.sweep(before, five, 0, 4);
eq("sweep: does not change the ticks it was given", before, ["e"]);

// --- Ctrl+A: every row shown, then none
eq("tickAll: ticks every shown row after the ticks there were", Stack.tickAll(["x"], ["a", "b"]), ["x", "a", "b"]);
eq("tickAll: a row ticked already keeps its place", Stack.tickAll(["b"], ["a", "b"]), ["b", "a"]);
eq("tickAll: every shown row ticked, unticks them and keeps the others", Stack.tickAll(["x", "a", "b"], ["a", "b"]), ["x"]);
eq("tickAll: no row shown, the ticks as they were", Stack.tickAll(["x"], []), ["x"]);

// --- Home, End, Page Up, Page Down over the rows the search keeps
const kept = [0, 2, 3, 5, 8];
eq("page: Home and End go to the first and last kept row", [Stack.page(kept, 3, -1, Infinity), Stack.page(kept, 3, 1, Infinity)], [0, 8]);
eq("page: a page down and up, n kept rows away", [Stack.page(kept, 0, 1, 2), Stack.page(kept, 8, -1, 3)], [3, 2]);
eq("page: never past the ends", [Stack.page(kept, 5, 1, 10), Stack.page(kept, 2, -1, 10)], [8, 0]);
eq("page: from a hidden row, counted from its neighbours", [Stack.page(kept, 4, 1, 1), Stack.page(kept, 4, -1, 1)], [5, 3]);
eq("page: no kept row, stays put", Stack.page([], 3, 1, 5), 3);

// --- what a stack can do
eq("nothing ticked: nothing", ids([]), []);
eq("one file: drag and ZIP", ids([rows[0]]), ["drag", "zip"]);
eq("PDFs: drag, ZIP, merge and rename", ids(rows), ["drag", "zip", "merge", "rename"]);
eq("one PDF: no merge", Stack.allowed("merge", [rows[0]]), false);
eq("files and a folder: drag, ZIP and rename", ids([file("p", "image", "/x/p.png"), file("f", "folder", "/x/dir"), rows[0]]), ["drag", "zip", "rename"]);
eq("a PDF and a picture: no merge", Stack.allowed("merge", [rows[0], file("p", "image", "/x/p.png")]), false);
eq("a missing file: drag, and rename for the one that is there", ids([rows[0], file("m", "pdf", "/x/m.pdf", { "missing": true })]), ["drag", "rename"]);
eq("only missing files, or a single file: no rename", [Stack.allowed("rename", [file("m", "pdf", "/x/m.pdf", { "missing": true }), file("n", "pdf", "/x/n.pdf", { "missing": true })]), Stack.allowed("rename", [rows[0]])], [false, false]);
eq("two files with the same name: no ZIP (7z refuses them)", ids([file("a", "doc", "/x/notes.txt"), file("b", "doc", "/y/notes.txt")]), ["drag", "compare", "rename"]);
eq("a PDF named like a file in another folder", ids([file("a", "pdf", "/x/a.pdf"), file("b", "pdf", "/y/a.pdf")]), ["drag", "merge", "rename"]);
const texts = [clip(1, "text", "hello"), clip(2, "link", "https://example.org"), clip(3, "json", "{}")];
eq("texts: drag and join", ids(texts), ["drag", "join"]);
eq("one text: drag only", ids([texts[0]]), ["drag"]);
eq("a text and a clipboard picture: drag only", ids([texts[0], clip(4, "image", "")]), ["drag"]);
eq("a text and a file: drag, and rename for the file", ids([texts[0], rows[0]]), ["drag", "rename"]);
eq("a dropped text has its file: ZIP, join and rename", ids([file("t", "text", "/c/dms-shelf/t1.txt"), file("u", "link", "/c/dms-shelf/t2.txt")]), ["drag", "zip", "join", "compare", "rename"]);
eq("a secret never joins", [Stack.allowed("join", [texts[0], clip(5, "secret", "x")]), Stack.allowed("join", [texts[0], clip(6, "otp", "1")]),
                             Stack.allowed("join", [texts[0], { "id": "s0", "type": "github", "masked": "gh********3f" }])], [false, false, false]);
eq("two texts: drag, join and compare", ids(texts.slice(0, 2)), ["drag", "join", "compare"]);
eq("compare: exactly two", [Stack.allowed("compare", texts), Stack.allowed("compare", [texts[0]])], [false, false]);
eq("compare: two text files on the shelf, or a text and one", [ids([file("a", "file", "/x/a.py"), file("b", "doc", "/x/b.md")]), Stack.allowed("compare", [texts[0], file("c", "file", "/x/c.log")])],
   [["drag", "zip", "compare", "rename"], true]);
eq("compare: never a PDF, a picture, an office file, a folder or a missing file", [rows.slice(0, 2), [texts[0], file("p", "image", "/x/p.png")], [texts[0], file("w", "doc", "/x/w.docx")],
                                                                                   [texts[0], file("f", "folder", "/x/notes.txt")], [texts[0], file("m", "doc", "/x/m.txt", { "missing": true })]].map(r => Stack.allowed("compare", r)), [false, false, false, false, false]);
eq("compare: never a secret", [Stack.allowed("compare", [texts[0], clip(5, "secret", "x")]), Stack.allowed("compare", [texts[0], { "id": "s0", "type": "github", "masked": "gh********3f" }])], [false, false]);
eq("an unknown action", Stack.allowed("print", rows), false);
eq("labels for the face", Stack.actions(rows).map(a => a.label), ["Drag all", "ZIP", "Merge PDFs", "Rename…"]);

// --- ZIP
const zip = Stack.job("zip", [file("p", "image", "/x/p.png"), file("f", "folder", "/y/My dir"), file("q", "doc", "/z/-rf.txt")]);
eq("zip: first path is the input, the rest in tick order", [zip.input, zip.opts], ["/x/p.png", { "with": ["/y/My dir", "/z/-rf.txt"] }]);
eq("zip: 7z argv, -- before every name", zip.choice.argv(zip.input, "/c/jobs/1", zip.opts),
   ["7z", "a", "-bsp1", "-bso0", "-tzip", "-spd", "--", "/c/jobs/1/Shelf.zip", "/x/p.png", "/y/My dir", "/z/-rf.txt"]);
eq("zip: several make Shelf.zip", zip.choice.out(zip.input, "/c/jobs/1", zip.opts), "/c/jobs/1/Shelf.zip");
const one = Stack.job("zip", [file("f", "folder", "/y/photos")]);
eq("zip: one keeps its name", one.choice.out(one.input, "/c/jobs/2", one.opts), "/c/jobs/2/photos.zip");
eq("zip: a relative name gets ./", Stack.zip.argv("-x", "out", { "with": ["@list"] }).slice(-3), ["./out/Shelf.zip", "./-x", "./@list"]);
eq("zip: progress read by the 7z parser, needs 7z", [zip.choice.parser, zip.choice.tool, zip.choice.pkg, zip.choice.probe], ["7z", "7z", "7zip", false]);
eq("zip: refused when not allowed", [Stack.job("zip", []), Stack.job("zip", texts), Stack.job("drag", rows), Stack.job("join", texts)], [null, null, null, null]);

// --- PDF merge
const merged = Stack.job("merge", Stack.picked(["c", "a"], rows));
eq("merge: tick order", [merged.input, merged.opts], ["/x/c.pdf", { "with": ["/x/a.pdf"] }]);
eq("merge: qpdf argv", merged.choice.argv(merged.input, "/c/jobs/3", merged.opts), ["qpdf", "--empty", "--pages", "/x/c.pdf", "/x/a.pdf", "--", "/c/jobs/3/c-merged.pdf"]);
eq("merge: a name starting with a dash gets ./", Stack.merge.argv("-a.pdf", "o", { "with": ["--b.pdf"] }), ["qpdf", "--empty", "--pages", "./-a.pdf", "./--b.pdf", "--", "./o/-a-merged.pdf"]);
eq("merge: needs qpdf", [merged.choice.tool, merged.choice.pkg], ["qpdf", "qpdf"]);
eq("merge: refused under two PDFs", Stack.job("merge", [rows[0]]), null);

// --- join and drag
eq("join: a newline between, tick order", Stack.join(["b", "a", "c"]), "b\na\nc");
eq("join: one trailing line break per text goes", Stack.join(["one\n", "two\r\n", "three\n\n"]), "one\ntwo\nthree\n");
eq("join: empty texts stay as empty lines", Stack.join(["a", "", "b"]), "a\n\nb");
eq("drag: files as a uri-list, encoded", Stack.mime([file("a", "pdf", "/x/a #1.pdf"), file("b", "folder", "/y/b")], [], ""),
   { "text/uri-list": "file:///x/a%20%231.pdf\r\nfile:///y/b\r\n", "x-special/gnome-copied-files": "copy\nfile:///x/a%20%231.pdf\nfile:///y/b" });
eq("drag: texts as one text", Stack.mime(texts, ["one", "two"], ""), { "text/plain": "one\ntwo" });
eq("drag: a missing file is left out", Object.keys(Stack.mime([file("m", "pdf", "/x/m.pdf", { "missing": true })], [], "")), []);
eq("drag: the portal key rides along", Stack.mime([rows[0]], [], "k1")["application/vnd.portal.filetransfer"], "k1");

// --- search: the rows the face shows, and where the arrows go among them
const titles = ["capture-island.png", "devis-2026.pdf", "Rapport.docx", "notes.txt"];
eq("kept: nothing typed, every row", Stack.kept(titles, "", false), [0, 1, 2, 3]);
eq("kept: titles holding the words, case aside", Stack.kept(titles, "RAPP", false), [2]);
eq("kept: the backend searched, every row it gave", Stack.kept(titles, "zz", true), [0, 1, 2, 3]);
eq("kept: nothing matches", Stack.kept(titles, "zz", false), []);
eq("step: down to the next kept row, over hidden ones", Stack.step([0, 2, 3], 0, 1), 2);
eq("step: up to the kept row before", Stack.step([0, 2, 3], 3, -1), 2);
eq("step: past the last kept row stays", Stack.step([0, 2], 2, 1), 2);
eq("step: from a hidden row, the next kept one", Stack.step([2], 0, 1), 2);
eq("step: no kept row stays", Stack.step([], 1, 1), 1);

done();
