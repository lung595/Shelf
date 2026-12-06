.pragma library

.import "Catalogue.js" as Catalogue
.import "Detect.js" as Detect
.import "Lang.js" as Lang

// The text in a picture, laid over it where it is drawn (ui/LiveText.qml): which rows are read,
// tesseract's fixed argv, its TSV answer turned into words and lines in reading order, where a
// word box lands on the picture as drawn, which word the pointer is on or nearest to, and the
// text and highlight of a selection. Pure functions so gjs tests cover them; run/Ocr.qml runs
// tesseract, only for the selected row. Also here: the noise tesseract reads beside the text
// and how it is left out (clean), each paragraph's lines made one aligned silhouette (shape,
// outline), the carets of a selection, where its bubble, a QR code's chip and the Text button
// stand (float, beside, corner), the links, addresses, phone
// numbers, dates and postal addresses among the words (entities), the QR codes zbarimg finds
// (codes), and the words a search finds (matches). First of all, which languages a picture is
// read in: the script tesseract's OSD names, and the packs that script needs (pick).

// What one read takes or keeps at most: the picture's bytes, tesseract's answer, the words laid
// out, how long it may run, how many pictures' words stay in memory, and the least confidence
// (0-100) a word, a line (its median) and a block (its median) need: under it tesseract mostly
// saw texture, an icon or blurred text behind a window, not text. Then the height in pixels
// under which words are small enough to read the picture again, larger (enlarge), and the
// longest side that larger picture may have. Then the QR codes of one
// picture, a code's payload, zbarimg's answer, and the characters a web search or a
// translation takes.
const most = { "file": 26214400, "answer": 2097152, "words": 3000, "ms": 20000, "kept": 8, "conf": 50, "line": 70, "block": 65, "small": 14, "side": 6000,
    "codes": 8, "code": 4096, "codeAnswer": 65536, "query": 300, "translate": 5000 };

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
// languages pick() chose (Catalogue.langs keeps anything odd out). psm, tesseract's page mode
// when it is not its own: 11 looks for text anywhere rather than for a page of paragraphs (the
// second read of a screenshot), 5 reads one block of vertical text (upright)
function argv(path, langs, psm) {
    return ["tesseract", Catalogue.safe(path), "stdout", "-l", Catalogue.langs(langs)].concat(psm === 5 || psm === 11 ? ["--psm", String(psm)] : [], ["tsv"]);
}

// --- which languages -------------------------------------------------------------------------
// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// tesseract's languages by the script OSD names (script): [the packs Live Text offers for it,
// the other packs of that script], as tesseract's codes; and what the Text button and the
// Tools page call it. Vietnamese is no script of its own: Live Text tells it by its words
// (lacking). Only the scripts OSD's own pack knows are here: a script it never names (Khmer,
// Georgian...) could not be told.
const scripts = {
    "Latin": ["", "afr aze bos bre cat ceb ces cos cym dan deu eng enm epo est eus fao fil fin fra frm fry gla gle glg hat hrv hun ind isl ita ita_old "
              + "jav kmr lat lav lit ltz mlt mri msa nld nor oci pol por que ron slk slv spa spa_old sqi srp_latn sun swa swe ton tur uzb vie yor"],
    "Vietnamese": ["vie", ""],
    "Japanese": ["jpn jpn_vert", ""],
    "Han": ["chi_sim chi_tra", "chi_sim_vert chi_tra_vert"],
    "Korean": ["kor", "kor_vert"],
    "Cyrillic": ["rus", "ukr bel bul mkd srp kaz kir mon tat tgk uzb_cyrl aze_cyrl"],
    "Greek": ["ell", "grc"],
    "Arabic": ["ara", "fas urd pus snd uig"],
    "Hebrew": ["heb", "yid"],
    "Devanagari": ["hin", "mar nep san"],
    "Bengali": ["ben", "asm"],
    "Thai": ["tha", ""],
    "Tamil": ["tam", ""],
    "Telugu": ["tel", ""],
    "Kannada": ["kan", ""],
    "Malayalam": ["mal", ""],
    "Fraktur": ["frk", ""]
};
const scriptNames = {
    "Vietnamese": tr("Vietnamese"), "Japanese": tr("Japanese"), "Han": tr("Chinese"), "Korean": tr("Korean"), "Cyrillic": tr("Cyrillic"), "Greek": tr("Greek"),
    "Arabic": tr("Arabic"), "Hebrew": tr("Hebrew"), "Devanagari": tr("Devanagari"), "Bengali": tr("Bengali"), "Thai": tr("Thai"), "Tamil": tr("Tamil"),
    "Telugu": tr("Telugu"), "Kannada": tr("Kannada"), "Malayalam": tr("Malayalam"), "Fraktur": tr("Fraktur")
};

// tesseract PICTURE stdout --psm 0: which script the picture's text is in, from the script
// detection's pack (osd), before the words are read. It fails (exit 1) on too few letters.
function osdArgv(path) {
    return ["tesseract", Catalogue.safe(path), "stdout", "--psm", "0"];
}

// The script OSD's answer names ("Latin", "Japanese", "Han", "Korean", "Cyrillic"...), "" for
// none; OSD's own name for Korean, Hangul, is called Korean here
function script(out) {
    const name = /^Script: ([A-Za-z_]+)\s*$/m.exec(String(out ?? ""))?.[1] ?? "";
    return name === "Hangul" ? "Korean" : name === "Hiragana" || name === "Katakana" ? "Japanese" : name;
}

// The languages a picture is read in, as -l takes them, and the packs it lacks: { langs, need }.
// script: what OSD named, "" where OSD is not installed or could not tell; own: the user's
// languages (Catalogue.own), those of them that are there; installed: the codes `tesseract
// --list-langs` gave, [] when it listed none (an old tesseract: own alone is read, as before).
// Latin letters, or no script known: own, and Vietnamese's pack when it is there, as Live Text
// offered it; not every Latin pack there, each of which slows every read by a tenth. Another
// script: only its own packs that are there, as the user's would slow the read for nothing
// (jpn reads a screenshot's Latin words as well); with none there, own, which still finds what
// is in Latin letters, and need names that script's packs.
function pick(script, own, installed) {
    const typed = Catalogue.langs(own).split("+"), group = scripts[script];
    const found = typed.filter(c => installed.length === 0 || installed.includes(c)), mine = found.length > 0 ? found : typed;
    const join = list => list.filter((c, i) => list.indexOf(c) === i).join("+");
    if (!group || script === "Latin" || script === "Vietnamese")
        return { "langs": join(mine.concat(scripts.Vietnamese[0].split(" ").filter(c => installed.includes(c)))), "need": [] };
    const there = (group[0] + " " + group[1]).split(" ").filter(c => installed.includes(c));
    return there.length > 0 ? { "langs": join(there), "need": [] } : { "langs": join(mine), "need": installed.length > 0 ? group[0].split(" ") : [] };
}

// The packs of every other script that are there, for a picture no script was told for and
// whose read went wrong (doubtful, or OSD found too few letters to tell); "" for none
function others(own, installed) {
    const latin = pick("Latin", own, installed).langs.split("+");
    return installed.filter(c => c !== "osd" && !latin.includes(c) && Object.keys(scripts).some(k => k !== "Latin" && (scripts[k][0] + " " + scripts[k][1]).split(" ").includes(c))).join("+");
}

// Whether a read went wrong for want of the right language: tesseract saw letters it was
// unsure of, 20 at least (a script it has no pack for reads as long unsure words:
// "BUSZABDESUZALTRE" for a line of kana), and less than half of its words were kept. A photo
// without text reads a few short scraps instead, and a clean page keeps nearly all.
function doubtful(raw, kept) {
    const lost = raw.words.filter(o => (o.conf ?? 100) < most.conf).reduce((n, o) => n + alnum(o.text), 0);
    return lost >= 20 && kept.words.length * 2 < raw.words.length;
}

