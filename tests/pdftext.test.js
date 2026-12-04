// Pure logic of core/PdfText.js: which PDF page is read, pdftotext's fixed argv, and its
// -bbox-layout answer turned into the scan core/Ocr.js makes of a picture, so Ocr's own
// selection and copy work on it. The XHTML is hand-made after pdftotext's: no PDF was read.
// Run from the plugin root: gjs tests/pdftext.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Pdf = load("PdfText.js");
const Ocr = load("Ocr.js");
const Peek = load("Peek.js");

// --- which page ----------------------------------------------------------------------------
const shown = { "path": "/h/a|b.pdf", "form": "pdf", "key": Peek.key("i7", "/h/a|b.pdf", "1700000003", "pdf", 2), "png": "file:///c/p.png", "page": 2, "pages": 3 };
const want = Pdf.wants(shown);
eq("the page shown is read from the PDF itself", want, { "key": "shelf|i7|/h/a|b.pdf|1700000003|pdf|2", "path": "/h/a|b.pdf", "page": 2 });
eq("its key names the shelf and its row, so its words go with the row", Ocr.owner(want.key), ["shelf", "i7"]);
eq("another page, an edited file: another key", [Pdf.wants(Object.assign({}, shown, { "key": Peek.key("i7", shown.path, "1700000003", "pdf", 3), "page": 3 })).key === want.key,
                                                  Pdf.wants(Object.assign({}, shown, { "key": Peek.key("i7", shown.path, "1700000009", "pdf", 2) })).key === want.key], [false, false]);
eq("no page shown, no page number, a relative path: never read", [Pdf.wants(null), Pdf.wants({ "key": "k", "path": "/a.pdf" }), Pdf.wants({ "key": "k", "path": "a.pdf", "page": 1 })], [null, null, null]);

// --- argv ----------------------------------------------------------------------------------
eq("pdftotext: boxes, that page only, to stdout", Pdf.argv("/h/-x $(rm) \"y\".pdf", 4), ["pdftotext", "-bbox-layout", "-f", "4", "-l", "4", "/h/-x $(rm) \"y\".pdf", "-"]);
eq("a path that could read as an option gets ./, an odd page is page 1", [Pdf.argv("-layout.pdf", 1)[6], Pdf.argv("/a.pdf", 0)[3], Pdf.argv("/a.pdf", 2.9)[5]], ["./-layout.pdf", "1", "2"]);

// --- the XHTML -----------------------------------------------------------------------------
const word = (x, y, X, Y, text) => "          <word xMin=\"" + x.toFixed(6) + "\" yMin=\"" + y.toFixed(6) + "\" xMax=\"" + X.toFixed(6) + "\" yMax=\"" + Y.toFixed(6) + "\">" + text + "</word>\n";
const line = (...words) => "        <line xMin=\"0.000000\" yMin=\"0.000000\" xMax=\"1.000000\" yMax=\"1.000000\">\n" + words.join("") + "        </line>\n";
const block = (...lines) => "      <block xMin=\"0.000000\" yMin=\"0.000000\" xMax=\"1.000000\" yMax=\"1.000000\">\n" + lines.join("") + "      </block>\n";
const page = (w, h, ...blocks) => "  <page width=\"" + w.toFixed(6) + "\" height=\"" + h.toFixed(6) + "\">\n" + (blocks.length ? "    <flow>\n" + blocks.join("") + "    </flow>\n" : "") + "  </page>\n";
const doc = (...pages) => "<!DOCTYPE html PUBLIC \"-//W3C//DTD XHTML 1.0 Transitional//EN\" \"http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd\">\n<html xmlns=\"http://www.w3.org/1999/xhtml\">\n<head>\n<title>Made &amp; up</title>\n"
    + "<meta name=\"Producer\" content=\"none\"/>\n</head>\n<body>\n<doc>\n" + pages.join("") + "</doc>\n</body>\n</html>\n";

