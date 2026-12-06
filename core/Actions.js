.pragma library

.import "Detect.js" as Detect
.import "Parse.js" as Parse

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// Leading icon of each kind of item
const glyph = {
    image: "image", pdf: "picture_as_pdf", doc: "description", iso: "album",
    archive: "folder_zip", video: "movie", audio: "music_note", file: "draft",
    command: "terminal", link: "link", color: "palette", secret: "key",
    otp: "pin", json: "data_object", text: "notes", markdown: "markdown", timestamp: "schedule",
    email: "mail", phone: "call", path: "folder", base64: "code", folder: "folder"
};

// One action. An empty running label means it is instant. The first choice is
// the one a quick drop applies; holding over the tile offers the others.
function act(icon, label, run, done, ok, choices) {
    return {
        "icon": icon,
        "label": label,
        "run": run || "",
        "done": done || "",
        "ok": ok !== false,
        "choices": choices || []
    };
}

// A real clipboard action: `key` tells the daemon what to do (see transform and outward)
function tool(key, icon, label, choices) {
    return Object.assign(act(icon, label, "", "", true, choices), { "key": key });
}

// What the clipboard tab really does with a text, never the history entry itself:
// a transform's result is pasted, the outward ones hand the text to another app
const open = tool("open", "open_in_new", "Open");
const qr = tool("qr", "qr_code_2", "QR code");
const outward = ["plain", "open", "qr", "reveal", "run"];

function sum(done, ok) {
    return act("fingerprint", "Checksum", "Checksum", done, ok, ["SHA-256", "SHA-1", "MD5"]);
}

const zip = act("folder_zip", "ZIP", "Compressing", "Compressed to ZIP");
// Its choices are the user's accounts, and its note why there are none: the daemon's (actions())
const cloud = Object.assign(act("cloud_upload", "Cloud", "Uploading", "Uploaded, link copied"), { "note": "" });

// The three handiest actions of each kind. Files also get the cloud: see actions().
// The same list feeds the preview's buttons and the tiles shown during a drag.
// `copied`: it also works on a copied picture, on a private copy the daemon puts on the shelf
const quick = {
    image: [Object.assign(act("transform", "Convert", "Converting", "Converted, " + Parse.size(421888), true, ["WebP", "PNG", "JPG", "AVIF"]), { "copied": true }),
            act("document_scanner", "Text", "Reading the text", "Text read (OCR)"),
            Object.assign(act("compress", "Shrink", "Compressing", "Shrunk, " + Parse.size(655360)), { "copied": true })],
    pdf: [act("compress", "Shrink", "Compressing", "Shrunk, " + Parse.size(120832)),
          act("image", "To images", "Exporting the pages", "3 images on the shelf", true, ["PNG", "JPG"]),
          act("document_scanner", "Text", "Reading the text", "Text read from the PDF")],
    doc: [act("picture_as_pdf", "To PDF", "Converting to PDF", "PDF ready"), zip, sum("SHA-256 computed")],
    iso: [sum("Checksum verified"),
          act("hard_drive", "Mount", "", "Image mounted"),
          act("folder_open", "Folder", "", "Folder opened"),
          // Opens the pane's list of USB drives (ui/FlashPicker.qml): nothing runs from the tile itself
          act("usb", "Flash to USB…")],
    archive: [act("unarchive", "Extract", "Extracting", "Extracted, 14 files"),
              act("list", "Contents", "", "14 files listed"),
              sum("Does not match", false)],
    video: [act("gif_box", "To GIF", "Converting to GIF", "GIF ready", true, ["480 px", "320 px", "720 px"]),
            act("compress", "Shrink", "Compressing", "Shrunk, " + Parse.size(8598323), true, ["Smaller files", "Balanced", "Better quality"]),
            act("music_note", "Audio", "Extracting the audio", "MP3 ready", true, ["MP3", "FLAC", "OGG", "WAV", "M4A", "Opus"])],
    audio: [act("transform", "Convert", "Converting", "Converted", true, ["MP3", "FLAC", "OGG", "WAV"]), zip, sum("SHA-256 computed")],
    file: [sum("SHA-256 computed"), zip, act("open_in_new", "Open", "", "Opened")],
    folder: [act("folder_open", "Open", "", "Opened"), zip],
    command: [tool("run", "play_arrow", "Run")],
    link: [open, tool("clean", "cleaning_services", "Clean"), qr],
    color: [tool("color", "swap_horiz", "Convert", ["RGB", "HSL", "HEX"])],
    secret: [act("visibility", "Show"), act("lock_open", "Not sensitive")],
    otp: [act("visibility", "Show")],
    json: [tool("format", "data_object", "Format"), tool("minify", "compress", "Minify")],
    text: [tool("plain", "format_clear", "Plain text"), tool("case", "match_case", "Case", ["abc", "ABC", "Abc"]),
           tool("trim", "format_align_left", "Trim"), tool("sort", "sort", "Sort lines"),
           tool("encode", "lock", "Encode", ["URL", "Base64"]), qr],
    timestamp: [tool("date", "event", "To date")],
    email: [open, qr],
    phone: [qr],
    path: [open, tool("reveal", "folder_open", "Folder")],
    base64: [tool("decode", "lock_open_right", "Decode", ["Base64", "URL"])]
};

