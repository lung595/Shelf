import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek

// The real preview of shelf files (ui/FilePreview.qml) on real store rows, with a fake runner in
// place of stat, head, bat, pandoc, pdfinfo, pdftoppm and pkexec: nothing runs at rest or for a
// gone row; a Markdown file is read once selected and rendered by Qt with its HTML and images
// tamed, only a web link opens on a click; a text file goes to Source's card, bat reading its path
// after "--" (500 lines, no stdin) and the header saying when it is cut; a PDF without
// poppler-utils and a document without pandoc keep the plain preview with a greyed Install, which
// installs through the Catalogue's path; a PDF page is drawn into the cache's preview folder and
// turned with the arrows; xlsx that pandoc cannot read is said so; with soffice an office
// document is made a PDF once in the row's folder (its own profile, an absolute path) and paged as
// one, one too slow said so; a run still going when the selection moves is killed; a preview seen again is not read again; a removed row's pages go.
// Every file is made up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // tools.spawn's stand-in: each run waits for the test to answer it
    property var runs: []
    property var killed: []
    property var opened: []
    property var stored: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => h.killed.push(argv[0])
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    function kills() {
        const out = h.killed;
        h.killed = [];
        return out;
    }

    property var ids: ({})
    function add(name, missing) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": "",
            "missing": missing === true
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    function path(name) {
        return "/made/up/" + name;
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    // children and data overlap: each item is visited once
    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            walk(kid, test, out, seen);
        return out;
    }
    function find(node, test) {
        return walk(node, test, [])[0] ?? null;
    }
    property var peek: null
    property var hero: null
    property var prose: null
    function source() {
        return find(peek, o => o.painted !== undefined && o.file !== undefined);
    }
    function words() {
        return walk(source(), o => o.word !== undefined && o.bare !== undefined && o.visible && o.word !== "", []).map(o => o.word);
    }
    function button(tip) {
        return find(peek, o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }
    function said() {
        return walk(peek, o => o.text !== undefined && o.font !== undefined && o.visible && o.text !== "" && o.textFormat !== Text.MarkdownText, []).map(o => o.text);
    }
    function picture() {
        return find(peek, o => o.fillMode !== undefined && o.sourceSize !== undefined && o.visible);
    }

    readonly property var md: "# Notes\n\nSee [the site](https://example.org/a) and [a file](file:///etc/passwd).\n\n<img src=\"http://x.invalid/p.png\">\n![shot](http://x.invalid/b.png)\n"

    readonly property var steps: [() => {
            h.peek = find(face, o => o.want !== undefined && o.counted !== undefined);
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined);
            h.prose = find(h.peek, o => o.textFormat === Text.MarkdownText);
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.files.runner = (argv, done) => h.opened.push(argv);
            daemon.store.runner = (argv, input, done) => h.stored.push(argv);
            daemon.tools.present = {
                "dnf": true,
                "bat": true,
                "python3": true
            };
            ["notes.md", "tool.py", "big.conf", "report.pdf", "letter.docx", "sheet.xlsx"].forEach(n => h.add(n));
            h.add("gone.txt", true);
            h.add("photo.jpg");
            pick("photo.jpg");
        }, () => {
            tally.check("at rest on a picture nothing runs, its thumbnail stays", [take().length, peek.shows, hero.visible], [0, false, true]);
            pick("notes.md");
        }, () => {
            const stat = take();
            tally.check("a selected file: stat first, its path after --", stat.map(r => r.argv), [Peek.statArgv(path("notes.md"))]);
            answer(stat[0], "1700000000 180");
            const head = take();
            tally.check("then its first 64 KiB, no program for Markdown", head.map(r => r.argv), [Peek.headArgv(path("notes.md"))]);
            answer(head[0], h.md);
            tally.check("Markdown is rendered in the preview's place", [peek.shows, prose.visible, hero.visible, prose.textFormat === Text.MarkdownText], [true, true, false, true]);
            tally.check("its HTML and images are only text", [prose.text.includes("<img"), prose.text.includes("!["), prose.text.includes("<​img"), prose.text.includes("# Notes")], [false, false, true, true]);
            tally.check("its links in the theme's colour, still links", [prose.text.includes("<a href=\"https://example.org/a\" style=\"color:" + Theme.primary + "\">the site</a>"), prose.text.includes("[the site]")], [true, false]);
            prose.linkActivated("file:///etc/passwd");
            prose.linkActivated("javascript:alert(1)");
            tally.check("a file or script link opens nothing", h.opened, []);
            prose.linkActivated("https://example.org/a");
            tally.check("a web link opens on a click, in its app", h.opened, [["gio", "open", "https://example.org/a"]]);
            pick("tool.py");
        }, () => {
            const stat = take();
            answer(stat[0], "1700000001 46");
            answer(take()[0], "def add(a, b):\n    return a + b\n");
        }, () => {
            const bat = take();
            tally.check("a code file: bat reads its path after --, 500 lines, its language from the name", bat.map(r => r.argv), [Peek.batArgv("py", path("tool.py"))]);
            tally.check("nothing on bat's stdin", bat[0]?.on.input, undefined);
            tally.check("Source's card in the preview's place, the header says Python", [source().visible, hero.visible, words()[0]], [true, false, "Python"]);
            tally.check("a whole file is not said cut, nor judged", words().filter(w => w.startsWith("First") || w.startsWith("Valid")), []);
            pick("big.conf");
        }, () => {
            tally.check("moving on kills bat still going", kills(), ["bat"]);
            const stat = take();
            answer(stat[0], "1700000002 200000");
            answer(take()[0], "one\ntwo\nthree\n");
        }, () => {
            const bat = take();
            tally.check("no language from the name: bat picks it, still after --", [bat[0]?.argv.includes("--language"), bat[0]?.argv.slice(-3)], [false, ["--line-range=:500", "--", path("big.conf")]]);
            tally.check("a file larger than its read: the header says so", words().some(w => w.startsWith("First ")), true);
            answer(bat[0], "one\ntwo\nthree\n");
            tally.check("bat's lines in the card", source().lines, ["one", "two", "three"]);
            pick("report.pdf");
        }, () => {
            // Source kills its ended bat run again on the way out: a no-op for a real run
            kills();
            tally.check("a PDF without poppler-utils: nothing runs, the plain preview stays", [take().length, peek.shows, hero.visible], [0, false, true]);
            const install = button("Install poppler-utils");
            tally.check("its Install, greyed, and what it needs", [install !== null, install?.iconColor === Theme.onSurface_38, said().includes("Preview needs poppler-utils")], [true, true, true]);
            install.clicked();
            const run = take();
            tally.check("the Install goes through the Catalogue's path", run.map(r => r.argv), [["pkexec", "dnf", "install", "-y", "poppler-utils"]]);
            tally.check("installing is said", button("Installing poppler-utils…") !== null, true);
            answer(run[0], "", 0);
            // The probe after it finds the programs
            const probe = take()[0];
            ["bat", "python3", "pdftoppm", "pdfinfo", "dnf"].forEach(t => probe.on.stdout(t));
            probe.on.exit(0);
        }, () => {
            answer(take()[0], "1700000003 9000");
            const info = take();
            tally.check("installed: pdfinfo counts the pages", info.map(r => r.argv), [Peek.pdfinfoArgv(path("report.pdf"))]);
            answer(info[0], "Title: made up\nPages:          3\n");
            const dir = Peek.pagesDir(daemon.store.cacheRoot, h.ids["report.pdf"]);
            const mkdir = take();
            tally.check("the row's page folder, private, under the cache", mkdir.map(r => r.argv), [["mkdir", "-p", "-m", "700", "--", daemon.store.cacheRoot + "/preview", dir]]);
            answer(mkdir[0], "");
            const page = take();
            const prefix = Peek.pageFile(daemon.store.cacheRoot, h.ids["report.pdf"], path("report.pdf"), "1700000003", 1);
            tally.check("pdftoppm draws page 1 at 96 dpi into it", page.map(r => r.argv), [Peek.pageArgv(path("report.pdf"), 1, prefix)]);
            answer(page[0], "");
            tally.check("the page shows, with 1 / 3", [peek.shows, hero.visible, picture()?.source.toString(), said().includes("1 / 3")], [true, false, "file://" + prefix + ".png", true]);
            tally.check("no page before the first", button("Previous page")?.enabled, false);
            // Wide, the keys turn it as Papers' do; nothing is drawn until they rest (one load, Qt.callLater)
            face.previewing = true;
            const turn = (k, mods) => {
                const e = {
                    "key": k,
                    "text": "",
                    "modifiers": mods ?? Qt.NoModifier,
                    "accepted": false,
                    "isAutoRepeat": false
                };
                face.key(e);
                return [e.accepted, peek.page];
            };
            tally.check("wide: PgUp on the first page stays there, End goes to the last, PgDn past it stays, PgUp the one before, Home the first",
                        [turn(Qt.Key_PageUp), turn(Qt.Key_End), turn(Qt.Key_PageDown), turn(Qt.Key_PageUp), turn(Qt.Key_Home)], [[true, 1], [true, 3], [true, 3], [true, 2], [true, 1]]);
            tally.check("with Ctrl, a page key is not the page's", peek.key({
                "key": Qt.Key_PageDown,
                "modifiers": Qt.ControlModifier
            }), false);
            face.previewing = false;
            button("Next page").clicked();
        }, () => {
            answer(take()[0], "1700000003 9000");
            answer(take()[0], "");
            const page = take();
            tally.check("the next arrow draws page 2, counted once", page.map(r => [r.argv[0], r.argv[5]]), [["pdftoppm", "2"]]);
            tally.check("page 1 stays until page 2 is drawn", said().includes("1 / 3"), true);
            pick("letter.docx");
        }, () => {
            tally.check("moving on kills pdftoppm still going", kills(), ["pdftoppm"]);
            tally.check("a document without pandoc: nothing runs, its Install greyed", [take().length, hero.visible, button("Install pandoc-cli")?.iconColor === Theme.onSurface_38], [0, true, true]);
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "pandoc": true
            });
        }, () => {
            answer(take()[0], "1700000004 5000");
            const pandoc = take();
            tally.check("pandoc reads it as docx, sandboxed, the path after --", pandoc.map(r => r.argv), [Peek.pandocArgv(path("letter.docx"))]);
            answer(pandoc[0], "# Letter\n\nHello **there**.\n");
            tally.check("its Markdown is rendered", [peek.shows, prose.visible, prose.text], [true, true, "# Letter\n\nHello **there**.\n"]);
            pick("sheet.xlsx");
        }, () => {
            answer(take()[0], "1700000005 7000");
            tally.check("xlsx goes to pandoc's own reader", take().map(r => r.argv[2]), ["--from=xlsx"]);
            pick("gone.txt");
        }, () => {
            tally.check("moving on kills pandoc still going", kills(), ["pandoc"]);
            tally.check("a gone row: nothing runs, no preview", [take().length, peek.shows, said()], [0, false, []]);
            pick("sheet.xlsx");
        }, () => {
            answer(take()[0], "1700000005 7000");
            const pandoc = take();
            pandoc[0].on.stderr && pandoc[0].on.stderr("Unknown input format xlsx");
            answer(pandoc[0], "", 21);
            const note = button("pandoc cannot read this file");
            tally.check("pandoc cannot read it: said, greyed, the plain preview kept", [said().includes("pandoc cannot read this file"), note?.enabled, note?.iconColor === Theme.onSurface_38, hero.visible, peek.shows], [true, false, true, true, false]);
            pick("notes.md");
        }, () => {
            const stat = take();
            answer(stat[0], "1700000000 180");
            tally.check("a file seen again, unchanged: no new read", [take().length, peek.shows, prose.text.includes("# Notes")], [0, true, true]);
            h.stored = [];
            daemon.store.remove(h.ids["report.pdf"]);
            tally.check("a removed row's pages go with it", h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), [Peek.pagesDir(daemon.store.cacheRoot, h.ids["report.pdf"])]);
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "soffice": true
            });
            h.add("slides.odt");
            h.add("late.docx");
            pick("slides.odt");
        }, () => {
            const root = daemon.store.cacheRoot;
            const id = h.ids["slides.odt"];
            const made = Peek.officePdf(root, id, path("slides.odt"), "1700000006");
            answer(take()[0], "1700000006 8000");
            const kept = take();
            tally.check("soffice there: its PDF looked for first, per file and mtime", kept.map(r => r.argv), [Peek.statArgv(made)]);
            answer(kept[0], "", 1);
            const mkdir = take();
            tally.check("none yet: soffice's folder, private, beside the pages", mkdir.map(r => r.argv), [["mkdir", "-p", "-m", "700", "--", root + "/preview", Peek.pagesDir(root, id), made + ".part"]]);
            answer(mkdir[0], "");
            const soffice = take();
            tally.check("soffice makes it a PDF: its own profile, the absolute path last, killed past 30 s", soffice.map(r => r.argv), [Peek.officeArgv(path("slides.odt"), made + ".part", root + "/lo-profile")]);
            answer(soffice[0], "");
            const mv = take();
            tally.check("the PDF made takes its kept name", mv.map(r => r.argv), [["mv", "-T", "--", made + ".part/slides.pdf", made]]);
            answer(mv[0], "");
            const info = take();
            tally.check("then paged as a PDF: pdfinfo reads the PDF made", info.map(r => r.argv), [Peek.pdfinfoArgv(made)]);
            answer(info[0], "Pages:          2\n");
            answer(take()[0], "");
            const page = take();
            const prefix = Peek.pageFile(root, id, path("slides.odt"), "1700000006", 1);
            tally.check("pdftoppm draws its page 1", page.map(r => r.argv), [Peek.pageArgv(made, 1, prefix)]);
            answer(page[0], "");
            tally.check("the page shows with its arrows, its text read from the PDF made", [peek.shows, hero.visible, prose.visible, said().includes("1 / 2"), button("Next page")?.enabled, peek.words?.path], [true, false, false, true, true, made]);
            pick("late.docx");
        }, () => {
            answer(take()[0], "1700000007 9000");
            answer(take()[0], "", 1);
            answer(take()[0], "");
            tally.check("soffice runs", take().map(r => r.argv[4]), ["soffice"]);
            pick("slides.odt");
        }, () => {
            tally.check("moving on kills soffice still going", kills(), ["timeout"]);
            answer(take()[0], "1700000006 8000");
            tally.check("a document made a PDF seen again: no new read", [take().length, said().includes("1 / 2")], [0, true]);
            pick("late.docx");
        }, () => {
            answer(take()[0], "1700000007 9000");
            answer(take()[0], "", 1);
            answer(take()[0], "");
            answer(take()[0], "", 124);
            tally.check("soffice too slow: said, nothing else runs, the plain preview kept", [said().includes("LibreOffice took too long to read this file"), take().length, hero.visible], [true, 0, true]);
            h.add("book.epub");
            pick("book.epub");
        }, () => {
            answer(take()[0], "1700000008 7000");
            tally.check("an EPUB, which LibreOffice cannot import, goes to pandoc even with soffice there", take().map(r => r.argv), [Peek.pandocArgv(path("book.epub"))]);
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
