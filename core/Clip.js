.pragma library
.import "Drag.js" as Drag
.import "Menu.js" as Menu
.import "Watch.js" as Watch

// Files on the clipboard, both ways, kept pure so tests/clip.test.js pins every rule.
// Out: the job scripts/clip.py reads to own the selection (run/Files.qml, copy()): the file
// list for a file manager, the plain path for a terminal, a picture's bytes for whoever pastes
// pictures. In: Ctrl+V in the face (ShelfDaemon.qml, pasteHere()) reads the live clipboard with
// wl-paste, not DMS's history, which holds no usable file and misses whatever DMS skips.

// A terminal, or any field that takes words, asks for one of these and gets the path
const texts = ["text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT"];
// The picture types Ctrl+V takes first, the ones every reader knows before the rare ones
const pictures = ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp", "image/avif", "image/tiff", "image/svg+xml"];
// A pasted text past this stays off the shelf: one byte more is read, to know it was cut
const textCap = 1048576;

// --- out: copy ----------------------------------------------------------------------------------

// What clip.py offers for these files, or null when none has an absolute path. The file list
// carries each real file:// URI (core/Drag.js encodes every segment); text/plain is one path
// per line with no newline after the last, since a newline pasted in a terminal runs the line.
// image: the one file whose bytes may be offered as a picture; clip.py reads its header and
// offers only what it can serve.
function job(paths, primary) {
    const list = (paths ?? []).map(p => String(p ?? "")).filter(p => p.startsWith("/"));
    if (list.length === 0)
        return null;
    const uris = list.map(Drag.uri);
    return {
        "primary": primary === true,
        "paths": list,
        "image": list.length === 1 && Menu.imageMime(list[0]) !== "" ? list[0] : "",
        "offers": [
            { "types": ["x-special/gnome-copied-files"], "text": "copy\n" + uris.join("\n") },
            { "types": ["text/uri-list"], "text": uris.map(u => u + "\r\n").join("") },
            { "types": texts, "text": list.join("\n") }
        ]
    };
}

// -I: nothing beside the script or in the user's folders is imported
function copyArgv(script) {
    return ["python3", "-I", script];
}

// --- in: paste ----------------------------------------------------------------------------------

// wl-paste, not DMS's clipboard history, which keeps one type an entry: a file manager's files,
// a picture's own type and a password manager's hint would be lost

// The types the clipboard offers, one per line; exit 1 when nothing is copied, 124 when the
// compositor never answered (timeout: the key must come back), 127 without wl-paste
function listArgv(primary) {
    return ["timeout", "5", "wl-paste"].concat(primary ? ["--primary"] : [], ["--list-types"]);
}

// What Ctrl+V takes of those types: { kind, type }. A password manager's copy is a secret
// before anything is read. Files before a picture: a file manager's copy of a photo offers both
// and means the file. A picture before text: a browser's copied picture comes with its HTML.
function pick(typesText) {
    const types = String(typesText ?? "").split("\n").map(l => l.trim()).filter(l => l !== "");
    const first = wanted => wanted.find(t => types.includes(t)) ?? "";
    if (types.includes(Watch.HINT))
        return { "kind": "secret", "type": "" };
    const files = first(["text/uri-list", "x-special/gnome-copied-files"]);
    if (files !== "")
        return { "kind": "files", "type": files };
    const image = first(pictures) || (types.find(t => t.startsWith("image/")) ?? "");
    if (image !== "")
        return { "kind": "image", "type": image };
    const text = first(texts);
    return text !== "" ? { "kind": "text", "type": text } : { "kind": "empty", "type": "" };
}