// A note is text with marks: the same tools
quick.markdown = quick.text;

const files = ["image", "pdf", "doc", "iso", "archive", "video", "audio", "file", "folder"];

// A real clipboard row gets only the actions that really work; made-up rows get them all.
// A held secret's two have no key: the daemon does them itself (reveal, not sensitive).
// clouds: the Cloud tile's { choices, note }, as the daemon has them
function actions(kind, real, clouds) {
    const list = quick[kind] ?? [];
    return (files.includes(kind) ? list.concat([Object.assign({}, cloud, clouds)]) : list).filter(action => !real || action.key || action.copied || kind === "secret" || kind === "otp");
}

// What a drag can be dropped on: "see" is a button to hold, not a place to drop
function tiles(kind, real, clouds) {
    return actions(kind, real, clouds).filter(action => action.icon !== "visibility");
}

// The tiles a narrow strip holds with every label whole: while fits(list) is false, a spare tile
// goes, "Folder" first (Ctrl+Enter shows a file in its folder), then "Copy to" (the row menu has
// it). The kind's own actions always stay.
function roomy(list, fits) {
    let out = list;
    for (const spare of ["Folder", "Copy to"]) {
        if (fits(out))
            break;
        out = out.filter(tile => tile.label !== spare);
    }
    return out;
}

// What the pane says about an item, the Depot way: one or two figures with a small
// caption, and a pill for the one thing worth a warning. Made up in the mockup; the made-up
// files' sizes are bytes, so their rows (ShelfDaemon.seed) say them as real rows do.
const sizes = { image: 2202009, pdf: 348160, doc: 90112, iso: 2576980378, archive: 12582912, video: 50331648, audio: 8808038 };
const stats = {
    image: [[Parse.size(sizes.image), "size"], ["2560 × 1440", "pixels"]],
    pdf: [[Parse.size(sizes.pdf), "size"], ["3", "pages"]],
    doc: [[Parse.size(sizes.doc), "size"], ["12", "pages"]],
    iso: [[Parse.size(sizes.iso), "size"], ["a3f1…9c2e", "SHA-256"]],
    archive: [[Parse.size(sizes.archive), "size"], ["14", "files"]],
    video: [[Parse.size(sizes.video), "size"], ["1:24", "length"]],
    audio: [[Parse.size(sizes.audio), "size"], ["3:42", "length"]],
    file: [],
    folder: [["24", "items"]],
    command: [["bash", "shell"]],
    link: [["github.com", "site"]],
    color: [["253, 185, 117", "RGB"], ["30°, 97 %, 73 %", "HSL"]],
    secret: [],
    otp: [],
    json: [["3", "keys"]],
    text: [["7", "words"], ["37", "characters"]]
};

// [text, tone]: the tone is "error", "warning", "success" or "" for the item's own colour
const badge = {
    image: ["PNG", ""], pdf: ["PDF", ""], doc: ["DOCX", ""], iso: ["ISO", ""],
    archive: ["ZIP", ""], video: ["MP4", ""], audio: ["MP3", ""], file: ["File", ""], folder: ["Folder", ""],
    command: ["Rewrites the remote history", "error"], link: ["2 trackers", "warning"],
    color: ["Color", ""], secret: ["GitHub token", ""], otp: ["2FA code", ""],
    json: ["Valid JSON", "success"], text: ["Text", ""]
};

