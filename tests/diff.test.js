// core/Diff.js: the compare script run for real on made-up fixtures (identical, one line
// changed, added at the end, CRLF against LF, empty against text, unicode), its answer mapped
// to unified and side-by-side rows, the cap, the argv and the rich text of a line.
// Run from the plugin root: gjs tests/diff.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const Gio = imports.gi.Gio;

const Diff = load("Diff.js");

// The script as the daemon starts it: its argv, both texts on stdin
function run(a, b) {
    const p = Gio.Subprocess.new(Diff.argv(), Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
    const [, out, err] = p.communicate_utf8(Diff.input(Diff.cap(a), Diff.cap(b)), null);
    if (err)
        print(err);
    return Diff.answer(out);
}
const diff = (a, b) => Diff.rows(run(a, b), Diff.cap(a), Diff.cap(b));
const short = rows => rows.map(r => [r.type, r.old, r.new, r.text]);

// --- argv and stdin ---------------------------------------------------------------------
const argv = Diff.argv();
eq("argv: isolated python3 and the fixed script, no text in it", [argv.length, argv[0], argv[1], argv[2]], [4, "python3", "-I", "-c"]);
eq("stdin: both texts as JSON", JSON.parse(Diff.input("a\n", "b")), { "a": "a\n", "b": "b" });

// --- identical --------------------------------------------------------------------------
const same = diff("one\ntwo\n", "one\ntwo\n");
eq("identical: no line differs", [same.identical, same.removed, same.added], [true, 0, 0]);
eq("identical: every line once, both numbers", short(same.unified), [["same", 1, 1, "one"], ["same", 2, 2, "two"]]);

// --- one line changed -------------------------------------------------------------------
const one = diff("const a = 1;\nkeep\n", "const a = 2;\nkeep\n");
eq("one line changed: −1 +1", [one.identical, one.removed, one.added], [false, 1, 1]);
eq("one line changed: removed, then added, then the rest", short(one.unified), [["del", 1, 0, "const a = 1;"], ["add", 0, 1, "const a = 2;"], ["same", 2, 2, "keep"]]);
eq("one line changed: only the changed word is marked", [one.unified[0].spans, one.unified[1].spans], [[[10, 11]], [[10, 11]]]);
eq("one line changed: side by side on one row", [one.split.length, one.split[0].left.type, one.split[0].right.type, one.split[0].left.n, one.split[0].right.n], [2, "del", "add", 1, 1]);

// --- added at the end -------------------------------------------------------------------
const end = diff("a\nb", "a\nb\nc\nd");
eq("added at the end: +2", [end.removed, end.added], [0, 2]);
eq("added at the end: new numbers only", short(end.unified).slice(2), [["add", 0, 3, "c"], ["add", 0, 4, "d"]]);
eq("added at the end: nothing on the left", end.split.slice(2).map(r => [r.left, r.right.n]), [[null, 3], [null, 4]]);

// --- CRLF against LF --------------------------------------------------------------------
const crlf = diff("one\r\ntwo\r\n", "one\ntwo\n");
eq("CRLF against LF: identical lines", [crlf.identical, crlf.unified.length], [true, 2]);
eq("a last line break adds no line", diff("x\n", "x").identical, true);

// --- empty against text -----------------------------------------------------------------
const empty = diff("", "first\nsecond\n");
eq("empty against text: everything added", [empty.removed, empty.added, short(empty.unified)], [0, 2, [["add", 0, 1, "first"], ["add", 0, 2, "second"]]]);
eq("text against empty: everything removed", [diff("gone\n", "").removed, diff("gone\n", "").added], [1, 0]);
eq("two empty texts are identical", diff("", "").identical, true);

// --- unicode: marks count UTF-16 units, as JS strings do ---------------------------------
const uni = diff("café ☕ prêt\n", "café 🍵 prêt\n");
const marked = (row, k) => row.text.slice(row.spans[k][0], row.spans[k][1]);
eq("unicode: the changed word, cut where JS cuts", [marked(uni.unified[0], 0), marked(uni.unified[1], 0)], ["☕", "🍵"]);
const accents = diff("Élève à l'école\n", "Élève à l'étude\n");
eq("unicode: accented words stay whole", [marked(accents.unified[0], 0), marked(accents.unified[1], 0)], ["école", "étude"]);

// --- a line that changed too much has no marks --------------------------------------------
eq("lines with little in common: no marks", diff("alpha beta\n", "gamma delta\n").unified.map(r => r.spans), [[], []]);

// --- a block of two replaced by three -----------------------------------------------------
const block = diff("x\nold one\nold two\ny\n", "x\nnew one\nnew two\nnew three\ny\n");
eq("a changed block: removed lines before added ones", short(block.unified).map(r => r[0]), ["same", "del", "del", "add", "add", "add", "same"]);
eq("a changed block side by side: paired, then alone", block.split.map(r => [r.left?.type ?? null, r.right?.type ?? null]),
   [["same", "same"], ["del", "add"], ["del", "add"], [null, "add"], ["same", "same"]]);

// --- long runs of unchanged lines fold, GitHub-style ---------------------------------------
const many = n => Array.from({ "length": n }, (_, k) => "line " + (k + 1)).join("\n") + "\n";
const middle = diff(many(30), many(30).replace("line 15\n", "line fifteen\n"));
const shape = rows => rows.map(r => r.type === "fold" ? "fold " + r.count : r.type ?? (r.left?.type ?? "-") + "/" + (r.right?.type ?? "-"));
eq("fold: a change in the middle keeps 3 lines each side", shape(Diff.fold(middle.unified, {})),
   ["fold 11", "same", "same", "same", "del", "add", "same", "same", "same", "fold 12"]);
eq("fold: side by side folds the same runs", shape(Diff.fold(middle.split, {})),
   ["fold 11", "same/same", "same/same", "same/same", "del/add", "same/same", "same/same", "same/same", "fold 12"]);
eq("fold: its key is the first hidden line, in the old text", Diff.fold(middle.unified, {}).filter(r => r.type === "fold").map(r => r.key), [1, 19]);
eq("fold: the same key in both layouts", Diff.fold(middle.split, {}).filter(r => r.type === "fold").map(r => r.key), [1, 19]);
const opened = Diff.fold(middle.unified, { "19": true });
eq("fold: an opened fold shows its lines again", [shape(opened).slice(-2), opened.length], [["same", "same"], 21]);
const gap = diff(many(20), many(20).replace("line 2\n", "line two\n").replace("line 10\n", "line ten\n").replace("line 19\n", "line nineteen\n"));
eq("fold: a gap of 7 keeps its lines (one would fold), a gap of 8 folds 2",
   shape(Diff.fold(gap.unified, {})), ["same", "del", "add", "same", "same", "same", "same", "same", "same", "same", "del", "add", "same", "same", "same", "fold 2", "same", "same", "same", "del", "add", "same"]);
eq("fold: identical texts are not folded", Diff.fold(diff(many(30), many(30)).unified, {}).length, 30);
eq("fold: a lone hidden line is shown, not folded", shape(Diff.fold(diff(many(5), many(5).replace("line 5\n", "five\n")).unified, {})), ["same", "same", "same", "same", "del", "add"]);

// --- the cap ------------------------------------------------------------------------------
const big = "x".repeat(Diff.most + 10);
eq("cap: cut past about 1 MB, and said so", [Diff.cap(big).length, Diff.cut(big), Diff.cut("short")], [Diff.most, true, false]);
eq("cap: never inside a surrogate pair", Diff.cap("x".repeat(Diff.most - 1) + "🍵").length, Diff.most - 1);

// --- the script's answer ------------------------------------------------------------------
eq("answer: noise is null", [Diff.answer(""), Diff.answer("Traceback"), Diff.answer("{\"ops\": 1}")], [null, null, null]);

// --- rich text of a line --------------------------------------------------------------------
eq("html: escaped, the marked words in a span", Diff.html("a < b", [[4, 5]], "#66ff0000"), "a &lt; <span style=\"background-color:#66ff0000\">b</span>");
eq("html: no spans, only escaped", Diff.html("<b>&", [], "#00000000"), "&lt;b&gt;&amp;");
eq("argb: a colour at an opacity", Diff.argb({ "r": 1, "g": 0.5, "b": 0 }, 0.4), "#66ff8000");

done();
