// Pure logic of core/Ocr.js: which rows are read (a picture of a real tab, never a held secret,
// a vanished file or a made-up row), tesseract's fixed argv, its TSV turned into words and lines
// in reading order, what is no text left out (clean), each paragraph made one even silhouette
// (shape, outline), where a box lands on the picture as drawn (fit, letterbox, scale), the word
// under or nearest to the pointer, the text, rows and carets of a selection, where its bubble
// floats, the links, e-mail addresses, dates, postal addresses and phone numbers among the
// words, the QR codes zbarimg finds, and the words a search finds. Most TSV is hand-made; the
// fixtures of tests/fixtures/ocr/ are what a real tesseract read in made-up pictures (make.sh).
// Run from the plugin root: gjs tests/ocr.test.js (or sh tests/run.sh)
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
eq("tesseract: the picture, stdout, the languages, TSV", Ocr.argv("/h/-x $(rm) \"y\".png", "fra+eng"), ["tesseract", "/h/-x $(rm) \"y\".png", "stdout", "-l", "fra+eng", "tsv"]);
eq("a path that could read as an option gets ./", Ocr.argv("-l.png")[1], "./-l.png");
eq("the languages given are read; anything odd is English", [Ocr.argv("/a.png", "deu+eng")[4], Ocr.argv("/a.png", "x; rm")[4], Ocr.argv("/a.png", "-l")[4]], ["deu+eng", "eng", "eng"]);
eq("Install brings the languages set with tesseract, and its script detection; nothing with another package", [Catalogue.extras(Catalogue.pkgs.tesseract), Catalogue.extras(Catalogue.pkgs.tesseract, "deu+eng"), Catalogue.extras("qpdf", "deu")],
   [["tesseract-langpack-eng", "tesseract-osd"], ["tesseract-langpack-deu", "tesseract-langpack-eng", "tesseract-osd"], []]);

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
const scan = Ocr.shape(Ocr.clean(Ocr.parse(page)));
eq("the page's size, in the picture's own pixels", [scan.width, scan.height], [400, 200]);
eq("parse: every word of the first page with how sure tesseract is; empty and other-page ones left out", Ocr.parse(page).words.map(w => [w.text, w.conf]), [["Hello", 96.5], ["world", 91], ["second", 88], ["l1ne", 12], ["here", 80], ["Total:", 90], ["42", 90]]);
eq("parse: each line's first and last word, the box around them, tesseract's block", Ocr.parse(page).lines,
   [{ "from": 0, "to": 1, "x": 20, "y": 20, "w": 130, "h": 22, "block": "1" }, { "from": 2, "to": 4, "x": 20, "y": 50, "w": 180, "h": 20, "block": "1" }, { "from": 5, "to": 6, "x": 20, "y": 120, "w": 100, "h": 20, "block": "2" }]);
eq("the words in reading order, the unsure one left out", scan.words.map(w => w.text), ["Hello", "world", "second", "here", "Total:", "42"]);
eq("each word keeps its box, its line and its confidence", scan.words[1], { "x": 90, "y": 22, "w": 60, "h": 20, "text": "world", "line": 0, "conf": 91 });
eq("each line: its first and last word, its block's index, and the block's one line height about its own centre", scan.lines,
   [{ "from": 0, "to": 1, "x": 20, "y": 20.5, "w": 130, "h": 21, "block": "0" }, { "from": 2, "to": 3, "x": 20, "y": 49.5, "w": 180, "h": 21, "block": "0" }, { "from": 4, "to": 5, "x": 20, "y": 120, "w": 100, "h": 20, "block": "1" }]);
eq("Windows line ends and a missing last newline", Ocr.clean(Ocr.parse(page.replace(/\n/g, "\r\n").trimEnd())).words.map(w => w.text), scan.words.map(w => w.text));
eq("nothing read: no words, no size", [Ocr.parse(""), Ocr.parse(null), Ocr.parse("garbage\nmore")].map(s => [s.width, s.height, s.words.length, s.lines.length]), [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]);
eq("no page line: the words' own extent", (s => [s.width, s.height])(Ocr.parse(tsv([5, 1, 1, 1, 1, 1, 20, 30, 60, 20, 90, "lone"]))), [80, 50]);
eq("a box without a size or out of the page is not a word", Ocr.parse(tsv([5, 1, 1, 1, 1, 1, 20, 30, 0, 20, 90, "flat"], [5, 1, 1, 1, 1, 2, -4, 30, 10, 20, 90, "out"], [5, 1, 1, 1, 1, 3, "x", 30, 10, 20, 90, "odd"])).words, []);
eq("at most 3000 words are laid out", Ocr.parse(tsv(...Array.from({ "length": Ocr.most.words + 50 }, (_, i) => [5, 1, 1, 1, 1, i + 1, i, 0, 1, 10, 90, "w"]))).words.length, Ocr.most.words);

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

// --- what is no text (real tesseract answers, tests/fixtures/ocr) ---------------------------
const fixture = name => new TextDecoder().decode(GLib.file_get_contents(root + "/tests/fixtures/ocr/" + name)[1]);
const deskRaw = Ocr.parse(fixture("desk.tsv")), desk = Ocr.shape(Ocr.clean(deskRaw));
const docRaw = Ocr.parse(fixture("doc.tsv")), doc = Ocr.shape(Ocr.clean(docRaw));
eq("a desktop: tesseract read a row of icons as \"Aa:\", a tray as \"|\" and a word with the whole bar's height", ["Aa:", "|", "Activities"].map(t => deskRaw.words.some(o => o.text === t)), [true, true, true]);
eq("none of them is kept, nor is anything tesseract was unsure of", [desk.words.filter(o => ["Aa:", "|", "Activities"].includes(o.text)).length, desk.words.every(o => o.conf >= Ocr.most.conf)], [0, true]);
eq("the note's own text is whole", Ocr.text(desk, 0, desk.words.length - 1).split("\n\n").slice(1),
   ["Team offsite", "We meet on Thursday 3 December 2026 at 14:30 in the\nHorizon room. Bring the budget draft and the hiring\nplan, we will go through both before lunch.", "Venue: 12 rue de la Paix, 75002 Paris\nContact: accueil@example.org or +33 1 23 45 67 89\nAgenda: https://example.org/offsite"]);
eq("a photographed page, a little turned: every word and line stays, a heading and two paragraphs", [doc.words.length, docRaw.words.length, doc.lines.length, doc.blocks.map(b => b.to - b.from + 1)], [67, 67, 8, [1, 4, 3]]);
// One line per array: [text, conf, height]; a block per call of `block`
const made = (...blocks) => {
    const s = { "width": 600, "height": 400, "words": [], "lines": [] };
    let y = 10;
    blocks.forEach((lines, b) => lines.forEach(line => {
        const from = s.words.length;
        line.forEach(([text, conf, h, gap], k) => s.words.push({ "x": 10 + k * 60, "y": y + (gap ?? 0), "w": 50, "h": h ?? 20, "text": text, "line": s.lines.length, "conf": conf }));
        s.lines.push({ "from": from, "to": s.words.length - 1, "x": 10, "y": y, "w": line.length * 60 - 10, "h": 20, "block": String(b + 1) });
        y += 30;
    }));
    return s;
};
const left = s => Ocr.clean(s).words.map(o => o.text);
eq("a word tesseract is unsure of, an unsure symbol, an icon far taller than its line: left out", left(made([[["Save", 95], ["th1s", 40], ["—", 30], ["oO", 72, 46], ["file", 93], ["now", 94], ["please", 95]]])), ["Save", "file", "now", "please"]);
// A word at x, w wide: [text, conf, x, w, h]; one line per array, a block per call of `block`
const laid = (...blocks) => {
    const s = { "width": 900, "height": 400, "words": [], "lines": [] };
    blocks.forEach((lines, b) => lines.forEach(([y, ...line]) => {
        const from = s.words.length;
        line.forEach(([text, conf, x, w, h]) => s.words.push({ "x": x, "y": y, "w": w, "h": h ?? 20, "text": text, "line": s.lines.length, "conf": conf }));
        s.lines.push(Object.assign({ "from": from, "to": s.words.length - 1 }, Ocr.bounds(s.words.slice(from)), { "block": String(b + 1) }));
    }));
    return s;
};
const lined = s => (c => c.lines.map(l => [l.block, Ocr.text(c, l.from, l.to)]))(Ocr.clean(s));
eq("the punctuation French sets apart stays in the text: between two words, after the last one, an opening quote or dash before the first",
   Ocr.all(Ocr.clean(made([[["Ordre", 95], ["du", 95], ["jour", 95], [":", 92], ["budget", 95], ["2027", 96]], [["«", 91], ["Ça", 93], ["va", 94], ["?", 90], ["»", 90]], [["—", 88], ["Oui", 95], ["!", 93]]]))), "Ordre du jour : budget 2027\n« Ça va ? »\n— Oui !");
