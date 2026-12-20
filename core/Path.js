.pragma library

.import "Store.js" as Store
.import "Files.js" as Files

// A path typed in the shelf's search, read as a file manager's address bar reads it: the folder
// it names, the entries of that folder the last name typed matches, and Tab's completion.
// Pure, so tests/path.test.js pins it; store/PlaceStore.qml (address) lists the folder through
// find, one level, as any folder of a place, and ui/ShelfFace.qml handles the keys.

// The search's text as a path, or null when it is none: a path starts with "/", "~" (alone or
// as "~/") or "file://". "~" is the home folder; a file:// address is decoded (Store.pathOf).
// { dir, parts, name }: the folder to list, its names from the root ("." and ".." resolved, as
// the kernel would), and the last name typed, which the folder's entries are matched against
// ("" right after a "/": every entry)
function parse(text, home) {
    const t = String(text ?? "");
    const full = t === "~" || t.startsWith("~/") ? home + t.slice(1) : t.startsWith("file://") ? Store.pathOf(t) : t;
    if (!full.startsWith("/"))
        return null;
    const names = full.split("/");
    const name = names.pop();
    const parts = [];
    for (const n of names) {
        if (n === "..")
            parts.pop();
        else if (n !== "" && n !== ".")
            parts.push(n);
    }
    return { "dir": "/" + parts.join("/"), "parts": parts, "name": name };
}

// Letters of q in n, in order, others between them ("pld" in "purelyrics-demo")
function inOrder(n, q) {
    let at = 0;
    for (const c of n)
        if (c === q[at])
            at++;
    return at === q.length;
}

// The entries of a folder ([{ name, folder }]) the name typed matches, the best first: the
// exact name, then the names that start with it, then those that hold it, then those that hold
// its letters in order. Case aside, but for the exact one. Folders before files in each lot,
// then by name as a person sorts them. A hidden entry (".name") only when the name typed starts
// with a dot, as a shell's completion does
function matches(entries, name) {
    const q = name.toLowerCase();
    const rank = e => {
        if (e.name === name)
            return 0;
        const n = e.name.toLowerCase();
        return n.startsWith(q) ? 1 : n.includes(q) ? 2 : inOrder(n, q) ? 3 : -1;
    };
    const names = Files.byNames();
    const byName = (a, b) => names(a.name, b.name);
    return entries.filter(e => name.startsWith(".") || !e.name.startsWith("."))
        .map(e => [rank(e), e])
        .filter(r => r[0] >= 0)
        .sort((a, b) => a[0] - b[0] || (b[1].folder === true) - (a[1].folder === true) || byName(a[1], b[1]))
        .map(r => r[1]);
}

// Tab on an entry of the folder `dir` the text names: the text with its last name replaced by
// the entry's (encoded in a file:// address), a folder's followed by "/" so the typing goes on
// inside it. "~" alone has no "/" to keep: the folder's own path is written
function complete(text, dir, name, folder) {
    const t = String(text ?? "");
    const cut = t.lastIndexOf("/");
    const head = cut >= 0 ? t.slice(0, cut + 1) : dir.replace(/\/$/, "") + "/";
    return head + (t.startsWith("file://") ? encodeURIComponent(name) : name) + (folder ? "/" : "");
}