// What a read in Latin letters shows it lacked: { script, packs } for the Text button to offer,
// null for nothing. A paragraph of Vietnamese words (core/Lang.js; a screenshot may hold others
// in English) where tesseract has no Vietnamese; a read gone wrong (doubtful) where it has no
// script detection either, which would tell the script to offer. installed: as pick() takes
// it; [] says nothing, so nothing is offered.
function lacking(raw, kept, installed) {
    if (installed.length === 0)
        return null;
    if (!installed.includes("vie") && all(kept).split(/\n\n+/).some(Lang.vietnamese))
        return { "script": "Vietnamese", "packs": ["vie"] };
    return !installed.includes("osd") && doubtful(raw, kept) ? { "script": "", "packs": ["osd"] } : null;
}

// What a script is called, in English (the face translates it): Japanese, Chinese, Cyrillic...
function scriptName(name) {
    return scriptNames[name] ?? String(name ?? "");
}

// --- small text: a second read -------------------------------------------------------------
// tesseract reads letters of 20 to 40 pixels well and letters under 14 badly: a screenshot's
// 9 px labels come out as half their words and a few icons. How many times larger a picture
// must be drawn for a second read: 1 for none, else 2 or 3, so the lower quarter of the words
// tesseract was sure of comes near 30 pixels tall, and never a picture over 6000 pixels wide
// or tall (tesseract's time and memory grow with it).
function enlarge(scan) {
    const sure = scan.words.filter(o => (o.conf ?? 100) >= most.conf);
    const tall = (sure.length > 0 ? sure : scan.words).map(o => o.h).sort((a, b) => a - b);
    const low = tall[Math.floor(tall.length / 4)] ?? 0;
    if (!(low > 0) || low >= most.small)
        return 1;
    let k = Math.max(2, Math.min(3, Math.round(30 / low)));
    while (k > 1 && Math.max(scan.width, scan.height) * k > most.side)
        k--;
    return k;
}

// ffmpeg PICTURE -> COPY, k times larger, smoothly (lanczos): its first frame only, as a PNG
// shortcut: a picture named with "%d" reads as an image sequence and fails, the first read then stands
function enlargeArgv(path, copy, k) {
    const n = Math.max(2, Math.min(3, Math.round(k)));
    return ["ffmpeg", "-nostdin", "-y", "-v", "error", "-i", Catalogue.safe(path), "-frames:v", "1", "-vf", "scale=iw*" + n + ":ih*" + n + ":flags=lanczos", Catalogue.safe(copy)];
}

// What was read in a picture drawn k times larger, in the picture's own pixels again
function shrunk(scan, k) {
    const box = o => Object.assign({}, o, { "x": o.x / k, "y": o.y / k, "w": o.w / k, "h": o.h / k });
    return { "width": scan.width / k, "height": scan.height / k, "words": scan.words.map(box), "lines": scan.lines.map(box) };
}

// Two reads of one picture, both cleaned, as one: the read that kept more words (the first
// when even), then the lines of the other that lie where it has none (a label only one of
// the two reads made out), each in a block of its own kind, after all the rest
function both(a, b) {
    const base = b.words.length > a.words.length ? b : a, more = base === a ? b : a;
    const out = { "width": base.width, "height": base.height, "words": base.words.slice(), "lines": base.lines.slice() };
    for (const l of more.lines) {
        if (base.lines.some(o => meet(o, l)))
            continue;
        const from = out.words.length;
        out.lines.push(Object.assign({}, l, { "from": from, "to": from + l.to - l.from, "block": "+" + l.block }));
        more.words.slice(l.from, l.to + 1).forEach(o => out.words.push(Object.assign({}, o, { "line": out.lines.length - 1 })));
    }
    return out;
}

// --- vertical text ---------------------------------------------------------------------------
// Japanese, Chinese and Korean are also written in columns, read from the right-hand one to
// the left. tesseract's page mode cuts such columns into short rows of a letter or two, out of
// order; its mode for one block of vertical text (argv's psm 5) reads them whole. Whether a
// read in languages that hold a vertical pack (jpn_vert, chi_sim_vert...) stands in columns:
// its lines more than twice as tall as wide hold more letters than those more than twice as
// wide as tall. A label or a line of kana stands across.
function upright(scan, langs) {
    if (!/_vert(\+|$)/.test(String(langs ?? "")))
        return false;
    let up = 0, across = 0;
    for (const l of scan.lines) {
        const n = alnum(scan.words.slice(l.from, l.to + 1).map(o => o.text).join(""));
        if (l.h > l.w * 2)
            up += n;
        else if (l.w > l.h * 2)
            across += n;
    }
    return up > across;
}

// A box of a picture of width wide, turned a quarter to the left: what stood at its right
// edge is at the top
function turnBox(box, wide) {
    return Object.assign({}, box, { "x": box.y, "y": wide - box.x - box.w, "w": box.h, "h": box.w });
}

// A read in columns (argv's psm 5), turned a quarter to the left: each column becomes a line,
// its top letter first, the right-hand column the first line. So clean(), shape(), the text,
// the carets and the selection work on it as on lines across. The page keeps its size; turned
// says its words are turned, and place() and toPage() turn them back on the picture.
function turn(scan) {
    return { "width": scan.width, "height": scan.height, "turned": true, "words": scan.words.map(o => turnBox(o, scan.width)), "lines": scan.lines.map(l => turnBox(l, scan.width)) };
}

// tesseract's TSV (level, page, block, par, line, word, left, top, width, height, conf, text)
// as { width, height, words: [{ x, y, w, h, text, line, conf }], lines: [{ from, to, x, y, w,
// h, block }] }: the page's size in the picture's own pixels, its words in reading order with
// how sure tesseract is of each, and each line's first and last word and box. Only the first
// page; empty words are left out, unsure ones are clean()'s to judge.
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
        if (f[0] !== "5" || text === "" || !(w > 0) || !(h > 0) || !(x >= 0) || !(y >= 0) || !(Number(f[10]) >= 0))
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
        scan.words.push({ "x": x, "y": y, "w": w, "h": h, "text": text, "line": scan.lines.length - 1, "conf": Number(f[10]) });
    }
    // No page line: the words' own extent, so they still land somewhere sensible
    if (!(scan.width > 0) || !(scan.height > 0)) {
        scan.width = scan.words.reduce((m, o) => Math.max(m, o.x + o.w), 0);
        scan.height = scan.words.reduce((m, o) => Math.max(m, o.y + o.h), 0);
    }
    return scan;
}

// --- what tesseract read that is no text ---------------------------------------------------
// How many letters and digits a word holds, in every script tesseract has a pack for: Latin
// with the letters Vietnamese stacks two marks on (U+1E00 to U+1EFF), Greek, Cyrillic and
// the scripts after them up to Georgian and Hangul's jamo, then kana, Han, Hangul and their
// full-width forms. By explicit ranges: the same in gjs and in QML's engine, which knows no \p{L}
function alnum(word) {
    return String(word).replace(/[^0-9A-Za-z\u00c0-\u024f\u0370-\u1fff\u3041-\u30fa\u30fc-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uac00-\ud7af\uf900-\ufaff\uff10-\uff19\uff21-\uff3a\uff41-\uff5a\uff66-\uff9f]/g, "").length;
}

// Kana and Han: Japanese and Chinese write a word in one or two of them, and no space between
// words. dense adds their signs and the full-width forms, which no space parts either.
const kanji = /[\u3041-\u30fa\u30fc-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uff66-\uff9f]/g;
const dense = /[\u3000-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uff00-\uffef]/;

// The middle value of a list of numbers, 0 for none; of two, the smaller when low is set (one
// tall icon beside one word must not become the line's height)
function median(list, low) {
    const s = list.slice().sort((a, b) => a - b), n = s.length;
    return n === 0 ? 0 : n % 2 === 1 ? s[(n - 1) / 2] : low ? s[n / 2 - 1] : (s[n / 2 - 1] + s[n / 2]) / 2;
}