// A hue per kind, so an item is recognised by its colour: one of DMS's categorical accent slots
// (Theme.accents: red, orange, yellow, green, teal, blue, purple, pink), so it follows the theme.
// Kinds left out take the theme's.
const hue = {
    pdf: "red", doc: "blue", iso: "purple", archive: "yellow",
    video: "pink", audio: "teal", command: "green", link: "blue", json: "orange",
    folder: "yellow"
};

// How each kind shows itself in the preview; the others get a Material shape
const form = {
    pdf: "page", doc: "page", text: "page", markdown: "page", command: "terminal", link: "link",
    json: "code", color: "swatch", secret: "hidden", otp: "hidden", video: "poster",
    timestamp: "code", email: "contact", phone: "code", path: "code", base64: "code"
};

// The shape behind the icon of a file that has no picture to show
const shape = {
    image: "sunny", pdf: "pentagon", doc: "clover4", iso: "cookie12",
    archive: "gem", video: "cookie6", audio: "flower", file: "cookie9", folder: "arch"
};

const mono = ["command", "secret", "otp", "json", "color", "base64", "path", "timestamp"];

function pretty(kind, text) {
    if (kind !== "json")
        return text;
    try {
        return JSON.stringify(JSON.parse(text), null, 2);
    } catch (e) {
        return text;
    }
}

// A command as the terminal card draws it: rich text that Qt lays out as it lays out the plain
// text (every space, tab and line kept), so the field edited over it lines up glyph for glyph.
// The program of each line in bold (not on a line that goes on after a trailing "\"), every flag
// in `accent`.
function shell(text, accent) {
    const lines = String(text).replace(/\r\n?/g, "\n").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").split("\n");
    return "<span style=\"white-space:pre-wrap\">" + lines.map((line, i) => {
        let first = i === 0 || !lines[i - 1].endsWith("\\");
        return line.replace(/\S+/g, word => {
            const program = first;
            first = false;
            return word.startsWith("-") ? `<font color="${accent}">${word}</font>` : program ? `<b>${word}</b>` : word;
        });
    }).join("<br>") + "</span>";
}

// A secret as the list and the pane show it (Detect.mask: dots, then its last three characters).
// A held row carries only its mask, which stays as it is
function mask(text, kind) {
    return text.startsWith("•") ? text : Detect.mask(text, kind === "otp" ? "otp" : "secret");
}

function kindOf(name) {
    const ext = name.slice(name.lastIndexOf(".") + 1).toLowerCase();
    const kinds = {
        image: ["png", "jpg", "jpeg", "webp", "avif", "gif", "svg", "heic", "bmp"],
        pdf: ["pdf"], doc: ["docx", "doc", "odt", "pptx", "xlsx", "md", "html", "txt"],
        iso: ["iso", "img"], archive: ["zip", "7z", "tar", "gz", "xz", "zst", "rar"],
        video: ["mp4", "mkv", "webm", "mov"], audio: ["mp3", "flac", "ogg", "wav", "m4a", "opus"]
    };
    for (const kind in kinds)
        if (kinds[kind].includes(ext))
            return kind;
    return "file";
}

function countdown(seconds) {
    const s = Math.max(0, Math.ceil(seconds));
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
}

// A quarter turn to x, y; a straight line when there is no room to bend
function arc(rad, sweep, x, y) {
    return rad < 0.5 ? `L ${x} ${y} ` : `A ${rad} ${rad} 0 0 ${sweep} ${x} ${y} `;
}

// The current row (0..p wide, y0..y1) and the pane (p..w wide, full height) as one
// outline, an SVG path. Where they meet, the two inner corners curve the other way.
function outline(w, h, p, y0, y1, r) {
    if (p < r * 2)
        return `M ${r} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${r} ${h} ` + arc(r, 1, 0, h - r) + `L 0 ${r} ` + arc(r, 1, r, 0) + "Z";
    const a = Math.min(r, y0 / 2);
    const b = Math.min(r, (h - y1) / 2);
    return `M ${p + a} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${p + b} ${h} ` + arc(b, 1, p, h - b) + `L ${p} ${y1 + b} ` + arc(b, 0, p - b, y1) + `L ${r} ${y1} ` + arc(r, 1, 0, y1 - r) + `L 0 ${y0 + r} ` + arc(r, 1, r, y0) + `L ${p - a} ${y0} ` + arc(a, 0, p, y0 - a) + `L ${p} ${a} ` + arc(a, 1, p + a, 0) + "Z";
}

