.pragma library

.import "../Parse.js" as Parse
.import "../Files.js" as Files
.import "../Peek.js" as Peek

// Pure logic of the Box family's Space preview (ui/peek/BoxPeek.qml): an ISO image, an archive
// or a package. The fixed argv of file, 7z, rpm, ar, tar, head and scripts/hash.py, the file's
// path last; what their output says, read within bounds; an archive's entries as a tree whose
// folders fold. Nothing here runs or opens the file: the view does, through ui/peek/Runs.qml.

// What is read of a program's output at most: past it the run is killed and the answer said cut
const most = { "list": 8 * 1024 * 1024, "control": 1024 * 1024, "ini": 16384, "files": 500, "value": 300 };

// "rpm", "deb", "ref" (.flatpakref, .flatpakrepo: small ini files) or "blob" (a .flatpak bundle,
// an AppImage: only what file says of them, never run)
function sort(name) {
    const ext = Peek.extOf(name);
    return ext === "rpm" || ext === "deb" ? ext : ext === "flatpakref" || ext === "flatpakrepo" ? "ref" : "blob";
}

function fileArgv(path) {
    return ["file", "-b", "--", path];
}

// -slt: one block per entry; -ba: no header; -p with no password: an archive with hidden names
// fails instead of asking on stdin (as run/Files.qml lists one)
function listArgv(path) {
    return ["7z", "l", "-slt", "-ba", "-p", "--", path];
}

function rpmInfoArgv(path) {
    return ["rpm", "-qip", "--", path];
}

function rpmFilesArgv(path) {
    return ["rpm", "-qlp", "--", path];
}

function arArgv(path) {
    return ["ar", "t", "--", path];
}

function headArgv(path) {
    return ["head", "-c", String(most.ini), "--", path];
}

// scripts/hash.py takes the file as its one argument and knows no "--": only an absolute path,
// which no option starts like. null for any other
function hashArgv(script, path) {
    return String(path).startsWith("/") ? ["python3", "-I", script, path] : null;
}

// The control member of a .deb (ar t's lines) and tar's flag for it; null when it holds none.
// Only these names: the member reaches tar's argv as a word of this table, never as read
const members = { "control.tar.gz": "-z", "control.tar.xz": "-J", "control.tar.zst": "--zstd", "control.tar": "--no-auto-compress" };

function debMember(stdout) {
    const name = String(stdout ?? "").split("\n").map(l => l.trim()).find(l => members[l] !== undefined);
    return name ? { "member": name, "flag": members[name] } : null;
}

// A .deb's control file without dpkg-deb: ar prints the member, tar reads it on stdin. sh only
// joins the two: the member, the flag and the path are its positional parameters, never parsed
// as code, and ar gets the path after "--". tar's names: older packages drop the "./"
function debArgv(path, member, flag) {
    return ["sh", "-c", "ar p -- \"$3\" \"$1\" | head -c " + most.control + " | tar \"$2\" -xOf - ./control control 2>/dev/null", "sh", member, flag, path];
}

// "Key : value" (rpm -qi), "Key: value" (a deb's control) or "Key=value" (an ini file): the keys
// asked for, in their order, each the first time it comes, its value bounded. A line that starts
// with a space continues the one before: only a value's first line is kept
function pick(text, keys) {
    const found = {};
    for (const line of String(text ?? "").split("\n")) {
        const m = /^([A-Za-z][\w -]*?)\s*[:=]\s*(.*)$/.exec(line);
        if (m && keys.includes(m[1]) && found[m[1]] === undefined)
            found[m[1]] = m[2].trim().slice(0, most.value);
    }
    return keys.filter(k => found[k] !== undefined && found[k] !== "").map(k => ({ "key": k, "value": found[k] }));
}

const rpmKeys = ["Name", "Version", "Release", "Architecture", "Summary", "Size", "License", "URL"];
const debKeys = ["Package", "Version", "Architecture", "Description", "Depends"];
const refKeys = ["Name", "Branch", "Title", "Url", "Homepage"];

