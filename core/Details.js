.pragma library
.import "Parse.js" as Parse

// What one action did, as the pane's action card tells it: the done line (the outcome, never the
// copy that came with it), a plain sentence for a failure, the hash and its verdict, the facts
// before and after, and the last lines a tool printed on stderr. run/Jobs.qml fills one record
// per job; the daemon keeps it in memory under the item's id and its result's id, never on disk,
// and lets it go with the item. Pure, so tests/details.test.js checks every rule.
//
// A record: { action, choiceId, choice, kind, tool, commands, started, ended, log, ok, error,
// hash, algo, verdict, count, before, after, iso }. before and after hold what is known of the
// file then: { name, size, w, h, duration }, any of them missing.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// The name a hash goes by
const names = { "sha256": "SHA-256", "sha1": "SHA-1", "md5": "MD5", "sha512": "SHA-512" };

// stderr kept per job: the last lines, each cut, so a record stays a few KB at most
const tailLines = 10;
const lineChars = 240;

// The done line: [text, arg] to translate, arg only when the text has a %1. For a job that worked;
// a failure says its error instead.
function said(rec) {
    const id = rec.action || rec.choiceId || "";
    const choice = rec.choice || "";
    switch (id) {
    case "checksum":
        return rec.verdict === "identical" ? [tr("Checksum verified")] : rec.verdict === "different" ? [tr("Does not match")] : [tr("%1 computed"), names[rec.algo] || choice];
    case "flash":
        return [tr("Written to %1"), rec.flash?.name ?? ""];
    case "verify":
        return rec.verdict === "identical" ? [tr("Verified")] : [tr("Does not match")];
    case "convert":
    case "pandoc":
    case "gif":
        return [tr("Converted to %1"), id === "gif" ? "GIF" : choice];
    case "pdf":
        return [tr("Converted to %1"), "PDF"];
    case "shrink":
        return [tr("File made smaller")];
    case "audio":
        return [tr("Audio saved as %1"), choice || "MP3"];
    case "pages":
        return [tr("Pages saved as %1"), choice];
    case "ocr":
        return [tr("Text read (OCR)")];
    case "text":
        return [tr("Text read from the PDF")];
    case "zip":
        return [tr("ZIP archive made")];
    case "merge":
        return [tr("PDFs merged")];
    case "clean":
        return [tr("Metadata removed")];
    case "resize":
        return [tr("Picture resized")];
    case "extract":
        return rec.count === 1 ? [tr("Extracted 1 file")] : rec.count > 1 ? [tr("Extracted %1 files"), String(rec.count)] : [tr("Archive extracted")];
    case "list":
        return rec.count >= 0 ? [tr("Listed %1 items"), String(rec.count)] : [tr("Contents listed")];
    case "mount":
        return [tr("Image mounted")];
    case "reveal":
        return [tr("Folder opened")];
    case "open":
        return [tr("Opened")];
    }
    return [tr("Done")];
}

// A printed result goes to the clipboard: a text read, a listing, a hash with nothing to compare
// with. A mount's line or a compared hash stays on the card.
function copies(rec) {
    const id = rec.action || rec.choiceId || "";
    return ["ocr", "text", "list"].includes(id) || id === "checksum" && !rec.verdict;
}

// What went wrong, in plain words, from the exit code and the last stderr lines. The raw lines
// stay in the record, for the card's Details.
const plainErrors = [
    [/not a mountable filesystem|wrong fs type|bad superblock/i, tr("The file is not a valid ISO image.")],
    [/cannot open the file as|is not archive|unsupported archive/i, tr("The file is not a valid archive.")],
    [/wrong password|enter password/i, tr("The archive needs a password.")],
    [/no space left/i, tr("The disk is full.")],
    [/permission denied|not authorized|not permitted/i, tr("Permission was refused.")],
    [/no such file or directory/i, tr("The file is no longer there.")],
    [/invalid data found|moov atom not found|cannot read input|could not open|unsupported image/i, tr("The file could not be read.")]
];

function plain(code, log) {
    if (code === 127 || code === -1)
        return tr("The tool could not be started.");
    const text = (log || []).join("\n");
    const hit = plainErrors.find(([re]) => re.test(text));
    return hit ? hit[1] : tr("The action stopped with an error.");
}

// log with what a tool printed added: blank lines and 7z's redraws dropped, each line cut, only
// the last few kept. A new array.
function tail(log, text) {
    const lines = String(text ?? "").split(/\r\n|\r|\n|\x08+/).map(l => l.trim()).filter(l => l !== "").map(l => l.length > lineChars ? l.slice(0, lineChars - 1) + "…" : l);
    return (log || []).concat(lines).slice(-tailLines);
}

// Seconds left from the time spent and the share done, -1 while it cannot be told
function left(elapsedMs, progress) {
    if (!(progress > 0.02) || progress >= 1 || !(elapsedMs > 1000))
        return -1;
    return Math.ceil(elapsedMs / 1000 * (1 - progress) / progress);
}

// "1.4 s", "12 s", "1:05"
function took(ms) {
    const s = Math.max(0, ms || 0) / 1000;
    return s < 10 ? Math.round(s * 10) / 10 + " s" : s < 60 ? Math.round(s) + " s" : Parse.duration(s);
}

