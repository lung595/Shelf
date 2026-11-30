// Pure logic of core/Ocr.js: which rows are read (a picture of a real tab, never a held secret,
// a vanished file or a made-up row), tesseract's fixed argv, its TSV turned into words and lines
// in reading order, where a box lands on the picture as drawn (fit, letterbox, scale), the word
// under or nearest to the pointer, the text and highlight of a selection, the links, addresses
// and phone numbers among the words, and the words a search finds. The TSV is
// hand-made: no picture was read. Run from the plugin root: gjs tests/ocr.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const Ocr = load("Ocr.js");
const Peek = load("Peek.js");
const Catalogue = load("Catalogue.js");

// --- which rows --------------------------------------------------------------------------
const shelfRow = over => Object.assign({ "id": "i1", "kind": "image", "name": "shot.png", "path": "/h/shot.png", "size": 4096, "missing": false }, over);
eq("a shelf picture is read from its own file", Ocr.wants("shelf", shelfRow()), { "key": "shelf|i1|/h/shot.png", "id": "i1", "path": "/h/shot.png" });
eq("every format tesseract reads, any case", ["a.PNG", "a.jpg", "a.jpeg", "a.webp", "a.bmp", "a.gif", "a.tif", "a.tiff", "a.pnm"].map(n => Ocr.wants("shelf", shelfRow({ "name": n })) !== null), [true, true, true, true, true, true, true, true, true]);
eq("a format it cannot read is left alone", ["a.svg", "a.avif", "a.heic", "a.ico", "noext"].map(n => Ocr.wants("shelf", shelfRow({ "name": n }))), [null, null, null, null, null]);
eq("not a picture, a vanished file, a relative path, a picture over 25 MiB: never read",
   [{ "kind": "pdf" }, { "missing": true }, { "path": "shot.png" }, { "size": Ocr.most.file + 1 }].map(o => Ocr.wants("shelf", shelfRow(o))), [null, null, null, null]);
const png = "data:image/png;base64,AAAA";
const clipRow = over => Object.assign({ "id": 7, "kind": "image", "src": png, "missing": false }, over);
eq("a copied picture is read from the bytes its row holds", Ocr.wants("clip", clipRow()), { "key": "clip|7|", "id": 7, "path": "", "ext": "png" });
eq("its private copy takes the format's extension", [Ocr.wants("clip", clipRow({ "src": "data:image/jpeg;base64,AAAA" })).ext, Ocr.wants("clip", clipRow({ "src": "data:image/WEBP;base64,AAAA" })).ext], ["jpg", "webp"]);
eq("a held secret's row (negative id), a text row, a picture not loaded, an unknown format, one too large: never read",
   [clipRow({ "id": -1 }), clipRow({ "kind": "secret" }), clipRow({ "kind": "text" }), clipRow({ "src": "" }), clipRow({ "src": "data:image/svg+xml;base64,AAAA" }),
    clipRow({ "src": "data:text/plain;base64,AAAA" }), clipRow({ "src": png + "A".repeat(Ocr.most.file * 4 / 3) })].map(r => Ocr.wants("clip", r)), [null, null, null, null, null, null, null]);
eq("a made-up row (no real tab) and no row: never read", [Ocr.wants("", shelfRow()), Ocr.wants("", clipRow()), Ocr.wants("shelf", null)], [null, null, null]);
eq("the bytes of a copied picture, out of its src", [Ocr.payload(png), Ocr.payload("file:///a.png"), Ocr.payload("")], ["AAAA", "", ""]);
eq("its private file's name says nothing of it", [Ocr.tempName(1700000000123, 4, "jpg"), Ocr.tempName("17x", 0, "../x")], ["ocr-1700000000123-4.jpg", "ocr-17-0.png"]);
eq("a key names its tab and row", [Ocr.owner(Ocr.key("shelf", "i1", "/a|b.png")), Ocr.owner(Ocr.key("clip", 7, ""))], [["shelf", "i1"], ["clip", "7"]]);

