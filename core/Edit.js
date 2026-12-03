.pragma library

.import "Peek.js" as Peek

// The text editor of the pane (ui/Editor.qml): which files it edits and in which look, what it
// refuses, the undo history, the find bar's matches, and Markdown's live preview as rich text.
// Pure functions so gjs tests cover them.
//
// Live preview follows Obsidian's (CodeMirror 6 decorations, rules as SilverBullet's open
// source port has them): markup is hidden and its text drawn styled, except inside the element
// the cursor or the selection touches (bounds included), where the raw marks show, faint.
// Inline marks (** * _ ~~ == ` [[ ]] [ ](url)) are revealed per element; a heading's "# ", a
// quote's "> " per line; a bullet's "- " and a task's "[ ]" when the cursor touches them.
// Headings stay large, tasks are boxes, bullets are dots, code is monospace.
// Every character of the source stays in the rich text, a hidden one 1 px wide and transparent,
// so a position in the editor is the same position in the source.

// What the editor opens: past "bytes" the read-only preview stays; past "live" a Markdown file
// is edited as plain text (the rich text is made again on every key)
const most = { "bytes": 1048576, "live": 262144, "undo": 300 };

// "md" (live preview), "code" (monospace), "text" (the theme's font), "" for a file it never edits
function kind(name) {
    const form = Peek.form(name, "");
    if (form === "md")
        return "md";
    if (!Peek.texts.includes(form))
        return "";
    const ext = Peek.extOf(name);
    return ext === "txt" || ext === "" ? "text" : "code";
}

// A NUL says binary, U+FFFD a file that is not UTF-8: saving either would change bytes the user never touched
function readable(text) {
    return !/[\u0000\uFFFD]/.test(String(text ?? ""));
}

// What the editor gets back from Qt's rich text: paragraph and line separators as "\n", no
// object character (a pasted picture)
function plain(text) {
    return String(text ?? "").replace(/[\u2029\u2028]/g, "\n").replace(/\uFFFC/g, "");
}

// --- find ------------------------------------------------------------------------------
// Every match of query, any case, as DMS's Notepad finds them: [{ from, to }]
function matches(text, query) {
    const out = [];
    const q = String(query ?? "").toLowerCase();
    if (q === "")
        return out;
    const t = String(text ?? "").toLowerCase();
    for (let at = t.indexOf(q); at >= 0; at = t.indexOf(q, at + 1))
        out.push({ "from": at, "to": at + q.length });
    return out;
}

// --- undo ------------------------------------------------------------------------------
// The states before each change, { text, from, to } (the selection), and those undone
function history() {
    return { "past": [], "future": [], "last": 0, "typing": false };
}

// Keeps `before` as the state to undo to. Characters typed in a run within a second are one step
function record(h, before, now, typing) {
    h.future = [];
    if (!(typing && h.typing && now - h.last < 1000 && h.past.length > 0)) {
        h.past.push(before);
        if (h.past.length > most.undo)
            h.past.shift();
    }
    h.last = now;
    h.typing = typing;
}

// The state to go back to, null when there is none; `now` goes to the other side
function undo(h, now) {
    if (h.past.length === 0)
        return null;
    h.future.push(now);
    h.typing = false;
    return h.past.pop();
}

function redo(h, now) {
    if (h.future.length === 0)
        return null;
    h.past.push(now);
    h.typing = false;
    return h.future.pop();
}

// One character typed (or one taken away) and nothing else changed: a typing step
function typed(before, after) {
    const d = after.length - before.length;
    if (Math.abs(d) !== 1)
        return false;
    let i = 0;
    while (i < before.length && before[i] === after[i])
        i++;
    const long = d > 0 ? after : before, short = d > 0 ? before : after;
    return long[i] !== "\n" && long.slice(i + 1) === short.slice(i);
}

