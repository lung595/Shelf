.pragma library

.import "Catalogue.js" as Catalogue
.import "Code.js" as Code

// The real preview of a shelf file: which view its name (or a mime, when one is known) gives it,
// its language, the fixed argv of the programs that read it (stat, head, bat, pandoc, soffice,
// pdfinfo, pdftoppm), where a rendered PDF page and an office document made a PDF are kept, the
// bounds of what is read and kept, and the small LRU of previews already made. Pure functions so
// gjs tests cover them; ui/FilePreview.qml runs the programs, only for the selected row, and
// shows the answers.

// What one preview reads or keeps of a file or of a program's answer, and how many previews
// stay in memory. bat's coloured answer is larger than its text: past "coloured" it is dropped
const most = { "bytes": 65536, "lines": 500, "kept": 20, "coloured": 1048576 };
// How long soffice may take to make an office document a PDF, in seconds: then it is killed
const convert = 30;

const markdown = ["md", "markdown", "mdown", "mkd"];
// pandoc's reader of each office format, named so pandoc never guesses one. pandoc reads xlsx
// and pptx from 3.8.3 on only: an older one says it cannot, and the pane says so
const office = { "docx": "docx", "odt": "odt", "rtf": "rtf", "epub": "epub", "xlsx": "xlsx", "pptx": "pptx" };
// A text file's bat language (Code.labels' keys); "" leaves it to bat, which knows a file by its name
const langs = {
    "py": "py", "sh": "bash", "bash": "bash", "zsh": "bash", "js": "js", "mjs": "js", "cjs": "js", "ts": "ts",
    "json": "json", "yaml": "yaml", "yml": "yaml", "toml": "toml", "qml": "qml", "c": "c", "h": "c", "cpp": "cpp",
    "cc": "cpp", "cxx": "cpp", "hpp": "cpp", "rs": "rs", "go": "go", "lua": "lua", "css": "css", "html": "html",
    "htm": "html", "sql": "sql", "java": "java", "diff": "diff", "patch": "diff",
    "txt": "", "log": "", "conf": "", "ini": "", "cfg": "", "xml": "", "csv": "", "tsv": "", "env": "", "service": ""
};
// The families ui/peek/ shows (one <Family>Peek.qml each, its argv in core/peek/<Family>.js), by
// extension. "ts" stays TypeScript and "img" stays the plain preview: both names mean too much
const families = {
    "image": ["png", "jpg", "jpeg", "webp", "gif", "bmp", "tif", "tiff", "heic", "heif", "avif", "jxl", "svg"],
    "video": ["mp4", "mkv", "webm", "mov", "avi", "m4v", "wmv", "flv", "mpg", "mpeg", "ogv", "3gp"],
    "audio": ["mp3", "flac", "ogg", "oga", "opus", "wav", "m4a", "aac", "wma", "aif", "aiff"],
    "iso": ["iso"],
    "archive": ["zip", "tar", "gz", "tgz", "bz2", "tbz2", "xz", "txz", "zst", "7z", "rar"],
    "package": ["rpm", "deb", "flatpak", "flatpakref", "flatpakrepo", "appimage"],
    "font": ["ttf", "otf", "ttc", "woff", "woff2"],
    "json": ["json", "geojson", "jsonl"],
    "log": ["log"]
};
// The forms ui/FilePreview.qml loads from ui/peek/ (the older four it draws itself), and the
// program each cannot do without: missing, the plain preview stays with its greyed Install
const loaded = { "image": "Media", "video": "Media", "audio": "Audio", "iso": "Box", "archive": "Box", "package": "Box",
                 "font": "Misc", "folder": "Misc", "binary": "Misc", "json": "Text", "log": "Text" };
// The forms whose file is plain text, which the editor, Compare and "Copy contents" take
const texts = ["code", "json", "log"];
const needs = { "video": "ffprobe", "audio": "ffprobe", "iso": "7z", "archive": "7z", "font": "fc-scan", "binary": "file" };
// Text files known by their whole name, as bat knows them
const named = ["makefile", "dockerfile", "readme", "license", "copying", "changelog", "authors", ".bashrc", ".zshrc", ".profile", ".gitignore", ".editorconfig"];

function extOf(name) {
    return Catalogue.extOf(String(name ?? "")).toLowerCase();
}