// Which of `count` equal cells of a band (w wide, top..top+h) holds the point x, y; -1 for
// none. A band still opening (under 20 px) holds nothing, so a drop never hits a half-drawn tile.
function cell(x, y, w, top, h, count) {
    if (count === 0 || h < 20 || x < 0 || x >= w || y < top || y >= top + h)
        return -1;
    return Math.min(count - 1, Math.floor(x / (w / count)));
}

// --- real clipboard text: transforms, figures, the row's status line --------------------------

// A copied colour as [r, g, b, a] (0-255, alpha 0-1), or null: #rgb(a), #rrggbb(aa), rgb(a)(), hsl(a)()
function rgbOf(text) {
    const t = text.trim().toLowerCase();
    let m = /^#([0-9a-f]{3,8})$/.exec(t);
    if (m && [3, 4, 6, 8].includes(m[1].length)) {
        const h = m[1].length < 6 ? m[1].replace(/./g, "$&$&") : m[1];
        const n = [0, 2, 4, 6].map(i => parseInt(h.slice(i, i + 2), 16));
        return [n[0], n[1], n[2], h.length === 8 ? Math.round(n[3] / 255 * 100) / 100 : 1];
    }
    m = /^(rgb|hsl)a?\(\s*([\d.]+)(?:deg)?%?(?:\s*,\s*|\s+)([\d.]+)%?(?:\s*,\s*|\s+)([\d.]+)%?(?:\s*[,\/]\s*([\d.]+)(%?))?\s*\)$/.exec(t);
    // [\d.]+ also takes "." or "1..2"
    if (!m || [m[2], m[3], m[4], m[5] ?? "0"].some(v => !isFinite(+v)))
        return null;
    const a = m[5] === undefined ? 1 : Math.min(1, +m[5] / (m[6] ? 100 : 1));
    if (m[1] === "rgb")
        return [+m[2], +m[3], +m[4]].map(v => Math.min(255, Math.round(v))).concat([a]);
    const hh = (+m[2] % 360) / 360, s = Math.min(1, m[3] / 100), l = Math.min(1, m[4] / 100);
    const q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q;
    const f = t => {
        t = (t + 1) % 1;
        return t < 1 / 6 ? p + (q - p) * 6 * t : t < 1 / 2 ? q : t < 2 / 3 ? p + (q - p) * (2 / 3 - t) * 6 : p;
    };
    return [f(hh + 1 / 3), f(hh), f(hh - 1 / 3)].map(v => Math.round(v * 255)).concat([a]);
}

function hslOf(c) {
    const [r, g, b] = c.slice(0, 3).map(v => v / 255);
    const max = Math.max(r, g, b), min = Math.min(r, g, b), l = (max + min) / 2, d = max - min;
    const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
    const h = d === 0 ? 0 : max === r ? ((g - b) / d + 6) % 6 : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    return [Math.round(h * 60) % 360, Math.round(s * 100), Math.round(l * 100)];
}

// "RGB", "HSL" or "HEX", keeping the alpha when there is one
function convert(text, to) {
    const c = rgbOf(text);
    if (!c)
        return null;
    const alpha = c[3] < 1;
    if (to === "HEX")
        return "#" + c.slice(0, 3).concat(alpha ? [Math.round(c[3] * 255)] : []).map(v => v.toString(16).padStart(2, "0")).join("").toUpperCase();
    if (to === "HSL") {
        const h = hslOf(c);
        return (alpha ? "hsla(" : "hsl(") + h[0] + ", " + h[1] + "%, " + h[2] + "%" + (alpha ? ", " + c[3] : "") + ")";
    }
    return (alpha ? "rgba(" : "rgb(") + c.slice(0, 3).join(", ") + (alpha ? ", " + c[3] : "") + ")";
}

// Base64 of the text's UTF-8 bytes, and back. Hand-made: Qt.btoa/atob warn on Qt 6.11.
const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
function toBase64(text) {
    const bytes = unescape(encodeURIComponent(text));
    let out = "";
    for (let i = 0; i < bytes.length; i += 3) {
        const n = (bytes.charCodeAt(i) << 16) | ((bytes.charCodeAt(i + 1) || 0) << 8) | (bytes.charCodeAt(i + 2) || 0);
        out += alphabet[n >> 18 & 63] + alphabet[n >> 12 & 63] + (i + 1 < bytes.length ? alphabet[n >> 6 & 63] : "=") + (i + 2 < bytes.length ? alphabet[n & 63] : "=");
    }
    return out;
}