eq("a mark tesseract is unsure of, one taller than the words, one before the first word that opens nothing, a sign after the last: left out",
   left(made([[["Prix", 95], [":", 30], ["12", 95], ["+", 95]], [[")", 92], ["notes", 95], ["|", 95, 40], ["lues", 95]]])), ["Prix", "12", "notes", "lues"]);
eq("a mark counts neither for nor against its line: a line of marks around one junk letter still goes", left(made([[["Sure", 95], ["text", 94]]], [[["x", 60], [":", 95], ["-", 95]]])), ["Sure", "text"]);
eq("less than half of a line's words left: the fragment goes with them (\"ago\" out of \"Link 5 min ago\"), the block's other line stays", lined(laid([[10, ["L1nk", 30, 10, 40], ["m1n", 35, 60, 30], ["ago", 92, 100, 30]], [40, ["Kept", 95, 10, 40], ["l1ne", 30, 60, 40], ["right", 95, 110, 40], ["here", 95, 160, 40], ["too", 95, 210, 30]]])), [["0", "Kept right here too"]]);
eq("an icon read as a short word at an end of its line goes: an odd one, a letter taller than the words, one character far away; a list's number, a small word and a number stay",
   lined(laid([[10, ["C3", 86, 10, 24, 20], ["sources.zip", 91, 50, 110]]], [[50, ["a", 93, 10, 28, 26], ["Proton", 96, 54, 70]]], [[90, ["4", 80, 10, 14], ["Downloads", 96, 60, 90]]], [[130, ["1.", 95, 10, 14], ["First", 95, 40, 50]]], [[170, ["a", 95, 10, 12, 12], ["cat", 95, 40, 30, 14]]], [[210, ["18", 97, 10, 22], ["more", 97, 40, 50, 14]]])).map(l => l[1]),
   ["sources.zip", "Proton", "Downloads", "1. First", "a cat", "18 more"]);
eq("a line tesseract read across two columns is cut where its words are out of reach, and each column is a block read from its top",
   lined(laid([[10, ["report.docx", 92, 10, 110], ["C3", 86, 400, 24], ["sources.zip", 91, 440, 110]], [40, ["DOCX", 92, 10, 50], ["88", 92, 70, 20], ["KiB", 92, 100, 30], ["ZIP", 92, 440, 30], ["12", 92, 480, 20], ["MiB", 92, 510, 30]]])), [["0", "report.docx"], ["0", "DOCX 88 KiB"], ["1", "sources.zip"], ["1", "ZIP 12 MiB"]]);
eq("two lines of one block far under each other are two blocks", lined(laid([[10, ["Title", 95, 10, 60]], [200, ["Foot", 95, 10, 50]]])).map(l => l[0]), ["0", "1"]);
eq("two key caps side by side, each a block for tesseract, are one line; a word out of reach on the same row is not",
   lined(laid([[10, ["Ctrl", 80, 10, 40]]], [[10, ["K", 93, 90, 14]]], [[10, ["Actions", 96, 130, 60]]], [[10, ["Far", 96, 400, 30]]])), [["0", "Ctrl K Actions"], ["3", "Far"]]);
eq("one character alone in its block is an icon and goes, a digit too; two stay", left(laid([[10, ["Q", 93, 10, 20]]], [[60, ["Title", 95, 10, 60]]], [[120, ["5", 95, 10, 12]]], [[180, ["42", 95, 10, 24]]])), ["Title", "42"]);
// --- other scripts: Japanese and Vietnamese (real tesseract answers: jpn and vie read kana.png
// and vie.png, eng and fra alone read vie.png as a tesseract without Vietnamese does)
eq("letters and digits of every script count: kana, Han, Hangul, Vietnamese's stacked marks, Cyrillic, full-width; signs do not",
   ["すべて", "人間", "한국어", "người", "đẳng", "Ещё", "ＡＢ１", "。、「」", "・"].map(Ocr.alnum), [3, 2, 3, 5, 4, 3, 3, 0, 0]);
const kanaRaw = Ocr.parse(fixture("kana.tsv")), kana = Ocr.shape(Ocr.clean(kanaRaw));
eq("a Japanese note: every word tesseract was sure of stays, and its lines read with no space between words, the commas and the full stop kept",
   [kana.words.length, kanaRaw.words.length, Ocr.text(kana, 0, kana.words.length - 1)], [36, 38, "人権\n\nすべての人間は、生まれながらにして自由であり、\nかつ、尊厳と権利とについて平等である。"]);
eq("two kana or two Han make a word, never too slight to be text; one alone in its block still goes", [left(laid([[10, ["日本", 92, 10, 40]]])), left(laid([[10, ["猫", 92, 10, 20]]]))], [["日本"], []]);
eq("a kana or a Han is no icon, however far from the next: a word on its own", lined(laid([[10, ["日本語", 95, 10, 90], ["を", 95, 140, 30, 30]]])), [["0", "日本語を"]]);
eq("a word of Japanese beside a Latin one keeps its space", Ocr.text(lay("Shelf の 設定"), 0, 2), "Shelf の設定");
eq("an opening and a closing Japanese quote stay around the words", Ocr.all(Ocr.clean(made([[["「", 91], ["はい", 95], ["」", 91], ["。", 92]]]))), "「はい」。");
eq("a Japanese comma jpn boxes as tall as its line stays; a Latin mark that tall is an icon's and goes",
   [Ocr.all(Ocr.clean(laid([[10, ["すべての", 96, 10, 116, 29], ["、", 90, 130, 20, 45], ["生まれ", 95, 155, 87, 29]]]))), Ocr.all(Ocr.clean(laid([[10, ["Save", 96, 10, 60], ["(", 90, 75, 10, 45], ["file", 95, 90, 50]]])))], ["すべての、生まれ", "Save file"]);
const vie = Ocr.shape(Ocr.clean(Ocr.parse(fixture("vie.tsv"))));
eq("a Vietnamese paragraph: no word is left out for its stacked marks", [vie.words.length, Ocr.text(vie, 0, 12)], [44, "Tất cả mọi người sinh ra đều được tự do và bình dang"]);
eq("Select all (Ctrl+A, the bubble's) marks every line of a Japanese and a Vietnamese text, and copies them whole", [kana, vie].map(t => [t.lines.every(l => Ocr.mark(t, l, 0, t.words.length - 1, 0, 0) !== null), Ocr.text(t, 0, t.words.length - 1) === Ocr.all(t)]), [[true, true], [true, true]]);
eq("a Vietnamese line in a display font, unsure at 55 to 62, stays; junk as unsure, or two Vietnamese words alone, still go",
   [left(made([[["Tất", 58], ["cả", 62], ["mọi", 55], ["người", 59], ["đều", 60]]])), left(made([[["Xkcd", 59], ["Brrt", 59], ["Qzvw", 60], ["Plmn", 58]]])), left(made([[["Tất", 59], ["cả", 59]]]))],
   [["Tất", "cả", "mọi", "người", "đều"], [], []]);
eq("a small Vietnamese word at an end of its line is no icon", lined(laid([[10, ["Tôi", 95, 10, 40], ["ở", 95, 80, 16]], [40, ["đi", 95, 10, 20], ["đâu", 95, 60, 40]]])).map(l => l[1]), ["Tôi ở", "đi đâu"]);
// --- vertical text (real tesseract answers: jpn and jpn_vert read kana-vert.png, three columns,
// as a page and as one block of vertical text)
const vertRaw = Ocr.parse(fixture("kana-vert.tsv")), vert = Ocr.shape(Ocr.clean(Ocr.turn(Ocr.parse(fixture("kana-vert-up.tsv")))));
eq("text in columns is told by its lines, only in languages with a vertical pack; a note across is not", [Ocr.upright(vertRaw, "jpn+jpn_vert"), Ocr.upright(vertRaw, "jpn"), Ocr.upright(vertRaw, "chi_sim+chi_sim_vert"), Ocr.upright(kanaRaw, "jpn+jpn_vert"), Ocr.upright(Ocr.parse(""), "jpn_vert")],
   [true, false, true, false, false]);
