.pragma library

.import "Parse.js" as Parse
.import "Drag.js" as Drag

// Pure rules for the shelf's own file work: the name an F2 rename may give (checked here so
// mv is only ever asked for a plain rename in the same folder) and the folder and archive
// listings the pane shows. run/Files.qml runs the programs; this file only reads their output.

// What the pane lists of a folder or an archive at most; the total is still told
const cap = 500;
// What is parsed and sorted at most: past it, entries are only counted, so a huge folder does
// not freeze the shell (300 000 entries took 5 s to sort in the shell's JS engine).
// shortcut: past `scan` entries, the `cap` shown are the first by name among the first `scan`
// read, not among all; upgrade to a one-pass top-`cap` selection if that shows.
const scan = 20000;

// UTF-8 length: the 255-byte limit of a Linux file name is in bytes, not characters
function bytes(s) {
    let n = 0;
    for (const ch of s) {
        const c = ch.codePointAt(0);
        n += c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
    }
    return n;
}

// A path the row menu may move to the Trash or delete for good, once confirmed: a file or folder
// of the user's, never Shelf's own folder or a copy in it, the root, the home folder or one that holds it
function deletable(path, home, cache) {
    const p = String(path ?? "").replace(/\/+$/, "");
    if (!p.startsWith("/") || p.split("/").includes("..") || p === cache || p.startsWith(cache + "/"))
        return false;
    return !(String(home ?? "") + "/").startsWith(p + "/");
}

// The folder a path sits in, as the row menu and the confirmation say it: "~" for the home folder
function folderOf(path, home) {
    const dir = String(path ?? "").replace(/\/+$/, "").replace(/\/[^\/]*$/, "") || "/";
    const h = String(home ?? "").replace(/\/+$/, "");
    return h !== "" && (dir === h || dir.startsWith(h + "/")) ? "~" + dir.slice(h.length) : dir;
}

// The command that does it: dms trash put, or rm (a folder with all it holds, never past its file
// system) for a delete for good; null for a path deletable() refuses
function discard(path, home, cache, forever) {
    if (!deletable(path, home, cache))
        return null;
    return forever ? ["rm", "-rf", "--one-file-system", "--", path] : ["dms", "trash", "put", "--", path];
}

// Ctrl+Z after a move to the Trash: DMS's list of every Trash it knows, as JSON
const trashList = ["dms", "trash", "list", "--json"];

// The Trash entry ({ name, trashDir }) of the file once at path, the latest deleted when it is
// there twice; null when it is not there or the listing cannot be read
function trashed(listing, path) {
    let items = [];
    try {
        items = JSON.parse(listing || "[]");
    } catch (e) {}
    let best = null;
    for (const it of Array.isArray(items) ? items : [])
        if (it?.originalPath === path && it.name && (!best || String(it.deletionDate) > String(best.deletionDate)))
            best = it;
    return best ? { "name": String(best.name), "trashDir": String(best.trashDir ?? "") } : null;
}

// The file back where it was; dms never writes over a file there (it exits 1). null for no entry
function untrash(entry) {
    if (!entry?.name)
        return null;
    return ["dms", "trash", "restore"].concat(entry.trashDir ? ["--trash-dir", entry.trashDir] : [], ["--", entry.name]);
}

// Several files on the clipboard where scripts/clip.py cannot own it (no python3, no data-control
// protocol): DMS's clipboard.copyFile takes one, so wl-copy offers them as one uri-list (CRLF
// lines, as a file manager copies them). wl-copy serves that same list under text/plain too.
function copyFiles(paths) {
    return ["wl-copy", "--type", "text/uri-list", "--", paths.map(p => Drag.uri(p) + "\r\n").join("")];
}

// Ctrl+D: the k-th name tried for a duplicate beside its original, as file managers name it:
// "name (copy).ext", then "name (copy 2).ext" and on (a .tar.* keeps its double extension)
function copyName(name, k, folder) {
    const cut = stem(name, folder);
    return name.slice(0, cut) + (k <= 1 ? " (copy)" : " (copy " + k + ")") + name.slice(cut);
}

// Whether a path is taken: exit 0 when it is
function there(path) {
    return ["test", "-e", path];
}

// The duplicate itself: cp -n never writes over a file; a folder with all it holds, its symlinks as links
function duplicate(src, to, folder) {
    return ["cp", "-n", "-T"].concat(folder ? ["-R"] : [], ["--", src, to]);
}

// { ok, path, error }: the renamed path, in the same folder. error is a code run/Files.qml
// puts into words; "same" means there is nothing to do and nothing to say.
function renameTarget(path, name) {
    const cut = path.lastIndexOf("/");
    const fail = error => ({ "ok": false, "path": path, "error": error });
    if (!path.startsWith("/") || cut === path.length - 1)
        return fail("nofile");
    if (name.trim() === "")
        return fail("empty");
    if (name.includes("/"))
        return fail("slash");
    if (name.includes("\0"))
        return fail("nul");
    if (name === "." || name === "..")
        return fail("reserved");
    if (bytes(name) > 255)
        return fail("long");
    if (name === path.slice(cut + 1))
        return fail("same");
    return { "ok": true, "path": path.slice(0, cut + 1) + name, "error": "" };
}

