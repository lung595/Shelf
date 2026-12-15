import QtQuick
import QtTest
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Feed.js" as Feed
import "core/Ocr.js" as Ocr

// Live text over pictures (run/Ocr.qml, ui/LiveText.qml and its button, bubble and chip) on real
// rows, with a fake runner in place of tesseract, zbarimg, install, sh and pkexec: nothing is
// read for a text file, a held secret or a made-up row; a picture is read 300 ms after its row
// is selected, never the rows passed on the way, tesseract's argv fixed and nothing on its
// stdin; moving on, closing the face or a run too long kills it. While it is read a sheen
// crosses the picture, with no veil; once read, nothing is drawn over it at rest: only the
// Text button shows, the pointer lights one paragraph, and the button reveals them all. A drag
// selects from letter to letter, a click a block, then all, Shift stretches, a click beside
// lets go; a resting selection has two handles and a bubble inside the picture: Copy, Select
// all, Search the web, the action of a link, an address, a date or a number, and Translate
// only while translations are offered; it asks the daemon's translator. Ctrl+C copies through DMS with a toast that never
// shows the text; Ctrl+A, Shift and the arrows and Esc are the picture's only while its text
// is active. A picture seen again is not read again, a removed row's words go; a copied
// picture goes to a private file first, deleted once after zbarimg and tesseract both ended;
// without tesseract the greyed button installs it with both languages. A QR code gets a chip
// that opens or copies it, and never shows a Wi-Fi password. What is typed in the search is
// tinted on the picture and counted on the button. With DMS's motion off nothing sweeps and
// nothing glints. A picture whose text is small is read a second time, on a copy ffmpeg draws
// three times larger (tesseract's sparse mode without ffmpeg), and a second read that takes
// too long leaves the first. The Text button, the chips and the bubble keep clear of each
// other and of the text.
// The TSV and zbarimg's XML are hand-made and no picture is read. Run with tests/qml/run.sh.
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
    // The daemon's own runner of what opens, put back once the note's step is over
    property var files: null
    // A note of 400 x 200: a word, a date with its time, a postal address on the next line;
    // then, in another block, a word and a token that reads as a secret
    readonly property string note: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 10, 20, 40, 20, 96, "Meet"], [5, 1, 1, 1, 1, 2, 60, 20, 90, 20, 95, "03/12/2026"], [5, 1, 1, 1, 1, 3, 160, 20, 20, 20, 95, "at"], [5, 1, 1, 1, 1, 4, 190, 20, 50, 20, 95, "14:30"],
        [5, 1, 1, 1, 2, 1, 10, 50, 20, 20, 94, "12"], [5, 1, 1, 1, 2, 2, 40, 50, 30, 20, 94, "rue"], [5, 1, 1, 1, 2, 3, 80, 50, 20, 20, 94, "de"], [5, 1, 1, 1, 2, 4, 110, 50, 20, 20, 94, "la"], [5, 1, 1, 1, 2, 5, 140, 50, 40, 20, 94, "Paix,"], [5, 1, 1, 1, 2, 6, 190, 50, 50, 20, 94, "75002"], [5, 1, 1, 1, 2, 7, 250, 50, 50, 20, 94, "Paris"],
        [5, 1, 2, 1, 1, 1, 10, 140, 40, 20, 93, "Token"], [5, 1, 2, 1, 1, 2, 60, 140, 220, 20, 93, "ghp_" + "a1B2".repeat(9)]].map(r => r.join("\t")).join("\n") + "\n"
    // What zbarimg would print for it: a link with its place, a Wi-Fi network without one
    readonly property string codes: "<barcodes xmlns='http://zbar.sourceforge.net/2008/barcode'><source href='x'><index num='0'><symbol type='QR-Code' quality='1'><polygon points='+300,+100 +300,+160 +360,+160 +360,+100'/><data><![CDATA[https://example.org/concert]]></data></symbol>"
                                    + "<symbol type='QR-Code' quality='1'><data><![CDATA[WIFI:T:WPA;S:home;P:hunter2;;]]></data></symbol></index></source></barcodes>"

    // A code in the bottom right corner of the 400 x 200 page
    readonly property string cornerCode: "<barcodes xmlns='http://zbar.sourceforge.net/2008/barcode'><source href='x'><index num='0'><symbol type='QR-Code' quality='1'><polygon points='+330,+130 +330,+190 +390,+190 +390,+130'/><data><![CDATA[https://example.org/concert]]></data></symbol></index></source></barcodes>"
    // A screenshot's small label, 9 pixels tall; the same page drawn three times larger, where
    // tesseract reads that label, a word after it and a line under it; and what its sparse
    // mode reads in the page itself
    readonly property string tiny: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 20, 20, 30, 9, 91, "Label"]].map(r => r.join("\t")).join("\n") + "\n"
    readonly property string tinyBig: [[1, 1, 0, 0, 0, 0, 0, 0, 1200, 600, -1, ""], [5, 1, 1, 1, 1, 1, 60, 60, 90, 27, 95, "Label"], [5, 1, 1, 1, 1, 2, 165, 60, 60, 27, 95, "here"], [5, 1, 2, 1, 1, 1, 60, 300, 60, 27, 95, "More"]].map(r => r.join("\t")).join("\n") + "\n"
    readonly property string tinySparse: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 20, 20, 30, 9, 91, "Label"], [5, 1, 2, 1, 1, 1, 20, 100, 20, 9, 91, "More"]].map(r => r.join("\t")).join("\n") + "\n"

    // tesseract's TSV for a page of w x h: words as [block, line, x, y, w, h, conf, text]
    function row(w, h, words) {
        return [[1, 1, 0, 0, 0, 0, 0, 0, w, h, -1, ""]].concat(words.map(([b, l, x, y, ww, hh, conf, text], i) => [5, 1, b, 1, l, i + 1, x, y, ww, hh, conf, text])).map(r => r.join("\t")).join("\n") + "\n";
    }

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
    // What aims the reader (ui/LiveTextAim.qml)
    property var line: null
    // The picture's stage (ui/Zoomable.qml): the overlay lies in its sheet, in its clip, in its frame
    function stage() {
        return text()?.parent.parent.parent.parent ?? null;
    }
    function named(name) {
        return find(stage(), o => o.objectName === name);
    }
    // The Text button, its clickable part, and what its tooltip says
    function button() {
        return named("liveButton");
    }
    function act() {
        return named("liveButtonAct");
    }
    function said() {
        return act()?.tooltipText ?? "";
    }
    // The selection's bubble, and a part of it by name, null when it does not show
    function bubble() {
        return named("liveBubble");
    }
    function part(name) {
        const o = named(name);
        return o && o.visible ? o : null;
    }
    // The button of a selected link, address, date or number, null when it is away
    function opener() {
        return part("liveBubbleDeed");
    }
    function copier() {
        return part("liveBubbleCopy");
    }
    function valued() {
        return part("liveBubbleValue")?.text ?? "";
    }
    // An item's box, as core/Ocr.js meet takes one
    function rect(o) {
        return {
            "x": o.x,
            "y": o.y,
            "w": o.width,
            "h": o.height
        };
    }
    // The lines the selection's outline goes around
    function marks() {
        return text().chosenRows.length;
    }
    // What is drawn over the picture now, by name
    function drawn() {
        return walk(text(), o => ["liveWave", "liveHover", "liveMark", "liveHandleStart", "liveHandleEnd", "liveCode"].includes(o.objectName) && o.visible, []).map(o => o.objectName);
    }
    // A fake translator, with the daemon's own API (run/Translate.qml): it notes what it is asked and answers when told
    QtObject {
        id: tongue

        property int revision: 0
        property var results: ({})
        property var asked: []
        function ask(key, text) {
            asked.push([key, text]);
            say(key, {
                "state": "translating"
            });
        }
        function say(key, answer) {
            results[key] = answer;
            revision++;
        }
    }
    property real tall: 0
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
            tally.check("a text file: tesseract never runs, nothing is aimed at", [take("tesseract").length, line.subject, ocr.target], [0, null, null]);
            ocr.on = false;
            pick("shot.png");
            tally.check("Live Text off: a picture is not aimed at", [line.want, ocr.target, take("tesseract").length], [null, null, 0]);
            ocr.on = true;
            tally.check("selecting a picture reads nothing at once", [take("tesseract").length, ocr.reading, line.want !== null], [0, false, true]);
            pick("photo.jpg");
        }, () => {
            const run = take("tesseract");
            tally.check("300 ms on a row: one tesseract, for that row only, never the one passed on the way", run.map(r => r.argv), [Ocr.argv(path("photo.jpg"), daemon.ocrLangs)]);
            tally.check("its picture by its path, nothing on its stdin", [run[0]?.on.input, run[0]?.argv[1]], [undefined, path("photo.jpg")]);
            tally.check("the Text button's tooltip says it reads", [ocr.reading, said()], [true, "Reading the text…"]);
            const sweep = named("liveSweep");
            tally.check("a sheen crosses the picture, and nothing veils it: no item fills the picture under the sweep", [sweep.visible, walk(sweep, o => o !== sweep && o.width === sweep.width && o.height === sweep.height, []).length], [true, 0]);
            h.tall = stage().height;
            tally.check("while tesseract reads, a band sweeps the picture; no click reaches the words yet", [text().visible, text().seeking, find(text(), o => o.objectName === "liveSweep")?.visible, text().has], [true, true, true, false]);
            pick("shot.png");
            tally.check("moving on kills tesseract still going", kills(), ["tesseract"]);
            // As a killed program does: it ends, and what it printed is dropped
            answer(run[0], h.tsv, 15);
            tally.check("a killed run leaves no words", [ocr.done, ocr.kept.keys.length], [null, 0]);
        }, () => {
            const run = take("tesseract");
            tally.check("the row the selection rests on is read", run.map(r => r.argv), [Ocr.argv(path("shot.png"), daemon.ocrLangs)]);
            answer(run[0], h.tsv);
            const t = text();
            tally.check("its words lie over the picture, the unsure and empty ones left out", [t.visible, t.scan.words.map(w => w.text), t.box.scale > 0], [true, ["Hello", "world", "second", "here", "Total:", "42"], true]);
            tally.check("the overlay is the picture as drawn: same shape, no band", [Math.round(t.width / t.height * 100), Math.round(t.box.x), Math.round(t.box.y)], [200, 0, 0]);
            tally.check("the Text button shows, and its tooltip says what was found", [ocr.reading, button().shows, said(), ocr.shown], [false, true, "Show text · 2 blocks · 6 words", false]);
            tally.check("the picture kept its size: nothing was added under it", stage().height, h.tall);
            tally.check("its paragraphs light up, once: the glint has started and nothing is selected", [glint().running, t.scan.hinted, marks()], [true, true, 0]);
            glint().stop();
            t.beat = 0.3;
            tally.check("on its way the glint shows the paragraphs' outlines and nothing else", [drawn().length > 0, drawn().every(n => n === "liveWave")], [true, true]);
            t.beat = 0;
            tally.check("at rest nothing is drawn over the picture", drawn(), []);
            t.move(at(1)[0], at(1)[1], false);
            const over = t.over;
            t.move(t.width - 2, t.height - 2, false);
            t.move(at(1)[0], at(1)[1], false);
            const hot = t.hot, lit = drawn();
            t.move(t.width - 2, t.height - 2, false);
            tally.check("the pointer is on a word: only its paragraph's outline shows, and only while it is on it", [over, t.over, hot, t.hot, lit], [true, false, [0, 3], null, ["liveHover"]]);
            ocr.toggle();
            tally.check("the Text button on: every paragraph shows, the tooltip offers to hide them", [ocr.shown, t.reveal > 0 || t.shown, walk(t, o => o.objectName === "liveWave" && o.outline !== "", []).length, said()], [true, true, 2, "Hide text · 2 blocks · 6 words"]);
            ocr.toggle();
            tally.check("off again: the clean picture", [ocr.shown, t.shown], [false, false]);
            // The left and the right end of word i, on the overlay
            const end = (i, right) => {
                const b = Ocr.place(t.scan.words[i], t.box);
                return [b.x + (right ? b.w : 0), b.y + b.h / 2];
            };
            t.press(at(0)[0], at(0)[1], false);
            t.move(at(1)[0], at(1)[1], true);
            t.release(at(1)[0], at(1)[1]);
            tally.check("a drag selects from letter to letter: both words are cut where the pointer was", [ocr.anchor, ocr.head, ocr.lead, ocr.trail, ocr.chosen], [0, 1, 3, 3, "lo wo"]);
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
            tally.check("the selection is one outline with a handle at each end", [drawn().filter(n => n !== "liveMark").sort(), walk(t, o => o.objectName === "liveMark" && o.visible, []).length], [["liveHandleEnd", "liveHandleStart"], 1]);
            const toasts = ToastService.said.length;
            tally.check("Ctrl+C is taken", key(Qt.Key_C, Qt.ControlModifier), true);
            tally.check("the selection goes to the clipboard through DMS, in reading order", copies(), ["world\nsecond here"]);
            tally.check("the toast never shows it", ToastService.said.slice(toasts).map(s => s.trim()), ["Text copied"]);
            tally.check("the selection stays after a copy", ocr.picked, true);
        }, () => {
            const t = text(), b = bubble();
            tally.check("its bubble floats inside the picture, a margin from its edges, with what it offers and how much is selected", [b.shows, (m => b.x >= b.room.x + m && b.y >= b.room.y + m && b.x + b.width <= b.room.x + b.room.w - m + 0.5 && b.y + b.height <= b.room.y + b.room.h - m + 0.5)(Theme.spacingS), copier()?.tooltipText, part("liveBubbleSize")?.text, part("liveBubbleSearch") !== null, part("liveBubbleAll") !== null, part("liveBubbleTranslate") !== null],
                        [true, true, "Copy the selection", "17 characters", true, true, true]);
            const ends = [named("liveHandleStart"), named("liveHandleEnd")], carets = t.carets.map(c => Ocr.place(Object.assign({ "w": 0 }, Ocr.caretBox(t.scan, c)), t.box));
            tally.check("the handles stand on the outer edges of the selection's fill: its margin before the first caret, after the last", ends.map(e => [Math.round(e.x), Math.round(e.y)]), carets.map((c, i) => [Math.round(c.x + (i ? 1 : -1) * t.edge(c.h)), Math.round(c.y)]));
            const knobs = ends.map(e => find(e, o => o.objectName === "liveKnob"));
            tally.check("their knobs stand wholly above the first line and under the last: 12 pixels each, the theme's hue made dark in a white ring", [knobs[0].y + knobs[0].height <= 0, knobs[1].y >= ends[1].height, knobs.map(k => k.width), knobs.map(k => Qt.colorEqual(k.color, t.grip) && Qt.colorEqual(k.border.color, "white") && k.border.width === 1.5)], [true, true, [12, 12], [true, true]]);
            const stems = ends.map(e => find(e, o => o.objectName === "liveStem"));
            tally.check("each stem is darker than the selection's fill whatever the theme, and runs from its line's far edge into its knob's middle", [stems.map(s => Qt.colorEqual(s.color, t.grip) && s.color.hslLightness < 0.5), stems[0].y, stems[0].y + stems[0].height, stems[1].y, stems[1].y + stems[1].height], [[true, true], knobs[0].y + 6, ends[0].height, 0, knobs[1].y + 6]);
            t.grab(1);
            t.pull(at(2)[0], at(2)[1]);
            t.drop();
            tally.check("dragging the end handle moves that end alone, from letter to letter", [ocr.anchor, ocr.head, ocr.lead, ocr.chosen], [1, 2, 0, "world\nsec"]);
            t.grab(0);
            t.pull(at(5)[0] + 1, at(5)[1]);
            t.drop();
            tally.check("a handle pulled past the other end: the two swap", [ocr.anchor, ocr.head, ocr.chosen], [2, 5, "ond here\n\nTotal: 4"]);
            ocr.take(1, 3);
            tally.check("Shift and an arrow stretch the selection by a word or a line; the face's own arrows are not reached", [key(Qt.Key_Right, Qt.ShiftModifier), ocr.head, key(Qt.Key_Left, Qt.ShiftModifier), key(Qt.Key_Left, Qt.ShiftModifier), ocr.chosen, key(Qt.Key_Up, Qt.ShiftModifier), ocr.chosen, key(Qt.Key_Down, Qt.ShiftModifier), key(Qt.Key_Down, Qt.ShiftModifier), ocr.chosen],
                        [true, 4, true, true, "world\nsecond", true, "world", true, true, "world\nsecond here\n\nTotal: 42"]);
            ocr.take(1, 3);
            tally.check("Esc lets the selection go first, the wide preview and the face stay", [key(Qt.Key_Escape), ocr.picked, marks(), holder.item !== null], [true, false, 0, true]);
            tally.check("with nothing selected and text mode off the picture takes no key: Ctrl+C, Ctrl+A, Esc, Shift and an arrow are the face's", [[Qt.Key_C, Qt.ControlModifier], [Qt.Key_A, Qt.ControlModifier], [Qt.Key_Escape, 0], [Qt.Key_Right, Qt.ShiftModifier], [Qt.Key_Down, Qt.ShiftModifier], [Qt.Key_Space, 0], [Qt.Key_Return, 0], [Qt.Key_F1, 0], [Qt.Key_K, Qt.ControlModifier]].map(k => ocr.key({
                    "key": k[0],
                    "modifiers": k[1]
                }, true)), [false, false, false, false, false, false, false, false, false]);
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
            // The pan is free (core/Zoom.js bounds()): the word stays under the pointer both ways,
            // whatever band that leaves above the picture
            tally.check("two notches of the wheel on a word: larger, the word still under the pointer, its box with it", [Math.round(stage.zoom * 100), Math.round(where().x - was.x), Math.round(where().y - was.y), pill.visible, t.zoomed], [156, 0, 0, true, true]);
            const button = find(stage, o => o.objectName === "liveButton");
            const low = Math.min(stage.height, stage.oy + frame.y + frame.height * stage.zoom) - Theme.spacingS;
            tally.check("zoomed in, the pill and the Text button stand in a corner of what is seen of the picture, not of the fitted frame", [Math.round(frame.y + pill.y + pill.height - low), Math.round(frame.y + button.y + button.height - low), Math.round(frame.x + pill.x + pill.width - (stage.width - Theme.spacingS)), button.x + button.width <= pill.x], [0, 0, 0, true]);
            // From twice the fit, any point of it comes to the middle (core/Zoom.js bounds())
            stage.zoomTo(2, aim.x, aim.y, false);
            stage.drag(-9999, -9999);
            tally.check("a drag moves the picture until its far corner is in the frame's middle, no further", [Math.round(stage.ox + frame.width * stage.zoom - frame.width / 2), Math.round(stage.oy + frame.height * stage.zoom - frame.height / 2)], [0, 0]);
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
            t.press(at(2)[0], at(2)[1], false);
            t.release(at(2)[0], at(2)[1]);
            part("liveBubbleAll").clicked();
            tally.check("the bubble's Select all takes every word, and then offers it no more", [ocr.whole, part("liveBubbleAll")], [true, null]);
            copier().clicked();
            tally.check("its Copy copies all the text, an empty line between blocks", copies(), ["Hello world\nsecond here\n\nTotal: 42"]);
            ocr.clear();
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
            click(t.width - 2, t.height - 2);
            tally.check("a click beside the text lets it go", ocr.picked, false);
            click(at(2)[0], at(2)[1]);
            find(face, o => o.objectName === "paneBack").clicked(null);
            tally.check("a click on the pane beside the picture lets it go too", ocr.picked, false);
            ocr.toggle();
            tally.check("in text mode Ctrl+A takes every word, unless a search is typed", [ocr.key({
                    "key": Qt.Key_A,
                    "modifiers": Qt.ControlModifier
                }, false), key(Qt.Key_A, Qt.ControlModifier), ocr.anchor, ocr.head, marks()], [false, true, 0, 5, 3]);
            tally.check("Esc lets the selection go, then leaves text mode; the next one is the face's", [key(Qt.Key_Escape), ocr.picked, ocr.shown, key(Qt.Key_Escape), ocr.shown, ocr.key({
                    "key": Qt.Key_Escape,
                    "modifiers": 0
                }, true)], [true, false, true, true, false, false]);
            ocr.toggle();
            t.press(at(2)[0], at(2)[1], false);
            t.release(at(2)[0], at(2)[1]);
            ocr.toggle();
            tally.check("turning text mode off lets the selection go", [ocr.shown, ocr.picked], [false, false]);
            ocr.take(0, 5);
            pick("photo.jpg");
            tally.check("another row: the selection goes with the picture", [ocr.picked, ocr.done], [false, null]);
        }, () => {
            const run = take("tesseract");
            answer(run[0], "level\tpage_num\n1\t1\t0\t0\t0\t0\t0\t0\t400\t200\t-1\t\n");
            tally.check("a picture without text: nothing over it, no button", [text().visible, button().shows], [false, false]);
            tally.check("the picture takes no key then: Ctrl+A ticks the rows shown", [ocr.key({
                    "key": Qt.Key_A,
                    "modifiers": Qt.ControlModifier
                }, true), key(Qt.Key_A, Qt.ControlModifier), daemon.ticks.length === face.kept.length], [false, true, true]);
            daemon.ticks = [];
            pick("shot.png");
            tally.check("a picture seen again has its words at once, nothing selected, text mode off", [ocr.done?.scan.words.length, ocr.picked, ocr.shown, said()], [6, false, false, "Show text · 2 blocks · 6 words"]);
        }, () => {
            tally.check("and is not read again, nor does it glow again", [take("tesseract").length, glint().running, text().beat], [0, false, 0]);
            // --- DMS's motion off
            h.add("still.png");
            Theme.currentAnimationBaseDuration = 0;
            pick("still.png");
            // tesseract starts 300 ms from here, and the Text button waits 400 ms more to show
        }, () => {}, () => {
            const run = take("tesseract");
            tally.check("motion off, while tesseract reads: no sheen crosses the picture; the Text button keeps its icon, in DMS's ring held still", [run.length, face.moving, text().seeking, named("liveSweep").visible, button().shows, act().iconName, said()], [1, false, true, false, true, "document_scanner", "Reading the text…"]);
            answer(run[0], h.tsv);
            tally.check("motion off, the words are there: no glint, nothing is drawn over the picture, and the Text button shows", [text().scan.words.length, text().scan.hinted, glint().running, text().beat, drawn(), button().shows, act().iconName], [6, true, false, 0, [], true, "document_scanner"]);
            ocr.toggle();
            tally.check("motion off: the Text button still reveals every paragraph, at once", [text().reveal, walk(text(), o => o.objectName === "liveWave" && o.visible, []).length], [1, 2]);
            ocr.toggle();
            Theme.currentAnimationBaseDuration = 500;
            daemon.store.remove(h.ids["still.png"]);
            h.add("card.png");
            pick("card.png");
            // A row just left: the 300 ms before tesseract starts may take two steps
        }, () => {}, () => {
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
            tally.check("at rest none is underlined; under the pointer, that one alone", [lines().length, (t.move(at(1)[0], at(1)[1], false), lines().length), (t.move(t.width - 2, t.height - 2, false), lines().length)], [0, 1, 0]);
            ocr.toggle();
            tally.check("in text mode each is underlined, the number under all its words", [lines().length, Math.round(lines()[2].width / t.box.scale), lines()[0].y > at(1)[1]], [3, 170, true]);
            const under = Ocr.place(Ocr.marks(t.scan, 1, 1)[0], t.box);
            tally.check("an underline is thin (a fourteenth of the line, 1 to 2 pixels), a pixel under the letters, and lets them show through", [lines()[0].height, lines()[0].y, lines()[0].color.a < 1], [Math.max(1, Math.min(2, under.h * 0.07)), under.y + under.h + 1, true]);
            ocr.toggle();
            tally.check("nothing selected: no bubble", [bubble().shows, opener()], [false, null]);
            click(1);
            tally.check("a click on a link takes it alone; the bubble shows it as it will open, without the comma", [ocr.anchor, ocr.head, valued(), opener()?.text, copier()?.tooltipText], [1, 1, "https://example.org/a", "Open link", "Copy the link"]);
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
            tally.check("an address: write to it", [ocr.anchor, ocr.head, valued(), opener()?.text, opener()?.iconName, copier()?.tooltipText], [2, 2, "ana@example.org", "Write e-mail", "mail", "Copy the address"]);
            opener().clicked();
            tally.check("its button starts a mail", gone(), [["gio", "open", "mailto:ana@example.org"]]);
            click(7);
            tally.check("a number: any of its words takes all of it, and it is only copied", [ocr.anchor, ocr.head, valued(), opener()?.text, copier()?.tooltipText], [4, 9, "+33 6 12 34 56 78", "Copy number", "Copy the number"]);
            copier().clicked();
            opener().clicked();
            tally.check("both buttons copy it, nothing opens", [copies(), gone()], [["+33 6 12 34 56 78", "+33 6 12 34 56 78"], []]);
            click(11);
            ocr.act();
            tally.check("half a link is a word like another: its block, nothing to open", [ocr.anchor, ocr.head, ocr.entity, opener(), gone()], [10, 11, null, null, []]);
            t.press(at(0)[0], at(0)[1], false);
            t.move(at(1)[0], at(1)[1], true);
            t.release(at(1)[0], at(1)[1]);
            tally.check("a drag over a link still selects word to word; the bubble waits a moment after a drag", [ocr.anchor, ocr.head, ocr.entity, bubble().shows], [0, 1, null, false]);
            // That moment (120 ms) has passed
            bubble().rested = true;
            ocr.clear();
            const shown = list => list.map(i => daemon.store.items.get(i).name);
            const rows = face.kept.length;
            face.search.text = "CARD";
            const hits = () => walk(t, o => o.hit !== undefined && o.visible, []);
            tally.check("typed in the search: the words that hold it are tinted on the picture at rest, and counted on the button", [ocr.hits, hits().length, said(), named("liveButtonCount").visible, ocr.shown], [[0], 1, "Show text · 1 match in this picture", true, false]);
            tally.check("the tint is stronger than a selection's", hits()[0].color.a > 0.4, true);
            tally.check("the list is searched as before", [shown(face.kept), rows > 1], [["card.png"], true]);
            face.search.text = "a";
            tally.check("several words found", [ocr.hits, said()], [[0, 1, 2, 3, 10], "Show text · 5 matches in this picture"]);
            click(2);
            tally.check("a selection keeps its bubble; Ctrl+A is the search field's while words are typed", [valued(), key(Qt.Key_A, Qt.ControlModifier)], ["ana@example.org", false]);
            ocr.clear();
            face.search.text = "png";
            tally.check("typed words the picture does not hold", [ocr.hits, hits().length, said(), named("liveButtonCount").visible], [[], 0, "Show text · No match in this picture", false]);
            face.search.text = "";
            tally.check("nothing typed: the count of what was found again", [ocr.query, hits().length, said()], ["", 0, "Show text · 2 blocks · 12 words"]);
            daemon.files.runner = files;
            daemon.store.remove(h.ids["card.png"]);
            pick("bad.png");
            // A row just left: the offscreen clock moves in large steps, and the 300 ms before
            // tesseract starts may take two of them
        }, () => {}, () => {
            answer(take("tesseract")[0], "", 1);
            tally.check("tesseract cannot read it: the button says so and does nothing, nothing kept", [said(), button().shows, act().enabled, ocr.failed, ocr.reading, ocr.kept.keys.length], ["tesseract cannot read this picture", true, false, true, false, 2]);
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
            const install = act();
            tally.check("without tesseract nothing runs, even for a picture read before", [take().length, ocr.done, text().visible], [0, null, false]);
            tally.check("the Text button greyed, what it is for and that a click installs", [button().shows, install?.tooltipText, install?.iconColor === Theme.onSurface_38], [true, "Text selection needs tesseract · Install tesseract", true]);
            tally.check("the picture is as tall as with its text", stage().height, h.tall);
            ocr.on = false;
            tally.check("Live Text off: no picture asks for tesseract", [line.lacking, button().shows], [false, false]);
            ocr.on = true;
            install.clicked();
            const run = take();
            tally.check("it brings tesseract with the user's languages and its script detection, in one prompt", run.map(r => r.argv), [["pkexec", "dnf", "install", "-y", "tesseract"].concat(daemon.ocrLangs.split("+").map(code => "tesseract-langpack-" + code), ["tesseract-osd"])]);
            tally.check("installing is said", act()?.tooltipText, "Text selection needs tesseract · Installing tesseract…");
            answer(run[0], "", 0);
            const probe = take()[0];
            probe.on.stdout("tesseract");
            probe.on.exit(0);
            tally.check("installed: nothing kept from before stands, and the picture on screen waits to be read again", [ocr.done, ocr.kept.keys.length, ocr.target?.key, ocr.wait.running, take("tesseract").length], [null, 0, Ocr.key("shelf", h.ids["photo.jpg"], path("photo.jpg")), true, 0]);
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
            tally.check("a held secret: nothing runs, nothing is aimed at", [take().length, line.subject, ocr.target], [0, null, null]);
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
            tally.check("tesseract reads that file", run.map(r => r.argv), [Ocr.argv(root + "/" + name, daemon.ocrLangs)]);
            h.stored = [];
            answer(run[0], h.tsv);
            tally.check("its words lie over it", [text().visible, text().scan.words.length, said()], [true, 6, "Show text · 2 blocks · 6 words"]);
            tally.check("the private file is deleted as soon as it is read", h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), [root + "/" + name]);
            face.show(3);
        }, () => {
            answer(take()[0], "");
            const write = take();
            answer(write[0], "");
            const run = take();
            h.stored = [];
            face.show(2);
            tally.check("moving to a text kills tesseract", [kills(), line.subject], [["tesseract"], null]);
            answer(run[0], "", 15);
            tally.check("the killed run's private file is deleted too", h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), [daemon.store.cacheRoot + "/" + write[0].argv[3]]);
            daemon.feed.rows.remove(1);
            tally.check("a deleted entry's words go with it", ocr.kept.keys.filter(k => k.startsWith("clip|")), []);
        }, () => {
            // --- QR codes: zbarimg is there too
            daemon.tools.present = {
                "tesseract": true,
                "zbarimg": true,
                "zbar:nodbus": true,
                "geo:handler": true
            };
            clip(11, {
                "kind": "image",
                "src": "data:image/png;base64," + h.png
            });
            face.show(daemon.feed.rows.count - 1);
        }, () => {
            answer(take()[0], "");
            const write = take();
            answer(write[0], "");
            const file = daemon.store.cacheRoot + "/" + write[0].argv[3];
            const first = take();
            tally.check("a copied picture with zbarimg there: zbarimg reads the private file first, tesseract not yet", first.map(r => r.argv), [Ocr.codeArgv(file, true)]);
            h.stored = [];
            // No code in it: zbarimg's exit 4, which fails nothing
            answer(first[0], "", 4);
            const then = take();
            tally.check("then tesseract reads the same file, which is still there", [then.map(r => r.argv), h.stored.filter(a => a[0] === "realpath").length], [[Ocr.argv(file, daemon.ocrLangs)], 0]);
            answer(then[0], h.tsv);
            tally.check("the private file is deleted once, after both; the words are there, with no code", [h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1]), ocr.done?.scan.words.length, ocr.codes], [[file], 6, []]);
            holder.visible = false;
            madeUp.tools.runner = fake;
            madeUp.tools.present = {
                "tesseract": true
            };
            madeUp.tab = "shelf";
            second.active = true;
        }, () => {
            const made = find(second.item, o => o.subject !== undefined && o.leads !== undefined);
            tally.check("a made-up picture row is never read", [second.item.kind, made.tab, made.subject, madeUp.ocr.target, take("tesseract").length], ["image", "", null, null, 0]);
            second.active = false;
            holder.visible = true;
            daemon.tab = "shelf";
            h.add("note.png");
            pick("note.png");
        }, () => {
            // --- a date, a postal address, the web search, the translator, a secret, QR codes
            const first = take("zbarimg");
            tally.check("a shelf picture: zbarimg first, off the system bus", first.map(r => r.argv), [Ocr.codeArgv(path("note.png"), true)]);
            answer(first[0], h.codes);
            answer(take("tesseract")[0], h.note);
            const t = text();
            const files = daemon.files.runner;
            daemon.files.runner = (argv, done) => h.opened.push(argv);
            const gone = () => h.opened.splice(0);
            const click = i => {
                t.press(at(i)[0], at(i)[1], false);
                t.release(at(i)[0], at(i)[1]);
            };
            tally.check("a date with its time and a postal address over two lines are found", ocr.entities.map(e => [e.kind, e.from, e.to, e.value]), [["date", 1, 3, "2026-12-03T14:30"], ["address", 4, 10, "12 rue de la Paix, 75002 Paris"]]);
            click(2);
            tally.check("a click on a date takes it whole: add it to the calendar; Ctrl+C copies it as written", [ocr.anchor, ocr.head, opener()?.text, valued(), (key(Qt.Key_C, Qt.ControlModifier), copies())], [1, 3, "Add to calendar", "", ["03/12/2026 at 14:30"]]);
            opener().clicked();
            answer(take()[0], "");
            const event = take();
            tally.check("its event is written to a private file of the cache, on stdin: the day, the hour, its line as the title", [event[0]?.argv.slice(0, 3), /^event-\d+\.ics$/.test(event[0]?.argv[3] ?? ""), /DTSTART:20261203T143000\r\nDTEND:20261203T153000\r\nSUMMARY:Meet 03\/12\/2026 at 14:30\r\n/.test(event[0]?.on.input ?? ""), gone()],
                        [["sh", daemon.store.cacheScript, daemon.store.cacheRoot], true, true, []]);
            answer(event[0], "");
            tally.check("and handed to the calendar app", gone(), [["gio", "open", "file://" + daemon.store.cacheRoot + "/" + event[0].argv[3]]]);
            click(6);
            tally.check("an address: all its words on both lines, shown as it will be looked up", [ocr.anchor, ocr.head, marks(), opener()?.text, valued(), copier()?.tooltipText], [4, 10, 1, "Open in Maps", "12 rue de la Paix, 75002 Paris", "Copy the address"]);
            opener().clicked();
            tally.check("it opens in the maps app the system has for geo: addresses", gone(), [["gio", "open", "geo:0,0?q=12%20rue%20de%20la%20Paix%2C%2075002%20Paris"]]);
            ocr.take(0, 0);
            // The daemon's own translator (run/Translate.qml); its first probe has not answered here
            const real = daemon.translator, mine = real.my;
            real.on = false;
            tally.check("translations not offered (the setting off): no Translate in the bubble", [part("liveBubbleSearch") !== null, part("liveBubbleTranslate")], [true, null]);
            real.on = true;
            real.my = "fr";
            part("liveBubbleSearch").clicked();
            tally.check("Search the web: the selection, with the engine set, in the browser", gone(), [["gio", "open", "https://duckduckgo.com/?q=Meet"]]);
            part("liveBubbleTranslate").item.clicked();
            const mark = bubble().key;
            tally.check("Translate asks the daemon's translator, by hand, under the selection's key", [bubble().translator === real, real.hands[mark], mark in real.results, bubble().answer === real.results[mark], part("liveBubbleSaid") !== null], [true, true, true, true, true]);
            real.set(mark, {
                "state": "same",
                "from": ""
            });
            tally.check("a language that is not sure: nothing to translate, said whole", part("liveBubbleNote")?.text, "Nothing to translate: this text is in your language, or its language is not clear.");
            real.set(mark, {
                "state": "missing",
                "from": "en",
                "to": "fr",
                "need": "model",
                "pairs": [["en", "fr"]],
                "mb": 216
            });
            tally.check("its model is missing: said", part("liveBubbleNote")?.text, "The English model is missing.");
            const tools = daemon.tools.present;
            tally.check("without python3 the button stays away: the translation card and the settings bring it", part("liveBubbleGet"), null);
            daemon.tools.present = Object.assign({}, tools, {
                "python3": true
            });
            tally.check("with it, the button", part("liveBubbleGet")?.text, "Download");
            take();
            part("liveBubbleGet").clicked();
            const fetch = take();
            tally.check("the button downloads that model; meanwhile the card says so, without the button", [fetch.map(r => r.argv.slice(-4)), bubble().fetching, part("liveBubbleGet"), part("liveBubbleNote")], [[["model", real.home, "en", "fr"]], true, null, null]);
            real.abort();
            answer(fetch[0], "", 1);
            take();
            real.set(mark, {
                "state": "done",
                "from": "en",
                "to": "fr",
                "text": "Rencontrer"
            });
            tally.check("once it is there the translator's answer shows by itself", [bubble().fetching, part("liveBubbleCrisp")?.text, part("liveBubblePair")?.text], [false, "Rencontrer", "EN → FR"]);
            real.forget(mark);
            real.my = mine;
            daemon.tools.present = tools;
            tally.check("an answer the translator forgot closes the card", [bubble().answer, part("liveBubbleSaid")], [null, null]);
            // A translator played, for every state it can answer with
            bubble().translator = tongue;
            const tr = part("liveBubbleTranslate");
            const note = () => part("liveBubbleNote")?.text ?? "";
            tr.item.clicked();
            const asked = tongue.asked[0];
            tally.check("Translate asks it for the selection, under a key of its own; the bubble says it works", [tongue.asked.length, asked[0].startsWith("ocr|" + ocr.done.key + "|"), asked[1], bubble().working, part("liveBubbleSaid") !== null], [1, true, "Meet", true, true]);
            tongue.say(asked[0], {
                "state": "done",
                "from": "en",
                "to": "fr",
                "text": "Rencontrer"
            });
            // The picture is 200 pixels tall here
            tally.check("its answer opens under the buttons, in a card that stays inside the picture", [part("liveBubbleCrisp")?.text, bubble().working, (m => bubble().x >= bubble().room.x + m && bubble().y >= bubble().room.y + m && bubble().x + bubble().width <= bubble().room.x + bubble().room.w - m + 0.5 && bubble().y + bubble().height <= bubble().room.y + bubble().room.h - m + 0.5)(Theme.spacingS)], ["Rencontrer", false, true]);
            part("liveBubbleCopySaid").clicked();
            tally.check("Copy the translation copies it", copies(), ["Rencontrer"]);
            const states = ["same", "missing", "failed"].map(state => {
                tongue.say(asked[0], {
                    "state": state,
                    "from": "en",
                    "to": "en"
                });
                return note();
            });
            tally.check("already in that language, no translator installed, a failure: each is said", states, ["Already in EN", "Translation is not available", "Translation failed"]);
            // A long answer for a word low in the picture: the bubble has more room above it.
            // Motion off, so the bubble has its full height once it is laid out, with the next frame
            Theme.currentAnimationBaseDuration = 0;
            ocr.take(11, 11);
            part("liveBubbleTranslate").item.clicked();
            tongue.say(tongue.asked[1][0], {
                "state": "done",
                "from": "en",
                "to": "fr",
                "text": "mot ".repeat(120)
            });
            h.files = files;
        }, () => {
            const t = text(), files = h.files;
            const gone = () => h.opened.splice(0);
            // The glint the words came with has run on meanwhile
            glint().stop();
            t.beat = 0;
            const b = bubble(), scroll = part("liveBubbleScroll");
            tally.check("a long translation scrolls, three lines of it at least in sight, in a bubble that stays between the picture's sides and inside the stage (the picture has no room for three lines), and off the selection; the two languages are said, the original is not said again in the pane",
                        [scroll.contentHeight > scroll.height, scroll.height <= b.most + 0.5, scroll.height >= 3 * part("liveBubbleCrisp").implicitHeight / part("liveBubbleCrisp").lineCount - 0.5, (m => b.x >= b.room.x + m && b.x + b.width <= b.room.x + b.room.w - m + 0.5 && b.y >= Math.min(b.room.y + m, b.outer.y) && b.y + b.height <= Math.max(b.room.y + b.room.h - m, b.outer.y + b.outer.h) + 0.5)(Theme.spacingS), Ocr.meet(rect(b), b.box), part("liveBubblePair")?.text, part("liveBubbleOriginal")], [true, true, true, true, false, "EN → FR", null]);
            tally.check("the bubble is drawn over the Text button, which stands down while the bubble covers its corner", [b.z >= button().z && Array.from(b.parent.children).indexOf(b) > Array.from(b.parent.children).indexOf(button()), Ocr.meet(rect(b), rect(button())), button().covered, button().opacity < 1 || !button().visible], [true, true, true, true]);
            ocr.take(0, 1);
            tally.check("another selection closes the answer, and the Text button is back", [bubble().answer, part("liveBubbleSaid"), button().covered], [null, null, false]);
            ocr.take(12, 12);
            tally.check("a selection that reads as a secret is neither searched nor translated", [ocr.guarded, part("liveBubbleSearch"), part("liveBubbleTranslate"), (ocr.search(), gone()), copier() !== null], [true, null, null, [], true]);
            ocr.clear();
            bubble().translator = null;
            // --- the codes
            const chips = walk(stage(), o => o.objectName === "liveChip", []);
            const inside = (c, name) => find(c, o => o.objectName === name);
            tally.check("two codes: a link with its place, a Wi-Fi network without one; neither shows at rest", [ocr.codes.map(c => [c.kind, c.hidden, c.box !== null]), chips.map(c => c.shows), drawn()], [[["link", false, true], ["wifi", true, false]], [false, false], []]);
            Theme.currentAnimationBaseDuration = 500;
            const mid = Ocr.place({ "x": 330, "y": 130, "w": 0, "h": 0 }, t.box);
            t.move(mid.x, mid.y, false);
            tally.check("the pointer on a code: its frame and its chip, with what it holds", [t.hotCode, drawn(), chips.map(c => c.shows), inside(chips[0], "liveChipText").text, inside(chips[0], "liveChipOpen").visible], [0, ["liveCode"], [true, false], "example.org/concert", true]);
            const c = chips[0];
            tally.check("the chip stands inside the picture", c.x >= 0 && c.y >= 0 && c.x + c.width <= c.room.w + 0.5 && c.y + c.height <= c.room.h + 0.5, true);
            inside(chips[0], "liveChipOpen").clicked();
            inside(chips[0], "liveChipCopy").clicked();
            tally.check("Open opens the link, Copy copies it", [gone(), copies()], [[["gio", "open", "https://example.org/concert"]], ["https://example.org/concert"]]);
            t.move(t.width - 2, t.height - 2, false);
            ocr.toggle();
            tally.check("in text mode every code has its chip; a Wi-Fi network is named, never shown, and only copied", [chips.map(c => c.shows), inside(chips[1], "liveChipText").text, inside(chips[1], "liveChipOpen").visible, walk(chips[1], o => typeof o.text === "string" && o.text.includes("hunter2"), []).length], [[true, true], "Wi-Fi network", false, 0]);
            inside(chips[1], "liveChipCopy").clicked();
            ocr.openCode(ocr.codes[1]);
            tally.check("its Copy copies what it holds; nothing of it ever opens", [copies(), gone()], [["WIFI:T:WPA;S:home;P:hunter2;;"], []]);
            // (the chip the pointer just left stays half a second more: kept)
            tally.check("Esc with nothing selected leaves text mode: the chips go", [key(Qt.Key_Escape), ocr.shown, chips.map(c => c.shows && !c.kept)], [true, false, [false, false]]);
            daemon.files.runner = files;
            h.add("corner.png");
            pick("corner.png");
        }, () => {
            // --- a code in the picture's bottom right corner, where the Text button would stand
            answer(take("zbarimg")[0], h.cornerCode);
            answer(take("tesseract")[0], h.tsv);
            const t = text(), b = button(), chip = find(stage(), o => o.objectName === "liveChip");
            const code = stage().framed(Ocr.place(ocr.codes[0].box, t.box));
            tally.check("the Text button takes the bottom left corner, clear of the code and of the text", [b.shows, b.nook, Ocr.meet(rect(b), code), stage().taken.some(a => Ocr.meet(rect(b), a))], [true, 1, false, false]);
            ocr.toggle();
            // The chip is laid out with the next frame
        }, () => {
            const b = button(), chip = find(stage(), o => o.objectName === "liveChip");
            tally.check("in text mode the code's chip stands inside the picture, a margin from its edges, clear of the Text button and of the text and never on the code, with its two buttons", [chip.shows, (m => chip.x >= chip.room.x + m && chip.y >= chip.room.y + m && chip.x + chip.width <= chip.room.x + chip.room.w - m + 0.5 && chip.y + chip.height <= chip.room.y + chip.room.h - m + 0.5)(Theme.spacingS), Ocr.meet(rect(chip), rect(b)), stage().taken.some(a => Ocr.meet(rect(chip), a)), Ocr.meet(rect(chip), chip.box), find(chip, o => o.objectName === "liveChipOpen").visible, find(chip, o => o.objectName === "liveChipCopy").visible],
                        [true, true, false, false, false, true, true]);
            // Room for the host and one button, no more
            chip.room = Object.assign({}, chip.room, {
                "w": chip.least + chip.each + Theme.spacingS * 2 + 1
            });
            tally.check("a narrow place: the copy button goes first, and the link's host is never cut", [find(chip, o => o.objectName === "liveChipCopy").visible, find(chip, o => o.objectName === "liveChipText").width >= chip.host - 0.5, chip.width >= chip.least - 0.5], [false, true, true]);
            const whole = stage();
            chip.room = Qt.binding(() => whole.floor);
            // --- a reader that comes while its picture is on screen: the picture is read again
            // at once, not when its row is next come back to. First zbarimg, in text mode (the
            // small button beside Text installs it): here it goes, then comes
            daemon.tools.present = {
                "tesseract": true,
                "dnf": true
            };
        }, () => {}, () => {
            const again = take().filter(r => r.argv[0] === "tesseract" || r.argv[0] === "zbarimg");
            tally.check("zbarimg gone: only tesseract reads the picture again", again.map(r => r.argv[0]), ["tesseract"]);
            answer(again[0], h.tsv);
            tally.check("read without zbarimg: its words, no code, text mode still on", [ocr.done?.scan.words.length, ocr.done?.scan.codes, ocr.shown], [6, null, true]);
            daemon.tools.present = {
                "tesseract": true,
                "zbarimg": true,
                "zbar:nodbus": true,
                "dnf": true
            };
            tally.check("zbar installed in text mode: what was read without it is dropped, and the picture on screen waits to be read again", [ocr.done, ocr.kept.keys.length, ocr.target?.key, ocr.wait.running], [null, 0, Ocr.key("shelf", h.ids["corner.png"], path("corner.png")), true]);
        }, () => {}, () => {
            answer(take("zbarimg")[0], h.cornerCode);
            answer(take("tesseract")[0], h.tsv);
        }, () => {
            const chip = find(stage(), o => o.objectName === "liveChip");
            tally.check("its code is found without leaving the row: its chip shows, text mode still on", [ocr.codes.length, ocr.shown, chip?.shows], [1, true, true]);
            ocr.toggle();
            // Then tesseract: zbarimg alone reads the picture, and no word is found
            daemon.tools.present = {
                "zbarimg": true,
                "zbar:nodbus": true,
                "dnf": true
            };
        }, () => {}, () => {
            answer(take("zbarimg")[0], h.cornerCode);
            tally.check("without tesseract zbarimg reads alone: the code, no word, the greyed Text button", [take("tesseract").length, ocr.done?.scan.words.length, ocr.codes.length, line.lacking], [0, 0, 1, true]);
            daemon.tools.present = {
                "tesseract": true,
                "zbarimg": true,
                "zbar:nodbus": true,
                "dnf": true
            };
            tally.check("tesseract installed: the read without words is dropped, and the picture on screen waits to be read again", [ocr.done, ocr.kept.keys.length, ocr.wait.running], [null, 0, true]);
        }, () => {}, () => {
            answer(take("zbarimg")[0], h.cornerCode);
            answer(take("tesseract")[0], h.tsv);
            tally.check("its text is there without leaving the row, with the Text button", [ocr.done?.scan.words.length, ocr.codes.length, button().shows], [6, 1, true]);
            // --- small text: a second read
            daemon.tools.present = {
                "tesseract": true,
                "ffmpeg": true
            };
            h.add("tiny.png");
            pick("tiny.png");
        }, () => {
            const root = daemon.store.cacheRoot;
            const run = take("tesseract");
            answer(run[0], h.tiny);
            const dir = take();
            tally.check("a picture whose words are small is not shown yet: the private folder first", [dir.map(r => r.argv), ocr.done, ocr.reading], [[["install", "-d", "-m", "700", "--", root]], null, true]);
            answer(dir[0], "");
            const draw = take();
            const big = draw[0]?.argv[draw[0].argv.length - 1] ?? "";
            tally.check("ffmpeg draws it three times larger, in a new file there", [draw.map(r => r.argv), new RegExp("^" + root + "/ocr-\\d+-\\d+\\.png$").test(big)], [[Ocr.enlargeArgv(path("tiny.png"), big, 3)], true]);
            answer(draw[0], "");
            const again = take();
            tally.check("tesseract reads that copy", again.map(r => r.argv), [Ocr.argv(big, daemon.ocrLangs)]);
            h.stored = [];
            answer(again[0], h.tinyBig);
            tally.check("the larger read's words lie over the picture, in the picture's own pixels; the copy is deleted", [ocr.reading, text().scan.words.map(o => o.text), text().scan.words[0].x, text().scan.words[0].h, text().scan.width, h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1])], [false, ["Label", "here", "More"], 20, 9, 400, [big]]);
            daemon.tools.present = {
                "tesseract": true
            };
            h.add("tiny2.png");
            pick("tiny2.png");
        }, () => {
            answer(take("tesseract")[0], h.tiny);
            const sparse = take();
            tally.check("without ffmpeg the second read is tesseract's sparse mode, on the picture itself", sparse.map(r => r.argv), [Ocr.argv(path("tiny2.png"), daemon.ocrLangs, 11)]);
            answer(sparse[0], h.tinySparse);
            tally.check("what it alone made out joins the first read", text().scan.words.map(o => o.text), ["Label", "More"]);
            h.add("tiny3.png");
            pick("tiny3.png");
        }, () => {
            answer(take("tesseract")[0], h.tiny);
            const sparse = take();
            h.killed = [];
            // As the guard does after 20 s
            ocr.fail(ocr.ticket);
            tally.check("a second read that takes too long is killed, and nothing is said to have failed", [kills(), ocr.failed, ocr.reading], [["tesseract"], false, true]);
            answer(sparse[0], "", 15);
            tally.check("the first read stands", [ocr.reading, ocr.failed, text().scan.words.map(o => o.text)], [false, false, ["Label"]]);
            // --- which languages: tesseract has the script detection (osd), French and English
            daemon.settings = Object.assign({}, daemon.settings, {
                "ocrLangs": "fra+eng"
            });
            daemon.tools.present = {
                "tesseract": true,
                "lang:eng": true,
                "lang:fra": true,
                "lang:osd": true,
                "dnf": true
            };
        }, () => {
            take();
            h.add("kana.png");
            pick("kana.png");
        }, () => {
            const osd = take();
            tally.check("OSD first: it names the picture's script", osd.map(r => r.argv), [Ocr.osdArgv(path("kana.png"))]);
            answer(osd[0], "Page number: 0\nOrientation in degrees: 0\nScript: Japanese\nScript confidence: 1.29\n");
            const run = take();
            tally.check("Japanese, and no Japanese pack: the user's languages read it (the system's, then French typed), which find what is in Latin letters", [run.map(r => r.argv), daemon.ocrLangs.split("+").includes("fra")], [[Ocr.argv(path("kana.png"), daemon.ocrLangs)], true]);
            // Kana read as Latin letters: long words tesseract is unsure of, none kept
            answer(run[0], [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 20, 20, 200, 20, 31, "BUSZABDESUZALTRE"], [5, 1, 1, 1, 1, 2, 230, 20, 150, 20, 22, "MNOPQRSTUV"]].map(r => r.join("\t")).join("\n") + "\n");
            tally.check("no word kept: the Text button greyed offers the Japanese packs; the Tools page lists them", [ocr.done?.scan.words.length, ocr.done?.scan.need, button().shows, said(), act()?.iconColor === Theme.onSurface_38, daemon.tools.scripts],
                        [0, { "script": "Japanese", "packs": ["jpn", "jpn_vert"] }, true, "Install tesseract-langpack-jpn tesseract-langpack-jpn_vert to read Japanese", true, ["Japanese"]]);
            act().clicked();
            const install = take();
            tally.check("a click installs both packs, in one prompt, and says so", [install.map(r => r.argv), said()], [[["pkexec", "dnf", "install", "-y", "tesseract-langpack-jpn", "tesseract-langpack-jpn_vert"]], "Installing tesseract-langpack-jpn tesseract-langpack-jpn_vert…"]);
            answer(install[0], "", 0);
            const probe = take()[0];
            ["tesseract", "lang:eng", "lang:fra", "lang:osd", "lang:jpn", "lang:jpn_vert", "dnf"].forEach(l => probe.on.stdout(l));
            probe.on.exit(0);
            tally.check("installed: the picture waits to be read again", [ocr.done, ocr.kept.keys.length, ocr.wait.running], [null, 0, true]);
        }, () => {
            answer(take()[0], "Script: Japanese\n");
            tally.check("read again in Japanese alone", take().map(r => r.argv), [Ocr.argv(path("kana.png"), "jpn+jpn_vert")]);
            h.add("viet.png");
            pick("viet.png");
        }, () => {
            const osd = take();
            answer(osd[0], "Script: Latin\n");
            const run = take();
            tally.check("Latin letters: the user's languages", run.map(r => r.argv), [Ocr.argv(path("viet.png"), daemon.ocrLangs)]);
            // Vietnamese as a tesseract without Vietnamese reads it: its marks gone
            answer(run[0], [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""]].concat("Tat ca moi nguoi sinh ra deu duoc tu do va binh dang".split(" ").map((w, i) => [5, 1, 1, 1, 1, i + 1, 10 + i * 30, 20, 26, 20, 90, w])).map(r => r.join("\t")).join("\n") + "\n");
            tally.check("its words are kept, and Vietnamese's pack is needed: no offer at rest", [ocr.done?.scan.words.length, ocr.done?.scan.need, said().startsWith("Show text"), named("liveButtonPack")?.visible], [13, { "script": "Vietnamese", "packs": ["vie"] }, true, false]);
            ocr.toggle();
            const offer = named("liveButtonPackAct");
            tally.check("in text mode a small button beside Text offers it", [named("liveButtonPack")?.visible, offer?.tooltipText, daemon.tools.scripts], [true, "Install tesseract-langpack-vie to read Vietnamese", ["Japanese", "Vietnamese"]]);
            offer.clicked();
            const install = take();
            tally.check("a click installs it", install.map(r => r.argv), [["pkexec", "dnf", "install", "-y", "tesseract-langpack-vie"]]);
            answer(install[0], "", 126);
            take();
            ocr.toggle();
            h.add("wall.png");
            pick("wall.png");
        }, () => {
            // A wallpaper: OSD names a script for a picture with no text too
            answer(take()[0], "Script: Arabic\nScript confidence: 5.00\n");
            answer(take()[0], h.row(400, 200, []));
            tally.check("no word read: no pack is offered, whatever script OSD named, and no button shows", [ocr.done?.scan.words.length, ocr.done?.scan.need, button().shows], [0, null, false]);
            h.add("labels.png");
            pick("labels.png");
        }, () => {
            // A few Japanese labels: OSD finds too few letters to tell their script (exit 1)
            answer(take()[0], "", 1);
            const run = take();
            tally.check("no script told: the user's languages read it first", run.map(r => r.argv), [Ocr.argv(path("labels.png"), daemon.ocrLangs)]);
            // One Latin word kept; the kana read as a few short unsure words, too few to call the read doubtful
            answer(run[0], h.row(400, 200, [[1, 1, 20, 20, 90, 20, 92, "Settings:"], [2, 1, 20, 60, 50, 20, 93, "Shelf"], [2, 1, 80, 60, 40, 20, 31, "BUS"], [2, 1, 130, 60, 40, 20, 22, "ZAB"], [2, 1, 180, 60, 40, 20, 25, "DES"], [2, 1, 230, 60, 40, 20, 28, "UZA"]]));
            const again = take();
            tally.check("less than half of its words kept: read once more in the other scripts' packs there", again.map(r => r.argv), [Ocr.argv(path("labels.png"), "jpn+jpn_vert")]);
            answer(again[0], h.row(400, 200, [[1, 1, 20, 20, 90, 20, 92, "Settings:"], [1, 1, 120, 20, 100, 20, 95, "設定を開く"], [1, 2, 20, 50, 50, 20, 95, "Shelf"], [1, 2, 80, 50, 20, 20, 95, "は"], [1, 2, 110, 50, 20, 20, 95, "12"], [1, 2, 140, 50, 120, 20, 95, "個のファイル"]]));
            tally.check("the two reads make one, and nothing is offered", [Ocr.all(ocr.done?.scan), ocr.done?.scan.need], ["Settings: 設定を開く\nShelf は 12 個のファイル", null]);
            h.add("columns.png");
            pick("columns.png");
        }, () => {
            answer(take()[0], "Script: Japanese\n");
            const run = take();
            tally.check("Japanese: its packs", run.map(r => r.argv), [Ocr.argv(path("columns.png"), "jpn+jpn_vert")]);
            // Two columns, the right-hand one first: the page mode reads each as a tall line
            answer(run[0], h.row(400, 200, [[1, 1, 300, 10, 30, 120, 93, "すべて"], [2, 1, 250, 10, 30, 90, 92, "人間は"]]));
            const up = take();
            tally.check("its lines stand in columns: read once more as one block of vertical text", up.map(r => r.argv), [Ocr.argv(path("columns.png"), "jpn+jpn_vert", 5)]);
            answer(up[0], h.row(400, 200, [[1, 1, 300, 10, 30, 80, 95, "すべ"], [1, 1, 300, 90, 30, 40, 96, "て"], [1, 2, 250, 10, 30, 60, 94, "人間"], [1, 2, 250, 70, 30, 30, 95, "は"]]));
            const scan = ocr.done?.scan;
            tally.check("its columns are its lines, the right-hand one first", [scan?.turned, Ocr.all(scan)], [true, "すべて\n人間は"]);
            const t = text(), first = Ocr.place(scan.words[0], t.box), third = Ocr.place(scan.words[2], t.box);
            tally.check("each word lies back on its column: the first on the right, top down", [t.box.turned, first.x > third.x, first.h > first.w, Math.round(first.y) === Math.round(t.box.y + 10 * t.box.scale)], [true, true, true, true]);
            tally.check("a point on a word of the second column finds it", t.wordAt(third.x + third.w / 2, third.y + third.h / 2), 2);
            copies();
            ocr.selectAll();
            ocr.copy();
            tally.check("Select all takes both columns, and copies them in order", [ocr.chosen, copies()], ["すべて\n人間は", ["すべて\n人間は"]]);
            tally.check("the handles lie across the columns", [named("liveHandleStart")?.visible, named("liveHandleStart")?.height > 0], [true, true]);
            ocr.clear();
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "ffmpeg": true
            });
            h.add("columns-small.png");
            pick("columns-small.png");
        }, () => {
            // The same two columns, their letters 10 pixels tall: the page mode reads a letter a word
            answer(take()[0], "Script: Japanese\n");
            answer(take()[0], h.row(400, 200, [[1, 1, 300, 10, 10, 10, 90, "す"], [1, 1, 300, 22, 10, 10, 90, "べ"], [1, 1, 300, 34, 10, 10, 90, "て"], [2, 1, 250, 10, 10, 10, 90, "人"], [2, 1, 250, 22, 10, 10, 90, "間"], [2, 1, 250, 34, 10, 10, 90, "は"]]));
            const root = daemon.store.cacheRoot;
            answer(take()[0], "");
            const draw = take();
            const big = draw[0]?.argv[draw[0].argv.length - 1] ?? "";
            tally.check("small columns: ffmpeg draws the picture three times larger", [draw.map(r => r.argv), new RegExp("^" + root + "/ocr-\\d+-\\d+\\.png$").test(big), ocr.again], [[Ocr.enlargeArgv(path("columns-small.png"), big, 3)], true, true]);
            answer(draw[0], "");
            const up = take();
            tally.check("that copy is read as one block of vertical text", up.map(r => r.argv), [Ocr.argv(big, "jpn+jpn_vert", 5)]);
            h.stored = [];
            answer(up[0], h.row(1200, 600, [[1, 1, 900, 30, 90, 240, 95, "すべ"], [1, 1, 900, 270, 90, 120, 96, "て"], [1, 2, 750, 30, 90, 180, 94, "人間"], [1, 2, 750, 210, 90, 90, 95, "は"]]));
            const scan = ocr.done?.scan, w = scan?.words[0];
            tally.check("its columns are lines, in the picture's own pixels and turned; the copy is deleted", [ocr.again, ocr.reading, scan?.turned, scan?.width, Ocr.all(scan), [w?.x, w?.y, w?.w, w?.h], h.stored.filter(a => a[0] === "realpath").map(a => a[a.length - 1])],
                        [false, false, true, 400, "すべて\n人間は", [10, 70, 80, 30], [big]]);
            const present = Object.assign({}, daemon.tools.present);
            delete present.ffmpeg;
            daemon.tools.present = present;
            h.add("columns-small2.png");
            pick("columns-small2.png");
        }, () => {
            answer(take()[0], "Script: Japanese\n");
            answer(take()[0], h.row(400, 200, [[1, 1, 300, 10, 10, 10, 90, "す"], [1, 1, 300, 22, 10, 10, 90, "べ"], [1, 1, 300, 34, 10, 10, 90, "て"], [2, 1, 250, 10, 10, 10, 90, "人"], [2, 1, 250, 22, 10, 10, 90, "間"], [2, 1, 250, 34, 10, 10, 90, "は"]]));
            const up = take();
            tally.check("without ffmpeg: one read of the picture itself as vertical text", up.map(r => r.argv), [Ocr.argv(path("columns-small2.png"), "jpn+jpn_vert", 5)]);
            answer(up[0], h.row(400, 200, [[1, 1, 300, 10, 30, 80, 95, "すべ"], [1, 1, 300, 90, 30, 40, 96, "て"], [1, 2, 250, 10, 30, 60, 94, "人間"], [1, 2, 250, 70, 30, 30, 95, "は"]]));
            tally.check("its columns are its lines", [ocr.again, ocr.done?.scan.turned, Ocr.all(ocr.done?.scan)], [false, true, "すべて\n人間は"]);
            ocr.clear();
            // No script detection, Russian's pack there
            daemon.tools.present = {
                "tesseract": true,
                "lang:eng": true,
                "lang:fra": true,
                "lang:rus": true,
                "dnf": true
            };
        }, () => {
            take().forEach(r => answer(r, "", 0));
            h.add("kana2.png");
            pick("kana2.png");
        }, () => {
            // Kana read as Latin letters, then in Russian: long unsure words both times
            const junk = h.row(400, 200, [[1, 1, 20, 20, 200, 20, 31, "BUSZABDESUZALTRE"], [1, 1, 230, 20, 150, 20, 22, "MNOPQRSTUV"]]);
            answer(take()[0], junk);
            const again = take();
            tally.check("a read gone wrong with no script told: read again in the other scripts' packs", again.map(r => r.argv), [Ocr.argv(path("kana2.png"), "rus")]);
            answer(again[0], junk);
            tally.check("still nothing: the script detection is offered", [ocr.done?.scan.need, said()], [{ "script": "", "packs": ["osd"] }, "Install tesseract-osd to tell each picture's language"]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "ocrLangs": ""
            });
            daemon.tools.present = {
                "tesseract": true
            };
        }, () => {
            // The picture read again in the languages back to the system's: it ends
            take().forEach(r => answer(r, "", 0));
            h.killed = [];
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
