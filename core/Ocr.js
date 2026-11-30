.pragma library

.import "Catalogue.js" as Catalogue
.import "Detect.js" as Detect

// The text in a picture, laid over it where it is drawn (ui/LiveText.qml): which rows are read,
// tesseract's fixed argv, its TSV answer turned into words and lines in reading order, where a
// word box lands on the picture as drawn, which word the pointer is on or nearest to, and the
// text and highlight of a selection. Pure functions so gjs tests cover them; run/Ocr.qml runs
// tesseract, only for the selected row. Also here: the links, addresses and phone numbers among
// the words (entities), and the words a search finds (matches).

// What one read takes or keeps at most: the picture's bytes, tesseract's answer, the words laid
// out, how long it may run, how many pictures' words stay in memory, and the least confidence
// (0-100) a word needs: under it tesseract mostly saw texture, not text
const most = { "file": 26214400, "answer": 2097152, "words": 3000, "ms": 20000, "kept": 8, "conf": 30 };

// The picture formats tesseract (leptonica) reads, by extension and by the mime's second half,
// and the extension its private copy takes
const formats = { "png": "png", "jpg": "jpg", "jpeg": "jpg", "webp": "webp", "bmp": "bmp", "gif": "gif", "tif": "tif", "tiff": "tif", "pnm": "pnm" };

function key(tab, id, path) {
    return [tab, id, path].join("|");
}

// The tab and the row's id (as text) a key was made for
function owner(k) {
    return String(k).split("|", 2);
}

// What to read for the current row of a tab ("shelf", "clip", "" for made-up rows): { key, id,
// path } for a shelf picture, { key, id, path: "", ext } for a copied one whose bytes the row
// holds (its src), null for anything else. A held secret's row (negative id, never a picture),
// a vanished file and a picture too large are never read.
function wants(tab, row) {
    if (!row || row.kind !== "image" || row.missing === true)
        return null;
    if (tab === "shelf") {
        const path = String(row.path ?? "");
        const ext = formats[Catalogue.extOf(String(row.name || path)).toLowerCase()];
        return path.startsWith("/") && ext && !(row.size > most.file) ? { "key": key(tab, row.id, path), "id": row.id, "path": path } : null;
    }
    const src = String(row.src ?? "");
    const cut = src.indexOf(";base64,");
    if (tab !== "clip" || !(row.id >= 0) || !src.startsWith("data:image/") || cut < 0 || src.length > most.file * 4 / 3)
        return null;
    const ext = formats[src.slice(11, cut).toLowerCase()];
    return ext ? { "key": key(tab, row.id, ""), "id": row.id, "path": "", "ext": ext } : null;
}

// The base64 of a copied picture, out of its row's src
function payload(src) {
    const s = String(src ?? "");
    const cut = s.indexOf(";base64,");
    return cut < 0 ? "" : s.slice(cut + 8);
}

// The name of a copied picture's private file: says nothing of the picture
function tempName(stamp, n, ext) {
    return "ocr-" + String(stamp).replace(/\D/g, "") + "-" + Math.floor(n) + "." + (formats[ext] ?? "png");
}

// tesseract PICTURE stdout -l fra+eng tsv: one line per box, words with their place, in the
// languages the "Text" action reads too (Catalogue.langs)
function argv(path, langs) {
    return ["tesseract", Catalogue.safe(path), "stdout", "-l", Catalogue.langs(langs), "tsv"];
}