// The k-th name tried for a result placed next to its original: the name itself, then
// "photo-2.webp", "photo-3.webp"... (a .tar.* keeps its double extension)
function placeName(name, k) {
    if (k <= 1)
        return name;
    const cut = stem(name, false);
    return name.slice(0, cut) + "-" + k + name.slice(cut);
}

// How much of a name the rename field selects first: all but its extension, as file managers do
function stem(name, folder) {
    if (folder)
        return name.length;
    const tar = name.match(/\.tar\.[a-z0-9]+$/i);
    const dot = tar ? tar.index : name.lastIndexOf(".");
    return dot > 0 ? dot : name.length;
}

// find DIR -mindepth 1 -maxdepth 1 -printf '%Y\t%s\t%f\0': a name may hold tabs and newlines,
// never a NUL, so the NUL ends an entry and only the first two tabs split it. A folder's own
// size says nothing of what it holds: 0.
function folderEntries(stdout) {
    return stdout.split("\0", scan).filter(s => s !== "").map(s => {
        const a = s.indexOf("\t"), b = s.indexOf("\t", a + 1);
        const folder = s.slice(0, a) === "d";
        return { "name": s.slice(b + 1), "size": folder ? 0 : Number(s.slice(a + 1, b)) || 0, "folder": folder };
    });
}

// 7z l -slt -ba: the entries' whole paths inside the archive
function archiveEntries(stdout) {
    return Parse.sevenZipList(stdout, scan).map(e => ({ "name": e.path, "size": e.size, "folder": e.folder }));
}

// How many entries the output holds, parsed or not: a NUL ends a folder's entry, a
// "Path = " line starts an archive's
function count(stdout, archive) {
    const mark = archive ? "\nPath = " : "\0";
    let n = archive && stdout.startsWith("Path = ") ? 1 : 0;
    for (let at = stdout.indexOf(mark); at !== -1; at = stdout.indexOf(mark, at + 1))
        n++;
    return n;
}

// { total, hidden, entries }: by name as a person sorts them, hidden ones last, at most `cap`.
// total defaults to the entries given; hidden: how many of them are hidden, for who lists
// without them (core/Columns.js count).
// shortcut: hidden counts only the first `scan` entries parsed; a folder larger than that
// says a few too many. Upgrade by counting the dot names in the raw output if it shows. Each name's keys are worked out once, not on every comparison.
// foldersFirst: a folder's listing, its folders before its files as a file manager lists them
// (an archive's entries are whole paths: they stay by name, each folder above what it holds).
function listing(entries, total, foldersFirst) {
    const keyed = entries.map(e => ({ "e": e, "hidden": /(^|\/)\./.test(e.name), "runs": runs(e.name) }));
    keyed.sort((a, b) => {
        if (a.hidden !== b.hidden)
            return a.hidden ? 1 : -1;
        if (foldersFirst && a.e.folder !== b.e.folder)
            return a.e.folder ? -1 : 1;
        return natural(a.runs, b.runs) || (a.e.name < b.e.name ? -1 : a.e.name > b.e.name ? 1 : 0);
    });
    return { "total": total ?? entries.length, "hidden": keyed.filter(k => k.hidden).length, "entries": keyed.slice(0, cap).map(k => k.e) };
}

// A name cut into runs of digits, leading zeros aside, and of the rest, lowercased:
// "F010.png" -> ["f", "10", ".png"]
function runs(name) {
    return (name.toLowerCase().match(/\d+|\D+/g) || []).map(r => r.replace(/^0+(?=\d)/, ""));
}

// A comparer of two names as a person sorts them, case aside ("f2" before "F10"), for one
// sort: each name is cut into runs once, not at each comparison
function byNames() {
    const memo = new Map();
    const key = name => {
        if (!memo.has(name))
            memo.set(name, runs(name));
        return memo.get(name);
    };
    return (x, y) => natural(key(x), key(y));
}

function digit(run) {
    const c = run.charCodeAt(0);
    return c >= 48 && c <= 57;
}

// Digit runs by value ("f2" before "f10"), the rest by the locale ("été" next to "eta").
// By hand: the shell's JS engine has no Intl and its localeCompare drops { numeric: true }.
function natural(x, y) {
    for (let i = 0; i < x.length && i < y.length; i++) {
        const p = x[i], q = y[i];
        if (p === q)
            continue;
        const d = digit(p) && digit(q) ? p.length - q.length || (p < q ? -1 : 1) : p.localeCompare(q);
        if (d)
            return d;
    }
    return x.length - y.length;
}
