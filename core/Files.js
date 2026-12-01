.pragma library

.import "Parse.js" as Parse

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

// The command that does it: gio trash, or rm (a folder with all it holds, never past its file
// system) for a delete for good; null for a path deletable() refuses
function discard(path, home, cache, forever) {
    if (!deletable(path, home, cache))
        return null;
    return forever ? ["rm", "-rf", "--one-file-system", "--", path] : ["gio", "trash", "--", path];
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

// { total, entries }: by name, case aside, hidden ones last, at most `cap`. total defaults to
// the entries given. Each name's keys are worked out once, not on every comparison.
function listing(entries, total) {
    const keyed = entries.map(e => ({ "e": e, "hidden": /(^|\/)\./.test(e.name), "low": e.name.toLowerCase() }));
    keyed.sort((a, b) => {
        if (a.hidden !== b.hidden)
            return a.hidden ? 1 : -1;
        const x = a.low, y = b.low;
        return x < y ? -1 : x > y ? 1 : a.e.name < b.e.name ? -1 : a.e.name > b.e.name ? 1 : 0;
    });
    return { "total": total ?? entries.length, "entries": keyed.slice(0, cap).map(k => k.e) };
}