// tesseract's TSV (level, page, block, par, line, word, left, top, width, height, conf, text)
// as { width, height, words: [{ x, y, w, h, text, line }], lines: [{ from, to, x, y, w, h,
// block }] }: the page's size in the picture's own pixels, its words in reading order, and
// each line's first and last word and box. Only the first page; empty and unsure words are left out.
function parse(tsv) {
    const scan = { "width": 0, "height": 0, "words": [], "lines": [] };
    let last = "";
    for (const row of String(tsv ?? "").split("\n")) {
        const f = row.split("\t");
        if (f.length < 12 || f[1] !== "1")
            continue;
        const x = Number(f[6]), y = Number(f[7]), w = Number(f[8]), h = Number(f[9]);
        if (f[0] === "1") {
            scan.width = w;
            scan.height = h;
            continue;
        }
        const text = f.slice(11).join(" ").trim();
        if (f[0] !== "5" || text === "" || !(w > 0) || !(h > 0) || !(x >= 0) || !(y >= 0) || Number(f[10]) < most.conf)
            continue;
        if (scan.words.length >= most.words)
            break;
        const id = f[2] + "." + f[3] + "." + f[4];
        const n = scan.words.length;
        if (id !== last) {
            last = id;
            scan.lines.push({ "from": n, "to": n, "x": x, "y": y, "w": w, "h": h, "block": f[2] });
        } else {
            const l = scan.lines[scan.lines.length - 1];
            const right = Math.max(l.x + l.w, x + w), bottom = Math.max(l.y + l.h, y + h);
            l.x = Math.min(l.x, x);
            l.y = Math.min(l.y, y);
            l.w = right - l.x;
            l.h = bottom - l.y;
            l.to = n;
        }
        scan.words.push({ "x": x, "y": y, "w": w, "h": h, "text": text, "line": scan.lines.length - 1 });
    }
    // No page line: the words' own extent, so they still land somewhere sensible
    if (!(scan.width > 0) || !(scan.height > 0)) {
        scan.width = scan.words.reduce((m, o) => Math.max(m, o.x + o.w), 0);
        scan.height = scan.words.reduce((m, o) => Math.max(m, o.y + o.h), 0);
    }
    return scan;
}

