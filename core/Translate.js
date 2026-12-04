.pragma library

.import "Catalogue.js" as Catalogue
.import "Peek.js" as Peek

// The offline translator's rules: where Shelf keeps Argos Translate (a Python of its own under
// the data folder), the fixed argv of scripts/translate.py, the lines it and its kept worker
// write, which models a pair of languages needs (Argos goes through English when it has no
// direct model), the bounds of what is translated and kept, and the names of the languages.
// Pure, so tests/translate.test.js covers it; run/Translate.qml runs the programs. A language
// code reaches an argv only when it is one of `langs`, and the text never does: it travels on
// the worker's stdin as one JSON line.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// chars: what one translation takes of a text; ms: how long one may last before the worker is
// let go; idle: how long a worker with nothing to do stays (it holds about 560 MB); kept: the
// translations in memory; results: the keys whose state is kept; answer: the longest line the
// worker may write; file, pages: what is read of a file and of a PDF; wrapped: the widest line
// a paragraph needs before its line breaks are taken for a program's wrapping (unwrap)
const most = { "chars": 5000, "ms": 30000, "idle": 120000, "kept": 50, "results": 20, "answer": 65536, "file": 65536, "pages": 5, "wrapped": 40 };
// What the engine takes on the disk, in GB, said before the click
const engineGb = "1.4";

// The languages of the Argos index (argospm-index, read on 2026-12-04), by their code there
const names = {
    "ar": tr("Arabic"), "az": tr("Azerbaijani"), "bg": tr("Bulgarian"), "bn": tr("Bengali"),
    "ca": tr("Catalan"), "cs": tr("Czech"), "da": tr("Danish"), "de": tr("German"),
    "el": tr("Greek"), "en": tr("English"), "eo": tr("Esperanto"), "es": tr("Spanish"),
    "et": tr("Estonian"), "eu": tr("Basque"), "fa": tr("Persian"), "fi": tr("Finnish"),
    "fr": tr("French"), "ga": tr("Irish"), "gl": tr("Galician"), "he": tr("Hebrew"),
    "hi": tr("Hindi"), "hu": tr("Hungarian"), "id": tr("Indonesian"), "it": tr("Italian"),
    "ja": tr("Japanese"), "ko": tr("Korean"), "ky": tr("Kyrgyz"), "lt": tr("Lithuanian"),
    "lv": tr("Latvian"), "ms": tr("Malay"), "nb": tr("Norwegian"), "nl": tr("Dutch"),
    "pb": tr("Portuguese (Brazil)"), "pl": tr("Polish"), "pt": tr("Portuguese"), "ro": tr("Romanian"),
    "ru": tr("Russian"), "sk": tr("Slovak"), "sl": tr("Slovenian"), "sq": tr("Albanian"),
    "sv": tr("Swedish"), "sw": tr("Swahili"), "th": tr("Thai"), "tl": tr("Tagalog"),
    "tr": tr("Turkish"), "uk": tr("Ukrainian"), "ur": tr("Urdu"), "vi": tr("Vietnamese"),
    "zh": tr("Chinese"), "zt": tr("Chinese (traditional)")
};
const langs = Object.keys(names);

