import QtQuick
import QtTest
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Feed.js" as Feed
import "core/Ocr.js" as Ocr

// Live text over pictures (run/Ocr.qml, ui/LiveText.qml, ui/LiveTextLine.qml) on real rows, with a
// fake runner in place of tesseract, install, sh and pkexec: nothing is read for a text file, a
// held secret or a made-up row; a picture is read 300 ms after its row is selected, never the
// rows passed on the way, tesseract's argv fixed and nothing on its stdin; moving on, closing
// the face or a run too long kills it; its words lie over the picture, a drag selects from word
// to word, a double click a word, a triple click a line, Shift stretches, a click lets go;
// Ctrl+C copies the selection through DMS with a toast that never shows it, the button copies
// it all, Esc lets the selection go first; a picture seen again is not read again, and a
// removed row's words go; a copied picture goes to a private file first, deleted once read or
// killed; without tesseract the greyed Install brings it with both languages. A link, an address
// or a phone number among the words is underlined, taken alone by a click, opened or copied
// from the line; what is typed in the search is tinted on the picture and counted.
// The TSV is hand-made and no picture is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // tools.spawn's stand-in: each run waits for the test to answer it
    property var runs: []
    property var killed: []
    property var stored: []
    property var sent: []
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
    function take(name) {
        const out = h.runs.filter(r => !name || r.argv[0] === name);
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    // FilePreview's own runs (stat on a text file) are killed too: only tesseract's count here
    function kills() {
        const out = h.killed.filter(name => name === "tesseract");
        h.killed = [];
        return out;
    }

    // A grey picture twice as wide as tall, as an SVG for the shelf and a PNG for the clipboard
    readonly property string svg: "data:image/svg+xml;charset=utf-8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='400' height='200'><rect width='400' height='200' fill='#cccccc'/></svg>")
    readonly property string png: "iVBORw0KGgoAAAANSUhEUgAAACgAAAAUCAIAAABwJOjsAAAAIklEQVR42mM4MUCAYdTiUYtHLR61eNTiUYtHLR61eORYDABe1FNq455uSAAAAABJRU5ErkJggg=="
    // What tesseract would print for a page of 400 x 200: two lines, then a block of one line;
    // an unsure word and an empty one, which are left out
    readonly property string tsv: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 20, 20, 60, 20, 96, "Hello"], [5, 1, 1, 1, 1, 2, 90, 20, 60, 20, 91, "world"], [5, 1, 1, 1, 2, 1, 20, 50, 70, 20, 88, "second"], [5, 1, 1, 1, 2, 2, 100, 50, 40, 20, 12, "l1ne"], [5, 1, 1, 1, 2, 3, 150, 50, 50, 20, 80, "here"], [5, 1, 1, 1, 2, 4, 210, 50, 10, 20, 95, " "], [5, 1, 2, 1, 1, 1, 20, 120, 60, 20, 90, "Total:"], [5, 1, 2, 1, 1, 2, 90, 120, 30, 20, 90, "42"]].map(r => r.join("\t")).join("\n") + "\n"

    // A card: a word, a link with the comma after it, an address; a phone number in six words;
    // then, in another block, a link cut at a space
    readonly property string card: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 10, 20, 40, 20, 96, "Card"], [5, 1, 1, 1, 1, 2, 60, 20, 180, 20, 91, "https://example.org/a,"], [5, 1, 1, 1, 1, 3, 250, 20, 130, 20, 91, "ana@example.org"], [5, 1, 1, 1, 2, 1, 10, 50, 40, 20, 88, "Call"], [5, 1, 1, 1, 2, 2, 60, 50, 30, 20, 88, "+33"], [5, 1, 1, 1, 2, 3, 100, 50, 10, 20, 88, "6"], [5, 1, 1, 1, 2, 4, 120, 50, 20, 20, 88, "12"], [5, 1, 1, 1, 2, 5, 150, 50, 20, 20, 88, "34"], [5, 1, 1, 1, 2, 6, 180, 50, 20, 20, 88, "56"], [5, 1, 1, 1, 2, 7, 210, 50, 20, 20, 88, "78"], [5, 1, 2, 1, 1, 1, 10, 120, 100, 20, 90, "https://exam"], [5, 1, 2, 1, 1, 2, 120, 120, 60, 20, 90, "ple.org"]].map(r => r.join("\t")).join("\n") + "\n"
    property var opened: []

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": Actions.kindOf(name) === "image" ? h.svg : ""
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    function path(name) {
        return "/made/up/" + name;
    }
    function clip(id, fields) {
        daemon.feed.rows.append(Object.assign(Feed.row({
            "id": id,
            "preview": "",
            "isImage": false
        }), fields));
    }

    ShelfDaemon {
        id: shelf
        mock: false
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            // Only a copy is answered: the history stays as the test made it
            function sendRequest(method, params, callback) {
                h.sent.push([method, params]);
                if (method === "clipboard.copy")
                    callback({
                        "result": {}
                    });
            }
        }
    }
    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: ShelfFace {
            daemon: shelf
        }
    }
    // Made-up rows, as the offscreen preview and `mock on` show them
    ShelfDaemon {
        id: madeUp
        mock: true
    }
    Loader {
        id: second
        anchors.fill: parent
        active: false
        sourceComponent: ShelfFace {
            daemon: madeUp
        }
    }
    readonly property var face: holder.item
    readonly property var daemon: shelf
    readonly property var ocr: daemon.ocr
    // Only for its event helpers: a real click beside the text of a zoomed picture
    TestCase {
        id: qt

        name: "clicks"
        when: false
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
    // The overlay is built with the picture: looked for again each time
    function text() {
        return find(face, o => o.objectName === "liveText");
    }
    property var line: null
    function button() {
        return Array.from(line.children).find(o => o.iconName !== undefined && o.visible) ?? null;
    }
    function said() {
        return Array.from(line.children).find(o => o.iconName === undefined && o.text !== undefined)?.text ?? "";
    }
    // The open button of a selected link or address, null when it is away
    function opener() {
        return Array.from(line.children).find(o => o.iconName !== undefined && o.visible && o.iconName !== "content_copy") ?? null;
    }
    function copier() {
        return Array.from(line.children).find(o => o.iconName === "content_copy" && o.visible) ?? null;
    }
    // The lines that show a part of the selection
    function marks() {
        return walk(text(), o => o.cut !== undefined && o.cut !== null && o.visible, []).length;
    }
    function glint() {
        return find(text(), o => o.property === "beat");
    }
    // The middle of word i, on the overlay
    function at(i) {
        const t = text();
        const b = Ocr.place(t.scan.words[i], t.box);
        return [b.x + b.w / 2, b.y + b.h / 2];
    }
    function key(k, modifiers) {
        const event = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    function copies() {
        const out = h.sent.filter(s => s[0] === "clipboard.copy").map(s => s[1].text);
        h.sent = [];
        return out;
    }

    readonly property var steps: [() => {
            h.line = find(face, o => o.subject !== undefined && o.leads !== undefined);
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => h.stored.push(argv);
            daemon.tools.present = {
                "tesseract": true
            };
            ["notes.md", "shot.png", "photo.jpg", "bad.png", "slow.png", "last.png"].forEach(n => h.add(n));
            pick("notes.md");
        }, () => {
            tally.check("a text file: tesseract never runs, the line stays away", [take("tesseract").length, line.visible, ocr.target], [0, false, null]);
            ocr.on = false;
            pick("shot.png");
            tally.check("Live Text off: a picture is not aimed at, its line stays away", [line.visible, ocr.target, take("tesseract").length], [false, null, 0]);
            ocr.on = true;
            tally.check("selecting a picture reads nothing at once", [take("tesseract").length, ocr.reading, line.visible], [0, false, true]);
            pick("photo.jpg");
        }, () => {
            const run = take("tesseract");
            tally.check("300 ms on a row: one tesseract, for that row only, never the one passed on the way", run.map(r => r.argv), [Ocr.argv(path("photo.jpg"))]);
            tally.check("its picture by its path, nothing on its stdin", [run[0]?.on.input, run[0]?.argv[1]], [undefined, path("photo.jpg")]);
            tally.check("the line says it reads", [ocr.reading, said()], [true, "Reading the text…"]);
            tally.check("while tesseract reads, a band sweeps the picture; no click reaches the words yet", [text().visible, text().seeking, find(text(), o => o.objectName === "liveSweep")?.visible, text().has], [true, true, true, false]);
            pick("shot.png");
            tally.check("moving on kills tesseract still going", kills(), ["tesseract"]);
            // As a killed program does: it ends, and what it printed is dropped
            answer(run[0], h.tsv, 15);
            tally.check("a killed run leaves no words", [ocr.done, ocr.kept.keys.length], [null, 0]);
        }, () => {
            const run = take("tesseract");
            tally.check("the row the selection rests on is read", run.map(r => r.argv), [Ocr.argv(path("shot.png"))]);
            answer(run[0], h.tsv);
            const t = text();
            tally.check("its words lie over the picture, the unsure and empty ones left out", [t.visible, t.scan.words.map(w => w.text), t.box.scale > 0], [true, ["Hello", "world", "second", "here", "Total:", "42"], true]);
            tally.check("the overlay is the picture as drawn: same shape, no band", [Math.round(t.width / t.height * 100), Math.round(t.box.x), Math.round(t.box.y)], [200, 0, 0]);
            tally.check("the line says so, with a button that copies it all", [ocr.reading, said(), button()?.tooltipText, button()?.iconName], [false, "2 blocks · 6 words", "Copy all text", "content_copy"]);
            tally.check("its lines glow, once: the glow has started and nothing is selected", [glint().running, t.scan.hinted, marks()], [true, true, 0]);
            t.move(at(1)[0], at(1)[1], false);
            const over = t.over;
            t.move(t.width - 2, t.height - 2, false);
            t.move(at(1)[0], at(1)[1], false);
            const hot = t.hot;
            t.move(t.width - 2, t.height - 2, false);
            tally.check("the pointer is on a word, whose block is tinted, over a word only", [over, t.over, hot, t.hot], [true, false, [0, 3], null]);
            // The left and the right end of word i, on the overlay
            const end = (i, right) => {
                const b = Ocr.place(t.scan.words[i], t.box);
                return [b.x + (right ? b.w : 0), b.y + b.h / 2];
            };
            t.press(at(0)[0], at(0)[1], false);
            t.move(at(1)[0], at(1)[1], true);
            t.release(at(1)[0], at(1)[1]);
            tally.check("a drag selects from letter to letter: both words are cut where the pointer was", [ocr.anchor, ocr.head, ocr.lead, ocr.trail, ocr.chosen, said()], [0, 1, 3, 3, "lo wo", "lo wo"]);
            t.press(at(2)[0], at(2)[1], false);
            t.move(at(2)[0], at(2)[1] + 14, true);
            tally.check("a drag that covers no letter yet selects nothing", [ocr.picked, ocr.chosen], [false, ""]);
            t.release(at(2)[0], at(2)[1] + 14);
            t.press(at(2)[0], at(2)[1], false);
            t.move(at(2)[0] + 12, at(2)[1], true);
            t.release(at(2)[0] + 12, at(2)[1]);
            tally.check("inside one word: a few of its letters", [ocr.anchor, ocr.head, ocr.chosen], [2, 2, "o"]);
            t.press(t.width - 2, t.height - 2, false);
            t.release(t.width - 2, t.height - 2);
            t.press(end(1)[0], end(1)[1], false);
            t.move(end(1)[0] + 1, end(1)[1], true);
            tally.check("a press that barely moves selects nothing", [ocr.picked, marks()], [false, 0]);
            t.move(end(3, true)[0], end(3, true)[1], true);
            t.release(end(3, true)[0], end(3, true)[1]);
            tally.check("a drag from a word's start to another's end takes them whole, across lines; its release changes nothing", [ocr.anchor, ocr.head, ocr.lead, ocr.trail, marks()], [1, 3, 0, 0, 2]);
            tally.check("the line shows what is selected, on one line, and how to copy it", [said(), button()?.tooltipText], ["world second here", "Copy the selection"]);
            const toasts = ToastService.said.length;
            tally.check("Ctrl+C is taken", key(Qt.Key_C, Qt.ControlModifier), true);
            tally.check("the selection goes to the clipboard through DMS, in reading order", copies(), ["world\nsecond here"]);
            tally.check("the toast never shows it", ToastService.said.slice(toasts).map(s => s.trim()), ["Text copied"]);
            tally.check("the selection stays after a copy", ocr.picked, true);
        }, () => {
            const t = text();
            tally.check("Esc lets the selection go first, the wide preview and the face stay", [key(Qt.Key_Escape), ocr.picked, marks(), holder.item !== null], [true, false, 0, true]);
            tally.check("with nothing selected, Ctrl+C is the row's own again", ocr.key({
                "key": Qt.Key_C,
                "modifiers": Qt.ControlModifier
            }, true), false);
            // --- zoom: the wheel about the pointer, the pill, the loupe
            const stage = find(face, o => o.objectName === "stage");
            const pill = find(stage, o => o.objectName === "zoomPill");
            const where = () => t.mapToItem(stage, at(1)[0], at(1)[1]);
            const was = where();
            const centre = t.mapToItem(stage, t.width / 2, t.height / 2);
            const frame = t.parent.parent.parent;
            const aim = stage.mapToItem(frame, was.x, was.y);
            tally.check("fitted at first: no pill, the words' own pointer", [stage.zoom, pill.visible, t.zoomed], [1, false, false]);
            stage.zoomBy(2, aim.x, aim.y);
            // Zoomed past the stage's height, the picture covers the stage (core/Zoom.js bounds()):
            // a word near its top rises with it rather than leave a band above
            tally.check("two notches of the wheel on a word: larger, the word still under the pointer across, the picture's top at the stage's, its box with it", [Math.round(stage.zoom * 100), Math.round(where().x - was.x), Math.round(stage.oy + frame.y), pill.visible, t.zoomed], [156, 0, 0, true, true]);
            stage.drag(-9999, -9999);
            tally.check("a drag moves the picture, never past the stage's edge", [Math.round(stage.ox + frame.x + frame.width * stage.zoom - stage.width), Math.round(stage.oy + frame.y + frame.height * stage.zoom - stage.height)], [0, 0]);
            const under = find(stage, o => o.objectName === "stageBack");
            t.press(at(2)[0], at(2)[1], false);
            t.release(at(2)[0], at(2)[1]);
            under.moved = true;
            under.clicked(null);
            tally.check("zoomed in: a drag beside the text moves the picture and keeps the selection", ocr.picked, true);
            under.moved = false;
            // Low on the stage: the picture's bottom, where no word lies
            qt.mouseClick(under, 10, under.height - 10);
            tally.check("zoomed in: a click beside the text lets it go", ocr.picked, false);
            stage.zoomBy(-9, aim.x, aim.y);
            tally.check("the wheel back: the whole picture again, where it was", [stage.zoom, stage.ox, stage.oy, pill.visible], [1, 0, 0, false]);
            t.press(at(2)[0], at(2)[1], false);
            t.release(at(2)[0], at(2)[1]);
            const one = [ocr.anchor, ocr.head];
            t.press(at(2)[0], at(2)[1], false);
            t.release(at(2)[0], at(2)[1]);
            tally.check("two quick clicks never zoom: the block, then all the text", [one, ocr.anchor, ocr.head, stage.zoom], [[0, 3], 0, 5, 1]);
            t.press(t.width - 2, t.height - 2, false);
            t.release(t.width - 2, t.height - 2);
            stage.hover(100, 50, Qt.AltModifier);
            stage.hover(140, 70, Qt.AltModifier);
            const loupe = find(stage, o => o.objectName === "loupe");
            tally.check("Alt held: a loupe on its own pointer, which goes half as far", [loupe.visible, stage.eye.x, stage.eye.y, t.blank], [true, 120, 60, true]);
            stage.hover(140, 70, 0);
            tally.check("Alt let go: no loupe", [loupe.visible, t.blank], [false, false]);
            pick("photo.jpg");
            pick("shot.png");
            tally.check("another picture starts fitted", [stage.zoom === 1 || find(face, o => o.objectName === "stage").zoom === 1], [true]);
        }, () => {
            const t = text();
            button().clicked();
            tally.check("the button copies all the text, an empty line between blocks", copies(), ["Hello world\nsecond here\n\nTotal: 42"]);
            const click = (x, y) => {
                t.press(x, y, false);
                t.release(x, y);
            };
            click(at(2)[0], at(2)[1]);
            tally.check("a click on a word takes its block", [ocr.anchor, ocr.head, marks()], [0, 3, 2]);
            click(at(1)[0], at(1)[1]);
            tally.check("a click on the block already taken takes all the text", [ocr.anchor, ocr.head, marks()], [0, 5, 3]);
            click(at(4)[0], at(4)[1]);
            tally.check("then a click takes one block again", [ocr.anchor, ocr.head, marks()], [4, 5, 1]);
            click(at(2)[0], at(2)[1]);
            t.press(at(5)[0], at(5)[1], true);
            t.release(at(5)[0], at(5)[1]);
            tally.check("Shift and a click stretch the selection", [ocr.anchor, ocr.head, marks()], [0, 5, 3]);
            const quote = Array.from(line.children).find(o => o.iconName === undefined && o.text !== undefined);
            line.width = 160;
            tally.check("a long selection stays on one line inside the line under the picture", [quote.lineCount, quote.truncated, quote.height <= line.height], [1, true, true]);
            line.width = Qt.binding(() => line.parent.width);
            click(t.width - 2, t.height - 2);
            tally.check("a click beside the text lets it go", ocr.picked, false);
            click(at(2)[0], at(2)[1]);
            find(face, o => o.objectName === "paneBack").clicked(null);
            tally.check("a click on the pane beside the picture lets it go too", ocr.picked, false);
            tally.check("Ctrl+A takes every word, unless a search is typed", [ocr.key({
                    "key": Qt.Key_A,
                    "modifiers": Qt.ControlModifier
                }, false), key(Qt.Key_A, Qt.ControlModifier), ocr.anchor, ocr.head, marks()], [false, true, 0, 5, 3]);
            pick("photo.jpg");
            tally.check("another row: the selection goes with the picture", [ocr.picked, ocr.done], [false, null]);
        }, () => {
            const run = take("tesseract");
            answer(run[0], "level\tpage_num\n1\t1\t0\t0\t0\t0\t0\t0\t400\t200\t-1\t\n");
            tally.check("a picture without text: said, nothing over it, no button", [said(), text().visible, button()], ["No text in this picture", false, null]);
            tally.check("the picture takes no key then: Ctrl+A ticks the rows shown", [ocr.key({
                    "key": Qt.Key_A,
                    "modifiers": Qt.ControlModifier
                }, true), key(Qt.Key_A, Qt.ControlModifier), daemon.ticks.length === face.kept.length], [false, true, true]);
            daemon.ticks = [];
            pick("shot.png");
            tally.check("a picture seen again shows its words at once, nothing selected", [ocr.done?.scan.words.length, ocr.picked, said()], [6, false, "2 blocks · 6 words"]);
        }, () => {
            tally.check("and is not read again, nor does it glow again", [take("tesseract").length, glint().running, text().beat], [0, false, 0]);
            h.add("card.png");
            pick("card.png");
        }, () => {
            // --- a link, an address, a phone number; then the search
            answer(take("tesseract")[0], h.card);
            const t = text();
            const files = daemon.files.runner;
            daemon.files.runner = (argv, done) => h.opened.push(argv);
            const click = i => {
                t.press(at(i)[0], at(i)[1], false);
                t.release(at(i)[0], at(i)[1]);
            };
            const gone = () => h.opened.splice(0);
            const lines = () => walk(t, o => o.entity !== undefined && o.visible && o.width > 0, []);
            tally.check("a link, an address and a number are found; the link cut at a space is not", ocr.entities.map(e => [e.kind, e.from, e.to]), [["link", 1, 1], ["email", 2, 2], ["phone", 4, 9]]);
            tally.check("each is underlined, the number under all its words", [lines().length, Math.round(lines()[2].width / t.box.scale), lines()[0].y > at(1)[1]], [3, 170, true]);
            tally.check("nothing selected: no open button", [opener(), copier()?.tooltipText], [null, "Copy all text"]);
            click(1);
            tally.check("a click on a link takes it alone; the line shows it as it will open, without the comma", [ocr.anchor, ocr.head, said(), opener()?.tooltipText, copier()?.tooltipText], [1, 1, "https://example.org/a", "Open the link", "Copy the link"]);
            tally.check("no click opened anything yet", gone(), []);
            opener().clicked();
            tally.check("its button opens it in its app", gone(), [["gio", "open", "https://example.org/a"]]);
            key(Qt.Key_C, Qt.ControlModifier);
            tally.check("Ctrl+C copies the link itself", copies(), ["https://example.org/a"]);
            click(1);
            const block = [ocr.anchor, ocr.head];
            click(1);
            tally.check("a click on it again takes its block, then all the text: no button to open then", [block, ocr.anchor, ocr.head, opener()], [[0, 9], 0, 11, null]);
            click(2);
            tally.check("an address: write to it", [ocr.anchor, ocr.head, said(), opener()?.tooltipText, opener()?.iconName, copier()?.tooltipText], [2, 2, "ana@example.org", "Write to this address", "mail", "Copy the address"]);
            opener().clicked();
            tally.check("its button starts a mail", gone(), [["gio", "open", "mailto:ana@example.org"]]);
            click(7);
            tally.check("a number: any of its words takes all of it, and it is only copied", [ocr.anchor, ocr.head, said(), opener(), copier()?.tooltipText], [4, 9, "+33 6 12 34 56 78", null, "Copy the number"]);
            copier().clicked();
            ocr.act();
            tally.check("the button copies it, nothing opens", [copies(), gone()], [["+33 6 12 34 56 78", "+33 6 12 34 56 78"], []]);
            click(11);
            ocr.act();
            tally.check("half a link is a word like another: its block, nothing to open", [ocr.anchor, ocr.head, ocr.entity, opener(), gone()], [10, 11, null, null, []]);
            t.press(at(0)[0], at(0)[1], false);
            t.move(at(1)[0], at(1)[1], true);
            t.release(at(1)[0], at(1)[1]);
            tally.check("a drag over a link still selects word to word", [ocr.anchor, ocr.head, ocr.entity], [0, 1, null]);
            ocr.clear();
            const shown = list => list.map(i => daemon.store.items.get(i).name);
            const rows = face.kept.length;
            face.search.text = "CARD";
            const hits = () => walk(t, o => o.hit !== undefined && o.visible, []);
            tally.check("typed in the search: the words that hold it are tinted on the picture, and counted", [ocr.hits, hits().length, said()], [[0], 1, "1 match in this picture"]);
            tally.check("the tint is stronger than a selection's", hits()[0].color.a > 0.4, true);
            tally.check("the list is searched as before", [shown(face.kept), rows > 1], [["card.png"], true]);
            face.search.text = "a";
            tally.check("several words found", [ocr.hits, said()], [[0, 1, 2, 3, 10], "5 matches in this picture"]);
            click(2);
            tally.check("a selection keeps its own line and its key", [said(), key(Qt.Key_A, Qt.ControlModifier)], ["ana@example.org", false]);
            ocr.clear();
            face.search.text = "png";
            tally.check("typed words the picture does not hold", [ocr.hits, hits().length, said()], [[], 0, "No match in this picture"]);
            face.search.text = "";
            tally.check("nothing typed: the count of what was found again", [ocr.query, hits().length, said()], ["", 0, "2 blocks · 12 words"]);
            daemon.files.runner = files;
            daemon.store.remove(h.ids["card.png"]);
            pick("bad.png");
            // A row just left: the offscreen clock moves in large steps, and the 300 ms before
            // tesseract starts may take two of them
        }, () => {}, () => {
            answer(take("tesseract")[0], "", 1);
            tally.check("tesseract cannot read it: said, nothing kept", [said(), ocr.failed, ocr.reading, ocr.kept.keys.length], ["tesseract cannot read this picture", true, false, 2]);
            ocr.guard.interval = 50;
            pick("slow.png");
        }, () => {
            const run = take("tesseract");
            tally.check("a run that takes too long is killed and said", [run.length, kills(), said(), ocr.reading], [1, ["tesseract"], "tesseract cannot read this picture", false]);
            answer(run[0], h.tsv, 15);
            tally.check("what it printed on the way out is dropped", [ocr.done, ocr.kept.keys.length], [null, 2]);
            ocr.guard.interval = Ocr.most.ms;
            daemon.store.remove(h.ids["shot.png"]);
            tally.check("a removed row's words go with it", ocr.kept.keys, [Ocr.key("shelf", h.ids["photo.jpg"], path("photo.jpg"))]);
            daemon.tools.present = {
                "dnf": true
            };
            pick("photo.jpg");
        }, () => {
            const install = button();
            tally.check("without tesseract nothing runs, even for a picture read before", [take().length, ocr.done, text().visible], [0, null, false]);
            tally.check("the greyed Install and what it is for", [install?.tooltipText, install?.iconColor === Theme.onSurface_38, said()], ["Install tesseract", true, "Text selection needs tesseract"]);
            install.clicked();
            const run = take();
            tally.check("it brings tesseract with both languages, in one prompt", run.map(r => r.argv), [["pkexec", "dnf", "install", "-y", "tesseract", "tesseract-langpack-fra", "tesseract-langpack-eng"]]);
            tally.check("installing is said", button()?.tooltipText, "Installing tesseract…");
            answer(run[0], "", 0);
            const probe = take()[0];
            probe.on.stdout("tesseract");
            probe.on.exit(0);
            tally.check("installed: the picture read before shows again, nothing runs", [ocr.done?.scan.words.length, said(), take("tesseract").length], [0, "No text in this picture", 0]);
            // The Clipboard tab: a held secret, a copied picture, a text
            daemon.tab = "clipboard";
            clip(-1, {
                "kind": "secret",
                "plain": "xx******xx",
                "title": "xx******xx"
            });
            clip(7, {
                "kind": "image",
                "src": "data:image/png;base64," + h.png
            });
            clip(8, {
                "kind": "text",
                "title": "plain words",
                "plain": "plain words"
            });
            clip(9, {
                "kind": "image",
                "src": "data:image/png;base64," + h.png
            });
            face.show(0);
        }, () => {
            tally.check("a held secret: nothing runs, the line stays away", [take().length, line.visible, ocr.target], [0, false, null]);
            face.show(1);
        }, () => {
            const root = daemon.store.cacheRoot;
            const dir = take();
            tally.check("a copied picture: the private folder first", dir.map(r => r.argv), [["install", "-d", "-m", "700", "--", root]]);
            answer(dir[0], "");
            const write = take();
            const name = write[0]?.argv[3] ?? "";
            tally.check("its bytes go to a new file there, on stdin, never in the arguments", [write[0]?.argv.slice(0, 3), write[0]?.argv[4], /^ocr-\d+-\d+\.png$/.test(name), write[0]?.on.input === h.png, write[0]?.argv.join(" ").includes(h.png)],
                        [["sh", daemon.store.cacheScript, root], "base64", true, true, false]);
            answer(write[0], "");
            const run = take();
            tally.check("tesseract reads that file", run.map(r => r.argv), [Ocr.argv(root + "/" + name)]);
            h.stored = [];
            answer(run[0], h.tsv);
            tally.check("its words lie over it", [text().visible, text().scan.words.length, said()], [true, 6, "2 blocks · 6 words"]);
            tally.check("the private file is deleted as soon as it is read", h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), [root + "/" + name]);
            face.show(3);
        }, () => {
            answer(take()[0], "");
            const write = take();
            answer(write[0], "");
            const run = take();
            h.stored = [];
            face.show(2);
            tally.check("moving to a text kills tesseract", [kills(), line.visible], [["tesseract"], false]);
            answer(run[0], "", 15);
            tally.check("the killed run's private file is deleted too", h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), [daemon.store.cacheRoot + "/" + write[0].argv[3]]);
            daemon.feed.rows.remove(1);
            tally.check("a deleted entry's words go with it", ocr.kept.keys.filter(k => k.startsWith("clip|")), []);
            holder.visible = false;
            madeUp.tools.runner = fake;
            madeUp.tools.present = {
                "tesseract": true
            };
            madeUp.tab = "shelf";
            second.active = true;
        }, () => {
            const made = find(second.item, o => o.subject !== undefined && o.leads !== undefined);
            tally.check("a made-up picture row is never read", [second.item.kind, made.tab, made.visible, madeUp.ocr.target, take("tesseract").length], ["image", "", false, null, 0]);
            second.active = false;
            holder.visible = true;
            daemon.tab = "shelf";
            pick("last.png");
        }, () => {
            tally.check("a picture is being read", [take("tesseract").length, ocr.reading], [1, true]);
            holder.active = false;
            tally.check("closing the face kills it: no tesseract is left", [kills(), ocr.target, ocr.reading], [["tesseract"], null, false]);
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
        }]

    // 700 ms after the step before has ended: a repeating Timer catches up after a slow step
    // and fires the next at once, before a run's 300 ms wait or its guard has passed
    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