// --- Markdown: lines and their elements --------------------------------------------------
// Each line: { from, to (absolute, end excluded), text, kind: "p" | "h" | "quote" | "li" |
// "task" | "fence" | "code" | "hr", level, prefix (its marks' end, absolute), mark: [from, to]
// the range whose touch reveals the prefix, done (a ticked task) }
function lines(text) {
    const out = [];
    let at = 0;
    let fenced = "";
    for (const line of String(text ?? "").split("\n")) {
        const l = { "from": at, "to": at + line.length, "text": line, "kind": "p", "level": 0, "prefix": at, "mark": null, "done": false };
        let m;
        const fence = /^ {0,3}(`{3,}|~{3,})/.exec(line);
        if (fence || fenced) {
            l.kind = fence ? "fence" : "code";
            if (fence)
                fenced = !fenced ? fence[1][0] : fence[1][0] === fenced ? "" : fenced;
        } else if ((m = /^(#{1,6})[ \t]+/.exec(line))) {
            l.kind = "h";
            l.level = m[1].length;
            l.prefix = at + m[0].length;
            l.mark = [l.from, l.to];
        } else if ((m = /^ {0,3}>[ \t]?/.exec(line))) {
            l.kind = "quote";
            l.prefix = at + m[0].length;
            l.mark = [l.from, l.to];
        } else if ((m = /^([ \t]*)[-*+][ \t]+\[([ xX])\][ \t]+/.exec(line))) {
            l.kind = "task";
            l.level = depth(m[1]);
            l.done = m[2] !== " ";
            l.prefix = at + m[0].length;
            // From the bullet to the "]" (SilverBullet's ListMark and task state, bounds included)
            l.mark = [at + m[1].length, at + m[0].replace(/[ \t]+$/, "").length];
        } else if ((m = /^([ \t]*)[-*+][ \t]+(?=\S)/.exec(line))) {
            l.kind = "li";
            l.level = depth(m[1]);
            l.prefix = at + m[0].length;
            l.mark = [at + m[1].length, at + m[1].length + 1];
        } else if (/^ {0,3}([-*_])(?: *\1){2,} *$/.test(line)) {
            l.kind = "hr";
        }
        out.push(l);
        at += line.length + 1;
    }
    return out;
}

// Nesting depth of a list item: a tab or two spaces a level
function depth(lead) {
    return Math.floor(lead.replace(/\t/g, "  ").length / 2);
}

// The inline elements of one line's text from `skip` on: [{ from, to, marks: [[from, to]],
// style: "code" | "b" | "i" | "s" | "hl" | "link" | "wiki", url }], positions within the line.
// Found in this order, each one's marks blanked so the next rules never read them again;
// a code span is blanked whole, nothing is found inside it
function inline(line, skip) {
    const nodes = [];
    let w = String(line);
    w = "\u0001".repeat(skip ?? 0) + w.slice(skip ?? 0);
    const blank = (from, to) => w = w.slice(0, from) + "\u0001".repeat(to - from) + w.slice(to);
    const rules = [
        ["code", /(`+)(?!`)([^\u0001]*?[^`\u0001])\1(?!`)/g, m => [[0, m[1].length], [m[0].length - m[1].length, m[0].length]], true],
        ["wiki", /\[\[([^\[\]\u0001]+?)\]\]/g, m => [[0, 2 + (m[1].includes("|") ? m[1].indexOf("|") + 1 : 0)], [m[0].length - 2, m[0].length]]],
        ["link", /\[([^\[\]\u0001]+)\]\(([^()\s\u0001]+)(?:\s+"[^"\u0001]*")?\)/g, m => [[0, 1], [1 + m[1].length, m[0].length]]],
        ["b", /(\*\*|__)(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])\1/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["s", /~~(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])~~/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["hl", /==(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])==/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["i", /(\*|_)(?=[^\s\u0001*_])([^\u0001]*?[^\s\u0001])\1/g, m => [[0, 1], [m[0].length - 1, m[0].length]]]
    ];
    for (const [style, re, marks, whole] of rules) {
        const found = [];
        let m;
        re.lastIndex = 0;
        while ((m = re.exec(w))) {
            // "_" never inside a word: snake_case stays as it is
            if (style === "i" && m[1] === "_" && (/\w/.test(w[m.index - 1] ?? "") || /\w/.test(w[m.index + m[0].length] ?? "")))
                continue;
            found.push({ "from": m.index, "to": m.index + m[0].length, "marks": marks(m).map(([a, b]) => [m.index + a, m.index + b]), "style": style, "url": style === "link" ? m[2] : "" });
        }
        for (const n of found) {
            if (whole)
                blank(n.from, n.to);
            else
                n.marks.forEach(([a, b]) => blank(a, b));
            nodes.push(n);
        }
    }
    return nodes;
}

// SilverBullet's isCursorInRange: the selection [from, to] touches [a, b], bounds included
function touches(sel, a, b) {
    return sel.from <= b && a <= sel.to;
}

// The link under a position of the text: its url, "" for none (a click with Ctrl opens it)
function linkAt(text, pos) {
    const l = lines(text).find(l => pos >= l.from && pos <= l.to);
    if (!l || l.kind === "code" || l.kind === "fence")
        return "";
    const n = inline(l.text, l.prefix - l.from).find(n => n.style === "link" && pos >= l.from + n.from && pos <= l.from + n.to);
    return n ? n.url : "";
}

// The task line whose box sits at `pos` (its first character), -1 for none
function taskAt(text, pos) {
    return lines(text).findIndex(l => l.kind === "task" && pos === l.from);
}

// The text with the n-th line's task ticked or unticked
function toggle(text, n) {
    const all = String(text).split("\n");
    all[n] = all[n].replace(/^([ \t]*[-*+][ \t]+\[)([ xX])\]/, (m, head, state) => head + (state === " " ? "x" : " ") + "]");
    return all.join("\n");
}

// --- Markdown: rich text ---------------------------------------------------------------
function escape(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// The whole text as Qt rich text, one paragraph a line, for a selection { from, to }. look:
// { size (px), mono (font family), ink, faint, accent, code (a code span's background) }
function html(text, sel, look) {
    const heads = [1.6, 1.4, 1.25, 1.12, 1.05, 1];
    const hidden = "font-size:1px;color:transparent";
    return lines(text).map(l => {
        const n = l.text.length;
        // Per character: hidden, faint (a revealed mark), and its styles
        const hide = new Array(n).fill(false), faint = new Array(n).fill(false), style = Array.from({ "length": n }, () => ({}));
        const block = l.kind === "code" || l.kind === "fence";
        const shown = l.mark === null || touches(sel, l.mark[0], l.mark[1]);
        const head = l.prefix - l.from;
        for (let i = 0; i < head; i++)
            (shown ? faint : hide)[i] = true;
        if (!block) {
            for (const node of inline(l.text, head)) {
                const open = touches(sel, l.from + node.from, l.from + node.to);
                for (const [a, b] of node.marks)
                    for (let i = a; i < b; i++)
                        (open ? faint : hide)[i] = true;
                for (let i = node.from; i < node.to; i++)
                    style[i][node.style] = true;
            }
        }
        const base = [];
        if (block)
            base.push("font-family:'" + look.mono.replace(/'/g, "") + "'");
        if (l.kind === "fence" || l.kind === "hr")
            base.push("color:" + look.faint);
        if (l.kind === "h")
            base.push("font-size:" + Math.round(look.size * heads[l.level - 1]) + "px", "font-weight:700");
        if (l.kind === "quote")
            base.push("font-style:italic", "color:" + look.faint);
        if (l.kind === "task" && l.done)
            base.push("text-decoration:line-through", "color:" + look.faint);
        let body = "";
        for (let i = 0; i < n;) {
            let j = i + 1;
            const key = c => [hide[c], faint[c], Object.keys(style[c]).sort().join()].join("|");
            while (j < n && key(j) === key(i))
                j++;
            const css = [];
            if (hide[i])
                css.push(hidden);
            else {
                const s = style[i];
                if (faint[i])
                    css.push("color:" + look.faint);
                if (s.b)
                    css.push("font-weight:700");
                if (s.i)
                    css.push("font-style:italic");
                if (s.s)
                    css.push("text-decoration:line-through");
                if (s.hl)
                    css.push("background-color:" + look.mark);
                if (s.code)
                    css.push("font-family:'" + look.mono.replace(/'/g, "") + "'", "background-color:" + look.code);
                if ((s.link || s.wiki) && !faint[i])
                    css.push("color:" + look.accent, s.link ? "text-decoration:underline" : "");
            }
            const chunk = escape(l.text.slice(i, j));
            body += css.filter(c => c).length ? "<span style=\"" + css.filter(c => c).join(";") + "\">" + chunk + "</span>" : chunk;
            i = j;
        }
        const wrap = base.length ? "<span style=\"" + base.join(";") + "\">" + body + "</span>" : body;
        const para = "margin:0;white-space:pre-wrap" + (l.kind === "quote" && !shown ? ";margin-left:" + Math.round(look.size) + "px" : "");
        if ((l.kind === "li" || l.kind === "task") && !shown)
            return "<ul style=\"margin:0;-qt-list-indent:" + (l.level + 1) + "\"><li" + (l.kind === "task" ? " class=\"" + (l.done ? "checked" : "unchecked") + "\"" : "") + " style=\"" + para + "\">" + wrap + "</li></ul>";
        // An empty paragraph Qt keeps (it drops a bare <p></p>), without the <br>'s character
        return n === 0 ? "<p style=\"-qt-paragraph-type:empty;margin:0\"><br/></p>" : "<p style=\"" + para + "\">" + wrap + "</p>";
    }).join("");
}