// "md", "code", "pdf", "office", a family of ui/peek/ ("image", "video", "audio", "iso",
// "archive", "package", "font", "json", "log"), "binary" for any other file, or "" for no name. A
// shelf row has no mime: its name decides; a text/* mime makes any other file a text one. A
// folder is "folder", by its row, never by its name (ui/FilePreview.qml)
function form(name, mime) {
    const ext = extOf(name);
    const type = String(mime ?? "");
    for (const f in families)
        if (families[f].includes(ext))
            return f;
    if (markdown.includes(ext) || type === "text/markdown")
        return "md";
    if (ext === "pdf" || type === "application/pdf")
        return "pdf";
    if (office[ext])
        return "office";
    const base = String(name ?? "").slice(String(name ?? "").lastIndexOf("/") + 1).toLowerCase();
    return ext in langs || named.includes(base) || type.startsWith("text/") ? "code" : base !== "" ? "binary" : "";
}

// { lang, label } from the file's extension, null when it names no language Code knows
function langOf(name) {
    const lang = langs[extOf(name)] ?? "";
    return lang ? { "lang": lang, "label": Code.labels[lang] } : null;
}

// The badge of a text file in no known language: its extension, "" for a plain .txt or none
function labelOf(name) {
    const ext = extOf(name);
    return ext === "txt" ? "" : ext.toUpperCase();
}

// --- programs: the path always last, after "--" -----------------------------------------
// "%Y %s": its mtime, so an edited file is read again, and its size, so a cut read says so
function statArgv(path) {
    return ["stat", "-L", "-c", "%Y %s", "--", path];
}

// { stamp, size } of stat's answer, null when it is not one
function stamped(out) {
    const m = /^(\d+) (\d+)\s*$/.exec(String(out ?? ""));
    return m ? { "stamp": m[1], "size": Number(m[2]) } : null;
}

function headArgv(path) {
    return ["head", "-c", String(most.bytes), "--", path];
}

// bat reads the file itself; lang "" lets it pick the syntax from the file's name
function batArgv(lang, path) {
    return ["bat", "--no-config", "--color=always", "--paging=never", "--style=plain", "--wrap=never", "--theme=ansi",
            "--line-range=:" + most.lines].concat(lang ? ["--language", lang] : []).concat(["--", path]);
}

// --sandbox: pandoc reads the named file only, never one a document points to
function pandocArgv(path) {
    return ["pandoc", "--sandbox", "--from=" + (office[extOf(path)] ?? "docx"), "--to=gfm", "--", path];
}

// The office document as a PDF, into outDir (soffice names it <stem>.pdf), its own profile so a
// running LibreOffice is never joined, killed past `convert` seconds. soffice takes no "--": a path
// that starts with "/" cannot be read as an option, so any other is refused (null)
function officeArgv(path, outDir, profile) {
    if (!String(path).startsWith("/") || !String(outDir).startsWith("/"))
        return null;
    return ["timeout", "-k", "5", String(convert), "soffice", "-env:UserInstallation=file://" + String(profile).split("/").map(encodeURIComponent).join("/"),
            "--headless", "--convert-to", "pdf", "--outdir", outDir, path];
}

// The PDF soffice writes in outDir, named after the document as Catalogue.stem names it
function officeOut(outDir, path) {
    return outDir + "/" + Catalogue.stem(String(path)) + ".pdf";
}

function pdfinfoArgv(path) {
    return ["pdfinfo", "--", path];
}

// pdfinfo's "Pages:" line; 0 when it has none
function pages(out) {
    const m = /^Pages:\s+(\d+)\s*$/m.exec(String(out ?? ""));
    return m ? Number(m[1]) : 0;
}

// One page, 96 dpi, to <prefix>.png (-singlefile: no page number added to the name)
function pageArgv(path, page, prefix) {
    return ["pdftoppm", "-png", "-r", "96", "-f", String(page), "-l", String(page), "-singlefile", "--", path, prefix];
}

// --- where and what is kept ------------------------------------------------------------
// FNV-1a over the UTF-16 units, twice with two seeds: 16 hex digits, enough to tell the
// shelf's files apart in a file name
function hash(s) {
    const half = seed => {
        let h = seed >>> 0;
        for (let i = 0; i < s.length; i++)
            h = Math.imul(h ^ s.charCodeAt(i), 16777619) >>> 0;
        return h.toString(16).padStart(8, "0");
    };
    return half(2166136261) + half(84696351);
}

