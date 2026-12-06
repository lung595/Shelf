// Pure logic of core/Edit.js: which files the pane's editor opens and in which look, what it
// refuses, the undo steps, the find bar's matches, and Markdown's live preview: which marks
// hide, which show with the cursor on them, tasks ticked and links found under a click.
// Run from the plugin root: gjs tests/edit.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Edit = load("Edit.js");

// --- which files ----------------------------------------------------------------------
eq("Markdown gets the live preview", ["a.md", "B.MARKDOWN"].map(Edit.kind), ["md", "md"]);
eq("plain text in the theme's font, code and config in monospace", ["a.txt", "README", "x.log", "app.conf", "s.ini", "p.toml", "c.yaml", "c.yml", "d.json", "r.sh", "m.py", "w.js", "Main.qml"].map(Edit.kind),
   ["text", "text", "code", "code", "code", "code", "code", "code", "code", "code", "code", "code", "code"]);
eq("never a picture, a PDF, an office document or an archive", ["a.jpg", "a.pdf", "a.docx", "a.zip", "noext", ""].map(Edit.kind), ["", "", "", "", "", ""]);
eq("1 MiB at most, live preview up to 256 KiB", [Edit.most.bytes, Edit.most.live], [1048576, 262144]);
eq("binary or not UTF-8 is refused", ["plain\ttext\n", "a\u0000b", "caf\uFFFD"].map(Edit.readable), [true, false, false]);
eq("Qt's rich text back to the source", Edit.plain("a\u2029b\u2028c\uFFFCd"), "a\nb\ncd");

// --- find -----------------------------------------------------------------------------
eq("find: every match, any case, overlapping ones too", Edit.matches("Aaa b AA", "aa"), [{ "from": 0, "to": 2 }, { "from": 1, "to": 3 }, { "from": 6, "to": 8 }]);
eq("find: nothing for an empty query", Edit.matches("abc", ""), []);

// --- undo -----------------------------------------------------------------------------
const s = (text, at) => ({ "text": text, "from": at, "to": at });
const h = Edit.history();
Edit.record(h, s("", 0), 1000, Edit.typed("", "a"));
Edit.record(h, s("a", 1), 1200, Edit.typed("a", "ab"));
Edit.record(h, s("ab", 2), 1400, Edit.typed("ab", "ab\n"));
Edit.record(h, s("ab\n", 3), 5000, Edit.typed("ab\n", "ab\nc"));
eq("a run of typing is one step; a new line or a pause starts another", h.past.map(p => p.text), ["", "ab", "ab\n"]);
eq("undo goes back a step and keeps where it was", [Edit.undo(h, s("ab\nc", 4)).text, Edit.undo(h, s("ab\n", 3)).text], ["ab\n", "ab"]);
eq("redo comes forward again", [Edit.redo(h, s("ab", 2)).text, Edit.redo(h, s("ab\n", 3)).text, Edit.redo(h, s("ab\nc", 4))], ["ab\n", "ab\nc", null]);
Edit.undo(h, s("ab\nc", 4));
Edit.record(h, s("ab\n", 3), 9000, false);
eq("a new change drops what was undone", h.future, []);
eq("an empty history undoes nothing", Edit.undo(Edit.history(), s("x", 0)), null);
eq("typed: one character in or out, never a newline nor a paste", [Edit.typed("ab", "abc"), Edit.typed("abc", "ac"), Edit.typed("ab", "a\nb"), Edit.typed("ab", "abcd")], [true, true, false, false]);

// --- Markdown elements ----------------------------------------------------------------
const kinds = Edit.lines("# Title\n> quote\n- item\n  - [x] done\n1. one\n```js\nlet a = 1;\n```\n---\nplain").map(l => [l.kind, l.level]);
eq("line kinds", kinds, [["h", 1], ["quote", 0], ["li", 0], ["task", 1], ["ol", 0], ["fence", 0], ["code", 0], ["fence", 0], ["hr", 0], ["p", 0]]);
eq("a fenced block hides nothing inside", Edit.lines("~~~\n# not a title\n~~~").map(l => l.kind), ["fence", "code", "fence"]);
const task = Edit.lines("- [ ] buy")[0];
eq("a task's marks: from the bullet to its ']', the text after", [task.mark, task.prefix, task.done], [[0, 5], 6, false]);
const nodes = line => Edit.inline(line, 0).map(n => [n.style, n.from, n.to, n.marks]);
eq("bold, italic, strike, highlight", nodes("**b** *i* ~~s~~ ==h=="), [["b", 0, 5, [[0, 2], [3, 5]]], ["s", 10, 15, [[10, 12], [13, 15]]], ["hl", 16, 21, [[16, 18], [19, 21]]], ["i", 6, 9, [[6, 7], [8, 9]]]]);
eq("italic inside bold", nodes("**a *b* c**").map(n => n[0]), ["b", "i"]);
eq("nothing inside a code span", nodes("`**x**` y").map(n => n[0]), ["code"]);
eq("a link: its label shows, the url hides", Edit.inline("see [site](https://e.org)", 0).map(n => [n.style, n.marks, n.url]), [["link", [[4, 5], [9, 25]], "https://e.org"]]);
eq("a wiki link with an alias shows the alias only", nodes("[[Page|alias]]"), [["wiki", 0, 14, [[0, 7], [12, 14]]]]);
eq("snake_case is no italic", nodes("a_b_c and _it_"), [["i", 10, 14, [[10, 11], [13, 14]]]]);

