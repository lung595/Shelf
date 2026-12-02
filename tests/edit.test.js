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
eq("line kinds", kinds, [["h", 1], ["quote", 0], ["li", 0], ["task", 1], ["p", 0], ["fence", 0], ["code", 0], ["fence", 0], ["hr", 0], ["p", 0]]);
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
const look = { "size": 14, "mono": "monospace", "ink": "#fff", "faint": "#888", "accent": "#0af", "code": "#222", "mark": "#550" };
const hid = "font-size:1px;color:transparent";
const far = { "from": 999, "to": 999 };
eq("away from the cursor the marks hide and the text is bold", Edit.html("a **b** c", far, look), "<p style=\"margin:0;white-space:pre-wrap\">a <span style=\"" + hid + "\">**</span><span style=\"font-weight:700\">b</span><span style=\"" + hid + "\">**</span> c</p>");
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
eq("text is escaped", Edit.html("<b>&", far, look), "<p style=\"margin:0;white-space:pre-wrap\">&lt;b&gt;&amp;</p>");

// --- clicks ---------------------------------------------------------------------------
const doc = "intro [site](https://e.org) end\n- [ ] task\n`[c](x)`";
eq("the link under a position", [Edit.linkAt(doc, 8), Edit.linkAt(doc, 2), Edit.linkAt(doc, 46)], ["https://e.org", "", ""]);
eq("a task box is at its line's first character", [Edit.taskAt(doc, 32), Edit.taskAt(doc, 34), Edit.taskAt(doc, 0)], [1, -1, -1]);
eq("toggle ticks and unticks", [Edit.toggle(doc, 1).split("\n")[1], Edit.toggle(Edit.toggle(doc, 1), 1) === doc], ["- [x] task", true]);

done();
