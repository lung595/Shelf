.pragma library

.import "Code.js" as Code

// Compare two ticked texts as GitHub shows a diff: python3's difflib matches them line by line,
// then word by word inside each changed pair of lines. These pure functions hold the script and
// its argv, build its stdin (both texts as JSON, never in argv nor in a file), and turn its answer
// into the rows ui/Compare.qml draws: one column in the pane, two side by side in the wide view.
// gjs tests (tests/diff.test.js) run the script on fixtures and pin the mapping.

// Each text is cut past this many characters (about 1 MB), so one huge copy never stalls python
const most = 1000000;

// stdin: {"a": old, "b": new}. stdout: {"ops": [[tag, i1, i2, j1, j2]...], "marks": [[i, j, old, new]...]}
// where tag is difflib's first letter (e, r, d, i), i and j count lines from 0, and old and new
// are the changed words of line i of a and line j of b as [start, end] in UTF-16 units, as a JS
// string counts them. A pair of lines with less than half of its words in common gets no marks:
// the whole line is new then, as on GitHub.
const script = [
    "import sys, json, re, difflib",
    "d = json.loads(sys.stdin.buffer.read())",
    "def lines(t):",
    "    out = t.replace('\\r\\n', '\\n').replace('\\r', '\\n').split('\\n')",
    "    if out[-1] == '':",
    "        out.pop()",
    "    return out",
    "a, b = lines(d['a']), lines(d['b'])",
    "word = re.compile(r'\\w+|\\s+|[^\\w\\s]')",
    "def ends(toks):",
    "    out = [0]",
    "    for t in toks:",
    "        out.append(out[-1] + len(t.encode('utf-16-le', 'surrogatepass')) // 2)",
    "    return out",
    "def marks(x, y):",
    "    p, q = word.findall(x), word.findall(y)",
    // shortcut: very long lines (minified files) get no word marks, kept cheap; raise it if one is missed
    "    if len(p) + len(q) > 4000:",
    "        return None",
    "    m = difflib.SequenceMatcher(None, p, q, autojunk=False)",
    "    if m.ratio() < 0.5:",
    "        return None",
    "    pe, qe = ends(p), ends(q)",
    "    old, new = [], []",
    "    for tag, i1, i2, j1, j2 in m.get_opcodes():",
    "        if tag != 'equal' and i2 > i1:",
    "            old.append([pe[i1], pe[i2]])",
    "        if tag != 'equal' and j2 > j1:",
    "            new.append([qe[j1], qe[j2]])",
    "    return [old, new]",
    "ops, pairs = [], []",
    "for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b).get_opcodes():",
    "    ops.append([tag[0], i1, i2, j1, j2])",
    "    if tag == 'replace':",
    "        for k in range(min(i2 - i1, j2 - j1)):",
    "            s = marks(a[i1 + k], b[j1 + k])",
    "            if s:",
    "                pairs.append([i1 + k, j1 + k] + s)",
    "print(json.dumps({'ops': ops, 'marks': pairs}))"
].join("\n");

function argv() {
    return ["python3", "-I", "-c", script];
}

// The text as it is compared: past `most` characters it is cut, never inside a surrogate pair
function cap(text) {
    const s = String(text ?? "");
    return s.length > most ? s.slice(0, most).replace(/[\uD800-\uDBFF]$/, "") : s;
}

function cut(text) {
    return String(text ?? "").length > most;
}

// The script's stdin for two capped texts, the first ticked one the old one
function input(a, b) {
    return JSON.stringify({ "a": a, "b": b });
}

// The text's lines as the script splits them: \r\n and \r end a line too, a last line break adds none
function lines(text) {
    const out = String(text ?? "").replace(/\r\n?/g, "\n").split("\n");
    if (out[out.length - 1] === "")
        out.pop();
    return out;
}

// The script's answer, null when the output is not its
function answer(out) {
    try {
        const r = JSON.parse(String(out ?? ""));
        return Array.isArray(r?.ops) && Array.isArray(r?.marks) ? r : null;
    } catch (e) {
        return null;
    }
}

