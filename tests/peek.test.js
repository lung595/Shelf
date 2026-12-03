// Pure logic of core/Peek.js: which preview a shelf file gets from its name or a mime, its
// language, the fixed argv of stat, head, bat, pandoc, pdfinfo and pdftoppm (the path last,
// after "--") and of soffice (an absolute path, as it takes no "--"), where a page and an office
// document's PDF are kept, the cache keys, the 64 KiB / 500-line bounds, the Markdown
// that reaches nothing, the links a click may open and the LRU's bound. Every name is made up.
// Run from the plugin root: gjs tests/peek.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Peek = load("Peek.js");
const Catalogue = load("Catalogue.js");

// --- which preview ---------------------------------------------------------------------
eq("Markdown by its extension, any case", ["notes.md", "READ.MARKDOWN", "a.mdown", "b.mkd"].map(n => Peek.form(n, "")), ["md", "md", "md", "md"]);
eq("text and code files", ["a.txt", "app.conf", "s.ini", "t.cfg", "run.sh", "m.py", "w.js", "t.ts", "c.yaml", "c.yml", "p.toml",
                           "Main.qml", "m.c", "m.h", "m.cpp", "lib.rs", "main.go", "init.lua", "s.css", "i.html", "f.xml", "q.sql"].map(n => Peek.form(n, "")).every(f => f === "code"), true);
eq("text files known by their whole name", ["Makefile", "README", "LICENSE", ".bashrc"].map(n => Peek.form(n, "")), ["code", "code", "code", "code"]);
eq("PDF", [Peek.form("Report.PDF", ""), Peek.form("scan", "application/pdf")], ["pdf", "pdf"]);
eq("office through pandoc, xlsx and pptx too (pandoc 3.8.3 on)", ["a.docx", "a.odt", "a.rtf", "a.epub", "a.xlsx", "a.pptx"].map(n => Peek.form(n, "")), ["office", "office", "office", "office", "office", "office"]);
eq("a text/* mime makes any name a text file; text/markdown is Markdown", [Peek.form("notes", "text/plain"), Peek.form("x.weird", "text/x-csrc"), Peek.form("x", "text/markdown")], ["code", "code", "md"]);
eq("the families of ui/peek/, by extension", ["photo.JPG", "clip.mkv", "song.mp3", "disk.iso", "a.tar.gz", "x.rpm", "f.otf", "d.json", "x.log"].map(n => Peek.form(n, "")),
   ["image", "video", "audio", "iso", "archive", "package", "font", "json", "log"]);
eq("TypeScript stays code, any other named file is binary, no name is none", ["t.ts", "a.doc", "noext", "a.img", ""].map(n => Peek.form(n, "")), ["code", "binary", "binary", "binary", ""]);
eq("each family has its view, and each program needed a package", [Object.keys(Peek.families).concat(["folder", "binary"]).every(f => Peek.loaded[f] !== undefined),
   Object.values(Peek.needs).every(t => Catalogue.pkgs[t] !== undefined)], [true, true]);

// --- language --------------------------------------------------------------------------
eq("the extension names the language, with Code's label", [Peek.langOf("a.py"), Peek.langOf("B.YML"), Peek.langOf("x.hpp"), Peek.langOf("run.sh")],
   [{ "lang": "py", "label": "Python" }, { "lang": "yaml", "label": "YAML" }, { "lang": "cpp", "label": "C++" }, { "lang": "bash", "label": "Bash" }]);
eq("every extension's language is one Code knows", Object.values(Peek.langs).filter(l => l !== "").every(l => Code().labels[l] !== undefined), true);
function Code() {
    return load("Code.js");
}
eq("no language from the name: Code.detect decides, else the badge says the extension", [Peek.langOf("a.txt"), Peek.langOf("x.log"), Peek.langOf("README"), Peek.labelOf("x.log"), Peek.labelOf("a.txt"), Peek.labelOf("README")], [null, null, null, "LOG", "", ""]);

// --- argv: fixed words, the path last after "--" ---------------------------------------
const odd = "/home/u/-x $(rm) \"y\".py";
eq("stat: mtime and size", Peek.statArgv(odd), ["stat", "-L", "-c", "%Y %s", "--", odd]);
eq("stat's answer", [Peek.stamped("1700000000 2048\n"), Peek.stamped(""), Peek.stamped("stat: cannot statx")], [{ "stamp": "1700000000", "size": 2048 }, null, null]);
eq("head: the first 64 KiB", Peek.headArgv(odd), ["head", "-c", "65536", "--", odd]);
eq("bat reads the path itself, 500 lines at most", Peek.batArgv("py", odd), ["bat", "--no-config", "--color=always", "--paging=never", "--style=plain", "--wrap=never", "--theme=ansi", "--line-range=:500", "--language", "py", "--", odd]);
eq("bat without a language picks it from the name", Peek.batArgv("", "/d/app.conf").slice(-3), ["--line-range=:500", "--", "/d/app.conf"]);
eq("pandoc: sandboxed, its reader named, GitHub Markdown out", [Peek.pandocArgv("/d/-a.docx"), Peek.pandocArgv("/d/b.ODT")[2], Peek.pandocArgv("/d/c.xlsx")[2]],
   [["pandoc", "--sandbox", "--from=docx", "--to=gfm", "--", "/d/-a.docx"], "--from=odt", "--from=xlsx"]);