eq("read as one block of columns and turned: each column a line, the right-hand one first, every character kept",
   [vert.turned, vert.width, vert.height, Ocr.all(vert)], [true, 300, 1100, "人権宣言\n\nすべての人間は、生まれながらにして自由であり、\n\nかつ、尊厳と権利とについて平等である。"]);
eq("its first line, the heading, runs down the picture's right-hand column; the next one beside it, to its left", (at => [0, 1].map(n => Ocr.place(Ocr.bounds(Ocr.marks(vert, vert.lines[n].from, vert.lines[n].to)), at)).map(b => [b.x > 200, b.h > b.w * 3]))(Ocr.fit(300, 1100, 300, 1100, true)),
   [[true, true], [false, true]]);
eq("Select all marks every column, and copies them whole", [vert.lines.every(l => Ocr.mark(vert, l, 0, vert.words.length - 1, 0, 0) !== null), Ocr.text(vert, 0, vert.words.length - 1) === Ocr.all(vert)], [true, true]);
eq("a box turned a quarter to the left: what stood on the right is at the top", Ocr.turnBox({ "x": 300, "y": 10, "w": 30, "h": 80, "text": "す" }, 400), { "x": 10, "y": 70, "w": 80, "h": 30, "text": "す" });
// --- small text: the second read (a real window on a large screen, read at its size and three times larger)
const uiRaw = Ocr.parse(fixture("ui.tsv")), uiBig = Ocr.shrunk(Ocr.parse(fixture("ui-big.tsv")), 3);
const ui = Ocr.shape(Ocr.both(Ocr.clean(uiRaw), Ocr.clean(uiBig)));
eq("small letters ask for a second read, three times larger; a note, a page and a poster ask for none", [Ocr.enlarge(uiRaw), Ocr.enlarge(deskRaw), Ocr.enlarge(docRaw), Ocr.enlarge(Ocr.parse(fixture("qr.tsv"))), Ocr.enlarge(Ocr.parse(""))], [3, 1, 1, 1, 1]);
eq("never larger than 6000 pixels a side: twice for a wide screen, not at all for a huge one", [2560, 3840, 7000].map(w => Ocr.enlarge({ "width": w, "height": 1000, "words": [{ "h": 9, "conf": 90 }], "lines": [] })), [2, 1, 1]);
eq("ffmpeg draws the larger copy: the first frame, smoothly, two or three times", [Ocr.enlargeArgv("/h/a b.gif", "/c/ocr-1-0.png", 3), Ocr.enlargeArgv("-x.png", "/c/o.png", 9)[6], Ocr.enlargeArgv("/a.png", "/c/o.png", 2)[10]],
   [["ffmpeg", "-nostdin", "-y", "-v", "error", "-i", "/h/a b.gif", "-frames:v", "1", "-vf", "scale=iw*3:ih*3:flags=lanczos", "/c/ocr-1-0.png"], "./-x.png", "scale=iw*2:ih*2:flags=lanczos"]);
eq("the larger read comes back in the picture's own pixels", [uiBig.width, uiBig.height, Ocr.shrunk({ "width": 30, "height": 60, "words": [{ "x": 3, "y": 6, "w": 9, "h": 12, "text": "a", "line": 0, "conf": 90 }], "lines": [{ "from": 0, "to": 0, "x": 3, "y": 6, "w": 9, "h": 12, "block": "1" }] }, 3)],
   [1920, 1200, { "width": 10, "height": 20, "words": [{ "x": 1, "y": 2, "w": 3, "h": 4, "text": "a", "line": 0, "conf": 90 }], "lines": [{ "from": 0, "to": 0, "x": 1, "y": 2, "w": 3, "h": 4, "block": "1" }] }]);
eq("of the two reads the one that kept more words stays, with the lines only the other made out, after it", [Ocr.clean(uiRaw).words.length, Ocr.clean(uiBig).words.length, ui.words.length, Ocr.all(ui).split("\n\n").slice(-1)], [28, 57, 59, ["photo-été.jpg"]]);
const readA = Ocr.clean(made([[["Left", 95], ["side", 95]]])), readB = Ocr.clean(made([[["Left", 95]], [["Under", 95]]]));
eq("even: the first read, and what the second alone holds; a read with nothing changes nothing", [Ocr.all(Ocr.shape(Ocr.both(readA, readB))), Ocr.both(readA, Ocr.clean(Ocr.parse(""))).words.length, Ocr.both(Ocr.clean(Ocr.parse("")), readA).words.map(o => o.text)], ["Left side\n\nUnder", 2, ["Left", "side"]]);
const uiText = Ocr.all(ui).split("\n\n");
eq("a window read larger: each tile, each file with its size under it (on its own where the two stand more than a line apart), the foot's keys as one line", ["Recents\nfacture-0412.pdf", "Downloads\n1 in progress", "capture-island.png\nPNG : 2.1 MiB", "rapport.docx\nDOCX 88 KiB", "sources.zip\nZIP 12 MiB", "Fedora-Workstation-45.iso", "ISO 2.4 GiB", "open Tab Clipboard Fi help"].map(t => uiText.includes(t)), [true, true, true, true, true, true, true, true]);
eq("no icon is left among its words, no line is a fragment, and its labels make few blocks", [ui.words.filter(o => Ocr.alnum(o.text) > 0 && o.text.length <= 2 && !/^\d+$/.test(o.text)).map(o => o.text), ui.blocks.length], [["in", "GB", "Fi"], 24]);
// --- which languages: the script OSD names, the packs that are there (a real OSD answer for
// kana.png; eng and fra alone read kana.png and vie.png as kana-latin.tsv and vie-latin.tsv)
eq("OSD: the picture, stdout, its page mode 0", Ocr.osdArgv("-x.png"), ["tesseract", "./-x.png", "stdout", "--psm", "0"]);
eq("OSD's answer names the script; Hangul is Korean; no answer, none", [Ocr.script("Page number: 0\nOrientation in degrees: 0\nRotate: 0\nOrientation confidence: 2.33\nScript: Japanese\nScript confidence: 1.29\n"), Ocr.script("Script: Hangul\n"), Ocr.script("Script: Latin"), Ocr.script(""), Ocr.script(null), Ocr.script("Script: $(rm)")],
   ["Japanese", "Korean", "Latin", "", "", ""]);
const there = ["eng", "fra", "osd", "jpn", "jpn_vert", "vie", "rus"];
eq("Latin letters, or no script told: the user's languages that are there, then Vietnamese's pack when it is there, never every Latin pack; all of them where the probe listed none",
   [Ocr.pick("Latin", "fra+eng", there), Ocr.pick("", "fra+eng", there), Ocr.pick("Latin", "deu+eng", ["eng", "osd"]), Ocr.pick("", "eng+fra", ["fra", "eng"]), Ocr.pick("Latin", "fra+eng", ["eng", "fra", "deu", "spa", "ita", "pol", "vie"]), Ocr.pick("Latin", "fra+eng+jpn", ["eng", "fra"]), Ocr.pick("Latin", "deu+eng", [])],
   [{ "langs": "fra+eng+vie", "need": [] }, { "langs": "fra+eng+vie", "need": [] }, { "langs": "eng", "need": [] }, { "langs": "eng+fra", "need": [] }, { "langs": "fra+eng+vie", "need": [] }, { "langs": "fra+eng", "need": [] }, { "langs": "deu+eng", "need": [] }]);
eq("another script: only its packs that are there (Japanese with its vertical one), not the user's",
   [Ocr.pick("Japanese", "fra+eng", there), Ocr.pick("Cyrillic", "fra+eng", there), Ocr.pick("Han", "fra+eng", ["eng", "chi_tra"]), Ocr.pick("Han", "eng", ["eng", "chi_tra", "chi_tra_vert"])],
   [{ "langs": "jpn+jpn_vert", "need": [] }, { "langs": "rus", "need": [] }, { "langs": "chi_tra", "need": [] }, { "langs": "chi_tra+chi_tra_vert", "need": [] }]);
eq("a script with no pack there: the user's languages read what is in Latin letters, and its packs are needed; nothing needed where the probe listed no pack",
   [Ocr.pick("Japanese", "fra+eng", ["eng", "fra", "osd"]), Ocr.pick("Han", "eng", ["eng"]), Ocr.pick("Korean", "eng", ["eng"]), Ocr.pick("Arabic", "fra+eng", []), Ocr.pick("Klingon", "eng", ["eng"])],
   [{ "langs": "fra+eng", "need": ["jpn", "jpn_vert"] }, { "langs": "eng", "need": ["chi_sim", "chi_tra"] }, { "langs": "eng", "need": ["kor"] }, { "langs": "fra+eng", "need": [] }, { "langs": "eng", "need": [] }]);