// Each model's download in MB, by "from_to", read from the index's links on the same day. A
// pair missing here shows no size. Besides Spanish and Portuguese, every model has English at one end
const sizes = {
    "ar_en": 82, "az_en": 121, "bg_en": 73, "bn_en": 71, "ca_en": 75, "cs_en": 71, "da_en": 69, "de_en": 151,
    "el_en": 72, "en_ar": 89, "en_az": 125, "en_bg": 72, "en_bn": 71, "en_ca": 72, "en_cs": 67, "en_da": 68,
    "en_de": 151, "en_el": 70, "en_eo": 125, "en_es": 88, "en_et": 156, "en_eu": 76, "en_fa": 124, "en_fi": 69,
    "en_fr": 65, "en_ga": 99, "en_gl": 76, "en_he": 126, "en_hi": 107, "en_hu": 68, "en_id": 68, "en_it": 88,
    "en_ja": 120, "en_ko": 121, "en_ky": 163, "en_lt": 68, "en_lv": 68, "en_ms": 69, "en_nb": 66, "en_nl": 72,
    "en_pb": 66, "en_pl": 67, "en_pt": 66, "en_ro": 71, "en_ru": 196, "en_sk": 71, "en_sl": 70, "en_sq": 70,
    "en_sv": 108, "en_sw": 76, "en_th": 67, "en_tl": 69, "en_tr": 125, "en_uk": 120, "en_ur": 69, "en_vi": 68,
    "en_zh": 71, "en_zt": 71, "eo_en": 120, "es_en": 285, "es_pt": 68, "et_en": 156, "eu_en": 76, "fa_en": 118,
    "fi_en": 69, "fr_en": 67, "ga_en": 96, "gl_en": 76, "he_en": 116, "hi_en": 102, "hu_en": 72, "id_en": 69,
    "it_en": 87, "ja_en": 117, "ko_en": 119, "ky_en": 146, "lt_en": 71, "lv_en": 71, "ms_en": 69, "nb_en": 67,
    "nl_en": 70, "pb_en": 69, "pl_en": 72, "pt_en": 69, "pt_es": 68, "ro_en": 71, "ru_en": 156, "sk_en": 71,
    "sl_en": 72, "sq_en": 70, "sv_en": 95, "sw_en": 76, "th_en": 72, "tl_en": 71, "tr_en": 121, "uk_en": 76,
    "ur_en": 70, "vi_en": 66, "zh_en": 74, "zt_en": 74
};

// The index's pairs as [from, to]: what can be downloaded
const offered = Object.keys(sizes).map(k => k.split("_"));

function known(code) {
    return langs.includes(code);
}

// A language's name in English (the face translates it), its code in capitals for an unknown one
function nameOf(code) {
    return names[code] ?? String(code ?? "").toUpperCase();
}

// A language's name inside a sentence: `local` is its translation, `english` the name here.
// English writes them with a capital, French does not.
// shortcut: any translation is lower-cased, right for French (the only one there is); a
// language that keeps the capital (German) needs a rule of its own when its file comes
function inline(english, local) {
    return local === english ? local : local.toLowerCase();
}

// Everything of the translator is in this one folder: venv/ (the Python), data/ (the models and
// what Argos caches). Remove deletes it whole
function home(dataRoot) {
    return dataRoot + "/dms-shelf/translate";
}

function python(root) {
    return root + "/venv/bin/python";
}

// "fr_FR.UTF-8", "fr-CA" or "fr" is "fr"; a locale Argos has no language for is English
function fromLocale(name) {
    const code = String(name ?? "").toLowerCase().split(/[_.@-]/)[0];
    return known(code) ? code : "en";
}

// The language texts are translated into: the "My language" setting, the system's for "auto"
function my(settings, locale) {
    const set = settings?.myLanguage ?? "auto";
    return set !== "auto" && known(set) ? set : fromLocale(locale);
}

function has(pairs, from, to) {
    return pairs.some(p => p[0] === from && p[1] === to);
}

// The models a translation goes through, among `pairs`: the direct one, else through English;
// null when there is no such way
function route(from, to, pairs) {
    if (!known(from) || !known(to) || from === to)
        return null;
    if (has(pairs, from, to))
        return [[from, to]];
    return has(pairs, from, "en") && has(pairs, "en", to) ? [[from, "en"], ["en", to]] : null;
}

// What must be downloaded before from can be translated into to: { pairs, mb }, pairs empty when
// all is there; null when the index has no way. installed: the pairs already on the disk
function needs(from, to, installed) {
    if (route(from, to, installed))
        return { "pairs": [], "mb": 0 };
    const way = route(from, to, offered);
    if (!way)
        return null;
    const pairs = way.filter(p => !has(installed, p[0], p[1]));
    return { pairs, "mb": pairs.reduce((sum, p) => sum + (sizes[p.join("_")] ?? 0), 0) };
}

// --- the fixed argv of each program ---------------------------------------------------------