eq("pdfinfo and its page count", [Peek.pdfinfoArgv(odd), Peek.pages("Title: x\nPages:          12\nEncrypted: no\n"), Peek.pages("garbage")], [["pdfinfo", "--", odd], 12, 0]);
eq("pdftoppm: one page at 96 dpi to <prefix>.png", Peek.pageArgv(odd, 3, "/c/dms-shelf/preview/i1/p"), ["pdftoppm", "-png", "-r", "96", "-f", "3", "-l", "3", "-singlefile", "--", odd, "/c/dms-shelf/preview/i1/p"]);
eq("no argv holds a path before its \"--\"", [Peek.statArgv(odd), Peek.headArgv(odd), Peek.batArgv("", odd), Peek.pandocArgv(odd), Peek.pdfinfoArgv(odd), Peek.pageArgv(odd, 1, "/p")].every(a => a.indexOf(odd) > a.indexOf("--") && a.indexOf("--") > 0), true);
eq("soffice: its own profile, PDF into outDir, killed past 30 s; an absolute path, never an option", Peek.officeArgv("/d/-a b.docx", "/c/p/x.pdf.part", "/c/dms shelf/lo-profile"),
   ["timeout", "-k", "5", "30", "soffice", "-env:UserInstallation=file:///c/dms%20shelf/lo-profile", "--headless", "--convert-to", "pdf", "--outdir", "/c/p/x.pdf.part", "/d/-a b.docx"]);
eq("soffice refuses a path or a folder that could read as an option", [Peek.officeArgv("-a.docx", "/o", "/p"), Peek.officeArgv("a.docx", "/o", "/p"), Peek.officeArgv("/a.docx", "--outdir", "/p")], [null, null, null]);
eq("soffice's PDF is named after the document", [Peek.officeOut("/o", "/d/Report.v2.docx"), Peek.officeOut("/o", "/d/-x.odt")], ["/o/Report.v2.pdf", "/o/-x.pdf"]);
const made = Peek.officePdf("/c/dms-shelf", "i1a", "/d/a.docx", "1700000000");
eq("an office document's PDF: per row, file and mtime, beside its pages", [made.startsWith("/c/dms-shelf/preview/i1a/"), /^[0-9a-f]{16}-1700000000\.pdf$/.test(made.split("/").pop()),
   made === Peek.officePdf("/c/dms-shelf", "i1a", "/d/a.docx", "1700000001"), Peek.officePdf("/c/dms-shelf", "../i", "/d/a.docx", "1/../2").split("/").slice(-2)], [true, true, false, ["___i", Peek.hash("/d/a.docx") + "-12.pdf"]]);
eq("the programs are the Catalogue's, so a missing one gets its Install", ["bat", "pandoc", "pdftoppm", "pdfinfo", "soffice"].map(t => Catalogue.pkgs[t]), ["bat", "pandoc-cli", "poppler-utils", "poppler-utils", "libreoffice-writer"]);

// --- where a page goes, the cache keys -------------------------------------------------
const page = Peek.pageFile("/c/dms-shelf", "i1a", "/d/a.pdf", "1700000000", 2);
eq("a page per row, file, mtime and page, under the cache", [page.startsWith("/c/dms-shelf/preview/i1a/"), /^[0-9a-f]{16}-1700000000-2$/.test(page.split("/").pop())], [true, true]);
eq("another file, mtime or page: another name", new Set([page, Peek.pageFile("/c/dms-shelf", "i1a", "/d/b.pdf", "1700000000", 2), Peek.pageFile("/c/dms-shelf", "i1a", "/d/a.pdf", "1700000001", 2), Peek.pageFile("/c/dms-shelf", "i1a", "/d/a.pdf", "1700000000", 3)]).size, 4);
eq("an id or a stamp never leaves the row's folder", [Peek.pagesDir("/c/dms-shelf", "../x"), Peek.pageFile("/c/dms-shelf", "i", "/a", "1/../2", 0).split("/").pop().split("-").slice(1)], ["/c/dms-shelf/preview/___x", ["12", "1"]]);
eq("a place's rows share one folder, a shelf row keeps its own", [Peek.pagesDir("/c", "place37"), Peek.pagesDir("/c", "place"), Peek.pagesDir("/c", "placeX1"), Peek.pagesDir("/c", "i1a")], ["/c/preview/place", "/c/preview/place", "/c/preview/placeX1", "/c/preview/i1a"]);
eq("the hash is stable and 16 hex digits", [Peek.hash("/d/a.pdf"), Peek.hash("/d/a.pdf") === Peek.hash("/d/a.pdF")], [Peek.hash("/d/a.pdf"), false]);
eq("cache keys: row, path, mtime, kind, page", [Peek.key("i1", "/a", "1", "pdf", 2), Peek.key("i1", "/a", "1", "md"), Peek.key("i1", "/a", "2", "md") === Peek.key("i1", "/a", "1", "md"), Peek.key("i2", "/a", "1", "md") === Peek.key("i1", "/a", "1", "md")],
   ["i1|/a|1|pdf|2", "i1|/a|1|md|0", false, false]);