// Too little to be text: fewer than 3 letters or digits ("EO", "x", "|"), unless they are all
// digits ("42") or tesseract is very sure of them. A kana or a Han counts twice: two of them
// make a word (日本)
function slight(words) {
    const letters = words.map(o => o.text).join("");
    return alnum(letters) + (letters.match(kanji) ?? []).length < 3 && !/^\D*\d[\d\W]*$/.test(letters) && Math.max(...words.map(o => o.conf ?? 100)) < 90;
}

// A word that is likely an icon beside a label ("C3 sources.zip", a cloud read as "a" before
// "Proton"): one or two characters in a box about as wide as tall, at an end of its line and
// further from its neighbour than words are from each other (gap, against the line's height
// tall), and either no word a text would have there (not small letters, a number or a list's
// "1." or "a)"), or letters taller than every other word of the line (peak), or one character very
// far from the next. Small letters are those of every alphabet ("ở", "đi", "и"); a kana or a
// Han is never an icon: each is as wide as tall, and one or two of them make a word.
// shortcut: a capital alone at the end of a spaced-out row ("A    first answer") goes too, weigh the gap against the line's other gaps if it is ever missed
function iconic(o, gap, tall, peak) {
    const odd = !/^([a-zà-ɏͰ-῿]+|\d+|[a-z0-9][.)])$/.test(o.text);
    return o.text.length <= 2 && !dense.test(o.text) && o.w >= o.h * 0.6 && o.w <= o.h * 1.6 && gap > tall * 0.6 && (odd || /\D/.test(o.text) && o.h > peak * 1.25 || o.text.length === 1 && gap > tall * 1.5);
}

// How far apart, in line heights, two words of one row may be and still be one line: nearer,
// two lines side by side are joined (two key caps, "Ctrl" and "K"); further, one line is cut
// in two (tesseract reads the rows of two columns as one line each)
const reach = 3;

// Whether line b goes on line a on the same row of the picture: their middles level, b right
// of a and within reach of it
function level(a, b) {
    const h = Math.min(a.h, b.h);
    return Math.abs(a.y + a.h / 2 - b.y - b.h / 2) < h / 2 && b.x >= a.x + a.w - h / 2 && b.x - a.x - a.w < h * reach;
}

