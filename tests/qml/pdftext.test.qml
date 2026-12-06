import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Ocr.js" as Ocr
import "core/PdfText.js" as PdfText

// A shelf PDF's page (ui/FilePreview.qml) zooms as a picture does and shows the PDF's own text
// (run/Ocr.qml with core/PdfText.js, ui/LiveText.qml with its button and bubble), with a fake runner
// in place of stat, pdfinfo, mkdir, pdftoppm and pdftotext: once the page is drawn, 300 ms
// later, one pdftotext for that page only, its argv fixed, nothing on its stdin, and never
// tesseract; its words lie over the page, points on pixels; a click takes a block, then all,
// Ctrl+C and the bubble copy through DMS; the wheel zooms about the pointer, the words with the
// page; another page is read in its turn and starts fitted; a page without text has no Text button; a
// page seen again is not read again; a PDF pdftotext cannot read says so; a gone file, a
// machine without pdftotext and Live Text off read nothing; a removed row's words go.
// The XHTML is hand-made and no PDF is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // tools.spawn's stand-in: each run waits for the test to answer it
    property var runs: []
    property var killed: []
    property var sent: []
    property var ran: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.ran.push(argv[0]);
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
    // stat, (pdfinfo,) mkdir and pdftoppm answered in a row: the page is drawn
    function draw(counts) {
        answer(take()[0], "1700000003 9000");
        if (counts)
            answer(take()[0], "Pages:          2\n");
        answer(take()[0], "");
        answer(take()[0], "");
    }

    // The page's picture: the fake pdftoppm draws none, so this one, of the page's shape, stands in
    readonly property string svg: "data:image/svg+xml;charset=utf-8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='300' height='400'><rect width='300' height='400' fill='#ffffff'/></svg>")
    function word(x, y, X, Y, text) {
        return "<word xMin=\"" + x + ".000000\" yMin=\"" + y + ".000000\" xMax=\"" + X + ".000000\" yMax=\"" + Y + ".000000\">" + text + "</word>\n";
    }
    function doc(inside) {
        return "<html xmlns=\"http://www.w3.org/1999/xhtml\">\n<head>\n<title>made up</title>\n</head>\n<body>\n<doc>\n  <page width=\"600.000000\" height=\"800.000000\">\n" + inside + "  </page>\n</doc>\n</body>\n</html>\n";
    }
    // What pdftotext -bbox-layout would print for a page of 600 x 800 points: a block of two
    // lines, then a block of one
    readonly property string xhtml: doc("<flow>\n<block xMin=\"60.000000\" yMin=\"80.000000\" xMax=\"300.000000\" yMax=\"140.000000\">\n<line>\n" + word(60, 80, 160, 100, "Hello") + word(170, 80, 270, 100, "world")
                                        + "</line>\n<line>\n" + word(60, 120, 180, 140, "R&amp;D") + word(190, 120, 300, 140, "here") + "</line>\n</block>\n<block>\n<line>\n" + word(60, 400, 180, 420, "Total:") + word(190, 400, 230, 420, "42")
                                        + "</line>\n</block>\n</flow>\n")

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
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            // Only a copy is answered: the history stays empty
            function sendRequest(method, params, callback) {
                h.sent.push([method, params]);
                if (method === "clipboard.copy")
                    callback({
                        "result": {}
                    });
            }
        }
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    readonly property var ocr: daemon.ocr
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
    property var line: null
    property var stage: null
    property var text: null
    // The page's Text button, what its tooltip says, and a part of the selection's bubble. The
    // fake pdftoppm draws no page: the picture has no height, and a button hides on a picture
    // that small, so the checks ask it what it found rather than whether it shows
    function button() {
        return find(stage, o => o.objectName === "liveButton");
    }
    function said() {
        return find(stage, o => o.objectName === "liveButtonAct")?.tooltipText ?? "";
    }
    function part(name) {
        const o = find(stage, o => o.objectName === name);
        return o && o.visible ? o : null;
    }
    function arrow(tip) {
        return find(peek, o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }
    // The middle of word i, on the overlay
    function at(i) {
        const b = Ocr.place(text.scan.words[i], text.box);
        return [b.x + b.w / 2, b.y + b.h / 2];
    }
    function click(i) {
        text.press(at(i)[0], at(i)[1], false);
        text.release(at(i)[0], at(i)[1]);
    }
    function copies() {
        const out = h.sent.filter(s => s[0] === "clipboard.copy").map(s => s[1].text);
        h.sent = [];
        return out;
    }

    readonly property var steps: [() => {
            h.peek = find(face, o => o.want !== undefined && o.counted !== undefined);
            h.line = find(face, o => o.subject !== undefined && o.leads !== undefined);
            h.stage = find(peek, o => o.objectName === "stage");
            h.text = find(stage, o => o.objectName === "liveText");
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => {};
            daemon.tools.present = {
                "pdftoppm": true,
                "pdfinfo": true
            };
            ["report.pdf", "locked.pdf"].forEach(n => h.add(n));
            h.add("gone.pdf", true);
            pick("report.pdf");
        }, () => {
            draw(true);
            tally.check("the page is drawn in the zooming stage, fitted", [peek.shows, stage.visible, stage.source === peek.done.png, stage.zoom], [true, true, true, 1]);
            tally.check("without pdftotext the page is not aimed at, and nothing asks to install", [peek.words !== null, ocr.target, button().shows], [true, null, false]);
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "pdftotext": true
            });
            tally.check("with it, the page shown is aimed at, and nothing is read at once", [ocr.target?.key === peek.words.key, ocr.target?.page, take().length, line.want !== null], [true, 1, 0, true]);
        }, () => {
            const run = take();
            tally.check("300 ms on the page: one pdftotext, that page only, to stdout", run.map(r => r.argv), [PdfText.argv(path("report.pdf"), 1)]);
            tally.check("the PDF by its path, nothing on its stdin, a band sweeps the page", [run[0]?.argv[6], run[0]?.on.input, said(), text.seeking], [path("report.pdf"), undefined, "Reading the text…", true]);
            answer(run[0], h.xhtml);
            tally.check("its words are held, entities decoded", [ocr.reading, ocr.done?.scan.words.map(w => w.text)], [false, ["Hello", "world", "R&D", "here", "Total:", "42"]]);
            tally.check("the page gets the picture's Text button, which counts them; nothing is drawn at rest", [button().found, said(), text.shown, text.chosenRows.length], [true, "Show text · 2 blocks · 6 words", false, 0]);
            // Same page, same key: only its picture changes, so nothing is read again
            peek.done = Object.assign({}, peek.done, {
                "png": h.svg
            });
        }, () => {
            const b = Ocr.place(text.scan.words[0], text.box);
            tally.check("nothing was read again for the same page", take().length, 0);
            tally.check("the overlay is the page as drawn: same shape, no band", [text.visible, text.has, Math.round(text.width / text.height * 100), Math.round(text.box.x), Math.round(text.box.y)], [true, true, 75, 0, 0]);
            tally.check("points land on the page's pixels: a word a tenth in from the corner", [Math.round(b.x / text.width * 100), Math.round(b.y / text.height * 100), Math.round(b.w / text.width * 100)], [10, 10, 17]);
            click(1);
            tally.check("a click on a word takes its block", [ocr.anchor, ocr.head], [0, 3]);
            const event = {
                "key": Qt.Key_C,
                "modifiers": Qt.ControlModifier,
                "accepted": false
            };
            const toasts = ToastService.said.length;
            face.key(event);
            tally.check("Ctrl+C copies the selection through DMS, the toast never shows it", [event.accepted, copies(), ToastService.said.slice(toasts).map(s => s.trim())], [true, ["Hello world\nR&D here"], ["Text copied"]]);
            click(3);
            tally.check("a click on the block already taken takes all the text; the bubble counts it and offers to copy it", [ocr.anchor, ocr.head, part("liveBubble") !== null, part("liveBubbleSize")?.text, part("liveBubbleAll")], [0, 5, true, "31 characters", null]);
            part("liveBubbleCopy").clicked();
            ocr.clear();
            tally.check("the bubble copies all the text, an empty line between blocks", copies(), ["Hello world\nR&D here\n\nTotal: 42"]);
            // --- zoom, as on a picture
            const frame = text.parent.parent.parent;
            const pill = find(stage, o => o.objectName === "zoomPill");
            const where = () => text.mapToItem(frame, at(4)[0], at(4)[1]);
            const was = where();
            stage.zoomBy(2, was.x, was.y);
            // The pan is free (core/Zoom.js bounds()): the word stays under the pointer both ways
            tally.check("two notches of the wheel on a word: the page larger, the word still under the pointer", [Math.round(stage.zoom * 100), Math.round(where().x - was.x), Math.round(where().y - was.y), pill.visible, text.zoomed], [156, 0, 0, true, true]);
            stage.zoomTo(2, was.x, was.y, false);
            stage.drag(-9999, -9999);
            tally.check("a drag moves the page until its right edge is in the frame's middle, its foot no further than the frame's", [Math.round(stage.ox + frame.width * stage.zoom - frame.width / 2), Math.round(stage.oy + frame.height * stage.zoom - frame.height)], [0, 0]);
            stage.hover(100, 50, Qt.AltModifier);
            tally.check("Alt held: the loupe", find(stage, o => o.objectName === "loupe").visible, true);
            stage.hover(100, 50, 0);
            arrow("Next page").clicked();
        }, () => {
            draw(false);
            tally.check("another page starts fitted, without the last one's words", [peek.done.page, stage.zoom, stage.ox, text.has, ocr.target?.page, ocr.picked], [2, 1, 0, false, 2, false]);
        }, () => {
            const run = take();
            tally.check("page 2 is read in its turn", run.map(r => r.argv), [PdfText.argv(path("report.pdf"), 2)]);
            answer(run[0], doc(""));
            tally.check("a page without text (a scan): nothing over it, no button", [text.has, button().shows], [false, false]);
            arrow("Previous page").clicked();
        }, () => {
            answer(take()[0], "1700000003 9000");
            tally.check("a page seen again has its words at once and is not read again", [peek.done.page, text.has, said(), take().length], [1, true, "Show text · 2 blocks · 6 words", 0]);
            pick("locked.pdf");
        }, () => {
            draw(true);
        }, () => {
            const run = take();
            tally.check("another PDF: its own page 1", run.map(r => r.argv), [PdfText.argv(path("locked.pdf"), 1)]);
            answer(run[0], "", 1);
            tally.check("pdftotext cannot read it: the button says so, the page stays", [said(), button().failed, ocr.failed, peek.shows], ["pdftotext cannot read this page", true, true, true]);
            pick("gone.pdf");
        }, () => {
            tally.check("a file gone missing: nothing runs, nothing aimed at", [take().length, ocr.target, peek.words, line.subject], [0, null, null, null]);
            ocr.on = false;
            pick("report.pdf");
        }, () => {
            answer(take()[0], "1700000003 9000");
            tally.check("Live Text off: the page shows, its text is not read", [peek.shows, ocr.target, line.want, text.visible], [true, null, null, false]);
            ocr.on = true;
            daemon.store.remove(h.ids["report.pdf"]);
            tally.check("a removed row's words go with it", ocr.kept.keys.filter(k => Ocr.owner(k)[1] === String(h.ids["report.pdf"])), []);
        }, () => {
            take();
        }, () => {
            tally.check("tesseract never ran, and at rest nothing runs", [h.ran.includes("tesseract"), take().length], [false, 0]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