// The row's folder of rendered pages under the cache, which goes when the row leaves the shelf.
// A place's rows ("place<n>", new at each listing) share "place", which goes when the place
// closes: the file names inside already tell files and mtimes apart
function pagesDir(root, id) {
    return root + "/preview/" + String(id).replace(/^place\d+$/, "place").replace(/[^A-Za-z0-9_-]/g, "_");
}

// A page's file name without ".png": per file, mtime and page
function pageFile(root, id, path, stamp, page) {
    return pagesDir(root, id) + "/" + hash(String(path)) + "-" + String(stamp).replace(/\D/g, "") + "-" + Math.max(1, Math.floor(page));
}

// An office document made a PDF, per file and mtime in the row's folder; soffice writes it in
// <file>.part first, so one killed half way is never taken for whole
function officePdf(root, id, path, stamp) {
    return pagesDir(root, id) + "/" + hash(String(path)) + "-" + String(stamp).replace(/\D/g, "") + ".pdf";
}

// Per row too: a page's PNG goes with its row, so the same file shelved again draws it again
function key(id, path, stamp, kind, page) {
    return [id, path, stamp, kind, page ?? 0].join("|");
}

// What head read, as whole lines: a file larger than the read is cut at its last newline
function head(out, size) {
    let text = String(out ?? "");
    const cut = size > most.bytes || text.length > most.bytes;
    if (cut) {
        text = text.slice(0, most.bytes);
        text = text.includes("\n") ? text.slice(0, text.lastIndexOf("\n") + 1) : text.replace(/[\uD800-\uDBFF\uFFFD]$/, "");
    }
    return { "text": text, "cut": cut };
}

// pandoc's answer, at most "bytes" long, cut the same way
function answer(out) {
    return head(out, String(out ?? "").length);
}

// Markdown Qt may render without reaching anything: a "<" that would open HTML (an <img>, a
// <link>) and a "![" that would load an image get a zero-width space after them. Same look,
// in code too, and only text and links are left
function tame(text) {
    return String(text ?? "").replace(/<(?=[A-Za-z\/!?])/g, "<\u200B").replace(/!\[/g, "!\u200B[");
}

// Markdown links drawn in the theme's colour: Qt's own Markdown draws them in the system's link
// colour, unreadable on a dark pane, so each [label](url) becomes the <a> Qt then draws with its
// own colour. Fenced and indented code and code spans keep their text; a link these rules miss
// (one over two lines, a bare URL) keeps the system's colour, and opens the same
function ink(text, colour) {
    let fenced = "";
    return String(text ?? "").split("\n").map(line => {
        const fence = /^ {0,3}(`{3,}|~{3,})/.exec(line);
        if (fence) {
            fenced = !fenced ? fence[1][0] : fence[1][0] === fenced ? "" : fenced;
            return line;
        }
        if (fenced || /^(?: {4}|\t)/.test(line))
            return line;
        return line.replace(/\[([^\[\]\n]+)\]\(([^()\s]+)(?:\s+"[^"\n]*")?\)/g, (all, label, url, at, whole) =>
            whole.slice(0, at).split("`").length % 2 === 0 ? all
            : "<a href=\"" + url.replace(/&/g, "&amp;").replace(/"/g, "&quot;") + "\" style=\"color:" + colour + "\">" + label.replace(/</g, "&lt;") + "</a>");
    }).join("\n");
}

// A clicked link that may open (web and mail only); "" for any other
function link(url) {
    const u = String(url ?? "").trim();
    return /^(?:https?:\/\/|mailto:)\S+$/i.test(u) ? u : "";
}

// --- the LRU ---------------------------------------------------------------------------
function lru(size) {
    return { "size": size ?? most.kept, "keys": [], "values": {} };
}

// The value, now the most recent; undefined when it is not kept
function get(cache, k) {
    if (!(k in cache.values))
        return undefined;
    cache.keys.splice(cache.keys.indexOf(k), 1);
    cache.keys.push(k);
    return cache.values[k];
}

// Keeps the value; returns the values pushed out, oldest first, for the caller to clear
function put(cache, k, value) {
    if (k in cache.values)
        cache.keys.splice(cache.keys.indexOf(k), 1);
    cache.keys.push(k);
    cache.values[k] = value;
    const out = [];
    while (cache.keys.length > cache.size) {
        const old = cache.keys.shift();
        out.push(cache.values[old]);
        delete cache.values[old];
    }
    return out;
}