eq("the other scripts' packs, for a doubtful read with no script told: never the script detection's or a Latin one", [Ocr.others("fra+eng", there), Ocr.others("fra+eng", ["eng", "fra", "osd"])], ["jpn+jpn_vert+rus", ""]);
eq("every script's packs are tesseract's codes", Object.values(Ocr.scripts).every(([offer, rest]) => (offer + " " + rest).trim().split(" ").every(code => Catalogue.code.test(code))), true);
const kanaLatinRaw = Ocr.parse(fixture("kana-latin.tsv")), kanaLatin = Ocr.clean(kanaLatinRaw);
const vieLatinRaw = Ocr.parse(fixture("vie-latin.tsv")), vieLatin = Ocr.clean(vieLatinRaw);
// What tesseract made of a photo of grass: a few short scraps
const scraps = made([[["~/", 12], ["ii", 30], ["Wv", 25]], [["=-", 9], ["yy", 20]]]);
eq("a read gone wrong: Japanese read in Latin letters keeps nothing of many unsure letters; a page, a note, a window and a Vietnamese text read without its marks did not go wrong, nor does a photo's few scraps",
   [Ocr.doubtful(kanaLatinRaw, kanaLatin), Ocr.doubtful(docRaw, Ocr.clean(docRaw)), Ocr.doubtful(deskRaw, Ocr.clean(deskRaw)), Ocr.doubtful(uiRaw, ui), Ocr.doubtful(vieLatinRaw, vieLatin), Ocr.doubtful(scraps, Ocr.clean(scraps))],
   [true, false, false, false, false, false]);
eq("what a Latin read lacked: Vietnamese's pack for Vietnamese words; the script detection for a read gone wrong; nothing once they are there, for a clean page, or where the probe listed no pack",
   [Ocr.lacking(vieLatinRaw, vieLatin, ["eng", "fra", "osd"]), Ocr.lacking(kanaLatinRaw, kanaLatin, ["eng", "fra"]), Ocr.lacking(kanaLatinRaw, kanaLatin, ["eng", "fra", "osd"]), Ocr.lacking(vieLatinRaw, vieLatin, ["eng", "vie"]), Ocr.lacking(docRaw, Ocr.clean(docRaw), ["eng"]), Ocr.lacking(vieLatinRaw, vieLatin, [])],
   [{ "script": "Vietnamese", "packs": ["vie"] }, { "script": "", "packs": ["osd"] }, null, null, null, null]);
// A Vietnamese typeface's specimen read by a tesseract without Vietnamese: its bold n read as u
const bold = made([[["gay", 90], ["wa", 95], ["dem", 90], ["hoa", 90], ["vao", 90], ["bau", 92]]], [[["hoaug", 88], ["hou", 83], ["sou;", 80], ["mat", 80], ["roi", 80]]], [[["m0", 80], ["do", 80], ["dao", 95], ["doug", 87], ["va", 86], ["Joi", 80], ["khoug", 84], ["thay", 80]], [["boug", 80], ["dang", 83], ["sao", 81], ["mao.", 80]]]);
eq("Vietnamese whose n reads as u still asks for Vietnamese's pack", Ocr.lacking(bold, Ocr.clean(bold), ["eng", "fra"]), { "script": "Vietnamese", "packs": ["vie"] });
eq("a screenshot with a Vietnamese paragraph under English words still asks for Vietnamese", Ocr.lacking(vieLatinRaw, Ocr.both(Ocr.clean(made([[["Nothing", 96], ["to", 97], ["translate", 95], ["here", 96]]])), vieLatin), ["eng"])?.packs, ["vie"]);
eq("a script is called by its name, Han Chinese", [Ocr.scriptName("Han"), Ocr.scriptName("Japanese"), Ocr.scriptName("Vietnamese"), Ocr.scriptName("Latin")], ["Chinese", "Japanese", "Vietnamese", "Latin"]);
eq("the second read on the picture itself: tesseract's sparse mode; vertical text: its mode for one block of columns; no other mode", [Ocr.argv("/a.png", "fra+eng", 11), Ocr.argv("/a.png", "jpn+jpn_vert", 5), Ocr.argv("/a.png", "eng", "3; rm")],
   [["tesseract", "/a.png", "stdout", "-l", "fra+eng", "--psm", "11", "tsv"], ["tesseract", "/a.png", "stdout", "-l", "jpn+jpn_vert", "--psm", "5", "tsv"], ["tesseract", "/a.png", "stdout", "-l", "eng", "tsv"]]);
eq("a line unsure in the middle goes; one of two junk letters goes; digits alone stay, and so does a short word tesseract is sure of", left(made([[["Sure", 95], ["text", 94]], [["mavbe", 62], ["th1s", 64], ["good", 90]], [["EO", 71]], [["42", 85]], [["OK", 96]]])), ["Sure", "text", "42", "OK"]);
eq("blurred text behind a window: more junk than words, so the whole block goes, its few sure words too", left(made([[["Title", 96], ["here", 95]]], [[["kemel:", 31], ["usb", 88], ["3-2", 20], ["dev1ce", 44]], [["desc", 91], ["r~ad", 12], ["err", 35]]])), ["Title", "here"]);
eq("a block unsure in the middle goes whole", left(made([[["these", 58], ["words", 96], ["are", 60]], [["all", 62], ["dim", 97], ["ones", 61]]])), []);
eq("the lines and words are numbered again", (s => [s.lines.map(l => [l.from, l.to]), s.words.map(o => o.line)])(Ocr.clean(made([[["a1", 20], ["Keep", 95]], [["x", 10]], [["this", 95], ["too", 95]]]))), [[[0, 0], [1, 2]], [0, 1, 1]]);
eq("the scan given is left as it was", (s => (Ocr.clean(s), s.words.length))(made([[["a1", 20], ["Keep", 95]]])), 2);

// --- one silhouette per paragraph ----------------------------------------------------------
const even = b => b.to === b.from || doc.lines.slice(b.from, b.to + 1).every(l => l.h === doc.lines[b.from].h);
eq("every line of a block has the block's one height", [doc.blocks.every(even), desk.blocks.every(b => desk.lines.slice(b.from, b.to + 1).every(l => l.h === desk.lines[b.from].h))], [true, true]);
const touching = s => s.blocks.every(b => b.rows.every((r, k) => k === 0 || Math.abs(b.rows[k - 1].y + b.rows[k - 1].h - r.y) < 0.001));
eq("its rows touch: one per line, joined halfway between two lines", [touching(doc), touching(desk), desk.blocks.map(b => b.rows.length)], [true, true, [1, 1, 3, 3]]);
eq("a paragraph's left side is straight: the jog of a line that starts a few pixels off is gone", [desk.blocks[2].rows.map(r => r.x), desk.lines.slice(desk.blocks[2].from, desk.blocks[2].to + 1).map(l => l.x)], [[470, 470, 470], [470, 472, 472]]);
eq("a block's box is the one around its rows", (b => [b.x, b.y, b.x + b.w, b.y + b.h])(desk.blocks[3]), (r => [470, r[0].y, Math.max(...r.map(o => o.x + o.w)), r[2].y + r[2].h])(desk.blocks[3].rows));
const split = lines => Ocr.shape({ "width": 600, "height": 600, "words": lines.map((l, i) => ({ "x": l[0], "y": l[1], "w": l[2], "h": l[3], "text": "w", "line": i })), "lines": lines.map((l, i) => ({ "from": i, "to": i, "x": l[0], "y": l[1], "w": l[2], "h": l[3], "block": "1" })) }).blocks.map(b => [b.from, b.to]);
eq("one tesseract block is cut where a paragraph ends: a wide gap, a heading over its text, two columns", [split([[10, 10, 200, 20], [10, 36, 200, 20], [10, 110, 200, 20]]), split([[10, 10, 300, 44], [10, 62, 200, 20], [10, 88, 200, 20]]), split([[10, 10, 100, 20], [10, 36, 100, 20], [300, 10, 100, 20], [300, 36, 100, 20]])],
   [[[0, 1], [2, 2]], [[0, 0], [1, 2]], [[0, 1], [2, 3]]]);
