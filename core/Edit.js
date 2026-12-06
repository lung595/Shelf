.pragma library

.import "Peek.js" as Peek

// The text editor of the pane (ui/Editor.qml): which files it edits and in which look, what it
// refuses, the undo history, the find bar's matches, and Markdown's live preview as rich text.
// Pure functions so gjs tests cover them.
//
// Live preview follows Obsidian's (CodeMirror 6 decorations, rules as SilverBullet's open
// source port has them, elements as help.obsidian.md lists them, GFM's as @lezer/markdown
// parses them): markup is hidden and its text drawn styled, except inside the element the
// cursor or the selection touches (bounds included), where the raw marks show, faint.
// Inline marks (** * _ ~~ == ` [[ ]] [ ](url) [^1] %% <u>) are revealed per element; a
// heading's "# ", a quote's "> " and a rule per line; a bullet's "- " and a task's "[ ]" when
// the cursor touches them; a fenced block, a callout and a table as a whole. Headings stay
// large, tasks are boxes, bullets are dots, code is monospace, a table is a grid, a callout and
// a fenced block cards. What rich text cannot draw the editor does, from decor(): the cards, a
// quote's bars, a rule, a bullet's dot, a task's box, the rounded chip under a code span or a
// #tag, a table's header tint, a picture embedded alone on its line.
// Every character of the source stays in the rich text, a hidden one 0.1 pt and transparent,
// so a position in the editor is the same position in the source; a grid gives Qt its own
// characters in the places of its pipes and newlines (grid(), merge()).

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
// Each line: { index, from, to (absolute, end excluded), text, kind, level, prefix (its marks' end,
// absolute), mark: [from, to] the range whose touch reveals the prefix (null: it always shows,
// faint), done (a ticked task), depth (a quote's nesting), lead (a list item's leading blanks) }. kind: "p", "h", "quote", "li",
// "ol", "task", "fence", "code", "hr", "under" (a setext heading's underline), "foot" (a
// footnote's text), "row" and "delim" (a table's). The lines of one element share it: block (a
// fenced block: from, to, first, lang, code), callout (type, word as typed, fold, key (its first
// line), from, to, first, last, head where its "[!" starts, titled), table (from, to, first,
// last, cols, align, fits)
function lines(text) {
    const out = [];
    let at = 0, block = null, callout = null, nest = [];
    for (const line of String(text ?? "").split("\n")) {
        const l = { "index": out.length, "from": at, "to": at + line.length, "text": line, "kind": "p", "level": 0, "prefix": at, "mark": null, "done": false, "depth": 0, "lead": 0 };
        const prev = out[out.length - 1];
        const fence = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line);
        const quote = block ? null : /^ {0,3}((?:>[ \t]?)+)/.exec(line);
        if (!quote)
            callout = null;
        let m;
        if (block) {
            // CommonMark's close: the same character, as many or more, nothing after; YAML's for the front matter
            const closing = block.char === "-" ? /^(?:---|\.\.\.)[ \t]*$/.test(line) : fence !== null && fence[1][0] === block.char && fence[1].length >= block.size && fence[2].trim() === "";
            l.kind = closing ? "fence" : "code";
            l.block = block;
            block.to = l.to;
            if (closing)
                block = null;
            else
                block.code.push(line);
        } else if (at === 0 && line === "---" && /\n(?:---|\.\.\.)[ \t]*(?:\n|$)/.test(text)) {
            // Obsidian's properties, the YAML front matter: a YAML block of its own, never a rule over a heading
            l.kind = "fence";
            l.block = block = { "from": 0, "to": l.to, "first": 0, "char": "-", "size": 3, "lang": "yaml", "code": [] };
        } else if (fence && !(fence[1][0] === "`" && fence[2].includes("`"))) {
            l.kind = "fence";
            // Only a plain name reaches bat's --language
            const info = fence[2].trim().split(/\s+/)[0];
            l.block = block = { "from": l.from, "to": l.to, "first": out.length, "char": fence[1][0], "size": fence[1].length, "lang": /^\w[\w+#.-]*$/.test(info) ? info.toLowerCase() : "", "code": [] };
        } else if ((m = /^(#{1,6})[ \t]+/.exec(line))) {
            l.kind = "h";
            l.level = m[1].length;
            l.prefix = at + m[0].length;
            l.mark = [l.from, l.to];
        } else if (quote) {
            l.kind = "quote";
            l.depth = (quote[1].match(/>/g) ?? []).length;
            l.prefix = at + quote[0].length;
            l.mark = [l.from, l.to];
            const head = /^\[!([\w-]+)\]([+-]?)[ \t]*/.exec(line.slice(quote[0].length));
            if (head)
                callout = { "type": head[1].toLowerCase(), "word": head[1], "fold": head[2], "key": line, "from": l.from, "to": l.to, "first": out.length, "last": out.length,
                            "head": l.prefix, "titled": line.slice(quote[0].length + head[0].length).trim() !== "" };
            if (callout) {
                callout.to = l.to;
                callout.last = out.length;
                l.callout = callout;
                if (head)
                    l.prefix += head[0].length;
            }
        } else if (prev?.kind === "p" && prev.text.trim() !== "" && /^ {0,3}(=+|-+)[ \t]*$/.test(line)) {
            // A setext heading: the paragraph above is the title, this line its underline
            prev.kind = "h";
            prev.level = line.trim()[0] === "=" ? 1 : 2;
            prev.mark = l.mark = [prev.from, l.to];
            l.kind = "under";
            l.prefix = l.to;
        } else if (/^ {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$/.test(line)) {
            // Before the lists: "- - -" and "* * *" are rules
            l.kind = "hr";
            l.prefix = l.to;
            l.mark = [l.from, l.to];
        } else if ((m = /^([ \t]*)[-*+][ \t]+\[([ xX])\][ \t]+/.exec(line))) {
            l.kind = "task";
            l.lead = m[1].length;
            l.done = m[2] !== " ";
            l.prefix = at + m[0].length;
            // From the bullet to the "]" (SilverBullet's ListMark and task state, bounds included)
            l.mark = [at + m[1].length, at + m[0].replace(/[ \t]+$/, "").length];
        } else if ((m = /^([ \t]*)[-*+][ \t]+(?=\S)/.exec(line))) {
            l.kind = "li";
            l.lead = m[1].length;
            l.prefix = at + m[0].length;
            l.mark = [at + m[1].length, at + m[1].length + 1];
        } else if ((m = /^([ \t]*)\d{1,9}[.)][ \t]+(?=\S)/.exec(line))) {
            // Its number stays, as Obsidian keeps it: the prefix always shows, faint
            l.kind = "ol";
            l.lead = m[1].length;
            l.prefix = at + m[0].length;
        } else if ((m = /^\[\^([^\]\s]+)\]:[ \t]?/.exec(line))) {
            l.kind = "foot";
            l.prefix = at + m[0].length;
            l.mark = [l.from, l.prefix];
            l.label = [2, 2 + m[1].length];
        }
        if (["li", "task", "ol"].includes(l.kind)) {
            // A level per list item it sits under, whatever its indent (Obsidian's tab, 2 or 4 spaces)
            const col = column(line.slice(0, l.lead));
            while (nest.length > 0 && nest[nest.length - 1] >= col)
                nest.pop();
            l.level = nest.length;
            nest.push(col);
        } else if (/^\S/.test(line))
            nest = [];
        out.push(l);
        at += line.length + 1;
    }
    tables(out);
    return out;
}

// The column a list item's leading blanks reach, a tab to the next multiple of 4 as CommonMark's
function column(lead) {
    let c = 0;
    for (const ch of lead)
        c = ch === "\t" ? c + 4 - c % 4 : c + 1;
    return c;
}

// A row's pipes, a backslash's left out: { lead, trail (the outer ones' index, -1 for none),
// inner (the others, which part its cells) }
function pipes(text) {
    const at = [];
    for (let i = 0; i < text.length; i++) {
        if (text[i] === "\\")
            i++;
        else if (text[i] === "|")
            at.push(i);
    }
    const first = text.search(/\S/), last = text.search(/\s*$/) - 1;
    const lead = at.length > 0 && at[0] === first ? at[0] : -1;
    const trail = at.length > (lead < 0 ? 0 : 1) && at[at.length - 1] === last ? last : -1;
    return { "lead": lead, "trail": trail, "inner": at.filter(i => i !== lead && i !== trail) };
}

// GFM's tables: a row of cells over a delimiter row of as many, then the rows under it that hold
// a pipe. fits: it can be drawn as a grid with every character kept (see grid())
function tables(all) {
    for (let i = 1; i < all.length; i++) {
        const head = all[i - 1], rule = all[i];
        if (head.kind !== "p" || rule.kind !== "p" || !head.text.includes("|") || !rule.text.includes("|")
            || !/^ {0,3}\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$/.test(rule.text))
            continue;
        const cols = pipes(head.text).inner.length + 1;
        const cut = pipes(rule.text);
        if (cut.inner.length + 1 !== cols)
            continue;
        const bounds = [cut.lead + 1].concat(cut.inner.map(p => p + 1));
        const t = { "from": head.from, "to": rule.to, "first": i - 1, "last": i, "cols": cols,
                    "align": bounds.map((a, c) => {
                        const cell = rule.text.slice(a, c < cut.inner.length ? cut.inner[c] : cut.trail < 0 ? rule.text.length : cut.trail).trim();
                        return cell.endsWith(":") ? cell.startsWith(":") ? "center" : "right" : "";
                    }) };
        head.kind = "row";
        rule.kind = "delim";
        head.table = rule.table = t;
        for (let j = i + 1; j < all.length && all[j].kind === "p" && all[j].text.includes("|"); j++) {
            all[j].kind = "row";
            all[j].table = t;
            t.last = j;
            t.to = all[j].to;
        }
        const rows = all.slice(t.first, t.last + 1);
        const next = all[t.last + 1];
        // Qt's table takes a character before its first cell and one after its last: the newline
        // before it (at the very start, the first row's first character) and the newline after
        // it (at the very end, the last row's last character). The line after it goes in the
        // paragraph Qt opens after a table, without a paragraph's own look: a plain one, a
        // heading or a rule only. Qt drops an empty first line before a table: that one stays raw
        t.fits = rows.every(l => pipes(l.text).inner.length + 1 === cols)
                 && (next ? ["p", "h", "hr"].includes(next.kind) : /[|\s]$/.test(all[t.last].text))
                 && (t.first > 0 ? !(t.first === 1 && all[0].text === "") : /^[|\s]/.test(head.text));
        i = t.last;
    }
}

// Obsidian's callouts: each type's Material Symbols icon and accent slot (Theme.accents, "" for
// the muted ink), the colour family Obsidian gives it; an unknown type is a note
const callouts = {
    "note": ["edit", "blue"], "abstract": ["summarize", "teal"], "info": ["info", "blue"], "todo": ["check_circle", "blue"],
    "tip": ["local_fire_department", "teal"], "success": ["check", "green"], "question": ["help", "orange"],
    "warning": ["warning", "orange"], "failure": ["close", "red"], "danger": ["bolt", "red"], "bug": ["bug_report", "red"],
    "example": ["format_list_bulleted", "purple"], "quote": ["format_quote", ""]
};
const aliases = {
    "summary": "abstract", "tldr": "abstract", "hint": "tip", "important": "tip", "check": "success", "done": "success",
    "help": "question", "faq": "question", "caution": "warning", "attention": "warning", "fail": "failure",
    "missing": "failure", "error": "danger", "cite": "quote"
};

// { type, icon, hue } of a callout's type as typed
function calloutOf(type) {
    const t = aliases[type] ?? (callouts[type] ? type : "note");
    return { "type": t, "icon": callouts[t][0], "hue": callouts[t][1] };
}

// A callout shows as its card while the cursor is away from it
function carded(c, sel) {
    return !touches(sel, c.from, c.to);
}

// "-" folds a callout, "+" opens it; a click on its chevron turns it the other way, until the
// text is opened again (flipped: { its first line: true })
function folded(c, flipped) {
    return c.fold !== "" && (c.fold === "-") !== (flipped?.[c.key] === true);
}

// Obsidian's %%comments%%, in a line or over several, never in code: [[from, to]] absolute
function comments(text, all) {
    const code = all.filter(l => l.kind === "code" || l.kind === "fence");
    const out = [];
    const re = /%%[\s\S]*?%%/g;
    let m;
    while ((m = re.exec(text))) {
        const a = m.index, b = a + m[0].length;
        if (code.some(l => l.from <= b && a <= l.to)) {
            re.lastIndex = a + 2;
            continue;
        }
        out.push([a, b]);
    }
    return out;
}

// The inline elements of one line's text from `skip` on: [{ from, to, marks: [[from, to]],
// style, url }], positions within the line. quiet: ranges read as nothing (comments). Found in
// this order, each one's marks blanked so the next rules never read them again; a code span,
// an escape, an HTML tag and a link's address are blanked whole, nothing is found inside them.
// style: "code", "esc", one of an HTML pair's ("b", "i", "u", "s", "hl", "kbd", "sub", "sup"),
// "html" (any other tag, hidden whole off the cursor), "auto" and "link" (a link), "wiki", "sup" (a footnote), "pill" (a
// #tag), "bi" (bold and italic at once), "b", "s", "hl", "i"
const pairs = { "b": "b", "strong": "b", "i": "i", "em": "i", "u": "u", "s": "s", "del": "s", "strike": "s", "mark": "hl", "kbd": "kbd", "sub": "sub", "sup": "sup" };
function inline(line, skip, quiet) {
    const nodes = [];
    let w = String(line);
    w = "\u0001".repeat(skip ?? 0) + w.slice(skip ?? 0);
    const blank = (from, to) => w = w.slice(0, from) + "\u0001".repeat(Math.max(0, to - from)) + w.slice(to);
    for (const [a, b] of quiet ?? [])
        blank(Math.max(0, a), Math.min(w.length, b));
    const ends = m => [[0, m[1].length], [m[0].length - m[1].length, m[0].length]];
    const rules = [
        ["code", /(`+)(?!`)([^\u0001]*?[^`\u0001])\1(?!`)/g, ends, true],
        ["esc", /\\[!-\/:-@\[-`{-~]/g, m => [[0, 1]], true],
        ["pair", /<(b|strong|i|em|u|s|del|strike|mark|kbd|sub|sup)>([^\u0001]*?)<\/\1\s*>/gi, m => [[0, m[0].indexOf(">") + 1], [m[0].lastIndexOf("</"), m[0].length]]],
        ["auto", /<((?:https?|mailto):[^\s<>\u0001]+)>/g, m => [[0, 1], [m[0].length - 1, m[0].length]], true],
        // Any other tag is all mark, as Obsidian draws HTML: hidden off the cursor, its text alone shows
        ["html", /<\/?[A-Za-z][\w.:-]*(?:\s[^<>\u0001]*?)?\/?>|<!--[^\u0001]*?-->/g, m => [[0, m[0].length]], true],
        ["wiki", /!?\[\[([^\[\]\u0001]+?)\]\]/g, m => [[0, m[0].indexOf("[") + 2 + (m[1].includes("|") ? m[1].indexOf("|") + 1 : 0)], [m[0].length - 2, m[0].length]]],
        ["link", /!?\[([^\[\]\u0001]+)\]\(([^()\s\u0001]+)(?:\s+"[^"\u0001]*")?\)/g, m => [[0, m[0].indexOf("[") + 1], [m[0].indexOf("[") + 1 + m[1].length, m[0].length]]],
        ["sup", /\[\^([^\]\s\u0001]+)\]/g, m => [[0, 2], [m[0].length - 1, m[0].length]]],
        ["auto", /\b(?:https?:\/\/|www\.)[^\s<>\u0001]*[^\s<>\u0001.,;:!?'")\]*_~]/g, m => [], true],
        ["pill", /(^|[\s(\u0001])(#[\w\/\u00c0-\uffff-]*[A-Za-z_\/\u00c0-\uffff-][\w\/\u00c0-\uffff-]*)/g, m => []],
        ["bi", /(\*\*\*|___)(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])\1/g, m => [[0, 3], [m[0].length - 3, m[0].length]]],
        ["b", /(\*\*|__)(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])\1/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["s", /~~(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])~~/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["hl", /==(?=[^\s\u0001])([^\u0001]*?[^\s\u0001])==/g, m => [[0, 2], [m[0].length - 2, m[0].length]]],
        ["i", /(\*|_)(?=[^\s\u0001*_])([^\u0001]*?[^\s\u0001])\1/g, m => [[0, 1], [m[0].length - 1, m[0].length]]]
    ];
    for (const [rule, re, marks, whole] of rules) {
        const found = [];
        let m;
        re.lastIndex = 0;
        while ((m = re.exec(w))) {
            // "_" never inside a word: snake_case stays as it is
            if (rule === "i" && m[1] === "_" && (/\w/.test(w[m.index - 1] ?? "") || /\w/.test(w[m.index + m[0].length] ?? "")))
                continue;
            // A tag starts after a space: its lead is not its own
            const at = rule === "pill" ? m.index + m[1].length : m.index;
            const all = rule === "pill" ? m[2] : m[0];
            const style = rule === "pair" ? pairs[m[1].toLowerCase()] : rule;
            const url = rule === "link" ? m[2] : rule === "auto" ? (m[1] ?? m[0]) : "";
            found.push({ "from": at, "to": at + all.length, "marks": marks(m).map(([a, b]) => [m.index + a, m.index + b]), "style": style === "auto" ? "link" : style, "url": url });
        }
        for (const n of found) {
            if (whole)
                blank(n.from, n.to);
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

// A table row's cells, absolute: [[from, to]] between its pipes, the outer ones left out
function cells(l) {
    const cut = pipes(l.text);
    const ends = cut.inner.concat([cut.trail < 0 ? l.text.length : cut.trail]);
    return [cut.lead + 1].concat(cut.inner.map(p => p + 1)).map((a, c) => [l.from + a, l.from + ends[c]]);
}

// What Tab selects in a cell: its text without the blanks around it, or a caret a blank in
function inside([a, b], text) {
    const s = a + /^[ \t]*/.exec(text.slice(a, b))[0].length, e = b - /[ \t]*$/.exec(text.slice(s, b))[0].length;
    return s < e ? { "text": text, "from": s, "to": e } : { "text": text, "from": Math.min(a + 1, b), "to": Math.min(a + 1, b) };
}

// The cursor's table line in a text, null off a table
function rowAt(all, pos) {
    const l = all.find(l => pos >= l.from && pos <= l.to);
    return l?.table ? l : null;
}

// An empty row at the header's indent, of as many cells. Both outer pipes always: without one,
// an empty row's first or last pipe reads as an outer one and the row loses a cell
function blank(t, all) {
    const head = all[t.first].text;
    return head.slice(0, head.search(/\S/)) + "|" + new Array(t.cols).fill("  ").join("|") + "|";
}

// Tab in a table's raw lines, as Obsidian's: the next cell's text selected (back: the one before),
// the delimiter row skipped; Tab in the last cell adds an empty row. { text, from, to }, null off a table
function cell(text, pos, back) {
    const all = lines(text), l = rowAt(all, pos);
    if (!l)
        return null;
    const t = l.table;
    const spots = [].concat(...all.slice(t.first, t.last + 1).filter(r => r.kind === "row").map(cells));
    // The last cell that starts at or before the cursor; between two (a delimiter row, before an outer pipe) it is the one behind
    const k = spots.filter(([a]) => a <= pos).length - 1;
    const on = k >= 0 && pos <= spots[k][1];
    if (!back && k + 1 >= spots.length) {
        const next = text.slice(0, t.to) + "\n" + blank(t, all) + text.slice(t.to);
        return inside(cells(lines(next)[t.last + 1])[0], next);
    }
    return inside(spots[Math.max(0, back ? on ? k - 1 : k : k + 1)], text);
}

// Enter in a table's raw lines: an empty row under the cursor's (under the delimiter row at least),
// the caret in its first cell; on an empty last row, the row goes and the table ends there, as an
// empty list item ends its list. { text, from, to }, null off a table and before its first character
function row(text, pos) {
    const all = lines(text), l = rowAt(all, pos);
    // Before the table, Enter stays a new line: the only way to write above a table that opens the note
    if (!l || text.slice(l.table.from, pos).trim() === "")
        return null;
    const t = l.table;
    if (l.index === t.last && l.index > t.first + 1 && cells(l).every(([a, b]) => text.slice(a, b).trim() === ""))
        return { "text": text.slice(0, l.from) + text.slice(l.to), "from": l.from, "to": l.from };
    const under = all[Math.max(l.index, t.first + 1)];
    const next = text.slice(0, under.to) + "\n" + blank(t, all) + text.slice(under.to);
    return inside(cells(lines(next)[under.index + 1])[0], next);
}

// The fenced blocks bat may colour: [{ lang, code }]
function fences(text) {
    return lines(text).filter(l => l.kind === "fence" && l.block.from === l.from && l.block.lang !== "" && l.block.code.length > 0)
                      .map(l => ({ "lang": l.block.lang, "code": l.block.code.join("\n") }));
}

// The picture a paragraph embeds alone (![alt](path), Obsidian's ![[name.png]]) as a file://
// url, "" for none. A path is the note's folder's (base) or absolute; a copied note has no
// folder. An address on the web is never fetched: it stays a link. None in a %%comment%% (hush),
// nor on the line under a table, Markdown's next row, which the grid leaves no room under (all)
function embed(l, base, all, hush) {
    const m = l.kind === "p" && !all?.[l.index - 1]?.table && !hush?.some(([a, b]) => a <= l.to && l.from <= b) ? /^!(?:\[\[([^\[\]|]+)(?:\|[^\[\]]*)?\]\]|\[[^\[\]]*\]\(([^()\s]+)(?:\s+"[^"]*")?\))$/.exec(l.text.trim()) : null;
    if (!m)
        return "";
    let path = m[1] ?? m[2].replace(/^file:\/\//i, "");
    if (/^[a-z][\w+.-]*:/i.test(path))
        return "";
    // A Markdown link's address is percent-encoded (%20 a space), a wiki name is not
    if (m[2] !== undefined)
        try {
            path = decodeURIComponent(path);
        } catch (e) {
            return "";
        }
    if (!path.startsWith("/"))
        path = base ? base + "/" + path : "";
    return path !== "" && Peek.form(path, "") === "image" ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
}

// A picture's height in the text (px) once the editor has loaded it (look.shapes, by url), 0 before
function room(l, all, hush, look) {
    return look.shapes?.[embed(l, look.base ?? "", all, hush)] ?? 0;
}

// --- Markdown: rich text ---------------------------------------------------------------
function escape(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// The live preview's sizes, all from the text's own (px): a quote's step (indent), a list
// level's (step), a callout's inner margin (pad), its icon's room (icon) and the room under its
// title (air), a table cell's padding (cellX, cellY), the room above and below a table (table,
// an empty line's) and a rule (gap), a
// hidden fence line's height (fence), the small text of code, tags and footnotes (small), the
// inner margins of a code span's chip (chip) and of a tag's pill (pill)
function sizes(size) {
    return { "indent": Math.round(size * 1.1), "step": Math.round(size * 1.6), "pad": Math.round(size * 0.85), "icon": Math.round(size * 1.6), "air": Math.round(size * 0.3),
             "cellX": Math.round(size * 0.7), "cellY": Math.round(size * 0.35), "table": Math.round(size * 1.2), "gap": Math.round(size * 0.6), "fence": Math.round(size * 0.6),
             "small": Math.round(size * 0.875), "chip": Math.round(size * 0.3), "pill": Math.round(size * 0.5) };
}

// Each character of a line as the preview draws it: { hide (0.1 pt, transparent), ghost
// (transparent, its own size), faint, style (flags), paint (bat's CSS), gap (px of room after
// it: rich text has no padding, a chip's inner margins are letter spacing) }
function chars(l, all, sel, hush, look) {
    const n = l.text.length;
    const hide = new Array(n).fill(false), ghost = new Array(n).fill(false), faint = new Array(n).fill(false);
    const style = Array.from({ "length": n }, () => ({})), paint = new Array(n).fill(""), gap = new Array(n).fill(0);
    const set = (a, b, on) => {
        for (let i = Math.max(0, a); i < Math.min(n, b); i++)
            on[i] = true;
    };
    const c = l.callout;
    const card = c && carded(c, sel);
    // A callout is raw as a whole while the cursor is in it, a fenced block too
    const shown = l.block ? touches(sel, l.block.from, l.block.to) : c ? !card : l.mark === null || touches(sel, l.mark[0], l.mark[1]);
    const head = l.prefix - l.from;
    if (l.kind === "fence" && !shown)
        set(0, n, ghost);
    else if (l.kind === "foot" && !shown) {
        set(0, head, hide);
        for (let i = l.label[0]; i < l.label[1]; i++) {
            hide[i] = false;
            style[i].label = true;
        }
        gap[l.label[1] - 1] = look.pill;
    } else
        set(0, head, shown ? faint : hide);
    // A list item's step is its margin: its leading blanks take no room, its marks shown or not
    for (let i = 0; i < l.lead; i++) {
        hide[i] = true;
        faint[i] = false;
    }
    if (card && l.from === c.from && !c.titled) {
        // Its title is the overlay's; its type keeps the line's height under it
        for (let i = c.head - l.from; i < head; i++) {
            hide[i] = false;
            ghost[i] = true;
        }
    }
    if (card && l.from !== c.from && folded(c, look.flipped))
        set(0, n, hide);
    if (l.kind === "delim")
        set(0, n, faint);
    if (l.block) {
        const spans = l.kind === "code" ? look.paints?.[l.block.lang + "\n" + l.block.code.join("\n")]?.[l.index - l.block.first - 1] : null;
        if (spans && spans.map(s => s.text).join("") === l.text) {
            let i = 0;
            for (const s of spans) {
                paint.fill(s.css, i, i + s.text.length);
                i += s.text.length;
            }
        }
        return { hide, ghost, faint, style, paint, gap };
    }
    const quiet = hush.filter(([a, b]) => a <= l.to && l.from <= b).map(([a, b]) => [a - l.from, b - l.from]);
    for (const node of inline(l.text, head, quiet)) {
        const open = touches(sel, l.from + node.from, l.from + node.to);
        for (const [a, b] of node.marks)
            set(a, b, open ? faint : hide);
        for (let i = node.from; i < node.to; i++)
            style[i][node.style] = true;
        // Inside its chip: after the hidden opening mark and after the closing one
        if ((node.style === "code" || node.style === "kbd") && !open)
            gap[node.marks[0][1] - 1] = gap[node.to - 1] = look.chip;
        // A tag has no mark: the room before it is the character's before it
        if (node.style === "pill") {
            gap[node.to - 1] = look.pill;
            if (node.from > 0)
                gap[node.from - 1] = look.pill;
        }
    }
    for (const [a, b] of quiet)
        set(a, b, touches(sel, l.from + a, l.from + b) ? faint : hide);
    // A loaded picture is drawn under its line (decor()): its source hides until the cursor comes
    if (room(l, all, hush, look) > 0 && !touches(sel, l.from, l.to))
        set(0, n, hide);
    if (card && l.from === c.from)
        for (let i = head; i < n; i++)
            style[i].title = true;
    return { hide, ghost, faint, style, paint, gap };
}

// Characters a..b of a line as spans of rich text
function spans(l, ch, a, b, look) {
    const key = c => [ch.hide[c], ch.ghost[c], ch.faint[c], ch.paint[c], ch.gap[c], Object.keys(ch.style[c]).sort().join()].join("|");
    const mono = "font-family:'" + look.mono.replace(/'/g, "") + "'";
    const hue = l.callout ? look.hues[calloutOf(l.callout.type).hue] ?? look.muted : look.accent;
    let body = "";
    for (let i = a; i < b;) {
        let j = i + 1;
        while (j < b && key(j) === key(i))
            j++;
        const css = [];
        const s = ch.style[i];
        if (ch.gap[i])
            css.push("letter-spacing:" + ch.gap[i] + "px");
        // 0.1 pt: no width at all, where a pixel's font still took one a character
        if (ch.hide[i])
            css.push("font-size:0.1pt;color:transparent");
        else {
            if (ch.ghost[i])
                css.push("color:transparent");
            else if (ch.faint[i] || s.html)
                css.push("color:" + look.faint);
            else if (s.link || s.wiki || s.pill || s.sup || s.label)
                css.push("color:" + look.accent);
            else if (s.title)
                css.push("color:" + hue);
            if (ch.paint[i])
                css.push(ch.paint[i]);
            if (s.b || s.bi || s.title || s.label)
                css.push("font-weight:600");
            if (s.i || s.bi)
                css.push("font-style:italic");
            if (s.s)
                css.push("text-decoration:line-through");
            if (s.u || (s.link || s.wiki) && !ch.faint[i])
                css.push("text-decoration:underline");
            if (s.hl)
                css.push("background-color:" + look.mark);
            // A code span's and a tag's rounded backgrounds are the editor's chips (decor())
            if (s.code || s.kbd || s.html)
                css.push(mono);
            if (s.code || s.kbd || s.html || s.pill)
                css.push("font-size:" + Math.round(look.size * 0.875) + "px");
            if (s.sup || s.sub)
                css.push("vertical-align:" + (s.sub ? "sub" : "super"), "font-size:" + Math.round(look.size * 0.75) + "px");
        }
        const chunk = escape(l.text.slice(i, j));
        body += css.length ? "<span style=\"" + css.join(";") + "\">" + chunk + "</span>" : chunk;
        i = j;
    }
    return body;
}

// A line's characters, in the look its whole line has (a heading's size, a code line's font)
function inner(l, all, sel, hush, look) {
    // Obsidian's scale; only the first title is bold, the others semi-bold
    const heads = [1.618, 1.462, 1.318, 1.188, 1.076, 1];
    const base = [];
    let size = look.size;
    if (l.block)
        base.push("font-family:'" + look.mono.replace(/'/g, "") + "'", "font-size:" + look.small + "px");
    if (l.kind === "fence")
        base.push(touches(sel, l.block.from, l.block.to) ? "color:" + look.faint : "font-size:" + look.fence + "px");
    if (l.kind === "h") {
        size = Math.round(look.size * heads[l.level - 1]);
        base.push("font-size:" + size + "px", "font-weight:" + (l.level === 1 ? 700 : 600));
    }
    if (l.kind === "foot") {
        size = look.small;
        base.push("font-size:" + size + "px", "color:" + look.muted);
    }
    if (l.kind === "task" && l.done)
        base.push("text-decoration:line-through", "color:" + look.muted);
    // What a span sizes from the text's size follows its line's
    const body = spans(l, chars(l, all, sel, hush, look), 0, l.text.length, size === look.size ? look : Object.assign({}, look, { "size": size }));
    return base.length ? "<span style=\"" + base.join(";") + "\">" + body + "</span>" : body;
}

// One line as one paragraph (or one list item)
function paragraph(l, all, sel, hush, look) {
    const n = l.text.length;
    const c = l.callout;
    const card = c && carded(c, sel);
    const shown = l.mark === null || touches(sel, l.mark[0], l.mark[1]);
    const wrap = inner(l, all, sel, hush, look);
    const para = ["margin:0", "white-space:pre-wrap"];
    if (card) {
        const shut = folded(c, look.flipped);
        const last = shut ? l.from === c.from : l.index === c.last;
        para.push("margin-left:" + (look.indent * (l.depth - 1) + look.pad + (l.from === c.from ? look.icon : 0)) + "px", "margin-right:" + look.pad + "px");
        if (l.from === c.from)
            para.push("margin-top:" + look.pad + "px");
        else if (l.index === c.first + 1)
            para.push("margin-top:" + look.air + "px");
        if (last)
            para.push("margin-bottom:" + look.pad + "px");
    } else if (l.kind === "quote")
        para.push("margin-left:" + look.indent * l.depth + "px");
    // Inside its card
    if (l.block)
        para.push("margin-left:" + look.pad + "px", "margin-right:" + look.pad + "px");
    if (l.kind === "hr" && !shown)
        para.push("margin-top:" + look.gap + "px", "margin-bottom:" + look.gap + "px");
    if (l.kind === "li" || l.kind === "task" || l.kind === "ol") {
        // A step a level; the dot and the box are the editor's (decor()). Marks that show (a
        // number always, a bullet under the cursor) hang in that margin, the text where it was
        const x = look.step * (l.level + 1);
        // Hidden tabs still reach the editor's tab stops, a step apart from the line's start: the indent takes them back
        const tabs = look.step * (l.text.slice(0, l.lead).split("\t").length - 1);
        para.push("margin-left:" + x + "px");
        if (shown || tabs > 0)
            para.push("text-indent:-" + Math.min(x, tabs + (shown ? Math.round(look.width(l.text.slice(l.lead, l.prefix - l.from))) : 0)) + "px");
    }
    // The room of its picture under the line, a title's air above it
    if (room(l, all, hush, look) > 0)
        para.push("margin-bottom:" + (room(l, all, hush, look) + look.air) + "px");
    // An empty paragraph Qt keeps (it drops a bare <p></p>), without the <br>'s character
    return n === 0 ? "<p style=\"-qt-paragraph-type:empty;" + para.filter(p => p.startsWith("margin")).join(";") + "\"><br/></p>" : "<p style=\"" + para.join(";") + "\">" + wrap + "</p>";
}

// A table away from the cursor, as Qt's grid, and the line after it. Every source character
// keeps its place: Qt's table puts a character of its own before each cell and after its last
// one, which take the places of the newline before each row, of the pipes between cells and of
// the newline after the table (at the end of the text, of the last row's last character). The
// outer pipes and the delimiter row stay in their cells, hidden; the delimiter row is the
// header's rule. As wide as the text, so the editor knows where its header's tint goes. The
// line after the table fills the paragraph Qt always opens after one
function grid(t, all, sel, hush, look) {
    // Room above and below it: Qt lays an empty line just before a table under it, and gives the one after it no height
    let out = "<table border=\"1\" cellspacing=\"0\" cellpadding=\"0\" width=\"100%\" style=\"border-collapse:collapse;border-color:" + look.rule + ";margin-top:" + look.table + "px;margin-bottom:" + look.table + "px\">";
    for (let r = t.first; r <= t.last; r++) {
        const l = all[r];
        const ch = chars(l, all, sel, hush, look);
        const cut = pipes(l.text);
        for (const p of [cut.lead, cut.trail])
            if (p >= 0)
                ch.hide[p] = true;
        if (l.kind === "delim")
            ch.hide.fill(true);
        const starts = [r === 0 ? 1 : 0].concat(cut.inner.map(p => p + 1));
        const ends = cut.inner.concat([r === all.length - 1 ? l.text.length - 1 : l.text.length]);
        // The hidden delimiter row's last cell ends at the grid's right edge, for the header's tint
        const align = c => l.kind === "delim" ? c === t.cols - 1 ? "right" : "" : t.align[c];
        out += "<tr>" + starts.map((a, c) => "<td" + (align(c) ? " align=\"" + align(c) + "\"" : "") + " style=\"white-space:pre-wrap;padding:" + (l.kind === "delim" ? "0" : look.cellY + "px " + look.cellX + "px")
                                    + (r === t.first ? ";font-weight:600" : "") + "\">" + spans(l, ch, a, ends[c], look) + "</td>").join("") + "</tr>";
    }
    return out + "</table>" + (all[t.last + 1] ? inner(all[t.last + 1], all, sel, hush, look) : "");
}

// The whole text as Qt rich text, one paragraph a line (a table a grid), for a selection
// { from, to }. look: sizes() and { size (px), mono (font family), faint (a mark's ink), muted
// (a done task's, a footnote's), accent, mark (a
// highlight's background), rule (a table's lines), hues (an accent slot's ink, for callouts),
// width (a function: a string's width in the text's font, px), paints ({ lang + "\n" + code:
// bat's spans per line }), flipped (the callouts turned from their fold), base (the note's
// folder, "" for a copied note), shapes ({ a picture's url: its height, once loaded }) }
function html(text, sel, look) {
    const all = lines(text);
    const hush = comments(String(text ?? ""), all);
    let out = "";
    for (let n = 0; n < all.length; n++) {
        const t = all[n].table;
        if (t && t.fits && !touches(sel, t.from, t.to)) {
            out += grid(t, all, sel, hush, look);
            n = t.last + 1;
        } else
            out += paragraph(all[n], all, sel, hush, look);
    }
    return out;
}

// What the editor draws under and over the text, in source positions (from, to): a fenced
// block's card (lang to label it, "" while its fences show; peak, its first line's end), a
// callout's card (icon, hue, title when it has none of its own, tail where its chevron goes,
// fold: "" or the state it shows, "-" folded, "+" open, key for flipped), a quote's bars (depth),
// a rule, a grid's header (from in its row, to in the delimiter's, edge at that row's end), the short rule over the
// footnotes under an empty line, a bullet's dot and a task's box (at the item's text; done), the chip under a
// code span or a #tag (style: "code", "pill"), a picture embedded alone on its line (url, drawn under it)
function decor(text, sel, look) {
    const out = [];
    const all = lines(text);
    const hush = comments(String(text ?? ""), all);
    for (const l of all) {
        const c = l.callout, t = l.table;
        const card = c && carded(c, sel);
        const shut = card && folded(c, look.flipped);
        if (l.kind === "fence" && l.block.from === l.from)
            out.push({ "kind": "code", "from": l.from, "to": l.block.to, "lang": touches(sel, l.block.from, l.block.to) ? "" : l.block.lang, "peak": l.block.code.length > 0 ? all[l.index + 1].to : -1 });
        else if (card && l.from === c.from) {
            const kind = calloutOf(c.type);
            out.push({ "kind": "callout", "from": c.from, "to": shut ? l.to : c.to, "head": c.head, "tail": l.to, "icon": kind.icon, "hue": kind.hue,
                       "title": c.titled ? "" : c.word[0].toUpperCase() + c.word.slice(1), "fold": c.fold === "" ? "" : shut ? "-" : "+", "key": c.key });
        } else if (l.kind === "quote" && !card)
            out.push({ "kind": "quote", "from": l.from, "to": l.to, "depth": l.depth });
        else if (l.kind === "hr" && !touches(sel, l.from, l.to))
            out.push({ "kind": "rule", "from": l.from, "to": l.to });
        else if (t && t.fits && l.from === t.from && !touches(sel, t.from, t.to))
            out.push({ "kind": "table", "from": t.from + 1, "to": all[t.first + 1].from, "edge": all[t.first + 1].to });
        else if (l.kind === "foot" && l.index > 0 && all[l.index - 1].text.trim() === "")
            out.push({ "kind": "foot", "from": l.from, "to": l.to });
        else if ((l.kind === "li" || l.kind === "task") && !touches(sel, l.mark[0], l.mark[1]))
            out.push({ "kind": l.kind === "task" ? "box" : "dot", "from": l.prefix, "to": l.prefix, "done": l.done });
        else if (embed(l, look.base ?? "", all, hush) !== "")
            out.push({ "kind": "image", "from": l.from, "to": l.to, "url": embed(l, look.base ?? "", all, hush) });
        // Nothing inline in code, nor in a folded callout's hidden lines
        if (l.block || shut && l.from !== c.from)
            continue;
        const quiet = hush.filter(([a, b]) => a <= l.to && l.from <= b).map(([a, b]) => [a - l.from, b - l.from]);
        for (const n of inline(l.text, l.prefix - l.from, quiet))
            if (n.style === "code" || n.style === "kbd" || n.style === "pill")
                out.push({ "kind": "chip", "from": l.from + n.from, "to": l.from + n.to, "style": n.style === "pill" ? "pill" : "code" });
    }
    return out;
}

// Qt's text read back after a key, as the source: the text shown (`seen`, read right after it was
// set) and the text now differ only where the key went; the rest is taken from the source, which
// a grid shows with characters of Qt's own in its pipes' and newlines' places
function merge(src, seen, now) {
    if (now === seen)
        return src;
    if (seen.length !== src.length)
        return now.replace(/[\ufdd0\ufdd1]/g, "");
    let a = 0, b = 0;
    while (a < seen.length && a < now.length && seen[a] === now[a])
        a++;
    while (b < seen.length - a && b < now.length - a && seen[seen.length - 1 - b] === now[now.length - 1 - b])
        b++;
    return src.slice(0, a) + now.slice(a, now.length - b).replace(/[\ufdd0\ufdd1]/g, "") + src.slice(src.length - b);
}