// One type read as text, at most cap bytes and one more. timeout: an app that offers and never
// answers must not hang the key; head: a huge text never fills the shell's memory. The exit
// code is wl-paste's, not head's (it goes round the pipe on its own descriptor), so a read
// that failed is not taken for an empty text. A read head cut short may fail too: tooLong()
// is asked first.
function readArgv(type, primary, cap) {
    return ["sh", "-c", "exec 3>&1; s=$({ { timeout 10 wl-paste \"$@\"; echo $? >&4; } | head -c " + ((cap ?? textCap) + 1) + " >&3; } 4>&1); exit \"${s:-1}\"", "sh"].concat(primary ? ["--primary"] : [], ["--no-newline", "--type", type]);
}

// Whether a text read through readArgv was cut: the cap counts bytes, as head does, and a
// letter is up to four of them (a surrogate half counts two, so a pair makes its four)
function tooLong(text, cap) {
    const max = cap ?? textCap;
    if (text.length <= max / 4)
        return false;
    let bytes = 0;
    for (let i = 0; i < text.length && bytes <= max; i++) {
        const c = text.charCodeAt(i);
        bytes += c < 0x80 ? 1 : c < 0x800 || (c >= 0xd800 && c <= 0xdfff) ? 2 : 3;
    }
    return bytes > max;
}

// A copied picture's bytes straight into dest, never through QML's memory: private (0600),
// never over a file (set -C), and an empty read is a failure
function saveArgv(type, dest, primary) {
    return ["sh", "-c", "umask 077; set -C; timeout 30 wl-paste \"$@\" > \"$0\" && [ -s \"$0\" ]", dest].concat(primary ? ["--primary"] : [], ["--type", type]);
}

// The URIs of a uri-list or of a file manager's own list ("copy" or "cut", then one per line).
// file://localhost/ is this computer too (RFC 8089): it becomes the plain file:/// form.
function uris(text) {
    return String(text ?? "").split("\n").map(l => l.replace(/\r$/, "").trim().replace(/^file:\/\/localhost\//i, "file:///")).filter(l => l !== "" && l !== "copy" && l !== "cut" && !l.startsWith("#"));
}

// A path the document portal made for a sandboxed app: it stands for a file that lives elsewhere
function portal(path) {
    return /^\/run\/user\/\d+\/doc\/(?:by-app\/[^/]+\/)?[^/]+\/./.test(String(path ?? ""));
}

// The real path behind each portal path, which the portal writes on its file as an attribute:
// one answer per path, a NUL after each, the path itself when there is none
function hostArgv(paths) {
    return ["python3", "-I", "-c", "import os, sys\nfor p in sys.argv[1:]:\n    try:\n        h = os.getxattr(p, 'user.document-portal.host-path').rstrip(b'\\0')\n    except OSError:\n        h = b''\n    sys.stdout.buffer.write((h or os.fsencode(p)) + b'\\0')"].concat(paths);
}

// hostArgv's answer; paths as they are when it gave anything else (no python3)
function hosts(stdout, paths) {
    const list = String(stdout ?? "").split("\0").slice(0, -1);
    return list.length === paths.length && list.every(p => p.startsWith("/")) ? list : paths;
}

// Whether each pasted file can be read: one line per path, ok, denied or gone (a link whose
// file left is gone too)
function checkArgv(paths) {
    return ["sh", "-c", "for p; do if [ -r \"$p\" ]; then echo ok; elif [ -e \"$p\" ]; then echo denied; else echo gone; fi; done", "sh"].concat(paths);
}

// checkArgv's answer over the pasted URLs, urls[i] being the file of line i or "" for a link:
// { ok, gone, denied }. A link is never checked: it lands as text, as a dropped link does.
function checked(stdout, urls) {
    const lines = String(stdout ?? "").split("\n");
    const out = { "ok": [], "gone": 0, "denied": 0 };
    let n = 0;
    for (const url of urls) {
        const said = Drag.pathOf(url) === "" ? "ok" : lines[n++];
        if (said === "ok")
            out.ok.push(url);
        else if (said === "denied")
            out.denied++;
        else
            out.gone++;
    }
    return out;
}