// What ui/Compare.qml draws, from the answer and the two texts the script got:
// unified: one row per line, { type: "same" | "del" | "add", old, new (line numbers, 0 for none),
//   text, spans }, a changed block's removed lines before its added ones;
// split: { left, right }, each { type, n, text, spans } or null, a removed line beside the line
//   that replaced it;
// removed and added (line counts), identical (no line differs; the texts may still differ by their line endings).
function rows(found, a, b) {
    const A = lines(a), B = lines(b);
    const oldMarks = {}, newMarks = {};
    found.marks.forEach(m => {
        oldMarks[m[0]] = m[2];
        newMarks[m[1]] = m[3];
    });
    const unified = [], split = [];
    let removed = 0, added = 0;
    const left = (type, i) => ({ "type": type, "n": i + 1, "text": A[i], "spans": type === "del" ? oldMarks[i] ?? [] : [] });
    const right = (type, j) => ({ "type": type, "n": j + 1, "text": B[j], "spans": type === "add" ? newMarks[j] ?? [] : [] });
    found.ops.forEach(([tag, i1, i2, j1, j2]) => {
        if (tag === "e") {
            for (let k = 0; k < i2 - i1; k++) {
                unified.push({ "type": "same", "old": i1 + k + 1, "new": j1 + k + 1, "text": A[i1 + k], "spans": [] });
                split.push({ "left": left("same", i1 + k), "right": right("same", j1 + k) });
            }
            return;
        }
        for (let i = i1; i < i2; i++)
            unified.push({ "type": "del", "old": i + 1, "new": 0, "text": A[i], "spans": oldMarks[i] ?? [] });
        for (let j = j1; j < j2; j++)
            unified.push({ "type": "add", "old": 0, "new": j + 1, "text": B[j], "spans": newMarks[j] ?? [] });
        for (let k = 0; k < Math.max(i2 - i1, j2 - j1); k++)
            split.push({ "left": i1 + k < i2 ? left("del", i1 + k) : null, "right": j1 + k < j2 ? right("add", j1 + k) : null });
        removed += i2 - i1;
        added += j2 - j1;
    });
    return { unified, split, removed, added, "identical": removed === 0 && added === 0 };
}

// Unchanged lines kept on each side of a change, as GitHub keeps them
const context = 3;

// The rows to draw, unified or split: in each run of unchanged rows, those more than `context`
// rows away from a change become one { type: "fold", key, count } row, key being the old line
// number of its first hidden line (the same in both layouts), so `open` ({ key: true }) keeps
// a fold opened across them. A fold of one line is not made: it would take that line's room.
// Identical texts are not folded: there is no change to read around.
function fold(rows, open) {
    const same = r => (r.type ?? r.left?.type) === "same";
    if (rows.every(same))
        return rows;
    const out = [];
    for (let i = 0; i < rows.length;) {
        let end = i;
        while (end < rows.length && same(rows[end]))
            end++;
        if (end === i) {
            out.push(rows[i++]);
            continue;
        }
        // A run at the very start or end touches a change on one side only
        const from = i === 0 ? 0 : i + context;
        const to = end === rows.length ? end : end - context;
        const key = rows[from]?.old ?? rows[from]?.left?.n;
        if (to - from > 1 && !open[key])
            out.push(...rows.slice(i, from), { "type": "fold", "key": key, "count": to - from }, ...rows.slice(to, end));
        else
            out.push(...rows.slice(i, end));
        i = end;
    }
    return out;
}

// A line as escaped rich text, its changed words in a span of the colour `mark` ("#AARRGGBB")
function html(text, spans, mark) {
    const s = String(text ?? "");
    let out = "", at = 0;
    (spans ?? []).forEach(([start, end]) => {
        out += Code.escape(s.slice(at, start)) + "<span style=\"background-color:" + mark + "\">" + Code.escape(s.slice(start, end)) + "</span>";
        at = end;
    });
    return out + Code.escape(s.slice(at));
}

// A QML colour (r, g, b from 0 to 1) at this opacity, as rich text reads it: #AARRGGBB
function argb(colour, alpha) {
    const hex = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0");
    return "#" + hex(alpha) + hex(colour.r) + hex(colour.g) + hex(colour.b);
}