// --- argv --------------------------------------------------------------------------------
eq("tesseract: the picture, stdout, both languages, TSV", Ocr.argv("/h/-x $(rm) \"y\".png"), ["tesseract", "/h/-x $(rm) \"y\".png", "stdout", "-l", "fra+eng", "tsv"]);
eq("a path that could read as an option gets ./", Ocr.argv("-l.png")[1], "./-l.png");
eq("the languages set are read; anything odd is French and English", [Ocr.argv("/a.png", "deu+eng")[4], Ocr.argv("/a.png", "x; rm")[4], Ocr.argv("/a.png", "-l")[4]], ["deu+eng", "fra+eng", "fra+eng"]);
eq("Install brings the languages set with tesseract, nothing with another package", [Catalogue.extras(Catalogue.pkgs.tesseract), Catalogue.extras(Catalogue.pkgs.tesseract, "deu+eng"), Catalogue.extras("qpdf", "deu")], [["tesseract-langpack-fra", "tesseract-langpack-eng"], ["tesseract-langpack-deu", "tesseract-langpack-eng"], []]);

// --- the TSV -----------------------------------------------------------------------------
const tsv = (...rows) => ["level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext"].concat(rows.map(r => r.join("\t"))).join("\n") + "\n";
const page = tsv(
    [1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""],
    [2, 1, 1, 0, 0, 0, 20, 20, 180, 50, -1, ""],
    [3, 1, 1, 1, 0, 0, 20, 20, 180, 50, -1, ""],
    [4, 1, 1, 1, 1, 0, 20, 20, 130, 20, -1, ""],
    [5, 1, 1, 1, 1, 1, 20, 20, 60, 20, 96.5, "Hello"],
    [5, 1, 1, 1, 1, 2, 90, 22, 60, 20, 91, "world"],
    [4, 1, 1, 1, 2, 0, 20, 50, 180, 20, -1, ""],
    [5, 1, 1, 1, 2, 1, 20, 50, 70, 20, 88, "second"],
    [5, 1, 1, 1, 2, 2, 100, 50, 40, 20, 12, "l1ne"],
    [5, 1, 1, 1, 2, 3, 150, 50, 50, 20, 80, "here"],
    [5, 1, 1, 1, 2, 4, 210, 50, 10, 20, 95, " "],
    [2, 1, 2, 0, 0, 0, 20, 120, 100, 20, -1, ""],
    [5, 1, 2, 1, 1, 1, 20, 120, 60, 20, 90, "Total:"],
    [5, 1, 2, 1, 1, 2, 90, 120, 30, 20, 90, "42"],
    [5, 2, 1, 1, 1, 1, 0, 0, 50, 20, 99, "other-page"]);
const scan = Ocr.parse(page);
eq("the page's size, in the picture's own pixels", [scan.width, scan.height], [400, 200]);
eq("the words in reading order; empty, unsure and other-page ones left out", scan.words.map(w => w.text), ["Hello", "world", "second", "here", "Total:", "42"]);
eq("each word keeps its box and its line", scan.words[1], { "x": 90, "y": 22, "w": 60, "h": 20, "text": "world", "line": 0 });
eq("each line: its first and last word, the box around them, its block", scan.lines,
   [{ "from": 0, "to": 1, "x": 20, "y": 20, "w": 130, "h": 22, "block": "1" }, { "from": 2, "to": 3, "x": 20, "y": 50, "w": 180, "h": 20, "block": "1" }, { "from": 4, "to": 5, "x": 20, "y": 120, "w": 100, "h": 20, "block": "2" }]);
eq("Windows line ends and a missing last newline", Ocr.parse(page.replace(/\n/g, "\r\n").trimEnd()).words.map(w => w.text), scan.words.map(w => w.text));
eq("nothing read: no words, no size", [Ocr.parse(""), Ocr.parse(null), Ocr.parse("garbage\nmore")].map(s => [s.width, s.height, s.words.length, s.lines.length]), [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]);
eq("no page line: the words' own extent", (s => [s.width, s.height])(Ocr.parse(tsv([5, 1, 1, 1, 1, 1, 20, 30, 60, 20, 90, "lone"]))), [80, 50]);
eq("a box without a size or out of the page is not a word", Ocr.parse(tsv([5, 1, 1, 1, 1, 1, 20, 30, 0, 20, 90, "flat"], [5, 1, 1, 1, 1, 2, -4, 30, 10, 20, 90, "out"], [5, 1, 1, 1, 1, 3, "x", 30, 10, 20, 90, "odd"])).words, []);
eq("at most 3000 words are laid out", Ocr.parse(tsv(...Array.from({ "length": Ocr.most.words + 50 }, (_, i) => [5, 1, 1, 1, 1, i + 1, i, 0, 1, 10, 90, "w"]))).words.length, Ocr.most.words);