// --- the picture as drawn ----------------------------------------------------------------
// Where a page of pw x ph sits in a view of vw x vh that shows it whole (PreserveAspectFit):
// { x, y, w, h, scale }, centred, the bands beside or above it left out
function fit(pw, ph, vw, vh) {
    if (!(pw > 0) || !(ph > 0) || !(vw > 0) || !(vh > 0))
        return { "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0 };
    const scale = Math.min(vw / pw, vh / ph);
    return { "x": (vw - pw * scale) / 2, "y": (vh - ph * scale) / 2, "w": pw * scale, "h": ph * scale, "scale": scale };
}

// A box of the page, in the view
function place(box, at) {
    return { "x": at.x + box.x * at.scale, "y": at.y + box.y * at.scale, "w": box.w * at.scale, "h": box.h * at.scale };
}

// A point of the view, on the page
function toPage(x, y, at) {
    return at.scale > 0 ? { "x": (x - at.x) / at.scale, "y": (y - at.y) / at.scale } : { "x": -1, "y": -1 };
}

// --- the pointer -------------------------------------------------------------------------
// The word nearest to a point of the page, -1 when there is none. A word's own line counts
// three times more than its place along it: beside a short line, that line's last word wins
// over a closer word of the line under it.
function near(scan, px, py) {
    let best = -1, least = Infinity;
    scan.words.forEach((o, i) => {
        const dx = Math.max(o.x - px, 0, px - o.x - o.w), dy = Math.max(o.y - py, 0, py - o.y - o.h) * 3;
        const d = dx * dx + dy * dy;
        if (d < least) {
            least = d;
            best = i;
        }
    });
    return best;
}

// The word under a point, its box grown by slack on every side; -1 when the point is on none
function wordAt(scan, px, py, slack) {
    const i = near(scan, px, py);
    const o = scan.words[i];
    return o && px >= o.x - slack && px <= o.x + o.w + slack && py >= o.y - slack && py <= o.y + o.h + slack ? i : -1;
}

// The first and last word of word i's block: the lines around its own that tesseract put in
// the same block
function blockOf(scan, i) {
    const at = scan.words[i]?.line;
    if (at === undefined)
        return [-1, -1];
    let a = at, b = at;
    while (a > 0 && scan.lines[a - 1].block === scan.lines[at].block)
        a--;
    while (b < scan.lines.length - 1 && scan.lines[b + 1].block === scan.lines[at].block)
        b++;
    return [scan.lines[a].from, scan.lines[b].to];
}

// How many blocks the words make
function blocks(scan) {
    return scan.lines.filter((l, i) => i === 0 || l.block !== scan.lines[i - 1].block).length;
}

// --- a selection: two word indices, in any order -----------------------------------------
// [first, last], null when nothing is selected
function range(scan, a, b) {
    const n = scan ? scan.words.length : 0;
    return n === 0 || !(a >= 0) || !(b >= 0) ? null : [Math.min(a, b, n - 1), Math.min(Math.max(a, b), n - 1)];
}

// Its text: a space between two words of a line, a new line for each line of the picture, an
// empty line between two blocks
// lead and trail: how many characters the selection leaves out of its first word's start
// and of its last word's end (0, or nothing given: whole words)
function text(scan, lo, hi, lead, trail) {
    let out = "";
    for (let i = Math.max(0, lo); i <= hi && i < scan.words.length; i++) {
        const o = scan.words[i], before = scan.words[i - 1];
        if (out !== "")
            out += o.line === before.line ? " " : scan.lines[o.line].block === scan.lines[before.line].block ? "\n" : "\n\n";
        out += o.text.slice(i === lo ? lead || 0 : 0, o.text.length - (i === hi ? trail || 0 : 0));
    }
    return lead || trail ? out.trim() : out;
}

// Where a point of the page falls in the text: { word, at }, the nearest word and how many of
// its characters lie before the point. tesseract places words, not letters: a word's letters
// are taken as equally wide, which is close enough to cut a word where the pointer is.
function caret(scan, px, py) {
    const word = near(scan, px, py), o = scan.words[word];
    if (!o)
        return { "word": -1, "at": 0 };
    const n = o.text.length;
    return { "word": word, "at": Math.max(0, Math.min(n, Math.round((px - o.x) / o.w * n))) };
}

// The selection between two carets, in any order: { lo, hi, lead, trail } as text() takes them
function span(scan, a, b) {
    const first = a.word < b.word || (a.word === b.word && a.at <= b.at) ? a : b, last = first === a ? b : a;
    return { "lo": first.word, "hi": last.word, "lead": first.at, "trail": scan.words[last.word].text.length - last.at };
}

function all(scan) {
    return text(scan, 0, scan.words.length - 1);
}

// What a line shows of the selection, on the page: one box from its first selected word to its
// last, as tall as the line; null when the selection does not reach it
function mark(scan, line, lo, hi, lead, trail) {
    const from = Math.max(line.from, lo), to = Math.min(line.to, hi);
    if (from > to)
        return null;
    const a = scan.words[from], b = scan.words[to];
    // A word cut by the selection gives the share of its width its kept letters take
    const left = a.x + (from === lo && lead ? a.w * lead / a.text.length : 0);
    const right = b.x + b.w - (to === hi && trail ? b.w * trail / b.text.length : 0);
    return { "x": left, "y": line.y, "w": Math.max(0, right - left), "h": line.h };
}

// --- what the words hold -----------------------------------------------------------------
// A word without the punctuation a sentence puts around it: an opening bracket or quote, a
// closing one, a full stop. A closing parenthesis stays when the word opens it itself (a
// link's path may hold a pair).
function bare(word) {
    let s = String(word).replace(/^[(\[<"'«“]+/, "");
    for (;;) {
        let cut = s.replace(/[.,;:!?"'»”>\]]+$/, "");
        if (cut.endsWith(")") && cut.split(")").length > cut.split("(").length)
            cut = cut.slice(0, -1);
        if (cut === s)
            return s;
        s = cut;
    }
}

// The endings a link without http:// may have. Any ending would turn "notes.md", or two
// sentences read without their space ("done.It"), into a link.
// shortcut: a bare domain of another ending needs its http:// or www. to count, add endings here when one is missed
const endings = ["com", "org", "net", "edu", "gov", "io", "dev", "app", "fr", "de", "uk", "es", "nl", "ch", "ca", "eu", "info", "co"];

// The address a word opens, "" when it is no link: http or https, a dotted host of plain
// letters, digits and hyphens, and only the characters a URL may hold after it. A misread
// character, a host without a dot or a user@host makes it no link: nothing half-read opens.
function linkOf(word) {
    const m = /^(https?:\/\/)?((?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+)([a-z]{2,})(?::\d{1,5})?(?:[\/?#][a-z0-9\-._~:\/?#\[\]@!$&'()*+,;=%]*)?$/i.exec(word);
    if (!m)
        return "";
    if (m[1])
        return word;
    return /^www\.[^.]+\./i.test(m[2]) || endings.includes(m[3]) ? "https://" + word : "";
}

// The links, e-mail addresses and phone numbers among the words, in reading order: [{ kind:
// "link" | "email" | "phone", from, to, value }], from and to its first and last word, value
// what opens or is copied (a link with its https://, an address without mailto:). A link or an
// address is one word; a phone number may be several words of one line.
function entities(scan) {
    const out = [];
    // A word of a phone number; a decimal ("0.50") and a date ("01.02.2024") are digits too, and are not
    const digits = t => /^[+(]?\d[\d().-]*$/.test(t) && !/^\d+\.\d+\.?$/.test(t) && !/^\d{1,2}([.\/-])\d{1,2}\1\d{2,4}\.?$/.test(t);
    const open = t => t.replace(/[,;:!?]$/, "");
    for (const line of scan?.lines ?? []) {
        for (let i = line.from; i <= line.to; i++) {
            const raw = scan.words[i].text, word = bare(raw);
            if (digits(open(raw))) {
                // The longest run of digit words from here that reads as a phone number
                // (Detect.kind), 15 digits at most; a word that ends a clause ends the run
                let last = i;
                const count = to => scan.words.slice(i, to + 1).map(o => o.text).join("").replace(/\D/g, "").length;
                while (last < line.to && digits(scan.words[last].text) && digits(open(scan.words[last + 1].text)) && count(last + 1) <= 15)
                    last++;
                for (let to = last; to >= i; to--) {
                    const value = scan.words.slice(i, to + 1).map(o => o.text).join(" ").replace(/[.,;:!?-]+$/, "");
                    if (Detect.kind(value) === "phone") {
                        out.push({ "kind": "phone", "from": i, "to": to, "value": value });
                        i = to;
                        break;
                    }
                }
                continue;
            }
            const link = linkOf(word);
            if (link !== "")
                out.push({ "kind": "link", "from": i, "to": i, "value": link });
            else if (Detect.kind(word) === "email")
                out.push({ "kind": "email", "from": i, "to": i, "value": word.replace(/^mailto:/i, "") });
            else if (/^(?:https?:|www\.)/i.test(word))
                // A link cut at a space: the word after it is its other half, never a link of its own
                i++;
        }
    }
    return out;
}

// The entity that is exactly the selection [lo, hi], null when there is none
function entityOf(list, lo, hi) {
    return list.find(e => e.from === lo && e.to === hi) ?? null;
}

// The entity word i belongs to, null for none
function entityAt(list, i) {
    return list.find(e => i >= e.from && i <= e.to) ?? null;
}

// Lower case, accents off: "Été" is found by "ete"
function fold(s) {
    return String(s ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
}

// The words a search finds, by index: those that hold any of the typed words, case and
// accents aside
function matches(scan, query) {
    const terms = fold(query).split(/\s+/).filter(t => t !== "");
    if (!scan || terms.length === 0)
        return [];
    return scan.words.map((o, i) => terms.some(t => fold(o.text).includes(t)) ? i : -1).filter(i => i >= 0);
}

// Lets a kept value go (the LRU is Peek.js's)
function forget(cache, k) {
    if (!(k in cache.values))
        return;
    cache.keys.splice(cache.keys.indexOf(k), 1);
    delete cache.values[k];
}