eq("a scan without words has no block", Ocr.shape(Ocr.clean(Ocr.parse(""))).blocks, []);
// The numbers of a path, in pairs
const points = d => (d.match(/-?\d+(\.\d+)?/g) ?? []).map(Number);
const within = (d, x0, y0, x1, y1) => points(d).every((v, i) => i % 2 === 0 ? v >= x0 && v <= x1 : v >= y0 && v <= y1);
const one = Ocr.outline([{ "x": 10, "y": 20, "w": 100, "h": 30 }], 4, 6);
eq("one row: a rounded rectangle, grown by the pad", one, "M108 16Q114 16 114 22L114 48Q114 54 108 54L12 54Q6 54 6 48L6 22Q6 16 12 16Z");
eq("four corners, inside the grown box", [one.split("Q").length - 1, one.split("M").length - 1, within(one, 6, 16, 114, 54), one.endsWith("Z")], [4, 1, true, true]);
const ell = Ocr.outline([{ "x": 10, "y": 20, "w": 200, "h": 30 }, { "x": 10, "y": 50, "w": 80, "h": 30 }], 4, 6);
eq("a long row over a short one: an L of six corners, the inner one rounded too, in one outline", [ell.split("Q").length - 1, ell.split("M").length - 1, within(ell, 6, 16, 214, 84)], [6, 1, true]);
eq("rows of the same width make no step", Ocr.outline([{ "x": 10, "y": 20, "w": 100, "h": 30 }, { "x": 10, "y": 50, "w": 100, "h": 30 }], 4, 6).split("Q").length - 1, 4);
eq("rows whose sides differ by a float's dust make no step: four corners, each on its own side", (d => [d.split("Q").length - 1, within(d, 54.5, 92.65, 291.58, 119.56)])(Ocr.outline([{ "x": 106.61562500000001, "y": 92.65, "w": 184.959375, "h": 13.625 }, { "x": 54.5, "y": 106.275, "w": 237.07500000000002, "h": 13.284375 }], 0, 5, 0)), [6, true]);
eq("a step shorter than twice the radius: its corners take half of it, never more", (d => [d.split("Q").length - 1, d.includes("NaN")])(Ocr.outline([{ "x": 10, "y": 20, "w": 100, "h": 30 }, { "x": 10, "y": 50, "w": 104, "h": 30 }], 0, 6)), [6, false]);
eq("rows that share no width or do not touch are separate outlines of one path", [Ocr.outline([{ "x": 200, "y": 20, "w": 100, "h": 30 }, { "x": 10, "y": 50, "w": 80, "h": 30 }], 4, 6).split("M").length - 1, Ocr.outline([{ "x": 10, "y": 20, "w": 100, "h": 30 }, { "x": 10, "y": 90, "w": 100, "h": 30 }], 4, 6).split("M").length - 1], [2, 2]);
eq("no rows, or an empty one: no path", [Ocr.outline([], 4, 6), Ocr.outline([{ "x": 10, "y": 20, "w": 0, "h": 30 }], 4, 6)], ["", ""]);
eq("a real paragraph: one outline inside its block's grown box", desk.blocks.map(b => (d => [d.split("M").length - 1, within(d, b.x - 4, b.y - 4, b.x + b.w + 4, b.y + b.h + 4)])(Ocr.outline(b.rows, 4, 6))), [[1, true], [1, true], [1, true], [1, true]]);

// --- a selection's rows, its carets, its bubble ----------------------------------------------
const para = desk.blocks[2], first = desk.lines[para.from].from, last = desk.lines[para.to].to;
eq("a paragraph taken whole shows the paragraph's own silhouette", Ocr.rows(desk, first, last, 0, 0), para.rows);
eq("a selection from inside one line to inside the next: the first row starts at its first word, the last ends at its last", (r => [r.length, r[0].x, r[0].x + r[0].w, r[1].x, r[1].x + r[1].w])(Ocr.rows(desk, first + 3, desk.lines[para.from + 1].from + 1, 0, 0)),
   [2, desk.words[first + 3].x, para.rows[0].x + para.rows[0].w, para.rows[1].x, (o => o.x + o.w)(desk.words[desk.lines[para.from + 1].from + 1])]);
eq("a cut word: the row starts at the share of its letters left out", Math.round(Ocr.rows(desk, first, first, 1, 0)[0].x - desk.words[first].x), Math.round(desk.words[first].w / 2));
eq("a scan without blocks: each line's own box, a line taken to its end as wide as the line", Ocr.rows(lay("one two", "three"), 1, 2, 0, 0), [{ "x": 50, "y": 0, "w": 350, "h": 20 }, { "x": 0, "y": 30, "w": 400, "h": 20 }]);
eq("a selection's outline has no margin above or under when asked: it stops at its rows, and so short of the line above", (d => [within(d, 6, 20, 214, 80), within(d, 6, 21, 214, 80)])(Ocr.outline([{ "x": 10, "y": 20, "w": 200, "h": 30 }, { "x": 10, "y": 50, "w": 80, "h": 30 }], 4, 6, 0)), [true, false]);
// A heading whose box dips into the line under it, each a block of its own: the selection of either stops halfway
const tight = Ocr.shape({ "width": 400, "height": 200, "words": [[10, 34], [40, 20]].map((l, i) => ({ "x": 10, "y": l[0], "w": 200, "h": l[1], "text": "word", "line": i })), "lines": [[10, 34], [40, 20]].map((l, i) => ({ "from": i, "to": i, "x": 10, "y": l[0], "w": 200, "h": l[1], "block": String(i) })) });
eq("a row never goes past halfway to the line above or under it, another block's too", [tight.blocks.length, Ocr.rows(tight, 0, 0, 0, 0).map(r => [r.y, r.h]), Ocr.rows(tight, 1, 1, 0, 0).map(r => [r.y, r.h])], [2, [[10, 32]], [[42, 18]]]);
// --- text mode on a window's labels: each entry of a list its own shape, hugging its words ---
// The lines of a block as shape() found them, and the first word with a letter or a digit of each
const linesOf = (s, b) => s.lines.slice(b.from, b.to + 1), firstWord = (s, l) => s.words.slice(l.from, l.to + 1).find(o => Ocr.alnum(o.text) > 0);
eq("no shape spans a gap taller than its lines: the entries of a list are a shape each, none fills the empty rows between two", [ui.blocks.every(b => linesOf(ui, b).every((l, k, own) => k === 0 || l.y - own[k - 1].y - own[k - 1].h <= l.h)), Math.max(...ui.blocks.map(b => b.to - b.from + 1)), Math.max(...ui.blocks.map(b => Math.round(b.h)))], [true, 2, 43]);
eq("no shape starts left of the first word of any of its lines, so the icon before a label stays out; a note's and a page's neither", [ui, desk, doc].map(s => s.blocks.every(b => b.rows.every((r, k) => r.x >= Math.min(...linesOf(s, b).map(l => firstWord(s, l).x)) && r.x <= firstWord(s, linesOf(s, b)[k]).x))), [true, true, true]);
eq("the two lines of a label share one left edge, only the right one steps", [ui.blocks.filter(b => b.rows.length === 2).length, ui.blocks.filter(b => b.rows.length === 2).every(b => b.rows[0].x === b.rows[1].x && b.rows[0].x === b.x)], [10, true]);
const marked = Ocr.shape({ "width": 400, "height": 100, "words": [{ "x": 10, "y": 10, "w": 8, "h": 20, "text": "—", "line": 0 }, { "x": 30, "y": 10, "w": 80, "h": 20, "text": "Title", "line": 0 }], "lines": [{ "from": 0, "to": 1, "x": 10, "y": 10, "w": 100, "h": 20, "block": "1" }] });
eq("a mark read before a line's first word is left out of its shape", [marked.blocks[0].rows[0].x, marked.blocks[0].x, marked.blocks[0].w], [30, 30, 80]);
eq("an entity's underlines: its part of each line it is on", Ocr.marks(desk, first + 3, first + 3).length, 1);
eq("the box around rows", [Ocr.bounds([{ "x": 10, "y": 20, "w": 100, "h": 30 }, { "x": 5, "y": 50, "w": 50, "h": 30 }]), Ocr.bounds([])], [{ "x": 5, "y": 20, "w": 105, "h": 60 }, null]);
eq("the two carets of a selection", [Ocr.ends(scan, 1, 3, 0, 0), Ocr.ends(scan, 0, 1, 2, 3)], [[{ "word": 1, "at": 0 }, { "word": 3, "at": 4 }], [{ "word": 0, "at": 2 }, { "word": 1, "at": 2 }]]);
eq("a caret on the page: at its letter's share of the word, as tall as its line's row", [Ocr.caretBox(scan, { "word": 0, "at": 0 }), Ocr.caretBox(scan, { "word": 1, "at": 5 }), Ocr.caretBox(scan, { "word": 3, "at": 2 })],
   [{ "x": 20, "y": 20.5, "h": 25 }, { "x": 150, "y": 20.5, "h": 25 }, { "x": 175, "y": 45.5, "h": 25 }]);