// --- the picture as drawn ----------------------------------------------------------------
eq("a view of the same shape: the page fills it", Ocr.fit(400, 200, 200, 100), { "x": 0, "y": 0, "w": 200, "h": 100, "scale": 0.5 });
eq("a wider view: bands left and right", Ocr.fit(400, 200, 600, 100), { "x": 200, "y": 0, "w": 200, "h": 100, "scale": 0.5 });
eq("a taller view: bands above and under", Ocr.fit(400, 200, 800, 1000), { "x": 0, "y": 300, "w": 800, "h": 400, "scale": 2 });
eq("no page or no view: nothing, and no division by zero", [Ocr.fit(0, 0, 100, 100), Ocr.fit(400, 200, 0, 100)], [{ "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0 }, { "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0 }]);
const at = Ocr.fit(400, 200, 600, 100);
eq("a word box lands on the picture as drawn", Ocr.place(scan.words[0], at), { "x": 210, "y": 10, "w": 30, "h": 10 });
eq("a point of the view, back on the page", [Ocr.toPage(210, 10, at), Ocr.toPage(0, 0, at), Ocr.toPage(5, 5, Ocr.fit(0, 0, 9, 9))], [{ "x": 20, "y": 20 }, { "x": -400, "y": 0 }, { "x": -1, "y": -1 }]);

// --- the pointer -------------------------------------------------------------------------
eq("the word under the pointer", [Ocr.wordAt(scan, 25, 25, 0), Ocr.wordAt(scan, 160, 60, 0), Ocr.wordAt(scan, 100, 130, 0)], [0, 3, 5]);
eq("between two words, beside the text, on an unsure word: none", [Ocr.wordAt(scan, 85, 30, 0), Ocr.wordAt(scan, 300, 30, 0), Ocr.wordAt(scan, 120, 60, 0)], [-1, -1, -1]);
eq("a little slack around a box", [Ocr.wordAt(scan, 17, 30, 4), Ocr.wordAt(scan, 15, 30, 4)], [0, -1]);
eq("the nearest word, wherever the pointer is", [Ocr.near(scan, 0, 0), Ocr.near(scan, 399, 199), Ocr.near(scan, 130, 60)], [0, 5, 3]);
// (170, 43): 20 px right of "world" and 1 px under it, 7 px above "here", which is right under the pointer
eq("beside a short line, that line's last word wins over a closer word of the next line", Ocr.near(scan, 170, 43), 1);
eq("no words: none", [Ocr.near(Ocr.parse(""), 5, 5), Ocr.wordAt(Ocr.parse(""), 5, 5, 2)], [-1, -1]);
eq("a word's block, for a click: every line of it", [Ocr.blockOf(scan, 0), Ocr.blockOf(scan, 3), Ocr.blockOf(scan, 4), Ocr.blockOf(scan, 99)], [[0, 3], [0, 3], [4, 5], [-1, -1]]);
eq("a caret: the nearest word and the letters before the point", [Ocr.caret(scan, scan.words[0].x, scan.words[0].y), Ocr.caret(scan, scan.words[0].x + scan.words[0].w, scan.words[0].y), Ocr.caret(Ocr.parse(""), 5, 5)].map(c => [c.word, c.at]), [[0, 0], [0, scan.words[0].text.length], [-1, 0]]);
eq("a selection between two carets, in any order, cuts its first and last word", (() => {
    const s = Ocr.span(scan, { "word": 1, "at": 3 }, { "word": 0, "at": 2 });
    return [s, Ocr.text(scan, s.lo, s.hi, s.lead, s.trail), Ocr.text(scan, 0, 1), Ocr.text(scan, 0, 0, 1, 1)];
})(), [{ "lo": 0, "hi": 1, "lead": 2, "trail": scan.words[1].text.length - 3 }, scan.words[0].text.slice(2) + " " + scan.words[1].text.slice(0, 3), scan.words[0].text + " " + scan.words[1].text, scan.words[0].text.slice(1, -1)]);
eq("a cut word is marked for the share of its letters kept", (() => {
    const w = scan.words[0], l = scan.lines[0], n = w.text.length;
    const m = Ocr.mark(scan, l, 0, 0, 1, 1);
    return [Math.round(m.x - w.x), Math.round(m.w)];
})(), [Math.round(scan.words[0].w / scan.words[0].text.length), Math.round(scan.words[0].w * (scan.words[0].text.length - 2) / scan.words[0].text.length)]);
eq("how many blocks the words make", [Ocr.blocks(scan), Ocr.blocks(Ocr.parse(""))], [2, 0]);