// The kept worker; jail: `unshare -rn` gives it a network of its own with nothing in it, so
// nothing can leave the machine. -I: Python reads no variable and no folder of the user's
function serveArgv(root, script, jail) {
    return (jail ? ["unshare", "-rn", "--"] : []).concat([python(root), "-I", script, "serve", root]);
}

function statusArgv(root, script) {
    return [python(root), "-I", script, "status", root];
}

// The whole install, by the system's python3: the venv, Argos Translate, then the model from
// `from` into `to`. null for a code the index does not have
function installArgv(script, root, from, to) {
    return known(from) && known(to) ? ["python3", "-I", script, "install", root, from, to] : null;
}

function modelArgv(root, script, from, to) {
    return known(from) && known(to) ? [python(root), "-I", script, "model", root, from, to] : null;
}

// Only Shelf's own folder is ever removed: a path that does not end as home() gives is refused
function removeArgv(root) {
    return /^\/.+\/dms-shelf\/translate$/.test(root) && !/\/\.\.?\//.test(root) ? ["rm", "-rf", "--", root] : null;
}

// Whether this kernel lets a user make a network of their own: exit 0 says yes
function jailArgv() {
    return ["unshare", "-rn", "true"];
}

// The first pages of a PDF as plain text, to stdout
function pdfArgv(path) {
    return ["pdftotext", "-l", String(most.pages), "-enc", "UTF-8", Catalogue.safe(path), "-"];
}

// --- the worker's lines -----------------------------------------------------------------------

// One request: one line of JSON, whatever the text holds (JSON.stringify leaves no line break
// in it; U+2028 and U+2029 are escaped too, which some readers take for one)
function request(id, from, to, text) {
    return JSON.stringify({ id, from, to, text }).replace(/\u2028/g, "\\u2028").replace(/\u2029/g, "\\u2029") + "\n";
}

// The pairs a program names, only those of known languages
function pairsOf(list) {
    return (Array.isArray(list) ? list : []).filter(p => Array.isArray(p) && p.length === 2 && known(p[0]) && known(p[1])).map(p => [p[0], p[1]]);
}

// The paragraphs the worker still owes for a request's text once it sent `got` lines of it: it
// answers line by line, and an empty line is no paragraph
function left(text, got) {
    return String(text).split("\n").slice(got).filter(l => l.trim() !== "").length;
}

// One line of the worker: { ready, pairs } when it starts, { id, part } for each paragraph,
// { id, ok: true, text } at the end, { id, ok: false, error }; null for anything else
function answer(line) {
    let got = null;
    try {
        got = JSON.parse(line);
    } catch (e) {
        return null;
    }
    if (got === null || typeof got !== "object" || Array.isArray(got))
        return null;
    if (got.ready === true)
        return { "ready": true, "pairs": pairsOf(got.pairs) };
    if (typeof got.id !== "number")
        return null;
    if (typeof got.part === "string")
        return { "id": got.id, "part": got.part };
    if (got.ok === true && typeof got.text === "string")
        return { "id": got.id, "ok": true, "text": got.text };
    if (got.ok === false)
        return { "id": got.id, "ok": false, "error": String(got.error ?? "failed") };
    return null;
}

// status's one line: { engine, pairs }; null for anything else (no engine)
function status(out) {
    try {
        const got = JSON.parse(String(out).trim());
        return got && got.engine === true ? { "engine": true, "pairs": pairsOf(got.pairs) } : null;
    } catch (e) {
        return null;
    }
}

const steps = ["venv", "engine", "model", "finish"];

// An install's "P <step> <done> <total>" line: { step, share, done, total }; share is -1 when
// the step cannot say how far it is. null for any other line
function progress(line) {
    const m = /^P (\w+) (-?\d+) (-?\d+)$/.exec(String(line).trim());
    if (!m || !steps.includes(m[1]))
        return null;
    const done = Number(m[2]), total = Number(m[3]);
    return { "step": m[1], "share": total > 0 && done >= 0 ? Math.min(1, done / total) : -1, done, total };
}