// rpm -qlp's lines, at most `most.files`; { files, cut }
function fileList(stdout) {
    const all = String(stdout ?? "").split("\n").filter(l => l !== "");
    return { "files": all.slice(0, most.files), "cut": all.length > most.files };
}

// 7z l -slt -ba, read up to `most.list` bytes (cut: the read stopped there): { entries, total,
// size, encrypted, cut }. total counts every entry the output holds, parsed or not; size adds the
// files parsed, so it is a floor once cut
function archive(stdout, cut) {
    const entries = Files.archiveEntries(stdout);
    const total = Files.count(stdout, true);
    return {
        "entries": entries,
        "total": total,
        "size": entries.reduce((n, e) => n + (e.folder ? 0 : e.size), 0),
        "encrypted": /^Encrypted = \+$/m.test(stdout),
        "cut": cut === true || total > entries.length
    };
}

// 7z's words for an archive whose names themselves are encrypted
function locked(said) {
    return /Wrong password|Can not open encrypted archive/i.test(String(said ?? ""));
}

// The entries as a tree: { name, path, folder, size, kids }. A folder 7z did not list on its own
// line is made from the paths under it; its size is what it holds. Folders first, then by name
function tree(entries) {
    const root = { "name": "", "path": "", "folder": true, "size": 0, "kids": [] };
    const at = { "": root };
    const node = (path, folder, size) => {
        if (at[path])
            return Object.assign(at[path], folder ? { "folder": true } : { "size": size });
        const cut = path.lastIndexOf("/");
        const up = node(cut < 0 ? "" : path.slice(0, cut), true, 0);
        const made = { "name": path.slice(cut + 1), "path": path, "folder": folder, "size": folder ? 0 : size, "kids": [] };
        up.kids.push(made);
        return at[path] = made;
    };
    // 7z writes a Windows archive's paths with "\" on some builds, and a leading "./" on some tars
    entries.forEach(e => {
        const path = e.name.replace(/\\/g, "/").replace(/^(\.\/)+|\/+$/g, "");
        if (path !== "" && path !== ".")
            node(path, e.folder, e.size);
    });
    // A name cut into runs of digits and of the rest, as Files.listing sorts them
    const runs = name => (name.toLowerCase().match(/\d+|\D+/g) || []).map(r => r.replace(/^0+(?=\d)/, ""));
    const weigh = n => {
        n.kids.sort((a, b) => a.folder !== b.folder ? (a.folder ? -1 : 1) : Files.natural(runs(a.name), runs(b.name)));
        if (n.folder)
            n.size = n.kids.reduce((s, k) => s + weigh(k), 0);
        return n.size;
    };
    weigh(root);
    return root;
}

// The tree's rows on view, top to bottom: the kids of open folders (open: path -> true), each
// { name, path, folder, size, depth, open, count }; past Files.cap kids in one folder, one row
// { more: n, depth } says how many are left out
function rows(root, open) {
    const out = [];
    const walk = (n, depth) => {
        n.kids.slice(0, Files.cap).forEach(k => {
            const shown = k.folder && open[k.path] === true;
            out.push({ "name": k.name, "path": k.path, "folder": k.folder, "size": k.size, "depth": depth, "open": shown, "count": k.kids.length, "more": 0 });
            if (shown)
                walk(k, depth + 1);
        });
        if (n.kids.length > Files.cap)
            out.push({ "name": "", "path": n.path + "/\u2026", "folder": false, "size": 0, "depth": depth, "open": false, "count": 0, "more": n.kids.length - Files.cap });
    };
    walk(root, 0);
    return out;
}

// What opens first: the top level, and a lone top folder (most archives hold one) opened too
function opened(root) {
    return root.kids.length === 1 && root.kids[0].folder ? { [root.kids[0].path]: true } : {};
}