// --- a selection -------------------------------------------------------------------------
eq("two ends in any order, kept inside the words", [Ocr.range(scan, 1, 3), Ocr.range(scan, 3, 1), Ocr.range(scan, 2, 2), Ocr.range(scan, 4, 99)], [[1, 3], [1, 3], [2, 2], [4, 5]]);
eq("nothing selected", [Ocr.range(scan, -1, -1), Ocr.range(scan, 2, -1), Ocr.range(Ocr.parse(""), 0, 0), Ocr.range(null, 0, 0)], [null, null, null, null]);
eq("its text: a space in a line, a new line per line, an empty line between blocks", Ocr.text(scan, 1, 5), "world\nsecond here\n\nTotal: 42");
eq("one word, and all of it", [Ocr.text(scan, 3, 3), Ocr.all(scan), Ocr.all(Ocr.parse(""))], ["here", "Hello world\nsecond here\n\nTotal: 42", ""]);
eq("its highlight on a line: from its first selected word to its last, as tall as the line", [Ocr.mark(scan, scan.lines[0], 1, 3), Ocr.mark(scan, scan.lines[1], 1, 3), Ocr.mark(scan, scan.lines[1], 3, 5)],
   [{ "x": 90, "y": 20, "w": 60, "h": 22 }, { "x": 20, "y": 50, "w": 180, "h": 20 }, { "x": 150, "y": 50, "w": 50, "h": 20 }]);
eq("a line the selection does not reach shows nothing", [Ocr.mark(scan, scan.lines[2], 1, 3), Ocr.mark(scan, scan.lines[0], 2, 5)], [null, null]);

// --- links, addresses, phone numbers -----------------------------------------------------
// Words on lines, one block: enough for entities and matches, which read only text and line
const lay = (...lines) => {
    const s = { "width": 400, "height": 200, "words": [], "lines": [] };
    lines.forEach((l, n) => {
        const from = s.words.length;
        l.split(" ").forEach((t, k) => s.words.push({ "x": k * 50, "y": n * 30, "w": 40, "h": 20, "text": t, "line": n }));
        s.lines.push({ "from": from, "to": s.words.length - 1, "x": 0, "y": n * 30, "w": 400, "h": 20, "block": "1" });
    });
    return s;
};
const found = (...lines) => (s => Ocr.entities(s).map(e => [e.kind, e.from, e.to, e.value]))(lay(...lines));
eq("a link, an address and a number among the words, each with its words and what it opens or copies", found("See https://example.org/a?b=1#c or write ana@example.org", "call +33 6 12 34 56 78 now"),
   [["link", 1, 1, "https://example.org/a?b=1#c"], ["email", 4, 4, "ana@example.org"], ["phone", 6, 11, "+33 6 12 34 56 78"]]);
eq("the punctuation of the sentence around it is left out; a parenthesis the link opens itself stays", found("(https://example.org/a_(b)). «example.org/path», mailto:a@example.fr; 06.12.34.56.78."),
   [["link", 0, 0, "https://example.org/a_(b)"], ["link", 1, 1, "https://example.org/path"], ["email", 2, 2, "a@example.fr"], ["phone", 3, 3, "06.12.34.56.78"]]);