// The step in words, for the bar: [text, arguments]. from, to: the model's languages by name
function stepWords(p, from, to) {
    if (p.step === "venv")
        return [tr("Preparing a private Python…"), []];
    if (p.step === "engine")
        return p.share < 0 ? [tr("Fetching Argos Translate…"), []] : [tr("Fetching Argos Translate… %1 %"), [Math.floor(p.share * 100)]];
    if (p.step === "model")
        return p.share < 0 ? [tr("Downloading the language model…"), []] : [tr("Downloading the language model… %1 of %2 MB"), [Math.round(p.done / 1e6), Math.round(p.total / 1e6)]];
    return [tr("Finishing…"), []];
}

// The step's title alone, for the card's progress block, which shows the figures beside it;
// %1 is the name of the language whose model comes
function stepTitle(p) {
    return p.step === "venv" ? tr("Preparing a private Python") : p.step === "engine" ? tr("Fetching Argos Translate") : p.step === "model" ? tr("Downloading the %1 model") : tr("Finishing");
}

// Where a whole install is among its three steps (the Python, the engine, the model): 1 to 3
function stage(p) {
    return Math.min(3, steps.indexOf(p.step) + 1);
}

// --- what is translated and kept ---------------------------------------------------------------

// A line that starts an item of a list, a heading, a quote or a table's row: its line break is meant
const listed = /^\s*(?:[-*+•‣◦–—>#|]|\d{1,3}[.)]|[a-zA-Z][.)])\s/;
// Scripts written without spaces between words: two of their lines join with none
const dense = /[\u3040-\u30ff\u3400-\u9fff\uff00-\uffef]/;

// A text as its author meant it, for the translator: a paragraph a program wrapped line by line
// (pdftotext, a picture's text, an email) becomes one line again, so no sentence is translated
// by halves. Paragraphs stay apart (an empty line; a page break counts as one). Inside one, a
// line break stays before an item of a list and after a line much shorter than the widest, which
// ended on purpose (a greeting, an address); a paragraph of short lines only keeps them all.
// A line that goes on in small letters after one with no full stop always joins it: a sentence
// in a narrow column. A word cut with a hyphen at a line's end is made whole
function unwrap(text) {
    return String(text ?? "").replace(/\r\n?/g, "\n").replace(/\f/g, "\n\n").split(/\n[ \t]*(?:\n[ \t]*)+/).map(para => {
        const lines = para.split("\n").map(l => l.trim()).filter(l => l !== "");
        const widest = lines.reduce((w, l) => Math.max(w, l.length), 0);
        let out = "";
        lines.forEach((l, i) => {
            const before = i > 0 ? lines[i - 1] : "";
            if (i === 0)
                out = l;
            else if (listed.test(l) || !(/^[a-zà-ÿ]/.test(l) && !/[.!?:]$/.test(before)) && (widest < most.wrapped || before.length < widest * 0.6))
                out += "\n" + l;
            else if (/[a-zà-ÿ]-$/.test(out) && /^[a-zà-ÿ]/.test(l))
                out = out.slice(0, -1) + l;
            else
                out += (dense.test(out.slice(-1)) && dense.test(l[0]) ? "" : " ") + l;
        });
        return out;
    }).filter(para => para !== "").join("\n\n");
}

// At most most.chars of a text, unwrapped, cut back to the end of a paragraph, else of a sentence,
// else of a word, so no sentence is translated by halves: { text, cut }
function cut(text) {
    const t = unwrap(text);
    if (t.length <= most.chars)
        return { "text": t, "cut": false };
    const head = t.slice(0, most.chars);
    const least = most.chars / 2;
    let at = head.lastIndexOf("\n\n");
    if (at < least)
        at = Math.max(head.lastIndexOf(". "), head.lastIndexOf("! "), head.lastIndexOf("? "), head.lastIndexOf(".\n")) + 1;
    if (at < least)
        at = head.lastIndexOf(" ");
    return { "text": (at < least ? head : head.slice(0, at)).trim(), "cut": true };
}

// What a kept translation is found by: never the text itself
function key(from, to, text) {
    return Peek.hash(from + "|" + to + "|" + text);
}