const a4 = doc(page(595.276, 841.89,
    block(line(word(56.8, 57.2, 88.1, 70.5, "Hello"), word(91.4, 57.2, 121.4, 70.5, "world")),
          line(word(56.8, 73.2, 96.8, 86.5, "second"), word(100, 73.2, 104, 86.5, " "), word(108, 73.2, 130, 86.5, "line"))),
    block(line(word(56.8, 120, 130.5, 133.3, "R&amp;D"), word(134, 120, 160, 133.3, "&lt;b&gt;"), word(164, 120, 190, 133.3, "&quot;caf&#233;&quot;"), word(194, 120, 230, 133.3, "&amp;lt;")))));
const scan = Pdf.parse(a4);
eq("the page's size, in points", [scan.width, scan.height], [595.276, 841.89]);
eq("its words in reading order, entities decoded, an empty word left out", scan.words.map(w => w.text), ["Hello", "world", "second", "line", "R&D", "<b>", "\"café\"", "&lt;"]);
eq("a word's box, from its two corners", [scan.words[0].x, scan.words[0].y, Math.round(scan.words[0].w * 10) / 10, Math.round(scan.words[0].h * 10) / 10], [56.8, 57.2, 31.3, 13.3]);
eq("each line's first and last word, its box around its words, its block", scan.lines.map(l => [l.from, l.to, l.x, Math.round(l.y * 10) / 10, Math.round(l.w * 10) / 10, l.block]),
   [[0, 1, 56.8, 57.2, 64.6, "0"], [2, 3, 56.8, 73.2, 73.2, "0"], [4, 7, 56.8, 120, 173.2, "1"]]);
eq("every word knows its line", scan.words.map(w => w.line), [0, 0, 1, 1, 2, 2, 2, 2]);
eq("Ocr's own selection works on it: a block, its text, all of it", [Ocr.blockOf(scan, 2), Ocr.blocks(scan), Ocr.text(scan, 0, 3), Ocr.all(scan).split("\n\n").length], [[0, 3], 2, "Hello world\nsecond line", 2]);
eq("a word lands on the page as drawn: half the size, half the place", (() => {
    const at = Ocr.place(scan.words[0], Ocr.fit(scan.width, scan.height, scan.width / 2, scan.height / 2));
    return [Math.round(at.x * 10) / 10, Math.round(at.y * 10) / 10, Ocr.wordAt(scan, 60, 60, 0)];
})(), [28.4, 28.6, 0]);

eq("a page with no words (a scan): its size, nothing to select", Pdf.parse(doc(page(612, 792))), { "width": 612, "height": 792, "words": [], "lines": [], "blocks": [] });
eq("only the first page of an answer", Pdf.parse(doc(page(612, 792, block(line(word(10, 10, 40, 20, "one")))), page(100, 100, block(line(word(1, 1, 4, 2, "two")))))).words.map(w => w.text), ["one"]);
eq("not an answer, nothing: an empty scan", [Pdf.parse("Syntax Error: no"), Pdf.parse(""), Pdf.parse(undefined)].map(s => [s.width, s.height, s.words.length]), [[0, 0, 0], [0, 0, 0], [0, 0, 0]]);
eq("a word without a box or turned inside out is left out", Pdf.parse(doc(page(612, 792, block(line("          <word>bare</word>\n", word(50, 10, 40, 20, "back"), word(10, 10, 40, 20, "kept")))))).words.map(w => w.text), ["kept"]);
eq("at most 3000 words are laid out", Pdf.parse(doc(page(612, 792, block(line(...Array.from({ "length": Ocr.most.words + 5 }, () => word(10, 10, 40, 20, "w"))))))).words.length, Ocr.most.words);
// A portrait page turned a quarter: its size is given before the turn, its words after it
eq("a turned page: the size follows its words", (() => {
    const s = Pdf.parse(doc(page(612, 792, block(line(word(700, 500, 760, 520, "wide"))))));
    return [s.width, s.height];
})(), [792, 612]);
eq("a word past the page both ways turns nothing", (() => {
    const s = Pdf.parse(doc(page(612, 792, block(line(word(700, 800, 900, 820, "out"))))));
    return [s.width, s.height];
})(), [612, 792]);

done();