const hop = (c, way, unit) => (o => [o.word, o.at])(Ocr.step(scan, { "word": c[0], "at": c[1] }, way, unit));
eq("a caret one word on: the end of its word, then of the next; back: the start of its word, then of the one before", [hop([0, 2], 1, "word"), hop([0, 5], 1, "word"), hop([1, 3], -1, "word"), hop([1, 0], -1, "word")], [[0, 5], [1, 5], [1, 0], [0, 0]]);
eq("it stops at both ends of the text", [hop([5, 2], 1, "word"), hop([0, 0], -1, "word")], [[5, 2], [0, 0]]);
eq("a caret one line down or up: the word nearest across, at the letter under it", [hop([1, 5], 1, "line"), hop([3, 4], -1, "line"), hop([2, 0], 1, "line")], [[3, 0], [1, 5], [4, 0]]);
eq("past the first or the last line: the start or the end of the text", [hop([1, 2], -1, "line"), hop([4, 1], 1, "line")], [[0, 0], [5, 2]]);
const room = { "x": 0, "y": 0, "w": 400, "h": 300 }, bubble = { "w": 120, "h": 40 };
eq("the bubble: centred above the selection", Ocr.float({ "x": 100, "y": 100, "w": 100, "h": 20 }, bubble, room, 8), { "x": 90, "y": 52, "below": false });
eq("no room above: under it", Ocr.float({ "x": 100, "y": 20, "w": 100, "h": 20 }, bubble, room, 8), { "x": 90, "y": 48, "below": true });
eq("no room above nor under: at the edge of the side with more room, inside the picture", [Ocr.float({ "x": 100, "y": 30, "w": 100, "h": 240 }, bubble, room, 8), Ocr.float({ "x": 100, "y": 10, "w": 100, "h": 260 }, bubble, room, 8)], [{ "x": 90, "y": 0, "below": false }, { "x": 90, "y": 260, "below": true }]);
eq("how tall a bubble may be to cover nothing of the selection: the room of the larger side, less the gap", [Ocr.headroom({ "x": 100, "y": 100, "w": 100, "h": 20 }, room, 8), Ocr.headroom({ "x": 100, "y": 200, "w": 100, "h": 20 }, room, 8)], [172, 192]);
const chip = { "w": 120, "h": 30, "least": 60 }, code = { "x": 250, "y": 100, "w": 80, "h": 80 };
eq("a QR code's chip: under the code, its right edge on the code's", Ocr.beside(code, chip, room, 8, []), { "x": 210, "y": 188, "w": 120, "below": true });
eq("text under the code's right half: under it still, its left edge on the code's; under all of it: above; above too: left of it, level with its middle; all taken but the right: right of it",
   [[{ "x": 100, "y": 190, "w": 45, "h": 20 }], [{ "x": 100, "y": 190, "w": 200, "h": 20 }], [{ "x": 100, "y": 190, "w": 200, "h": 20 }, { "x": 100, "y": 60, "w": 200, "h": 30 }], [{ "x": 0, "y": 60, "w": 330, "h": 30 }, { "x": 0, "y": 110, "w": 145, "h": 110 }, { "x": 0, "y": 185, "w": 400, "h": 30 }]].map(avoid => Ocr.beside({ "x": 150, "y": 100, "w": 80, "h": 80 }, chip, room, 8, avoid)),
   [{ "x": 150, "y": 188, "w": 120, "below": true }, { "x": 110, "y": 62, "w": 120, "below": false }, { "x": 22, "y": 125, "w": 120, "below": false }, { "x": 238, "y": 125, "w": 120, "below": false }]);
eq("a code in the bottom right corner with the Text button beside it: above the code, clear of the button, inside the picture", Ocr.beside({ "x": 300, "y": 200, "w": 80, "h": 80 }, chip, room, 8, [{ "x": 240, "y": 262, "w": 30, "h": 30 }]), { "x": 260, "y": 162, "w": 120, "below": false });
// The poster of the fixtures: a code at the picture's foot, lines of text above it and under its left
const poster = [{ "x": 0, "y": 140, "w": 360, "h": 40 }, { "x": 0, "y": 260, "w": 150, "h": 20 }], foot = { "x": 250, "y": 190, "w": 100, "h": 100 };
eq("a code at the picture's foot with text above it: never on the code, left of it and clear of the text; with less room there than the chip is wide, it is given what there is and its text is cut",
   [Ocr.beside(foot, chip, room, 8, poster), Ocr.beside(Object.assign({}, foot, { "x": 100 }), chip, room, 8, poster.slice(0, 1))], [{ "x": 122, "y": 225, "w": 120, "below": false }, { "x": 0, "y": 225, "w": 92, "below": false }]);
const on = (s, box) => Ocr.meet({ "x": s.x, "y": s.y, "w": s.w, "h": chip.h }, box);
eq("every place covers something: the one that covers the least (here a thin line of text above the code rather than a paragraph under it), and still not the code",
   (s => [s.x, s.y, s.w, on(s, code)])(Ocr.beside(code, chip, room, 8, [{ "x": 0, "y": 80, "w": 400, "h": 4 }, { "x": 0, "y": 90, "w": 400, "h": 210 }])), [210, 62, 120, false]);
eq("a chip wider than the picture is as wide as the picture; a code that fills the picture leaves no place but its own foot",
   [Ocr.beside({ "x": 10, "y": 10, "w": 40, "h": 40 }, { "w": 500, "h": 30, "least": 60 }, room, 8, []), Ocr.beside({ "x": 0, "y": 0, "w": 100, "h": 100 }, { "w": 120, "h": 30, "least": 60 }, { "x": 0, "y": 0, "w": 110, "h": 110 }, 8, [])],
   [{ "x": 0, "y": 58, "w": 400, "below": true }, { "x": 0, "y": 80, "w": 110, "below": true }]);
const knob = { "w": 30, "h": 30 };
eq("the Text button: the bottom right corner, left of the zoom's pill when it is there", [Ocr.corner(knob, room, 8, []), Ocr.corner(knob, room, 8, [], 50)], [{ "x": 362, "y": 262, "at": 0 }, { "x": 312, "y": 262, "at": 0 }]);
eq("the zoom's pill goes with it: in the bottom left corner the button stands right of the pill, and text under the pill alone counts", [Ocr.corner(knob, room, 8, [{ "x": 350, "y": 250, "w": 40, "h": 40 }], 50), Ocr.corner(knob, room, 8, [{ "x": 350, "y": 250, "w": 40, "h": 40 }, { "x": 0, "y": 250, "w": 20, "h": 40 }], 50)], [{ "x": 58, "y": 262, "at": 1 }, { "x": 312, "y": 8, "at": 2 }]);
eq("text in all three corners: the one where the least of it is covered", Ocr.corner(knob, room, 8, [{ "x": 300, "y": 250, "w": 100, "h": 50 }, { "x": 0, "y": 285, "w": 100, "h": 15 }, { "x": 300, "y": 0, "w": 100, "h": 50 }]), { "x": 8, "y": 262, "at": 1 });
eq("text or a code there: the bottom left corner, then the top right one, the bottom right one when all three are taken",
   [[{ "x": 350, "y": 250, "w": 40, "h": 40 }], [{ "x": 0, "y": 250, "w": 400, "h": 40 }], [{ "x": 0, "y": 0, "w": 400, "h": 300 }]].map(avoid => Ocr.corner(knob, room, 8, avoid)), [{ "x": 8, "y": 262, "at": 1 }, { "x": 362, "y": 8, "at": 2 }, { "x": 362, "y": 262, "at": 0 }]);
eq("at the left and the right edge: kept inside", [Ocr.float({ "x": 0, "y": 100, "w": 20, "h": 20 }, bubble, room, 8).x, Ocr.float({ "x": 380, "y": 100, "w": 20, "h": 20 }, bubble, room, 8).x], [0, 280]);