// null when it is not base64; bytes that are not UTF-8 come back as Latin-1
function fromBase64(data) {
    const s = String(data || "").replace(/[\s=]/g, "");
    const bytes = [];
    let bits = 0, value = 0;
    for (const c of s) {
        const v = alphabet.indexOf(c);
        if (v < 0)
            return null;
        value = (value << 6) | v;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            bytes.push((value >> bits) & 0xff);
        }
    }
    const chunks = [];
    for (let i = 0; i < bytes.length; i += 8192)
        chunks.push(String.fromCharCode.apply(null, bytes.slice(i, i + 8192)));
    const binary = chunks.join("");
    try {
        return decodeURIComponent(escape(binary));
    } catch (e) {
        return binary;
    }
}

// A copied date or Unix time as "2026-11-29 14:05:09", local time unless utc; null when it is none
function dateOf(text, utc) {
    const t = text.trim();
    const ms = /^\d{10}$/.test(t) ? +t * 1000 : /^\d{13}$/.test(t) ? +t : Date.parse(t);
    if (!Detect.isTimestamp(t) || isNaN(ms))
        return null;
    const d = new Date(ms);
    const get = part => utc ? d["getUTC" + part]() : d["get" + part]();
    const two = v => String(v).padStart(2, "0");
    return get("FullYear") + "-" + two(get("Month") + 1) + "-" + two(get("Date")) + " " + two(get("Hours")) + ":" + two(get("Minutes")) + ":" + two(get("Seconds"));
}

function json(text, indent) {
    try {
        return JSON.stringify(JSON.parse(text), null, indent);
    } catch (e) {
        return null;
    }
}

function decodeUrl(text) {
    try {
        return decodeURIComponent(text);
    } catch (e) {
        return null;
    }
}

// The text a transform pastes, or null when this text cannot take it
function transform(key, choice, text) {
    switch (key) {
    case "case":
        return choice === "ABC" ? text.toUpperCase() : choice === "Abc" ? text.toLowerCase().replace(/(^|\s)(\S)/g, (m, gap, c) => gap + c.toUpperCase()) : text.toLowerCase();
    case "trim":
        return text.trim();
    case "sort":
        return text.split("\n").sort((a, b) => a.localeCompare(b)).join("\n");
    case "encode":
        return choice === "Base64" ? toBase64(text) : encodeURIComponent(text);
    case "decode":
        return choice === "URL" ? decodeUrl(text.trim()) : fromBase64(text.trim());
    case "format":
        return json(text, 2);
    case "minify":
        return json(text);
    case "color":
        return convert(text, choice || "RGB");
    case "clean":
        return Detect.cleanLink(text.trim()).url;
    case "date":
        return dateOf(text, false);
    }
    return null;
}

// Where "open" sends a copied link, address or path ("" for none). A path comes back as is
// (~ left for the daemon, which knows the home folder).
function target(kind, text) {
    const t = text.trim();
    if (kind === "link")
        return /^www\./i.test(t) ? "https://" + t : t;
    if (kind === "email")
        return /^mailto:/i.test(t) ? t : "mailto:" + t;
    return kind === "path" ? t : "";
}

// What a risky command may do, in words, for the pane's red pill; the first risk found wins
const danger = {
    "rm -rf": tr("Deletes files for good"), "chmod -R 777": tr("Opens files to everyone"),
    "force push": tr("Rewrites the remote history"), "sudo": tr("Runs as administrator"),
    "pipe into a shell": tr("Runs a downloaded script"), "dd": tr("Writes raw to a disk"),
    "mkfs": tr("Formats a disk"), "fork bomb": tr("Freezes the computer"),
    "hidden characters": tr("Hides characters")
};

const named = {
    text: tr("Text"), markdown: tr("Markdown"), link: tr("Link"), color: tr("Color"), json: tr("JSON"), command: tr("Command"),
    timestamp: tr("Date"), email: tr("Email"), phone: tr("Phone"), path: tr("Path"), base64: tr("Base64"),
    image: tr("Image")
};