// A scan without what is no text, its lines and blocks put right. In this order: a word
// tesseract is unsure of or that holds no letter or digit goes; a word far taller or shorter
// than its line (an icon read as "oO"); each line is cut where two of its words are out of
// reach of each other; an icon read as a short word at an end of a line (iconic); a line
// less than half of whose words are left (a fragment is worse than nothing), whose words are
// unsure in the middle (three Vietnamese words or more need only each word's own floor) or too
// slight to be text; a block tesseract read more junk than words in (blurred text behind a
// window), unsure in the middle (the same for Vietnamese) or too slight. Then what is kept is
// put together: the punctuation tesseract reads as words of its own (" : ", " ? ", a dash)
// comes back between or after the words kept, though it never counts for or against a line;
// the lines of a block that stand in columns or far under each other make a block each; a
// one-line block that goes on the line before it on the same row (level) joins it; and a
// block that is one character alone (an icon read as "Q") goes.
// A new scan, its words and lines numbered again; the scan given is left as it is.
function clean(scan) {
    const words = scan.words, sure = words.map(o => (o.conf ?? 100) >= most.conf), ok = words.map((o, i) => sure[i] && alnum(o.text) > 0);
    const kept = (from, to) => words.slice(from, to + 1).filter((o, k) => ok[from + k]);
    const drop = (from, to) => ok.fill(false, from, to + 1);
    const gap = (i, j) => words[j].x - words[i].x - words[i].w;
    // Three words or more of Vietnamese: a display font reads at ~59 and is text all the same
    const viet = list => list.length >= 3 && Lang.vietnamese(list.map(o => o.text).join(" "));
    // How many of the words from..to could have been text: all but the marks tesseract is sure of
    const read = (from, to) => words.slice(from, to + 1).filter((o, k) => !sure[from + k] || alnum(o.text) > 0).length;
    // The lines, cut where two words read one after the other are out of reach: { lo, hi
    // (all it holds of tesseract's line), from, to (its first and last word kept, -1 for
    // none), start, end (tesseract's own line), tall, block }
    const cuts = [];
    for (const l of scan.lines) {
        const tall = median(kept(l.from, l.to).map(o => o.h), true);
        let cut = null;
        for (let i = l.from; i <= l.to; i++) {
            ok[i] = ok[i] && words[i].h <= tall * 2.2 && words[i].h >= tall * 0.35;
            if (cut === null || gap(i - 1, i) > tall * reach)
                cuts.push(cut = { "lo": i, "hi": i, "from": -1, "to": -1, "start": l.from, "end": l.to, "tall": tall, "block": l.block });
            cut.hi = i;
            if (ok[i]) {
                cut.from = cut.from < 0 ? i : cut.from;
                cut.to = i;
            }
        }
    }
    for (const c of cuts) {
        if (c.to > c.from) {
            const next = ok.indexOf(true, c.from + 1), prev = ok.lastIndexOf(true, c.to - 1);
            const peak = i => Math.max(...kept(c.from, c.to).filter(o => o !== words[i]).map(o => o.h));
            if (iconic(words[c.from], gap(c.from, next), c.tall, peak(c.from))) {
                ok[c.from] = false;
                c.from = next;
            } else if (iconic(words[c.to], gap(prev, c.to), c.tall, peak(c.to))) {
                ok[c.to] = false;
                c.to = prev;
            }
        }
        const left = c.from < 0 ? [] : kept(c.from, c.to);
        if (left.length > 0 && (left.length * 2 < read(c.lo, c.hi) || median(left.map(o => o.conf ?? 100)) < (viet(left) ? most.conf : most.line) || slight(left)))
            drop(c.from, c.to);
    }
    for (let a = 0; a < scan.lines.length;) {
        let b = a;
        while (b + 1 < scan.lines.length && scan.lines[b + 1].block === scan.lines[a].block)
            b++;
        const from = scan.lines[a].from, to = scan.lines[b].to, left = kept(from, to);
        if (left.length * 2 < read(from, to) || median(left.map(o => o.conf ?? 100)) < (viet(left) ? most.conf : most.block) || slight(left))
            drop(from, to);
        a = b + 1;
    }
    // The lines left, each with its words: those kept, and the punctuation among them. A mark
    // stays between two words that stay, what ends a sentence or closes a quote after the
    // last one (。 and 」 too), and an opening quote or a dash before the first; never when it is taller than
    // the words (a bracket-shaped icon), except a sign of Japanese or Chinese (、。「), which
    // jpn boxes as tall as its line. Then each tesseract block's lines by paragraph: a line goes under the line of
    // its block it follows closely (apart), else it starts a block of its own, so the rows of
    // two columns make two blocks, each read from its top to its bottom.
    const mark = (i, c) => !ok[i] && sure[i] && alnum(words[i].text) === 0 && (dense.test(words[i].text) || words[i].h <= c.tall * 1.3);
    const blocks = [];
    let own = [], last = null;
    for (const c of cuts) {
        if (c.from < 0 || kept(c.from, c.to).length === 0)
            continue;
        const list = [];
        if (c.from > c.start && mark(c.from - 1, c) && /^[«“"—–\-「『（【〔〈《]+$/.test(words[c.from - 1].text))
            list.push(c.from - 1);
        for (let i = c.from; i <= c.to; i++)
            if (ok[i] || mark(i, c))
                list.push(i);
        for (let i = c.to + 1; i <= c.end && mark(i, c) && /^[.,;:!?…»”"'’)\]。、，．！？：；」』）】〕〉》]+$/.test(words[i].text); i++)
            list.push(i);
        const row = { "list": list, "box": bounds(kept(c.from, c.to)) };
        if (c.block !== last) {
            last = c.block;
            own = [];
        }
        const under = own.find(b => !apart(b[b.length - 1].box, row.box, c.tall));
        if (under) {
            under.push(row);
        } else {
            own.push([row]);
            blocks.push(own[own.length - 1]);
        }
    }
    const out = { "width": scan.width, "height": scan.height, "words": [], "lines": [] };
    if (scan.turned)
        out.turned = true;
    let before = null;
    blocks.forEach((rows, n) => {
        // A block of one line beside the last line laid: one line with it
        if (rows.length === 1 && before !== null && level(before.box, rows[0].box)) {
            const l = out.lines[out.lines.length - 1];
            before.box = bounds([before.box, rows[0].box]);
            rows[0].list.forEach(i => out.words.push(Object.assign({}, words[i], { "line": out.lines.length - 1 })));
            Object.assign(l, bounds(out.words.slice(l.from)), { "to": out.words.length - 1 });
            return;
        }
        // One character alone; the block after it may still join it away, so it is taken out then
        if (rows.length === 1 && rows[0].list.length === 1 && alnum(words[rows[0].list[0]].text) === 1) {
            const next = blocks[n + 1];
            if (!(next && next.length === 1 && level(rows[0].box, next[0].box)))
                return;
        }
        for (const r of rows) {
            const from = out.words.length;
            out.lines.push(Object.assign({ "from": from, "to": from + r.list.length - 1 }, bounds(r.list.map(i => words[i])), { "block": String(n) }));
            r.list.forEach(i => out.words.push(Object.assign({}, words[i], { "line": out.lines.length - 1 })));
            before = r;
        }
    });
    return out;
}

// --- one aligned shape per paragraph -------------------------------------------------------
// Whether line b starts another paragraph than line a above it: a gap taller than a line
// (tall: the lines' median height, of the letters' own boxes, so the lines of a paragraph
// stand about half of it apart; more, and one shape would fill the empty rows between the
// entries of a list), a line twice as tall or as short (a heading over its text), no overlap
// across (two columns), or b not under a at all
function apart(a, b, tall) {
    return b.y - a.y - a.h > tall || Math.max(a.h, b.h) > Math.min(a.h, b.h) * 2 || b.x >= a.x + a.w || a.x >= b.x + b.w || b.y + b.h / 2 <= a.y + a.h / 2;
}

// Edges closer than slack to their neighbour's take the outermost of them (pick: Math.min for
// left edges, Math.max for right ones), so a paragraph's side is straight, not a jog per line
function snap(edges, slack, pick) {
    for (let a = 0; a < edges.length;) {
        let b = a;
        while (b + 1 < edges.length && Math.abs(edges[b + 1] - edges[b]) < slack)
            b++;
        edges.fill(pick(...edges.slice(a, b + 1)), a, b + 1);
        a = b + 1;
    }
    return edges;
}

// The scan with its blocks: tesseract's (or pdftotext's) blocks cut where a paragraph ends
// (apart), and in each the lines made even. Every line of a block gets the block's median line
// height about its own centre (lines[].y and .h: a line with a "g" is no taller than one
// without); then the lines are joined halfway between them and their sides straightened
// (each starts at its first word with a letter or a digit, so an icon read as a mark before it
// stays out; the two lines of a label share one left edge, only the right one steps), which
// gives blocks[]: { from, to (lines), x, y, w, h, rows: [{ x, y, w, h }] }, one row per line,
// each touching the next, so outline() draws the block as one silhouette. lines[].block
// becomes the block's index, as a string. The scan itself is changed and returned.
function shape(scan) {
    const lines = scan.lines;
    scan.blocks = [];
    let tall = 0;
    lines.forEach((l, i) => {
        const prev = lines[i - 1];
        if (i === 0 || l.block !== prev.block) {
            let b = i;
            while (b + 1 < lines.length && lines[b + 1].block === l.block)
                b++;
            tall = median(lines.slice(i, b + 1).map(o => o.h));
        }
        if (i === 0 || l.block !== prev.block || apart(prev, l, tall))
            scan.blocks.push({ "from": i, "to": i });
        else
            scan.blocks[scan.blocks.length - 1].to = i;
    });
    scan.blocks.forEach((b, n) => {
        const own = lines.slice(b.from, b.to + 1), h = median(own.map(l => l.h));
        own.forEach(l => {
            l.y = l.y + l.h / 2 - h / 2;
            l.h = h;
            l.block = String(n);
        });
        const starts = own.map(l => (scan.words.slice(l.from, l.to + 1).find(o => alnum(o.text) > 0) ?? l).x);
        const lefts = own.length === 2 ? starts.fill(Math.min(...starts)) : snap(starts, h * 0.6, Math.min), rights = snap(own.map(l => l.x + l.w), h * 1.2, Math.max);
        b.rows = own.map((l, k) => {
            const top = k === 0 ? l.y : (own[k - 1].y + own[k - 1].h + l.y) / 2;
            const bottom = k === own.length - 1 ? l.y + l.h : (l.y + l.h + own[k + 1].y) / 2;
            return { "x": lefts[k], "y": top, "w": rights[k] - lefts[k], "h": bottom - top };
        });
        b.x = Math.min(...lefts);
        b.y = b.rows[0].y;
        b.w = Math.max(...rights) - b.x;
        b.h = b.rows[b.rows.length - 1].y + b.rows[b.rows.length - 1].h - b.y;
    });
    return scan;
}

// Rows stacked top to bottom as one closed outline, an SVG path: grown by pad on every side,
// every corner rounded by radius, the inner ones too (never more than half the shorter edge
// beside it). Rows that do not touch, or that share no width, start another outline in the
// same path: a selection from the end of one line to the start of the next is two shapes.
// One row gives a rounded rectangle. Serves a block, a selection and a QR code's frame.
// rise: the margin above and under when it is not pad (0 for a selection, which must not
// reach into the lines beside it).
function outline(rows, pad, radius, rise) {
    rise = rise ?? pad;
    let d = "", run = [];
    for (const r of rows.concat([null])) {
        const p = run[run.length - 1];
        if (p && (r === null || r.y > p.y + p.h + 0.5 || r.x >= p.x + p.w || p.x >= r.x + r.w)) {
            d += loop(run, pad, radius, rise);
            run = [];
        }
        if (r !== null && r.w > 0 && r.h > 0)
            run.push(r);
    }
    return d + (run.length > 0 ? loop(run, pad, radius, rise) : "");
}

function loop(rows, pad, radius, rise) {
    // Edges to a hundredth: two rows as wide as each other, placed on screen, differ by a
    // float's dust, which would read as a step and bend the corner beside it
    const n = rows.length, right = r => Math.round((r.x + r.w + pad) * 100) / 100, left = r => Math.round((r.x - pad) * 100) / 100;
    // Where the side steps between row i and the next: the wider row keeps its grown edge
    const seam = (i, edge, out) => rows[i].y + rows[i].h + rise * Math.sign(out * (edge(rows[i]) - edge(rows[i + 1])));
    let pts = [];
    for (let i = 0; i < n; i++)
        pts.push([right(rows[i]), i === 0 ? rows[0].y - rise : seam(i - 1, right, 1)], [right(rows[i]), i === n - 1 ? rows[i].y + rows[i].h + rise : seam(i, right, 1)]);
    for (let i = n - 1; i >= 0; i--)
        pts.push([left(rows[i]), i === n - 1 ? rows[i].y + rows[i].h + rise : seam(i, left, -1)], [left(rows[i]), i === 0 ? rows[0].y - rise : seam(i - 1, left, -1)]);
    // No point twice, none in the middle of a straight side
    const same = (a, b) => Math.abs(a[0] - b[0]) < 0.01 && Math.abs(a[1] - b[1]) < 0.01;
    pts = pts.filter((p, i) => !same(p, pts[(i + 1) % pts.length]));
    pts = pts.filter((p, i) => {
        const a = pts[(i + pts.length - 1) % pts.length], c = pts[(i + 1) % pts.length];
        return !(Math.abs(a[0] - p[0]) < 0.01 && Math.abs(c[0] - p[0]) < 0.01) && !(Math.abs(a[1] - p[1]) < 0.01 && Math.abs(c[1] - p[1]) < 0.01);
    });
    const f = v => String(Math.round(v * 100) / 100), far = (a, b) => Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]);
    let d = "";
    pts.forEach((b, i) => {
        const a = pts[(i + pts.length - 1) % pts.length], c = pts[(i + 1) % pts.length];
        const r = Math.max(0, Math.min(radius, far(a, b) / 2, far(b, c) / 2));
        const toward = (p, q) => [p[0] + Math.sign(q[0] - p[0]) * r, p[1] + Math.sign(q[1] - p[1]) * r];
        const in_ = toward(b, a), out = toward(b, c);
        d += (i === 0 ? "M" : "L") + f(in_[0]) + " " + f(in_[1]) + "Q" + f(b[0]) + " " + f(b[1]) + " " + f(out[0]) + " " + f(out[1]);
    });
    return d + "Z";
}

// --- the picture as drawn ----------------------------------------------------------------
// Where a page of pw x ph sits in a view of vw x vh that shows it whole (PreserveAspectFit):
// { x, y, w, h, scale, turned }, centred, the bands beside or above it left out. turned: the
// scan's words are turned (turn), and place() and toPage() turn them back
function fit(pw, ph, vw, vh, turned) {
    if (!(pw > 0) || !(ph > 0) || !(vw > 0) || !(vh > 0))
        return { "x": 0, "y": 0, "w": 0, "h": 0, "scale": 0, "turned": false };
    const scale = Math.min(vw / pw, vh / ph);
    return { "x": (vw - pw * scale) / 2, "y": (vh - ph * scale) / 2, "w": pw * scale, "h": ph * scale, "scale": scale, "turned": turned === true };
}

// A box of the page, in the view. A turned scan's box is turned back a quarter to the right
// first: its top edge lies on the picture's right. keep: a turned box stays as the scan has
// it, only scaled, for outline() to draw it as the lines across it is, then turnPath()
function place(box, at, keep) {
    if (at.turned && keep)
        return { "x": box.x * at.scale, "y": box.y * at.scale, "w": box.w * at.scale, "h": box.h * at.scale };
    const b = at.turned && at.scale > 0 ? { "x": at.w / at.scale - box.y - box.h, "y": box.x, "w": box.h, "h": box.w } : box;
    return { "x": at.x + b.x * at.scale, "y": at.y + b.y * at.scale, "w": b.w * at.scale, "h": b.h * at.scale };
}

// An outline() of boxes placed and kept turned (place's keep), turned back onto the view
function turnPath(d, at) {
    const f = v => String(Math.round(v * 100) / 100);
    return String(d).replace(/(-?[\d.]+) (-?[\d.]+)/g, (m, x, y) => f(at.x + at.w - Number(y)) + " " + f(at.y + Number(x)));
}

// A point of the view, on the page (in a turned scan's own turn)
function toPage(x, y, at) {
    if (!(at.scale > 0))
        return { "x": -1, "y": -1 };
    const px = (x - at.x) / at.scale, py = (y - at.y) / at.scale;
    return at.turned ? { "x": py, "y": at.w / at.scale - px } : { "x": px, "y": py };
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

// Its text: a space between two words of a line (none between two of Japanese or Chinese,
// which write none: tesseract still cuts their lines in words where the letters stand apart),
// a new line for each line of the picture, an empty line between two blocks
// lead and trail: how many characters the selection leaves out of its first word's start
// and of its last word's end (0, or nothing given: whole words)
function text(scan, lo, hi, lead, trail) {
    let out = "";
    for (let i = Math.max(0, lo); i <= hi && i < scan.words.length; i++) {
        const o = scan.words[i], before = scan.words[i - 1];
        if (out !== "")
            out += o.line !== before.line ? (scan.lines[o.line].block === scan.lines[before.line].block ? "\n" : "\n\n") : dense.test(before.text.slice(-1)) && dense.test(o.text[0]) ? "" : " ";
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

// The row a line has in its block's silhouette (shape), the line's own box in a scan without blocks
function rowOf(scan, n) {
    const l = scan.lines[n], b = scan.blocks?.[Number(l.block)];
    return b?.rows[n - b.from] ?? l;
}

// What a selection shows, on the page: one row per line it reaches, for outline(). A line taken
// whole is as wide as its row in the block, so the selection of a paragraph is the paragraph's
// own silhouette; the first and the last one start and end where the selection does. No row
// goes past halfway to the line just above or under it (another block's, close or
// overlapping: a heading over its text), so a selection never lies over a line it does not hold.
function rows(scan, lo, hi, lead, trail) {
    const out = [];
    for (let n = scan.words[lo]?.line ?? 0; n <= (scan.words[hi]?.line ?? -1); n++) {
        const l = scan.lines[n], m = mark(scan, l, lo, hi, lead, trail), r = rowOf(scan, n);
        const left = lo > l.from || (lo === l.from && lead) ? m.x : r.x;
        const right = hi < l.to || (hi === l.to && trail) ? m.x + m.w : r.x + r.w;
        let top = r.y, bottom = r.y + r.h;
        for (const o of [scan.lines[n - 1], scan.lines[n + 1]]) {
            if (!o || o.x >= l.x + l.w || l.x >= o.x + o.w)
                continue;
            if (o.y + o.h / 2 < l.y + l.h / 2)
                top = Math.max(top, (o.y + o.h + l.y) / 2);
            else
                bottom = Math.min(bottom, (l.y + l.h + o.y) / 2);
        }
        out.push({ "x": left, "y": top, "w": Math.max(0, right - left), "h": Math.max(0, bottom - top) });
    }
    return out;
}

// The selection's part of each line it reaches, as mark() gives it: an entity's underlines
function marks(scan, lo, hi) {
    const out = [];
    for (let n = scan.words[lo]?.line ?? 0; n <= (scan.words[hi]?.line ?? -1); n++)
        out.push(mark(scan, scan.lines[n], lo, hi));
    return out;
}

// The box around rows, null for none
function bounds(list) {
    if (list.length === 0)
        return null;
    const x = Math.min(...list.map(r => r.x)), y = Math.min(...list.map(r => r.y));
    return { "x": x, "y": y, "w": Math.max(...list.map(r => r.x + r.w)) - x, "h": Math.max(...list.map(r => r.y + r.h)) - y };
}

// The two carets of a selection, { word, at } each: where its handles stand
function ends(scan, lo, hi, lead, trail) {
    return [{ "word": lo, "at": lead || 0 }, { "word": hi, "at": scan.words[hi].text.length - (trail || 0) }];
}

// Where a caret stands on the page: { x, y, h }, as tall as its line's row, at its letter's
// share of the word's width
function caretBox(scan, c) {
    const o = scan.words[c.word], r = rowOf(scan, o.line);
    return { "x": o.x + o.w * c.at / Math.max(1, o.text.length), "y": r.y, "h": r.h };
}

// A caret moved by the keys: one word (unit "word": to the word's nearer end that way, then to
// the next word's) or one line (unit "line": the word of the next line nearest across, at the
// letter under the caret) forward (way 1) or back (-1). It stops at the text's two ends.
function step(scan, c, way, unit) {
    const n = scan.words.length, o = scan.words[c.word];
    if (unit === "word") {
        if (way > 0)
            return c.at < o.text.length ? { "word": c.word, "at": o.text.length } : c.word < n - 1 ? { "word": c.word + 1, "at": scan.words[c.word + 1].text.length } : c;
        return c.at > 0 ? { "word": c.word, "at": 0 } : c.word > 0 ? { "word": c.word - 1, "at": 0 } : c;
    }
    const to = scan.lines[o.line + way];
    if (!to)
        return way > 0 ? { "word": n - 1, "at": scan.words[n - 1].text.length } : { "word": 0, "at": 0 };
    const x = caretBox(scan, c).x;
    let best = to.from;
    for (let i = to.from; i <= to.to; i++)
        if (Math.max(scan.words[i].x - x, 0, x - scan.words[i].x - scan.words[i].w) < Math.max(scan.words[best].x - x, 0, x - scan.words[best].x - scan.words[best].w))
            best = i;
    const b = scan.words[best];
    return { "word": best, "at": Math.max(0, Math.min(b.text.length, Math.round((x - b.x) / b.w * b.text.length))) };
}

// Where a bubble of size { w, h } floats for a selection's box, inside bounds: { x, y, below }.
// Centred above the box, gap away; under it when there is no room above; with room on
// neither side, at the edge of the side that has more, so it covers as little of the
// selection as it can (headroom says how tall it may be to cover none). Never out of bounds
// across, unless it is wider than them.
function float(box, size, bounds, gap) {
    const x = Math.max(bounds.x, Math.min(bounds.x + bounds.w - size.w, box.x + box.w / 2 - size.w / 2));
    const above = box.y - gap - size.h, under = box.y + box.h + gap;
    if (above >= bounds.y)
        return { "x": x, "y": above, "below": false };
    if (under + size.h <= bounds.y + bounds.h)
        return { "x": x, "y": under, "below": true };
    return box.y - bounds.y >= bounds.y + bounds.h - box.y - box.h ? { "x": x, "y": bounds.y, "below": false } : { "x": x, "y": bounds.y + bounds.h - size.h, "below": true };
}

// How tall a bubble may be and still float clear of the box: the room on the side that has more
function headroom(box, bounds, gap) {
    return Math.max(box.y - bounds.y, bounds.y + bounds.h - box.y - box.h) - gap;
}

// Whether two boxes share some of the picture
function meet(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// Where a QR code's chip of size { w, h, least } stands, inside bounds: { x, y, w, below }.
// Never on the code it tells of: under it, gap away, its right edge on the code's, or its
// left one; else above it the same way; else left of it, then right of it, level with its
// middle. A chip wider than the room beside the code, or than bounds, is given what there is
// (w: its text is cut), down to least. The first of these that is inside bounds and covers
// nothing of avoid (the text's blocks, the Text button); the one that covers the least of
// them when each covers something. Only where the code leaves no room on any side (it fills
// the picture) does the chip stand on the code's foot.
function beside(box, size, bounds, gap, avoid) {
    const wide = Math.min(size.w, bounds.w), least = Math.min(wide, size.least ?? wide);
    const across = (x, w) => Math.max(bounds.x, Math.min(bounds.x + bounds.w - w, x));
    const down = y => Math.max(bounds.y, Math.min(bounds.y + bounds.h - size.h, y));
    const level = down(box.y + box.h / 2 - size.h / 2), spots = [];
    for (const [y, below] of [[box.y + box.h + gap, true], [box.y - gap - size.h, false]])
        for (const x of [box.x + box.w - wide, box.x])
            spots.push({ "x": across(x, wide), "y": y, "w": wide, "below": below });
    const left = Math.min(wide, box.x - gap - bounds.x), right = Math.min(wide, bounds.x + bounds.w - box.x - box.w - gap);
    spots.push({ "x": box.x - gap - left, "y": level, "w": left, "below": false }, { "x": box.x + box.w + gap, "y": level, "w": right, "below": false });
    const inside = s => s.w >= least && s.y >= bounds.y - 0.5 && s.y + size.h <= bounds.y + bounds.h + 0.5;
    // How much of avoid a place covers, in square pixels
    const covers = s => avoid.reduce((sum, a) => sum + Math.max(0, Math.min(s.x + s.w, a.x + a.w) - Math.max(s.x, a.x)) * Math.max(0, Math.min(s.y + size.h, a.y + a.h) - Math.max(s.y, a.y)), 0);
    return spots.filter(inside).reduce((best, s) => best === null || covers(s) < covers(best) ? s : best, null)
        ?? { "x": across(box.x + box.w - wide, wide), "y": down(box.y + box.h + gap), "w": wide, "below": true };
}

// The corner of bounds the Text button of size { w, h } stands in, gap from its edges:
// { x, y, at }, at 0 for the bottom right one, 1 for the bottom left, 2 for the top right.
// What already stands in that corner (the zoom's pill, taken wide) keeps its outer side and
// the button stands beside it, towards the middle. The first where the two cover nothing of
// avoid (the text's blocks, the QR codes); the one where they cover the least when text is
// in all three (a picture zoomed in), the bottom right one first.
function corner(size, bounds, gap, avoid, taken) {
    const wide = size.w + (taken || 0);
    const left = bounds.x + gap, right = bounds.x + bounds.w - wide - gap, low = bounds.y + bounds.h - size.h - gap;
    const spots = [{ "x": right, "y": low, "at": 0 }, { "x": left + wide - size.w, "y": low, "at": 1 }, { "x": right, "y": bounds.y + gap, "at": 2 }];
    // How much of avoid the button and what stands beside it cover there, in square pixels
    const covers = s => {
        const x = s.at === 1 ? left : s.x;
        return avoid.reduce((sum, a) => sum + Math.max(0, Math.min(x + wide, a.x + a.w) - Math.max(x, a.x)) * Math.max(0, Math.min(s.y + size.h, a.y + a.h) - Math.max(s.y, a.y)), 0);
    };
    return spots.reduce((best, s) => covers(s) < covers(best) ? s : best);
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

// --- dates -------------------------------------------------------------------------------
// A text without its accents, each letter still in its place ("décembre" as "decembre")
function plain(s) {
    return String(s).normalize("NFD").replace(/[̀-ͯ]/g, "");
}

// The months as French, English, German and Spanish write them (the languages tesseract is
// offered in), whole or cut short, without accents: name -> 1 to 12
const months = (() => {
    const out = {};
    ["janvier janv january jan januar enero", "fevrier fevr february feb februar febrero", "mars march mar marz marzo", "avril avr april apr abril",
     "mai may mayo", "juin june jun juni junio", "juillet juil july jul juli julio", "aout august aug agosto", "septembre sept september sep septiembre setiembre",
     "octobre october oct oktober okt octubre", "novembre november nov noviembre", "decembre dec december dezember dez diciembre dic"].forEach((names, i) => names.split(" ").forEach(n => out[n] = i + 1));
    return out;
})();
const monthNames = Object.keys(months).sort((a, b) => b.length - a.length).join("|");
const weekdays = "lundi|mardi|mercredi|jeudi|vendredi|samedi|dimanche|monday|tuesday|wednesday|thursday|friday|saturday|sunday|mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonntag|lunes|martes|miercoles|jueves|viernes|sabado|domingo";
// A time after a date: "14:30", "14h30", "14 h 30", "14 h", "2:30 pm", with "à", "at", "um" or a comma before it
const clock = "(?:,? (?:(?:a|at|um|a las) )?(\\d{1,2})(?: ?h ?(\\d{2})?|:(\\d{2}))(?: ?([ap])\\.?m\\.?)?(?![\\w:]))?";
// The ways a date is written, each with what its groups are. A date starts the text or
// follows a space or a bracket, never a letter, a digit or a dot: "v1.2.2024" is a version.
const before = "(^|[\\s(\\[«\"'])";
const dateForms = [
    { "re": before + "(\\d{4})-(\\d{2})-(\\d{2})" + clock + "(?![\\w\\/-])", "at": m => [m[2], m[3], m[4]], "time": 5 },
    { "re": before + "(\\d{1,2})([.\\/-])(\\d{1,2})\\3(\\d{4}|\\d{2})" + clock + "(?![\\w\\/-]|\\.\\d)", "at": m => Number(m[4]) > 12 && Number(m[2]) <= 12 ? [m[5], m[2], m[4]] : [m[5], m[4], m[2]], "time": 6 },
    { "re": before + "(?:(?:" + weekdays + ")\\.?,? (?:le |the |den |el )?)?(\\d{1,2})(?:er|st|nd|rd|th|\\.)? (?:de |of )?(" + monthNames + ")\\b\\.?(?:,? (?:de )?(\\d{4})(?![\\w\\/-]))?" + clock, "at": m => [m[4], months[m[3]], m[2]], "time": 5 },
    { "re": before + "(?:(?:" + weekdays + ")\\.?,? )?(" + monthNames + ")\\b\\.? (\\d{1,2})(?:st|nd|rd|th)?(?![\\w:.\\/-])(?:,? (\\d{4})(?![\\w\\/-]))?" + clock, "at": m => [m[4], months[m[2]], m[3]], "time": 5,
      // "may 12" is no date without its year, nor is "mars 3": the short names are words too
      "sure": m => m[4] !== undefined || (m[2].length > 3 && !["mars", "mayo"].includes(m[2])) }
];

// The dates a line of text holds: [{ from, to (characters), value }], value "2026-12-03" or
// "2026-12-03T14:30". The day comes first ("03/12/2026"), the month only when the second
// number cannot be one ("12/25/2026"). A date without its year is the next such day from now.
// A day that does not exist (31/02) is no date.
function dates(text, now) {
    const flat = plain(text).toLowerCase(), out = [];
    if (flat.length !== String(text).length)
        return out;
    const two = n => String(n).padStart(2, "0");
    for (const form of dateForms) {
        const re = new RegExp(form.re, "g");
        for (let m; (m = re.exec(flat)) !== null;) {
            const from = m.index + m[1].length, to = m.index + m[0].length;
            if (form.sure && !form.sure(m) || out.some(d => from < d.to && to > d.from))
                continue;
            let [y, mo, d] = form.at(m).map(v => v === undefined ? undefined : Number(v));
            if (y !== undefined && y < 100)
                y += y < 70 ? 2000 : 1900;
            if (y === undefined) {
                y = now.getFullYear();
                if (mo < now.getMonth() + 1 || (mo === now.getMonth() + 1 && d < now.getDate()))
                    y++;
            }
            const day = new Date(Date.UTC(y, mo - 1, d));
            if (!(mo >= 1 && mo <= 12 && d >= 1) || day.getUTCMonth() !== mo - 1 || day.getUTCDate() !== d)
                continue;
            let value = y + "-" + two(mo) + "-" + two(d);
            const t = form.time;
            if (m[t] !== undefined) {
                const hour = Number(m[t]) % (m[t + 3] ? 12 : 24) + (m[t + 3] === "p" ? 12 : 0), min = Number(m[t + 1] ?? m[t + 2] ?? 0);
                if (Number(m[t]) <= 24 && min < 60)
                    value += "T" + two(hour) + ":" + two(min);
            }
            out.push({ "from": from, "to": to, "value": value });
        }
    }
    return out.sort((a, b) => a.from - b.from);
}

// --- postal addresses --------------------------------------------------------------------
// A street as French, English and German write one: a number and a street word, in the order
// each language has them, then its postal code and town when they follow. The street is
// needed: a postal code alone is nothing. Names start with a capital, so the sentence after
// an address is not taken for its end.
const addressForms = (() => {
    const either = list => "(?:" + list.split(" ").map(w => "[" + w[0].toUpperCase() + w[0] + "]" + w.slice(1)).join("|") + ")";
    const name = "(?:(?: (?:de|du|des|la|le|les|aux?|of|the|d'|l'))* (?:[dl]')?[A-Z][\\w'’-]*)";
    const town = "[A-Z][\\w'’-]*(?:[ -][A-Z][\\w'’-]*){0,3}";
    return [
        // 12 rue de la Paix, 75002 Paris
        "\\d{1,4}(?: ?(?:bis|ter))?,? " + either("rue avenue av. boulevard bd place chemin impasse allee quai route cours") + name + "{1,5}(?:,?[ \\n]\\d{5} " + town + ")?",
        // 1600 Pennsylvania Ave NW, Washington, DC 20500 and 221B Baker Street, London NW1 6XE
        "\\d{1,5}[A-Za-z]?(?: [A-Z][\\w'’.-]*){1,4} (?:Street|St|Avenue|Ave|Road|Rd|Boulevard|Blvd|Lane|Ln|Drive|Dr|Square|Sq|Court|Ct|Way|Place|Pl)\\b\\.?(?: (?:NW|NE|SW|SE|N|S|E|W)\\b)?(?:,?[ \\n]" + town + ",? (?:[A-Z]{2} \\d{5}(?:-\\d{4})?|[A-Z]{1,2}\\d[A-Z\\d]? ?\\d[A-Z]{2})\\b)?",
        // Musterstraße 12, 10115 Berlin
        "[A-Z][\\w.-]*(?:stra(?:ss|ß)e|str\\.|gasse|weg|platz|allee|ring|damm|ufer) \\d{1,4}[a-z]?\\b(?:,?[ \\n]\\d{5} " + town + ")?"
    ];
})();

// The postal addresses a text holds: [{ from, to }] in characters. A new line in the text may
// stand only before the postal code or the town: an address goes on under its street, a
// sentence does not
function addresses(text) {
    const flat = plain(text), out = [];
    if (flat.length !== String(text).length)
        return out;
    for (const form of addressForms) {
        const re = new RegExp("(^|[\\s(:])(" + form + ")", "g");
        for (let m; (m = re.exec(flat)) !== null;) {
            const from = m.index + m[1].length, to = from + m[2].length;
            if (!out.some(a => from < a.to && to > a.from))
                out.push({ "from": from, "to": to });
        }
    }
    return out.sort((a, b) => a.from - b.from);
}

// The links, e-mail addresses, dates, postal addresses and phone numbers among the words, in
// reading order: [{ kind: "link" | "email" | "date" | "address" | "phone", from, to, value }],
// from and to its first and last word, value what opens or is copied (a link with its
// https://, an e-mail address without mailto:, a date as "2026-12-03T14:30", an address or a
// number as written). A link or an e-mail address is one word; a date or a phone number may
// be several words of one line; a postal address may go on to the next line of its block.
// Where two could claim a word: a link, an e-mail address, a date, an address, a number.
// now: the day a date without a year is counted from.
function entities(scan, now) {
    const out = [], lines = scan?.lines ?? [], taken = {};
    const wired = t => linkOf(bare(t)) !== "" || Detect.kind(bare(t)) === "email";
    // Words from..to as one text, and the word each of its characters is in
    const read = (from, to) => {
        const at = [];
        let text = "";
        for (let i = from; i <= to; i++) {
            text += (i === from ? "" : scan.words[i].line === scan.words[i - 1].line ? " " : "\n") + scan.words[i].text;
            while (at.length < text.length)
                at.push(i);
        }
        return { "text": text, "at": at };
    };
    const claim = (kind, r, hit, value) => {
        const from = r.at[hit.from], to = r.at[hit.to - 1];
        for (let i = from; i <= to; i++)
            if (taken[i] || wired(scan.words[i].text))
                return;
        for (let i = from; i <= to; i++)
            taken[i] = true;
        out.push({ "kind": kind, "from": from, "to": to, "value": value ?? scan.words.slice(from, to + 1).map(o => o.text).join(" ").replace(/[.,;:!?]+$/, "") });
    };
    lines.forEach(l => {
        const r = read(l.from, l.to);
        dates(r.text, now ?? new Date()).forEach(d => claim("date", r, d, d.value));
    });
    lines.forEach((l, n) => {
        // With the next line of its block: a town is often written under its street
        const next = lines[n + 1], r = read(l.from, next && next.block === l.block ? next.to : l.to);
        addresses(r.text).filter(a => r.at[a.from] <= l.to).forEach(a => claim("address", r, a));
    });
    // A word of a phone number; a decimal ("0.50") and a date ("01.02.2024") are digits too, and are not
    const digits = (t, i) => !taken[i] && /^[+(]?\d[\d().-]*$/.test(t) && !/^\d+\.\d+\.?$/.test(t) && !/^\d{1,2}([.\/-])\d{1,2}\1\d{2,4}\.?$/.test(t);
    const open = t => t.replace(/[,;:!?]$/, "");
    for (const line of lines) {
        for (let i = line.from; i <= line.to; i++) {
            if (taken[i])
                continue;
            const raw = scan.words[i].text, word = bare(raw);
            if (digits(open(raw), i)) {
                // The longest run of digit words from here that reads as a phone number
                // (Detect.kind), 15 digits at most; a word that ends a clause ends the run
                let last = i;
                const count = to => scan.words.slice(i, to + 1).map(o => o.text).join("").replace(/\D/g, "").length;
                while (last < line.to && digits(scan.words[last].text, last) && digits(open(scan.words[last + 1].text), last + 1) && count(last + 1) <= 15)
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
    return out.sort((a, b) => a.from - b.from);
}

// --- what a date, an address and a selection open ----------------------------------------
// The engines a selection is searched with; the first is the one an unknown name falls back to
const engines = { "duckduckgo": "https://duckduckgo.com/?q=", "google": "https://www.google.com/search?q=", "bing": "https://www.bing.com/search?q=",
    "brave": "https://search.brave.com/search?q=", "ecosia": "https://www.ecosia.org/search?q=", "qwant": "https://www.qwant.com/?q=", "startpage": "https://www.startpage.com/do/search?q=" };

// The address that searches the web for a text: its spaces and new lines made one space, 300
// characters at most, percent-encoded after the engine's own fixed address
function searchUrl(engine, text) {
    const q = String(text ?? "").replace(/\s+/g, " ").trim().slice(0, most.query);
    return (engines[engine] ?? engines.duckduckgo) + encodeURIComponent(q);
}

// The address that shows a postal address on a map: the maps app when the system has one for
// geo: (geo), else OpenStreetMap in the browser
function mapUrl(text, geo) {
    const q = encodeURIComponent(String(text ?? "").replace(/\s+/g, " ").trim().slice(0, most.query));
    return geo ? "geo:0,0?q=" + q : "https://www.openstreetmap.org/search?query=" + q;
}

// A calendar file (RFC 5545) with one event for a date's value: the whole day without a time,
// one hour with one, in the computer's own time. title: what the event is called; stamp: now,
// in milliseconds, for the file's own date and the event's name.
function ics(value, title, stamp) {
    const m = /^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2}))?$/.exec(String(value));
    if (!m)
        return "";
    const two = n => String(n).padStart(2, "0");
    const day = t => t.getUTCFullYear() + two(t.getUTCMonth() + 1) + two(t.getUTCDate());
    const at = t => day(t) + "T" + two(t.getUTCHours()) + two(t.getUTCMinutes()) + "00";
    const start = new Date(Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4] ?? 0), Number(m[5] ?? 0)));
    const end = new Date(start.getTime() + (m[4] === undefined ? 86400000 : 3600000));
    const safe = String(title ?? "").replace(/\s+/g, " ").trim().slice(0, 120).replace(/\\/g, "\\\\").replace(/([;,])/g, "\\$1");
    return ["BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//Shelf//Live Text//EN", "BEGIN:VEVENT", "UID:" + Math.floor(stamp) + "@shelf", "DTSTAMP:" + at(new Date(stamp)) + "Z",
        m[4] === undefined ? "DTSTART;VALUE=DATE:" + day(start) : "DTSTART:" + at(start), m[4] === undefined ? "DTEND;VALUE=DATE:" + day(end) : "DTEND:" + at(end),
        "SUMMARY:" + safe, "END:VEVENT", "END:VCALENDAR", ""].join("\r\n");
}

// --- QR codes ----------------------------------------------------------------------------
// zbarimg PICTURE, quiet, as XML (a code's place comes only with it), QR codes alone. nodbus:
// this zbar knows --nodbus, which keeps what it decodes off the system bus, where a zbar built
// with D-Bus would otherwise broadcast it; an older one would refuse the option.
function codeArgv(path, nodbus) {
    return ["zbarimg", "--quiet", "--xml"].concat(nodbus ? ["--nodbus"] : [], ["-Sdisable", "-Sqrcode.enable", "--", Catalogue.safe(path)]);
}

// What a code's payload is: { kind: "link" | "email" | "phone" | "wifi" | "otp" | "contact" |
// "text", hidden }. hidden: a Wi-Fi password, a sign-in key or anything that reads as a secret
// is named by its kind and never shown; it is only copied.
function codeKind(data) {
    const s = String(data ?? "");
    const kind = /^https?:\/\//i.test(s) ? "link" : /^mailto:/i.test(s) ? "email" : /^tel:/i.test(s) ? "phone" : /^WIFI:/i.test(s) ? "wifi"
               : /^otpauth(-migration)?:/i.test(s) ? "otp" : /^(BEGIN:VCARD|MECARD:)/i.test(s) ? "contact" : "text";
    return { "kind": kind, "hidden": kind === "wifi" || kind === "otp" || Detect.secret(s) !== null };
}

// What a code's chip says of its payload, on one line: a link by its host and path (no
// scheme, no "www.", no last slash: what tells one link from another, at the start where a
// narrow chip cuts last), a mailto: or tel: address by the address alone, anything else as it is
function codeLabel(code) {
    const s = String(code.data ?? "").replace(/\s+/g, " ").trim();
    return code.kind === "link" ? s.replace(/^https?:\/\/(www\.)?/i, "").replace(/\/$/, "") : code.kind === "email" || code.kind === "phone" ? s.replace(/^(mailto|tel):/i, "") : s;
}

// The start of that label a chip never cuts: a link's host, which says where it leads and is
// what to check before opening it; "" for anything else
function codeHost(code) {
    return code.kind === "link" ? codeLabel(code).split(/[\/?#]/)[0] : "";
}

// zbarimg's XML answer as the codes of a picture of width x height: [{ box: { x, y, w, h } or
// null, data, kind, hidden }], 8 at most, a payload cut at 4096 characters. The box is the
// one around the code's corners (<polygon points>); an older zbar gives none (null). Only QR
// codes whose payload is text. turned: the picture's words are turned (turn), and its codes'
// boxes are turned the same way, for place() to turn them all back.
function codes(xml, width, height, turned) {
    const out = [], re = /<symbol\b([^>]*)>([\s\S]*?)<\/symbol>/g, src = String(xml ?? "");
    for (let m; (m = re.exec(src)) !== null && out.length < most.codes;) {
        const data = /<data(?:\s[^>]*)?>(?:<!\[CDATA\[([\s\S]*?)\]\]>|([^<]*))<\/data>/.exec(m[2]);
        if (!/\btype=['"]QR-Code['"]/.test(m[1]) || !data || /<data[^>]*\bformat=/.test(m[2]))
            continue;
        const text = (data[1] ?? data[2].replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&")).slice(0, most.code);
        if (text === "")
            continue;
        const pts = (/<polygon\b[^>]*\bpoints=['"]([^'"]*)['"]/.exec(m[2])?.[1] ?? "").trim().split(/\s+/).map(p => p.split(",").map(Number)).filter(p => p.length === 2 && isFinite(p[0]) && isFinite(p[1]));
        let box = null;
        if (pts.length >= 3) {
            const far = (v, top) => Math.max(0, top > 0 ? Math.min(top, v) : v);
            const x = far(Math.min(...pts.map(p => p[0])), width), y = far(Math.min(...pts.map(p => p[1])), height);
            box = { "x": x, "y": y, "w": far(Math.max(...pts.map(p => p[0])), width) - x, "h": far(Math.max(...pts.map(p => p[1])), height) - y };
            if (!(box.w > 0) || !(box.h > 0))
                box = null;
            else if (turned)
                box = turnBox(box, width);
        }
        out.push(Object.assign({ "box": box, "data": text }, codeKind(text)));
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