// --- the picture as drawn ----------------------------------------------------------------
eq("a view of the same shape: the page fills it", Ocr.fit(400, 200, 200, 100), { "x": 0, "y": 0, "w": 200, "h": 100, "scale": 0.5, "turned": false });
eq("a wider view: bands left and right", Ocr.fit(400, 200, 600, 100), { "x": 200, "y": 0, "w": 200, "h": 100, "scale": 0.5, "turned": false });
eq("a taller view: bands above and under", Ocr.fit(400, 200, 800, 1000, true), { "x": 0, "y": 300, "w": 800, "h": 400, "scale": 2, "turned": true });
eq("no page or no view: nothing, and no division by zero", [Ocr.fit(0, 0, 100, 100), Ocr.fit(400, 200, 0, 100)], [{ "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0, "turned": false }, { "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0, "turned": false }]);
const at = Ocr.fit(400, 200, 600, 100);
eq("a word box lands on the picture as drawn", Ocr.place(scan.words[0], at), { "x": 210, "y": 10, "w": 30, "h": 10 });
eq("a point of the view, back on the page", [Ocr.toPage(210, 10, at), Ocr.toPage(0, 0, at), Ocr.toPage(5, 5, Ocr.fit(0, 0, 9, 9))], [{ "x": 20, "y": 20 }, { "x": -400, "y": 0 }, { "x": -1, "y": -1 }]);
// A page of 400 x 200 read in columns, drawn at half its size beside a band 10 wide
const turnedAt = Object.assign(Ocr.fit(400, 200, 220, 100, true), { "x": 10 });
eq("a turned box lands back on its column: its top on the picture's right", Ocr.place({ "x": 10, "y": 70, "w": 80, "h": 30 }, turnedAt), { "x": 160, "y": 5, "w": 15, "h": 40 });
eq("a point of the view comes back in the scan's own turn", [Ocr.toPage(165, 25, turnedAt), Ocr.toPage(0, 0, Ocr.fit(0, 0, 9, 9, true))], [{ "x": 50, "y": 90 }, { "x": -1, "y": -1 }]);
eq("kept as the scan has it, a box is only scaled; its outline is turned back onto the view", [Ocr.place({ "x": 10, "y": 70, "w": 80, "h": 30 }, turnedAt, true), Ocr.turnPath("M5 35L45 35Z", turnedAt), Ocr.place({ "x": 2, "y": 4, "w": 6, "h": 8 }, at, true)],
   [{ "x": 5, "y": 35, "w": 40, "h": 15 }, "M175 5L175 45Z", Ocr.place({ "x": 2, "y": 4, "w": 6, "h": 8 }, at)]);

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
   [{ "x": 90, "y": 20.5, "w": 60, "h": 21 }, { "x": 20, "y": 49.5, "w": 180, "h": 21 }, { "x": 150, "y": 49.5, "w": 50, "h": 21 }]);
eq("a line the selection does not reach shows nothing", [Ocr.mark(scan, scan.lines[2], 1, 3), Ocr.mark(scan, scan.lines[0], 2, 5)], [null, null]);

// --- links, addresses, phone numbers -----------------------------------------------------
// A fixed day, so a date without its year is the same at every run: Friday 4 December 2026
const now = new Date(2026, 11, 4);
const found = (...lines) => (s => Ocr.entities(s, now).map(e => [e.kind, e.from, e.to, e.value]))(lay(...lines));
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
eq("prices, a version, an IP address, a year: no number; a date is a date", found("0.50 1.20 3.40 9.99", "01.02.2024 1.2.3 192.168.1.10 2024 0.123456789"), [["date", 4, 4, "2024-02-01"]]);
eq("no words, no scan: nothing", [Ocr.entities(Ocr.parse("")), Ocr.entities(null)], [[], []]);
const some = Ocr.entities(lay("call +33 6 12 34 56 78 or ana@example.org"));
eq("the entity a word is part of, and the one a selection is exactly", [Ocr.entityAt(some, 3)?.kind, Ocr.entityAt(some, 0), Ocr.entityOf(some, 1, 6)?.kind, Ocr.entityOf(some, 1, 5), Ocr.entityOf(some, 8, 8)?.value], ["phone", null, "phone", null, "ana@example.org"]);

// --- dates ---------------------------------------------------------------------------------
const day = text => Ocr.dates(text, now).map(d => [text.slice(d.from, d.to), d.value]);
eq("a date in figures: the day first, the year in two or four figures, any of three marks", [day("le 03/12/2026."), day("03.12.2026"), day("3-12-26"), day("(2026-12-03)")], [[["03/12/2026", "2026-12-03"]], [["03.12.2026", "2026-12-03"]], [["3-12-26", "2026-12-03"]], [["2026-12-03", "2026-12-03"]]]);
eq("the month first only when the second number cannot be a month", [day("12/25/2026"), day("5/12/2026")], [[["12/25/2026", "2026-12-25"]], [["5/12/2026", "2026-12-05"]]]);
eq("a date in words, in French, English, German and Spanish", [day("Jeudi 3 décembre 2026"), day("le 1er août 2027"), day("December 3, 2026"), day("on Thursday, 3 December 2026"), day("am 3. Dezember 2026"), day("el 3 de diciembre de 2026")].map(d => d[0]),
   [["Jeudi 3 décembre 2026", "2026-12-03"], ["1er août 2027", "2027-08-01"], ["December 3, 2026", "2026-12-03"], ["Thursday, 3 December 2026", "2026-12-03"], ["3. Dezember 2026", "2026-12-03"], ["3 de diciembre de 2026", "2026-12-03"]]);
eq("without its year: the next such day, today included", [day("jeudi 3 décembre"), day("4 décembre"), day("3 Dec"), day("June 12")].map(d => d[0][1]), ["2027-12-03", "2026-12-04", "2027-12-03", "2027-06-12"]);
eq("a time after it: 14:30, 14h30, 14 h 30, 14 h, 2:30 pm, with or without a word between", [day("3 décembre 2026 à 14 h 30"), day("3 décembre à 14h30"), day("le 3/12/2026 14 h"), day("December 3, 2026 at 2:30 pm"), day("3 Dec 14:32"), day("2026-12-03, 09:05")].map(d => d[0]),
   [["3 décembre 2026 à 14 h 30", "2026-12-03T14:30"], ["3 décembre à 14h30", "2027-12-03T14:30"], ["3/12/2026 14 h", "2026-12-03T14:00"], ["December 3, 2026 at 2:30 pm", "2026-12-03T14:30"], ["3 Dec 14:32", "2027-12-03T14:32"], ["2026-12-03, 09:05", "2026-12-03T09:05"]]);
eq("a day that does not exist is no date", [day("31/02/2026"), day("30 février 2026"), day("00/12/2026"), day("2026-13-01")], [[], [], [], []]);
eq("a version, a decimal, an IP address, a part number, a short word that is also a month: no date", [day("v1.2.2024"), day("version1.2.2024"), day("0.50"), day("192.168.1.10"), day("12-34-5678-9"), day("you may 12 times"), day("in mars 3 rovers")], [[], [], [], [], [], [], []]);
eq("two dates on a line", day("du 3/12/2026 au 5/12/2026").map(d => d[1]), ["2026-12-03", "2026-12-05"]);
eq("a real note: the dates among its words, and a number after one is still a phone number", Ocr.entities(desk, now).map(e => [e.kind, e.value]),
   [["date", "2027-12-03T14:32"], ["date", "2026-12-03T14:30"], ["address", "12 rue de la Paix, 75002 Paris"], ["email", "accueil@example.org"], ["phone", "+33 1 23 45 67 89"], ["link", "https://example.org/offsite"]]);
eq("a date takes its words: the weekday, the time", (e => Ocr.text(desk, e.from, e.to))(Ocr.entities(desk, now)[1]), "Thursday 3 December 2026 at 14:30");
eq("a date and a phone number on one line", found("Call 06 12 34 56 78 before 03/12/2026"), [["phone", 1, 5, "06 12 34 56 78"], ["date", 7, 7, "2026-12-03"]]);

// --- postal addresses ----------------------------------------------------------------------
const street = text => Ocr.addresses(text).map(a => text.slice(a.from, a.to));
eq("a French address, with or without its postal code and town", [street("Rendez-vous au 12 rue de la Paix, 75002 Paris demain"), street("au 5 bis avenue des Champs-Élysées puis"), street("3 place de l'Étoile")], [["12 rue de la Paix, 75002 Paris"], ["5 bis avenue des Champs-Élysées"], ["3 place de l'Étoile"]]);
eq("an English one: a street, a US state and ZIP code, a UK postcode", [street("at 221B Baker Street today"), street("1600 Pennsylvania Ave NW, Washington, DC 20500"), street("10 Downing Street, London SW1A 2AA")], [["221B Baker Street"], ["1600 Pennsylvania Ave NW, Washington, DC 20500"], ["10 Downing Street, London SW1A 2AA"]]);
eq("a German one: the street, then its number", [street("in der Musterstraße 12, 10115 Berlin."), street("Hauptstr. 5")], [["Musterstraße 12, 10115 Berlin"], ["Hauptstr. 5"]]);
eq("a postal code alone, a number before any word, a street without a number: nothing", [street("75002 Paris"), street("12 pommes de terre"), street("rue de la Paix"), street("DC 20500")], [[], [], [], []]);
eq("the town may be on the next line of the block; the sentence after an address is not its end", [found("Venue: 12 rue de la Paix", "75002 Paris"), found("Venue: 12 rue de la Paix", "Contact us")], [[["address", 1, 7, "12 rue de la Paix 75002 Paris"]], [["address", 1, 5, "12 rue de la Paix"]]]);
eq("never across two blocks", (s => (s.lines[1].block = "2", Ocr.entities(s, now).map(e => [e.from, e.to])))(lay("Venue: 12 rue de la Paix", "75002 Paris")), [[1, 5]]);