// The pane's figures and pill for a real row of either tab: { stats: [[value, caption]], badge: [text, tone, arg] }.
// Values are the item's own (shown as is); captions and pill texts go through I18n; a pill with
// an arg shows its %1 filled in. What is not known is left out. Made-up rows keep the tables above.
function facts(row, full) {
    // The feed's short preview until the whole text comes; a shelf row has none (its title is a file name)
    const text = full !== "" ? full : row.plain || "";
    const kind = row.kind;
    const words = text.trim() === "" ? 0 : text.trim().split(/\s+/).length;
    const own = [named[kind] || tr("Text"), ""];
    // A held secret: no figure of its text, which the row only has masked; its label in sub
    if (kind === "secret" || kind === "otp")
        return { stats: [], badge: [row.sub || "", "warning"] };
    // A file, or a picture: its size (the feed gives it as text, the shelf in bytes), its pixels when the feed knows them, its format from its mime or its name. No mime on a
    // shelf row. A folder's count comes from its listing.
    if (files.includes(kind)) {
        const name = row.title || "";
        const format = String(row.mime || "").split("/")[1] || (name.lastIndexOf(".") > 0 ? name.slice(name.lastIndexOf(".") + 1) : "");
        const size = typeof row.size === "string" ? row.size : kind === "folder" ? "" : Parse.size(row.size);
        return { stats: [[size, tr("size")], [row.pixels || "", tr("pixels")]].filter(f => f[0] !== ""),
                 badge: kind === "folder" ? [tr("Folder"), ""] : format ? ["%1", "", format.toUpperCase()] : [named[kind] || tr("File"), ""] };
    }
    // A dropped text not read back yet: nothing to count
    if (text.trim() === "")
        return { stats: [], badge: own };
    if (kind === "json") {
        const value = (() => { try { return JSON.parse(text); } catch (e) { return null; } })();
        if (value === null)
            return { stats: [], badge: own };
        return { stats: [[String(Object.keys(value).length), Array.isArray(value) ? tr("items") : tr("keys")]], badge: [tr("Valid JSON"), "success"] };
    }
    if (kind === "link") {
        const host = text.trim().replace(/^[a-z]+:\/\//i, "").split(/[\/?#]/)[0];
        const removed = Detect.cleanLink(text.trim()).removed;
        return { stats: [[host, tr("site")], [String(removed), tr("trackers")]], badge: removed > 0 ? [tr("%1 trackers"), "warning", removed] : [tr("No trackers"), "success"] };
    }
    if (kind === "color") {
        const c = rgbOf(text);
        return { stats: c ? [[c.slice(0, 3).join(", "), "RGB"], [hslOf(c).map((v, i) => v + (i ? " %" : "°")).join(", "), "HSL"]] : [], badge: own };
    }
    if (kind === "command") {
        const risk = Detect.risk(text)[0];
        return { stats: [[String(text.split("\n").length), tr("lines")], [String(words), tr("words")]], badge: risk ? [danger[risk], "error"] : own };
    }
    if (kind === "timestamp")
        return { stats: [[dateOf(text, false) || "", tr("local time")]], badge: own };
    return { stats: [[String(words), tr("words")], [String([...text].length), tr("characters")]], badge: own };
}

// A shelf file's status line, "PNG · 2.1 MiB": its format from its name's extension, then its size;
// a folder's is empty (its pane counts its entries). `pixels`, a picture's "1200 × 1200" when
// given, goes between the two
function fileLine(kind, name, size, pixels) {
    const dot = name.lastIndexOf(".");
    return kind === "folder" ? "" : (dot > 0 ? name.slice(dot + 1).toUpperCase() + " · " : "") + (pixels ? pixels + " · " : "") + Parse.size(size);
}

// A backend time as milliseconds: Unix seconds, milliseconds or an ISO string; 0 when unknown
function msOf(time) {
    if (typeof time === "number")
        return time > 0 && time < 1e12 ? time * 1000 : time;
    const n = Date.parse(time || "");
    return isNaN(n) ? 0 : n;
}

// The row's status line, as [template, arg]: "Link · %1 min ago" is ["Link", "%1 min ago", 5]
function ago(time, now) {
    const ms = msOf(time);
    if (ms === 0)
        return ["", 0];
    const min = Math.floor(Math.max(0, now - ms) / 60000);
    return min < 1 ? [tr("just now"), 0] : min < 60 ? [tr("%1 min ago"), min] : min < 1440 ? [tr("%1 h ago"), Math.floor(min / 60)] : [tr("%1 d ago"), Math.floor(min / 1440)];
}