eq("a bare domain: a known ending in lower case, or www.", found("GitHub.com www.site.xyz/p example.org:8080/x"), [["link", 0, 0, "https://GitHub.com"], ["link", 1, 1, "https://www.site.xyz/p"], ["link", 2, 2, "https://example.org:8080/x"]]);
eq("a file name, two sentences read without their space, an unknown ending: no link", found("notes.md done.It index.html site.xyz e.g. U.S. v1.2.com/"), [["link", 6, 6, "https://v1.2.com/"]]);
eq("a link cut at a space is not opened, nor is its other half", found("https://exam ple.org www.exam ple.com/a then example.org"), [["link", 5, 5, "https://example.org"]]);
eq("a misread character, a host without a dot, a user before the host, another scheme: no link", found("https://exa|mple.org/ x https://localhost/a x https://bank.com@evil.org x ftp://example.org x https://example.org/a…b x https://-a.org x file:///etc/passwd"), []);
eq("an address needs its dotted host", found("x@y ana@ @example.org ana@example ana@@example.org"), []);
eq("a number: several words of one line, never across lines, 15 digits at most", found("(555) 123-4567", "06 12 34", "56 78", "+33 6 12 34 56 78 90 12 34 56 78"), [["phone", 0, 1, "(555) 123-4567"], ["phone", 7, 14, "+33 6 12 34 56 78 90 12"]]);
eq("a comma ends a number; the words before it that are no number are passed", found("12 06 12 34 56 78, 2024"), [["phone", 1, 5, "06 12 34 56 78"]]);
eq("prices, a date, a version, an IP address, a year: no number", found("0.50 1.20 3.40 9.99", "01.02.2024 01/02/2024 1.2.3 192.168.1.10 2024 0.123456789"), []);
eq("no words, no scan: nothing", [Ocr.entities(Ocr.parse("")), Ocr.entities(null)], [[], []]);
const some = Ocr.entities(lay("call +33 6 12 34 56 78 or ana@example.org"));
eq("the entity a word is part of, and the one a selection is exactly", [Ocr.entityAt(some, 3)?.kind, Ocr.entityAt(some, 0), Ocr.entityOf(some, 1, 6)?.kind, Ocr.entityOf(some, 1, 5), Ocr.entityOf(some, 8, 8)?.value], ["phone", null, "phone", null, "ana@example.org"]);

// --- a search in the picture -------------------------------------------------------------
const page2 = lay("Été à Paris", "l'ETE parisien coûte");
eq("the words that hold what is typed, case and accents aside", [Ocr.matches(page2, "ete"), Ocr.matches(page2, "PARIS"), Ocr.matches(page2, "Coute")], [[0, 3], [2, 4], [5]]);
eq("every typed word is looked for", Ocr.matches(page2, "  ete   paris "), [0, 2, 3, 4]);
eq("nothing typed, nothing found, no scan", [Ocr.matches(page2, ""), Ocr.matches(page2, "   "), Ocr.matches(page2, "zebra"), Ocr.matches(null, "a")], [[], [], [], []]);

// --- what is kept ------------------------------------------------------------------------
const kept = Peek.lru(Ocr.most.kept);
for (let i = 0; i < 10; i++)
    Peek.put(kept, "k" + i, i);
eq("the words of 8 pictures at most stay in memory", kept.keys, ["k2", "k3", "k4", "k5", "k6", "k7", "k8", "k9"]);
Ocr.forget(kept, "k5");
Ocr.forget(kept, "never");
eq("a row that leaves takes its words with it", [kept.keys, "k5" in kept.values], [["k2", "k3", "k4", "k6", "k7", "k8", "k9"], false]);

// --- nothing of the words leaves memory ---------------------------------------------------
const read = path => new TextDecoder().decode(GLib.file_get_contents(root + "/" + path)[1]);
eq("the reader and its overlay log, toast and save nothing", ["core/Ocr.js", "run/Ocr.qml", "ui/LiveText.qml", "ui/LiveTextLine.qml"].map(f => read(f).match(/\b(?:console|log|ToastService|PluginService|savePlugin\w*|print)\b\s*[.(]/g)), [null, null, null, null]);
eq("the daemon's toast for a copy says only that it happened", /onCopied: text => feed\.put\(text, \(\) => ToastService\.showInfo\(I18n\.trFor\("shelf", "Text copied"\)\)\)/.test(read("ShelfDaemon.qml")), true);

done();