// A long hash cut in the middle: its first and last characters, which is what people compare
function middle(hash, keep) {
    const k = keep || 8;
    const h = String(hash ?? "");
    return h.length <= k * 2 + 1 ? h : h.slice(0, k) + "…" + h.slice(-k);
}

function extOf(name) {
    const base = String(name ?? "").slice(String(name ?? "").lastIndexOf("/") + 1);
    const dot = base.lastIndexOf(".");
    return dot > 0 ? base.slice(dot + 1).toUpperCase() : "";
}

// The card's before and after lines, [label, before, after, note], each only when it is known:
// the size and how it changed, the file type when it changed, the pixels, the length. A side
// not known is "".
function changes(before, after) {
    const b = before || {}, a = after || {};
    const out = [];
    const known = v => typeof v === "number" && v >= 0;
    if (known(b.size) || known(a.size)) {
        const note = known(b.size) && known(a.size) && b.size > 0 ? Math.round((a.size - b.size) / b.size * 100) : null;
        out.push([tr("Size"), known(b.size) ? Parse.size(b.size) : "", known(a.size) ? Parse.size(a.size) : "", note === null ? "" : (note > 0 ? "+" : note < 0 ? "−" : "") + Math.abs(note) + " %"]);
    }
    const [fb, fa] = [extOf(b.name), extOf(a.name)];
    if (fb !== "" && fa !== "" && fb !== fa)
        out.push([tr("File type"), fb, fa, ""]);
    const px = f => f.w > 0 && f.h > 0 ? f.w + " × " + f.h : "";
    if (px(b) !== "" || px(a) !== "")
        out.push([tr("Pixels"), px(b), px(a), ""]);
    const len = f => f.duration > 0 ? Parse.duration(f.duration) : "";
    if (len(b) !== "" || len(a) !== "")
        out.push([tr("Length"), len(b), len(a), ""]);
    return out;
}

// ffprobe's JSON (-show_entries stream=width,height:format=size,duration -of json): { size, w, h,
// duration }, each only when it was there. A still picture's duration is no length.
function probed(json, timed) {
    let v;
    try {
        v = JSON.parse(json);
    } catch (e) {
        return {};
    }
    const out = {};
    const pic = (v.streams || []).find(s => s.width > 0 && s.height > 0);
    if (pic) {
        out.w = pic.width;
        out.h = pic.height;
    }
    const size = Number(v.format?.size);
    if (size >= 0 && v.format?.size !== undefined)
        out.size = size;
    const d = Number(v.format?.duration);
    if (timed && d > 0)
        out.duration = d;
    return out;
}

// stat -L -c "%s %F" of the original and the result, one line each: the sizes of plain files
function sizes(stdout) {
    return String(stdout ?? "").split("\n").filter(l => l !== "").map(l => {
        const m = l.match(/^(\d+) regular (empty )?file$/);
        return m ? Number(m[1]) : -1;
    });
}

// 7z's summary after an extraction: "Files: N", or one file when it names only its size
function extracted(stdout) {
    const text = String(stdout ?? "");
    const m = text.match(/^Files: (\d+)$/m);
    return m ? Number(m[1]) : /Everything is Ok/.test(text) && /^Size: /m.test(text) ? 1 : -1;
}

// udisksctl mount's "Mounted /dev/loop0p1 at /run/media/u/DISK": the folder, "" when none
function mountPoint(text) {
    const m = String(text ?? "").match(/^Mounted \S+ at (.+?)\.?$/m);
    return m ? m[1] : "";
}

// An ISO image as `file -b` and its volume descriptor's creation date (16 digits, read at byte
// 33581) tell it: { label, bootable, date }, null when it is no ISO 9660 image. file gives no date.
function iso(fileOut, stamp) {
    const text = String(fileOut ?? "").trim();
    if (!/^ISO 9660/.test(text))
        return null;
    const label = text.match(/'([^']*)'/);
    const d = String(stamp ?? "").match(/^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})/);
    const date = d && d[1] !== "0000" ? d[1] + "-" + d[2] + "-" + d[3] + " " + d[4] + ":" + d[5] : "";
    return { "label": label ? label[1].trim() : "", "bootable": /\(bootable\)/.test(text), "date": date };
}

// The daemon's map of records: rec under each of ids (the item's, its result's). A new map.
function put(map, ids, rec) {
    const out = Object.assign({}, map);
    ids.filter(id => id !== "" && id !== undefined && id !== null).forEach(id => out[id] = rec);
    return out;
}

// The ids leaving the shelf take their record along; the other ids keep it. A new map.
function drop(map, gone) {
    const out = Object.assign({}, map);
    gone.forEach(id => delete out[id]);
    return out;
}

// The card's heading, [action, choice]: the action's label to translate, then the hash used or
// the choice, "" when it only repeats the action (Text) or the action is a stack's
function heading(rec) {
    const choice = rec.algo ? names[rec.algo] || rec.choice : rec.choice || "";
    return [rec.label || "", choice === rec.label || rec.kind === "stack" ? "" : choice];
}
