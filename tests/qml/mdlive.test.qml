import QtQuick
import QtQuick.Controls
import QtTest
import Quickshell.Io
import qs.Common
import "ui"
import "core/Code.js" as Code
import "core/Edit.js" as Edit

// Markdown's live preview in the pane's editor (ui/Editor.qml) on a copied note with a table,
// callouts, a fenced block, a rule, a comment and a task: away from the cursor the table is Qt's
// grid and every position after it is still the source's; a key typed after it is read back
// right; the cursor in it shows its raw lines, of the same length; the cards, bars, rules, boxes
// and chips come from Edit.decor; a callout's chevron, clicked, opens it in the view only; a
// click on a task's box ticks it; bat colours the fenced block once, on stdin, and only that block; nested
// items sit a step apart, tabs or spaces; Tab, Shift+Tab and Enter move and add in a table's raw lines;
// a picture alone on its line, next to the note, takes its room under the line once loaded (the last line too), its
// source hidden off the cursor and shown on it; a copied note's picture at an absolute path too; a
// picture is read quietly first, a missing one never asked of Qt (whose warning would log its path). A stand-in face, no daemon. Run with tests/qml/run.sh.
Item {
    id: h
    width: 560
    height: 900

    readonly property string note: "# Title\n\nSome **bold** words.\n\n| Name | Size |\n| --- | ---: |\n| shelf | 12 MB |\n\n> [!faq]- Why?\n> Hidden body.\n\n> a quote\n\n---\n\n```js\nconst a = 1;\n```\n\nAfter %%hidden%% the end.\n- [ ] do `it` #now"
    property var runs: []
    property var edits: []
    property string was: ""
    // A note beside the fixture picture (640 x 360), the copy of the plugin the runner made
    readonly property string dir: decodeURIComponent(String(Qt.resolvedUrl("scripts/preview/mock")).replace(/^file:\/\//, ""))
    readonly property string pics: "a\n\n![w](wallpaper.png)\n\nb"
    readonly property string url: "file://" + dir + "/wallpaper.png"
    property var pic: null

    QtObject {
        id: feed
        function fullText(id, done) {
            done(h.note);
        }
        function edit(id, text) {
            h.edits.push(text);
        }
    }
    QtObject {
        id: tools
        function has(tool) {
            return tool === "bat";
        }
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => {}
            };
        }
    }
    QtObject {
        id: face
        property var it: ({
                "kind": "markdown",
                "id": 7
            })
        readonly property var daemon: ({
                "mock": false,
                "feed": feed,
                "tools": tools
            })
        readonly property bool remote: true
        readonly property bool onShelf: false
        readonly property bool browsing: false
        readonly property color accent: Theme.primary
        function focusFace() {}
    }
    Editor {
        id: ed
        anchors.fill: parent
        face: face
        peek: QtObject {
            property string form: ""
            property bool ready: false
            property var done: ({})
            property string path: ""
            function reread() {}
        }
    }
    Tally {
        id: tally
    }
    TestEvent {
        id: ev
    }

    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? [])) {
            const hit = find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }
    property var area: null
    // The task's box among the marks
    function box() {
        return find(area, o => o.ticking !== undefined && o.modelData.kind === "box");
    }
    readonly property int after: note.indexOf("> a quote")
    readonly property string text: area ? area.getText(0, area.length) : ""
    readonly property string grid: "| one | two |\n| --- | --- |\n| six | ten |\n\nend"
    readonly property string nested: "- a\n\t- b\n\t\t- c\n    - d"
    function xOf(s) {
        return area.positionToRectangle(nested.indexOf("- " + s) + 2).x;
    }

    readonly property var steps: [() => {
            h.area = find(ed, o => o.objectName === "editorArea");
        }, () => {
            tally.check("a copied note opens in live preview, its table a grid while the cursor is away", [ed.live, h.text.includes("\ufdd0"), area.text.includes("<table")], [true, true, true]);
            tally.check("every character keeps its place: the same length, the source read back, a line after the table where it is", [area.length, Edit.merge(ed.src, ed.seen, Edit.plain(h.text)), h.text.slice(h.after, h.after + 9)], [h.note.length, h.note, "> a quote"]);
            tally.check("its header's tint, cards, bars and rule, its task's box, its chip and its pill", ed.decor.map(d => d.kind), ["table", "callout", "quote", "rule", "code", "box", "chip", "chip"]);
            tally.check("bat colours the fenced block once, its code on stdin", h.runs.map(r => [r.argv.slice(-2).join(" "), r.on.input]), [["--language js", "const a = 1;\n"]]);
            h.runs[0].on.stdout("\u001b[35mconst\u001b[0m a = \u001b[33m1\u001b[0m;\n");
            h.runs[0].on.exit(0);
            area.insert(h.after, "X");
        }, () => {
            tally.check("bat's colours on the block, nothing added", [area.length, ed.paints["js\nconst a = 1;"].length, area.text.includes(String(Code.inks(Theme.accents, Theme.isLightMode, Theme.surfaceVariantText)[5]).slice(1))], [h.note.length + 1, 1, true]);
            tally.check("a key after the table is read back in its place", ed.src, h.note.slice(0, h.after) + "X" + h.note.slice(h.after));
            ed.step(true);
            area.forceActiveFocus();
            area.cursorPosition = h.note.indexOf("shelf");
        }, () => {
            tally.check("the cursor in the table shows its raw lines, of the same length", [h.text.includes("\ufdd0"), area.length, Edit.plain(h.text)], [false, h.note.length, h.note]);
            tally.check("the cursor where it was put", area.cursorPosition, h.note.indexOf("shelf"));
            const chevron = find(area, o => o.name === "chevron_right" && o.visible);
            ev.mouseClick(chevron, chevron.width / 2, chevron.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("the chevron the click made turns from where the old one pointed", find(area, o => o.turning !== undefined).turning, true);
        }, () => {
            tally.check("and comes to rest pointing down, played once", [find(area, o => o.turning !== undefined).turning, find(area, o => o.name === "chevron_right" && o.visible).rotation, ed.turned], [false, 90, null]);
            tally.check("a click on the chevron opens the callout, in the view only", [ed.decor.find(d => d.kind === "callout").fold, ed.src.includes("[!faq]- Why?"), ed.flipped["> [!faq]- Why?"]], ["+", true, true]);
            tally.check("its body shows, its '> ' hidden", ed.drawn.includes("&gt; </span>Hidden body."), true);
            const text = area.positionToRectangle(h.note.indexOf("do `it`"));
            const tip = find(area, o => o.cursorShape === Qt.PointingHandCursor && o.acceptedButtons === Qt.NoButton && o.visible);
            const spot = tip ? tip.mapFromItem(area, text.x - ed.sizes.step / 2, text.y + text.height / 2) : null;
            // Over the room a click ticks in, and no further: before it and on the text, the I-beam
            const outside = [text.x - ed.sizes.step - 1, text.x + 1].map(x => tip ? tip.contains(tip.mapFromItem(area, x, text.y + text.height / 2)) : true);
            tally.check("the pointer over the task's box is a hand, the click left to the text", [tip !== null, tip !== null && tip.contains(spot), outside], [true, true, [false, false]]);
            ev.mouseClick(area, text.x - ed.sizes.step / 2, text.y + text.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("the box the click ticked plays its fill and its check", h.box().ticking, true);
        }, () => {
            tally.check("a click on the task's box, in the step before its text, ticks it", [ed.src.endsWith("- [x] do `it` #now"), ed.decor.find(d => d.kind === "box").done], [true, true]);
            tally.check("the box came to rest full, its check whole", [h.box().ticking, find(h.box(), o => o.fill !== undefined).fill, find(h.box(), o => o.name === "check").scale, ed.turned], [false, 1, 1, null]);
            // Drawn again for another reason (the cursor moved): nothing plays a second time
            ed.put(ed.src, ed.anchor(), area.cursorPosition);
            tally.check("drawn again, it does not play again", h.box().ticking, false);
            // DMS's animations off: a click's mark is at its end state at once
            const speed = Theme.currentAnimationBaseDuration;
            Theme.currentAnimationBaseDuration = 0;
            ed.flip("> [!faq]- Why?");
            tally.check("with the animations off the chevron is turned at once", [find(area, o => o.turning !== undefined).turning, find(area, o => o.name === "chevron_right" && o.visible).rotation], [false, 0]);
            ed.flip("> [!faq]- Why?");
            Theme.currentAnimationBaseDuration = speed;
            h.was = ed.drawn;
            Theme.isLightMode = !Theme.isLightMode;
        }, () => {
            tally.check("the other theme redraws the text in its inks at once", [ed.drawn !== h.was, ed.drawn === Edit.html(ed.src, ed.revealing(ed.anchor(), area.cursorPosition), ed.look())], [true, true]);
            Theme.isLightMode = !Theme.isLightMode;
            // A key whose step onto the next element reveals its marks: Qt moves the cursor before it says the text changed
            area.forceActiveFocus();
            area.cursorPosition = ed.src.indexOf(" **bold**");
            ev.keyClick(Qt.Key_Q, Qt.NoModifier, 0);
            tally.check("a key just before an element is kept, the element's marks shown at the cursor", [ed.src.includes("Someq **bold** words."), area.cursorPosition, ed.drawn === Edit.html(ed.src, ed.revealing(ed.anchor(), area.cursorPosition), ed.look())],
                        [true, ed.src.indexOf(" **bold**"), true]);
            area.cursorPosition = ed.src.indexOf("\n```js") + 1;
            ev.keyClick(Qt.Key_Return, Qt.NoModifier, 0);
        }, () => {
            tally.check("Enter on the line before a fenced block is kept", ed.src.includes("---\n\n\n```js"), true);
            // Qt reads a lone \r as a paragraph's end: a key is read back against Qt's own text, the rest kept as written
            const crlf = "# T\r\n\r\nSome **b** x\r\n";
            ed.open("c|8", crlf, "", 8, "md");
            area.forceActiveFocus();
            area.cursorPosition = 3;
            ev.keyClick(Qt.Key_Z, Qt.NoModifier, 0);
            tally.check("a note's \\r\\n line ends stay as they are around a key", ed.src, "# Tz" + crlf.slice(3));
            ed.open("c|9", h.nested, "", 9, "md");
            area.cursorPosition = h.nested.length;
        }, () => {
            tally.check("nested items a step apart, whether indented by tabs or 4 spaces", ["b", "c", "d"].map(s => h.xOf(s) - h.xOf("a")), [ed.sizes.step, ed.sizes.step * 2, ed.sizes.step]);
            area.cursorPosition = h.nested.indexOf("- b");
        }, () => {
            // Rounded: the shown marks' width is rounded to a pixel (Edit.paragraph)
            tally.check("a tabbed item's text stays in place while its bullet shows", Math.round(h.xOf("b") - h.xOf("a")), ed.sizes.step);
            ed.open("c|10", h.grid, "", 10, "md");
            area.forceActiveFocus();
            area.cursorPosition = h.grid.indexOf("one");
        }, () => {
            ev.keyClick(Qt.Key_Tab, Qt.NoModifier, 0);
            const next = area.selectedText;
            ev.keyClick(Qt.Key_Backtab, Qt.ShiftModifier, 0);
            tally.check("in a table Tab selects the next cell, Shift+Tab the one before, the text untouched", [next, area.selectedText, ed.src], ["two", "one", h.grid]);
            area.cursorPosition = h.grid.indexOf("ten");
            ev.keyClick(Qt.Key_Return, Qt.NoModifier, 0);
            tally.check("Enter in a table adds an empty row under the cursor's, the caret in its first cell", [ed.src, area.cursorPosition], [h.grid.replace("ten |", "ten |\n|  |  |"), h.grid.indexOf("\n\nend") + 3]);
            area.cursorPosition = ed.src.length;
            ev.keyClick(Qt.Key_Tab, Qt.NoModifier, 0);
            tally.check("Tab off a table still types a tab", ed.src.endsWith("end\t"), true);
            Disk.files[h.dir + "/wallpaper.png"] = "png";
            ed.open("f|" + h.dir + "/n.md", h.pics, h.dir + "/n.md", -1, "md");
        }, () => {
            h.pic = find(area, o => o.objectName === "editorPicture");
            const room = ed.shapes[h.url];
            const line = area.positionToRectangle(h.pics.indexOf(")"));
            tally.check("a picture next to the note: loaded, as wide as the text, its room under its hidden line", [room > 100 && room === h.pic.height && h.pic.visible, Math.abs(room / (area.width - area.leftPadding - area.rightPadding) * 640 - 360) < 2, ed.drawn.includes("margin-bottom:" + (room + ed.sizes.air) + "px"), line.height < 4],
                        [true, true, true, true]);
            tally.check("the text after it starts under it, every character in its place", [area.positionToRectangle(h.pics.length - 1).y >= h.pic.y + h.pic.height, area.length, Edit.merge(ed.src, ed.seen, Edit.plain(h.text))], [true, h.pics.length, h.pics]);
            area.cursorPosition = h.pics.indexOf("![w]") + 2;
        }, () => {
            const line = area.positionToRectangle(h.pics.indexOf(")"));
            h.pic = find(area, o => o.objectName === "editorPicture");
            tally.check("the cursor on its line shows its source, the picture under it still", [line.height > 8, h.pic.visible, h.pic.y >= line.y + line.height], [true, true, true]);
            // A copied note: an absolute path, read first on the (pretend) disk; a missing one stays a link, without a word in the log
            ed.shapes = {};
            ed.open("c|9", "![w](" + h.dir + "/wallpaper.png)\n\n![m](/made/up/missing.png)", "", 9, "md");
        }, () => {
            tally.check("a copied note's picture at an absolute path shows once read; a missing one is never loaded, nor tried again",
                        [ed.shapes[h.url] > 100, ed.shapes["file:///made/up/missing.png"], ed.decor.map(d => d.kind), find(area, o => o.objectName === "editorPicture" && o.visible) !== null], [true, -1, ["image", "image"], true]);
            // Qt counts no margin under a note's last line
            ed.open("c|8", "a\n\n![w](" + h.dir + "/wallpaper.png)", "", 8, "md");
        }, () => {
            h.pic = find(area, o => o.objectName === "editorPicture");
            tally.check("a picture on the note's last line is inside the text's height, its padding under it", [h.pic.visible, area.implicitHeight >= h.pic.y + h.pic.height + area.padding - 1], [true, true]);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