// --- the bounds ------------------------------------------------------------------------
eq("a small file is read whole", Peek.head("a\nb\n", 4), { "text": "a\nb\n", "cut": false });
const big = "line\n".repeat(13107) + "half";
eq("a file past 64 KiB: whole lines only, and said cut", [Peek.head(big.slice(0, 65536), 200000).text.endsWith("line\n"), Peek.head(big.slice(0, 65536), 200000).cut], [true, true]);
eq("one long line past 64 KiB: 64 Ki characters, no broken last one", [Peek.head("x".repeat(65535) + "\uFFFD", 70000).text.length, Peek.head("x".repeat(65535) + "\uD83D", 70000).text.length], [65535, 65535]);
eq("pandoc's answer is cut at 64 KiB too", [Peek.answer("p\n".repeat(40000)).text.length <= 65536, Peek.answer("p\n".repeat(40000)).cut, Peek.answer("short\n").cut], [true, true, false]);
eq("the bounds: 64 KiB, 500 lines, 20 previews", [Peek.most.bytes, Peek.most.lines, Peek.most.kept], [65536, 500, 20]);

// --- Markdown that reaches nothing, links a click may open -----------------------------
eq("raw HTML and images are only text, the look kept", Peek.tame("# T\n<img src=\"http://x/p.png\"> ![a](http://x/b.png) </div> <!-- c -->"),
   "# T\n<\u200Bimg src=\"http://x/p.png\"> !\u200B[a](http://x/b.png) <\u200B/div> <\u200B!-- c -->");
eq("a lone < or a comparison stays as it is", Peek.tame("a < b, 1<2, x <= y"), "a < b, 1<2, x <= y");
eq("web and mail links open; files, scripts and relative ones do not", ["https://example.org/a", "http://x.y", "mailto:a@b.c", "file:///etc/passwd", "javascript:alert(1)", "notes.md", "", "https://a b"].map(Peek.link),
   ["https://example.org/a", "http://x.y", "mailto:a@b.c", "", "", "", "", ""]);

eq("links in the theme's colour, as Qt's own <a>", Peek.ink("see [the notes](https://x.org/a?b=1&c=\"2\" \"T\") and [x](mailto:a@b.c)", "#d0bcff"),
   "see <a href=\"https://x.org/a?b=1&amp;c=&quot;2&quot;\" style=\"color:#d0bcff\">the notes</a> and <a href=\"mailto:a@b.c\" style=\"color:#d0bcff\">x</a>");
eq("code keeps its links as written", Peek.ink("`[a](b)` [c](d)\n```\n[e](f)\n```\n    [g](h)\n~~~md\n[i](j)\n~~~\n[k](l)", "#fff"),
   "`[a](b)` <a href=\"d\" style=\"color:#fff\">c</a>\n```\n[e](f)\n```\n    [g](h)\n~~~md\n[i](j)\n~~~\n<a href=\"l\" style=\"color:#fff\">k</a>");
eq("a tamed label stays text", Peek.ink(Peek.tame("[<b>x</b>](https://y)"), "#fff"), "<a href=\"https://y\" style=\"color:#fff\">&lt;\u200Bb>x&lt;\u200B/b></a>");

// --- the LRU ---------------------------------------------------------------------------
const cache = Peek.lru(3);
const out = [];
["a", "b", "c"].forEach(k => out.push(...Peek.put(cache, k, k.toUpperCase())));
eq("under its bound nothing goes", [out, cache.keys], [[], ["a", "b", "c"]]);
eq("a read makes it the most recent", [Peek.get(cache, "a"), cache.keys, Peek.get(cache, "z")], ["A", ["b", "c", "a"], undefined]);
eq("past its bound the least recent goes, handed back", [Peek.put(cache, "d", "D"), cache.keys, "b" in cache.values], [["B"], ["c", "a", "d"], false]);
eq("putting a kept key again only moves it", [Peek.put(cache, "c", "C2"), cache.keys, Peek.get(cache, "c")], [[], ["a", "d", "c"], "C2"]);
const full = Peek.lru();
for (let i = 0; i < 50; i++)
    Peek.put(full, "k" + i, i);
eq("the default LRU keeps 20", [full.keys.length, Object.keys(full.values).length, full.keys[0]], [20, 20, "k30"]);

done();