// --- what a date, an address and a selection open --------------------------------------------
eq("a web search: the engine's fixed address, the text on one line, encoded", [Ocr.searchUrl("duckduckgo", "café  au\nlait & co"), Ocr.searchUrl("google", "a b"), Ocr.searchUrl("qwant", "x")], ["https://duckduckgo.com/?q=caf%C3%A9%20au%20lait%20%26%20co", "https://www.google.com/search?q=a%20b", "https://www.qwant.com/?q=x"]);
eq("an unknown engine is the first one; a long text is cut at 300 characters", [Ocr.searchUrl("x; rm", "a"), Ocr.searchUrl("", "a"), Ocr.searchUrl("google", "a".repeat(999)).length], ["https://duckduckgo.com/?q=a", "https://duckduckgo.com/?q=a", "https://www.google.com/search?q=".length + Ocr.most.query]);
eq("an address on a map: the maps app when there is one, else OpenStreetMap", [Ocr.mapUrl("12 rue de la Paix,\n75002 Paris", true), Ocr.mapUrl("12 rue de la Paix", false)], ["geo:0,0?q=12%20rue%20de%20la%20Paix%2C%2075002%20Paris", "https://www.openstreetmap.org/search?query=12%20rue%20de%20la%20Paix"]);
// ^ stands for a backslash in what is expected
const cal = Ocr.ics("2026-12-03", "Team; offsite, room\\A\nnext", Date.UTC(2026, 11, 4, 9, 30)).split("\r\n");
eq("a calendar file for a day: one event, the whole day, its text escaped", cal, ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Shelf//Live Text//EN", "BEGIN:VEVENT", "UID:" + Date.UTC(2026, 11, 4, 9, 30) + "@shelf", "DTSTAMP:20261204T093000Z", "DTSTART;VALUE=DATE:20261203", "DTEND;VALUE=DATE:20261204", "SUMMARY:Team^; offsite^, room^^A next".replace(/\^/g, "\\"), "END:VEVENT", "END:VCALENDAR", ""]);
eq("with a time: one hour, in the computer's own time; over midnight too", [Ocr.ics("2026-12-03T14:30", "x", 0).split("\r\n").slice(6, 8), Ocr.ics("2026-12-31T23:30", "x", 0).split("\r\n").slice(6, 8)], [["DTSTART:20261203T143000", "DTEND:20261203T153000"], ["DTSTART:20261231T233000", "DTEND:20270101T003000"]]);
eq("no date, no file", [Ocr.ics("tomorrow", "x", 0), Ocr.ics("", "x", 0)], ["", ""]);

// --- QR codes --------------------------------------------------------------------------------
eq("zbarimg: quiet, XML, QR codes only, the picture after --", [Ocr.codeArgv("/h/a b.png", true), Ocr.codeArgv("-x.png", false)], [["zbarimg", "--quiet", "--xml", "--nodbus", "-Sdisable", "-Sqrcode.enable", "--", "/h/a b.png"], ["zbarimg", "--quiet", "--xml", "-Sdisable", "-Sqrcode.enable", "--", "./-x.png"]]);
eq("the code of a poster: its payload, the box around its corners, what it is", Ocr.codes(fixture("qr.xml"), 900, 600), [{ "box": { "x": 598, "y": 298, "w": 204, "h": 204 }, "data": "https://example.org/concert", "kind": "link", "hidden": false }]);
const symbol = (data, more) => "<symbol type='QR-Code' quality='1'>" + (more ?? "<polygon points='+10,+10 +10,+50 +50,+50 +50,+10'/>") + "<data><![CDATA[" + data + "]]></data></symbol>";
const wrap = body => "<barcodes xmlns='http://zbar.sourceforge.net/2008/barcode'><source href='a.png'><index num='0'>" + body + "</index></source></barcodes>";
eq("no polygon (an older zbar): no box", Ocr.codes(wrap(symbol("hello", "")), 100, 100), [{ "box": null, "data": "hello", "kind": "text", "hidden": false }]);
eq("in a picture read in columns, a code's box is turned with the words", Ocr.codes(fixture("qr.xml"), 900, 600, true)[0].box, { "x": 298, "y": 98, "w": 204, "h": 204 });
eq("8 codes at most, a payload cut at 4096 characters, a box kept inside the picture", [Ocr.codes(wrap(symbol("a").repeat(12)), 100, 100).length, Ocr.codes(wrap(symbol("a".repeat(9999))), 100, 100)[0].data.length, Ocr.codes(wrap(symbol("a", "<polygon points='-5,-5 -5,+150 +150,+150 +150,-5'/>")), 100, 100)[0].box], [Ocr.most.codes, Ocr.most.code, { "x": 0, "y": 0, "w": 100, "h": 100 }]);
eq("another kind of code, bytes that are no text, an empty payload, no XML: nothing", [Ocr.codes(wrap(symbol("123").replace("QR-Code", "EAN-13")), 9, 9), Ocr.codes(wrap("<symbol type='QR-Code'><data format='base64' length='2'><![CDATA[AAE=]]></data></symbol>"), 9, 9), Ocr.codes(wrap(symbol("")), 9, 9), Ocr.codes("", 9, 9), Ocr.codes(null, 9, 9)], [[], [], [], [], []]);
eq("a payload outside CDATA has its entities read", Ocr.codes(wrap("<symbol type='QR-Code'><data>a &amp; b &lt;c&gt;</data></symbol>"), 9, 9)[0].data, "a & b <c>");
eq("a chip names a link by its host and path, an address by the address, anything else as it is, on one line", ["https://example.org/concert", "HTTP://www.Example.org/", "mailto:ana@example.org", "tel:+33123456789", "plain\nwords"].map(d => Ocr.codeLabel(Object.assign({ "data": d }, Ocr.codeKind(d)))),
   ["example.org/concert", "Example.org", "ana@example.org", "+33123456789", "plain words"]);
eq("a link's host is what its chip never cuts; nothing else has one", ["https://example.org/concert?x=1", "https://www.example.org", "mailto:ana@example.org", "plain/words"].map(d => Ocr.codeHost(Object.assign({ "data": d }, Ocr.codeKind(d)))), ["example.org", "example.org", "", ""]);
eq("what a payload is", ["https://example.org/a", "HTTP://EXAMPLE.ORG", "mailto:ana@example.org", "tel:+33123456789", "WIFI:T:WPA;S:home;P:hunter2;;", "otpauth://totp/a?secret=JBSWY3DPEHPK3PXP", "BEGIN:VCARD\nFN:Ana\nEND:VCARD", "MECARD:N:Ana;;", "plain words"].map(d => Ocr.codeKind(d).kind),
   ["link", "link", "email", "phone", "wifi", "otp", "contact", "contact", "text"]);
eq("a Wi-Fi password, a sign-in key and anything that reads as a secret are never shown", ["WIFI:T:WPA;S:home;P:hunter2;;", "otpauth://totp/a?secret=JBSWY3DPEHPK3PXP", "ghp_" + "a1B2".repeat(9), "https://example.org/a", "plain words"].map(d => Ocr.codeKind(d).hidden), [true, true, true, false, false]);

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
eq("the reader and its overlay log, toast and save nothing", ["core/Ocr.js", "run/Ocr.qml", "ui/LiveText.qml", "ui/LiveTextAim.qml", "ui/LiveTextButton.qml", "ui/LiveTextBubble.qml", "ui/LiveTextChip.qml"].map(f => read(f).match(/\b(?:console|log|ToastService|PluginService|savePlugin\w*|print)\b\s*[.(]/g)), [null, null, null, null, null, null, null]);
eq("the daemon's toast for a copy says only that it happened", /onCopied: text => feed\.put\(text, \(\) => ToastService\.showInfo\(I18n\.trFor\("shelf", "Text copied"\)\)\)/.test(read("ShelfDaemon.qml")), true);

done();