// --- live preview ---------------------------------------------------------------------
const look = Object.assign(Edit.sizes(14), { "size": 14, "mono": "monospace", "faint": "#888", "accent": "#0af", "code": "#222", "mark": "#550", "tag": "#035", "rule": "#444",
                                            "hues": { "blue": "#00f", "teal": "#0aa", "green": "#0a0", "orange": "#f80", "red": "#f00", "purple": "#a0f" } });
const hid = "font-size:0.1pt;color:transparent";
const far = { "from": 999, "to": 999 };
eq("away from the cursor the marks hide and the text is bold", Edit.html("a **b** c", far, look), "<p style=\"margin:0;white-space:pre-wrap\">a <span style=\"" + hid + "\">**</span><span style=\"font-weight:700\">b</span><span style=\"" + hid + "\">**</span> c</p>");
eq("three stars are bold and italic at once", [nodes("***x***"), /font-weight:\d+;font-style:italic">x</.test(Edit.html("***x***", far, look))], [[["bi", 0, 7, [[0, 3], [4, 7]]]], true]);
eq("touching the element shows its marks, faint, bounds included", [2, 7].map(at => /color:#888[^"]*">\*\*/.test(Edit.html("a **b** c", { "from": at, "to": at }, look))), [true, true]);
eq("one step outside it hides them again", Edit.html("a **b** c", { "from": 8, "to": 8 }, look).includes(hid), true);
eq("a selection over the element shows them too", Edit.html("a **b** c", { "from": 0, "to": 3 }, look).includes(hid), false);
eq("a heading is large, its '# ' hidden off its line", [Edit.html("## Hi", far, look).includes("font-size:20px;font-weight:700"), Edit.html("## Hi", far, look).includes("<span style=\"" + hid + "\">## </span>")], [true, true]);
eq("the cursor on the heading's line shows the '# '", Edit.html("## Hi", { "from": 5, "to": 5 }, look).includes(hid), false);
eq("a task off the cursor is a box, ticked one struck", [Edit.html("- [ ] a", far, look).includes("class=\"unchecked\""), Edit.html("- [x] a", far, look).includes("class=\"checked\""), Edit.html("- [x] a", far, look).includes("line-through")], [true, true, true]);
eq("the cursor on its '[ ]' shows the raw line, after it the box", [Edit.html("- [ ] a", { "from": 3, "to": 3 }, look).includes("<li"), Edit.html("- [ ] a", { "from": 6, "to": 6 }, look).includes("<li")], [false, true]);
eq("a nested bullet is a dot one level in", Edit.html("  - a", far, look).includes("-qt-list-indent:2\"><li style"), true);
eq("code blocks are monospace, nothing hidden", [Edit.html("```\n**x**\n```", far, look).includes(hid), Edit.html("```\nx\n```", far, look).includes("font-family:'monospace'")], [false, true]);
eq("an empty line is a paragraph Qt keeps", Edit.html("a\n", far, look).endsWith("<p style=\"-qt-paragraph-type:empty;margin:0\"><br/></p>"), true);
eq("text is escaped", Edit.html("a < b & \"c\"", far, look), "<p style=\"margin:0;white-space:pre-wrap\">a &lt; b &amp; &quot;c&quot;</p>");

// --- Obsidian's other elements ---------------------------------------------------------
const at = n => ({ "from": n, "to": n });
const kindsOf = text => Edit.lines(text).map(l => l.kind);
eq("rules: ---, *** and - - -; under a paragraph --- and === make a setext heading", [kindsOf("a\n\n---\n***\n- - -"), kindsOf("Title\n---\nText\n===").join(), Edit.lines("Title\n===")[0].level],
   [["p", "p", "hr", "hr", "hr"], "h,under,h,under", 1]);
eq("a rule away from the cursor is hidden with room around it, on it raw and faint", [Edit.html("---", far, look), Edit.html("---", at(1), look)],
   ["<p style=\"margin:0;white-space:pre-wrap;margin-top:8px;margin-bottom:8px\"><span style=\"" + hid + "\">---</span></p>", "<p style=\"margin:0;white-space:pre-wrap\"><span style=\"color:#888\">---</span></p>"]);
eq("a setext heading is large, its underline hidden off it", [Edit.html("Hi\n==", far, look).includes("font-size:22px;font-weight:700"), Edit.html("Hi\n==", far, look).includes("<span style=\"" + hid + "\">==</span>"), Edit.html("Hi\n==", at(0), look).includes(hid)],
   [true, true, false]);
const ol = Edit.lines("1. one\n   2) two")[1];
eq("an ordered item keeps its number, faint, a level in", [ol.kind, ol.level, Edit.html("1. one", far, look)], ["ol", 1, "<p style=\"margin:0;white-space:pre-wrap;-qt-block-indent:1\"><span style=\"color:#888\">1. </span>one</p>"]);
eq("nested bullets go a level in each", ["- a", "  - b", "    - c"].map(t => /-qt-list-indent:(\d)/.exec(Edit.html(t, far, look))[1]), ["1", "2", "3"]);

const table = "Intro\n| Name | Size |\n| :--- | ---: |\n| shelf | **12** MB |\nafter";
const rows = Edit.lines(table);
eq("a table: its rows, its delimiter, alignment from the colons", [rows.map(l => l.kind), rows[1].table.cols, rows[1].table.align, rows[1].table.fits, rows[1].table.from, rows[1].table.to],
   [["p", "row", "delim", "row", "p"], 2, ["", "right"], true, 6, 59]);
const g = Edit.html(table, far, look);
eq("away from the cursor a table is a grid: header bold, right column right, delimiter row a rule, outer pipes hidden",
   [g.includes("<table border=\"1\" cellspacing=\"0\" cellpadding=\"0\" style=\"border-collapse:collapse;border-color:#444;margin-top:8px;margin-bottom:8px\">"), (g.match(/<tr>/g) ?? []).length, g.includes("align=\"right\" style=\"white-space:pre-wrap;padding:4px 8px;font-weight:700\"> Size <span"),
    g.includes("style=\"white-space:pre-wrap;padding:0\"><span style=\"" + hid + "\">"), g.includes("<span style=\"" + hid + "\">|</span> Name </td>"), g.includes("<span style=\"font-weight:700\">12</span>")],
   [true, 3, true, true, true, true]);
// Qt's table takes a character before each cell and one after its last, and a paragraph's end is
// Qt's own too: the grid's cells hold every other character
const kept = html => html.replace(/<[^>]+>/g, "").replace(/&[a-z]+;/g, "x").length;
eq("the grid keeps every character but the 4 newlines and the 3 pipes between cells; the line after it follows bare, in Qt's own paragraph",
   [kept(g), g.endsWith("</table>after")], [table.length - 4 - 3, true]);
eq("the cursor in the table shows its raw lines", [Edit.html(table, at(10), look).includes("<table"), Edit.html(table, at(5), look).includes("<table")], [false, true]);
eq("a grid only when Qt keeps every character: rows of the header's width, a first and a last character to give, a plain line after it, no empty first line",
   [Edit.lines("| a | b |\n|---|---|\n| 1 |")[0].table.fits, Edit.lines("| a |\n|---|\n| 1 |x")[0].table.fits, Edit.lines("\n| a |\n|---|")[1].table.fits, Edit.lines("| a |\n|---|")[0].table.fits, Edit.lines("a | b\n--|--\n1 | 2 ")[0].table.fits,
    Edit.lines("x\na | b\n--|--\n1 | 2 ")[1].table.fits, Edit.lines("| a |\n|---|\n| 1 x\n")[0].table.fits, Edit.lines("| a |\n|---|\n- item")[0].table.fits],
   [false, false, false, true, false, true, true, false]);
eq("a table at the very start gives its first character to Qt", Edit.html("| a |\n|---|", far, look).startsWith("<table border=\"1\" cellspacing=\"0\" cellpadding=\"0\" style=\"border-collapse:collapse;border-color:#444;margin-top:8px;margin-bottom:8px\"><tr><td style=\"white-space:pre-wrap;padding:4px 8px;font-weight:700\"> a <span"), true);
eq("no table without a delimiter row of as many cells, nor a pipe in it", [kindsOf("| a | b |\n|---|"), kindsOf("a | b\n---")], [["p", "p"], ["h", "under"]]);

const note = "> [!faq]- Why?\n> Because.\n> More.\nafter";
const c = Edit.lines(note)[0].callout;
eq("a callout: its type, fold and lines; an alias takes its type's icon and colour", [c.type, c.fold, c.first, c.last, c.titled, Edit.calloutOf("faq"), Edit.calloutOf("whatever").type, Edit.calloutOf("cite").hue],
   [ "faq", "-", 0, 2, true, { "type": "question", "icon": "help", "hue": "orange" }, "note", ""]);
const card = Edit.html(note, far, look);
eq("away from the cursor a callout is a card: its marks hidden, its title bold in its colour, folded with '-'",
   [card.includes("<span style=\"" + hid + "\">&gt; [!faq]- </span><span style=\"color:#f80;font-weight:700\">Why?</span>"), card.includes("margin-left:" + (look.pad + look.icon) + "px"), card.includes("<span style=\"" + hid + "\">&gt; Because.</span>")],
   [true, true, true]);
eq("a click on its chevron opens it", Edit.html(note, far, Object.assign({}, look, { "flipped": { "> [!faq]- Why?": true } })).includes("<span style=\"" + hid + "\">&gt; </span>Because."), true);
eq("the cursor in it shows its source, as a quote", [Edit.html(note, at(20), look).includes("<span style=\"color:#888\">&gt; [!faq]- </span>Why?"), Edit.html(note, at(20), look).includes("margin-left:15px")], [true, true]);
eq("without a title its type stays under the overlay's, transparent", Edit.html("> [!tip]\n> x", far, look).includes("<span style=\"" + hid + "\">&gt; </span><span style=\"color:transparent\">[!tip]</span>"), true);
eq("decor: the card with its icon, colour, title and fold; the quote's bars once in it",
   [Edit.decor("> [!tip]\n> x", far, look), Edit.decor(note, far, look)[0].to, Edit.decor(note, at(20), look).map(d => d.kind)],
   [[{ "kind": "callout", "from": 0, "to": 12, "head": 2, "icon": "local_fire_department", "hue": "teal", "title": "Tip", "fold": "", "key": "> [!tip]" }], 14, ["quote", "quote", "quote"]]);
eq("a quote is a step in, one more each '>', not faint", [Edit.html("> a", far, look), Edit.lines(">> b")[0].depth], ["<p style=\"margin:0;white-space:pre-wrap;margin-left:15px\"><span style=\"" + hid + "\">&gt; </span>a</p>", 2]);

const styled = (line, style) => Edit.inline(line, 0).filter(n => n.style === style).map(n => [n.from, n.to, n.marks]);
eq("a footnote: [^1] a superscript, its definition's label one too", [styled("text[^1] more", "sup"), Edit.html("x[^1]", far, look).includes("vertical-align:super"), Edit.lines("[^1]: The note")[0].kind,
    Edit.html("[^1]: The note", far, look)],
   [[[4, 8, [[4, 6], [7, 8]]]], true, "foot", "<p style=\"margin:0;white-space:pre-wrap\"><span style=\"" + hid + "\">[^</span><span style=\"color:#888;vertical-align:super;font-size:11px\">1</span><span style=\"" + hid + "\">]: </span>The note</p>"]);
eq("a %%comment%% hides off the cursor, over lines too, never in code; nothing inside it is read",
   [Edit.html("a %%b **c**%% d", far, look), Edit.html("a %%b%% d", at(4), look).includes("color:#888\">%%b%%"), Edit.comments("x\n%%\nhid\n%%", Edit.lines("x\n%%\nhid\n%%")), Edit.comments("```\n%%\n```\n%%", Edit.lines("```\n%%\n```\n%%"))],
   ["<p style=\"margin:0;white-space:pre-wrap\">a <span style=\"" + hid + "\">%%b **c**%%</span> d</p>", true, [[2, 11]], []]);
eq("#tags are pills; not a number, not inside a word, not a heading", [styled("a #tag and #nested/one", "pill").map(n => n.slice(0, 2)), styled("#123 a#b", "pill"), Edit.html("## Head", far, look).includes("#035"), styled("- #todo", "pill").length],
   [[[2, 6], [11, 22]], [], false, 1]);
eq("HTML: a known pair styles its text, its tags hidden; any other tag shows, faint and monospace",
   [styled("<u>x</u>", "u"), Edit.html("<CommitMap a=\"b\">", far, look).includes("color:#888;font-family:'monospace';font-size:12px\">&lt;CommitMap a=&quot;b&quot;&gt;</span>"), Edit.html("<kbd>K</kbd>", far, look).includes("background-color:#222")],
   [[[0, 8, [[0, 3], [4, 8]]]], true, true]);
eq("bare and bracketed addresses are links, Ctrl+click opens them", [Edit.linkAt("see https://e.org/a.", 6), Edit.linkAt("<https://e.org>", 3), styled("see https://e.org/a.", "link")[0].slice(0, 2)], ["https://e.org/a", "https://e.org", [4, 19]]);
eq("an escaped mark is no mark: its backslash hides", [styled("\\*no\\*", "i"), Edit.html("\\*", far, look)], [[], "<p style=\"margin:0;white-space:pre-wrap\"><span style=\"" + hid + "\">\\</span>*</p>"]);
eq("a picture's and an embed's '!' hide with their marks", [styled("![alt](a.png)", "link")[0][2], styled("![[Note]]", "wiki")[0][2]], [[[0, 2], [5, 13]], [[0, 3], [7, 9]]]);

const fenced = "```JS\nlet a = 1;\n```\n```--x\ny\n```\n~~~\nz\n~~~";
eq("fences: a block's language for bat, only a plain name", [Edit.fences(fenced), Edit.lines("````\n```\n````")[1].kind], [[{ "lang": "js", "code": "let a = 1;" }], "code"]);
const paints = { "js\nlet a = 1;": [[{ "text": "let", "css": "color:#f0f;" }, { "text": " a = 1;", "css": "" }]] };
eq("bat's colours paint a block's line only when they hold its very characters",
   [Edit.html("```js\nlet a = 1;\n```", far, Object.assign({}, look, { "paints": paints })).includes("<span style=\"color:#f0f;\">let</span> a = 1;"),
    Edit.html("```js\nlet a = 2;\n```", far, Object.assign({}, look, { "paints": paints })).includes("color:#f0f;")],
   [true, false]);
const inCard = "<p style=\"margin:0;white-space:pre-wrap;margin-left:" + look.pad + "px;margin-right:" + look.pad + "px\">";
eq("a block's fences are transparent and small off it, faint in it; its lines inside its card", [Edit.html("```\nx\n```", far, look).startsWith(inCard + "<span style=\"font-family:'monospace';font-size:8px\"><span style=\"color:transparent\">```</span>"),
    Edit.html("```\nx\n```", at(4), look).startsWith(inCard + "<span style=\"font-family:'monospace';color:#888\">```</span>")], [true, true]);
eq("YAML front matter is a YAML block, not a rule over a heading; a later --- is a rule", [kindsOf("---\ntitle: x\n---\ntext\n\n---"), Edit.fences("---\ntitle: x\n---\n")],
   [["fence", "code", "fence", "p", "p", "hr"], [{ "lang": "yaml", "code": "title: x" }]]);
eq("decor: a block's card, a rule off the cursor", [Edit.decor("```sh\nx\n```\n---", far, look), Edit.decor("---", at(0), look)],
   [[{ "kind": "code", "from": 0, "to": 11, "lang": "sh" }, { "kind": "rule", "from": 12, "to": 15 }], []]);

// --- reading Qt's text back -------------------------------------------------------------
const src = "ab\n|x|y|\ncd", seen = "ab\ufdd0|x\ufdd0y\ufdd1\ncd";
eq("read back: what a key changed, the rest from the source a grid shows otherwise",
   [Edit.merge(src, seen, seen), Edit.merge(src, seen, seen + "e"), Edit.merge(src, seen, "Xab\ufdd0|x\ufdd0y\ufdd1\ncd"), Edit.merge("abc", "abc", "abXc"), Edit.merge("ab", "a", "ax")],
   [src, src + "e", "X" + src, "abXc", "ax"]);

// --- clicks ---------------------------------------------------------------------------
const doc = "intro [site](https://e.org) end\n- [ ] task\n`[c](x)`";
eq("the link under a position", [Edit.linkAt(doc, 8), Edit.linkAt(doc, 2), Edit.linkAt(doc, 46)], ["https://e.org", "", ""]);
eq("a task box is at its line's first character", [Edit.taskAt(doc, 32), Edit.taskAt(doc, 34), Edit.taskAt(doc, 0)], [1, -1, -1]);
eq("toggle ticks and unticks", [Edit.toggle(doc, 1).split("\n")[1], Edit.toggle(Edit.toggle(doc, 1), 1) === doc], ["- [x] task", true]);

done();
