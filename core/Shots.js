.pragma library
.import "Actions.js" as Actions

// "Put new screenshots on the shelf": the logic of store/ShotWatch.qml, kept here so gjs tests
// cover it. `gio monitor -- <dir>` prints one line per change, "<dir>: <path>: <event>"; a
// picture counts once it is whole: written ("created" then "changes done"), renamed from a file
// made since the watch started (a tool that writes a temporary name first), or moved in.
// A file there before the watch started, or renamed later by hand, is never added.

// The watcher, as argv: no shell, the folder after "--" so a name starting with "-" is no option
function argv(dir) {
    return ["gio", "monitor", "--", dir];
}

// A line of the watcher about a file of `dir`: { path, event, to }, or null
function parse(line, dir) {
    const s = String(line).replace(/\r?\n$/, "");
    const head = dir + ": ";
    if (!dir || !s.startsWith(head + dir + "/"))
        return null;
    const rest = s.slice(head.length);
    const moved = / renamed to (\/.*)$/.exec(rest);
    if (moved && rest.charAt(moved.index - 1) === ":")
        return { "path": rest.slice(0, moved.index - 1), "event": "renamed", "to": moved[1] };
    const m = /^(.+): (created|changes done(?: hint)?|moved in)$/.exec(rest);
    return m ? { "path": m[1], "event": m[2].startsWith("changes") ? "done" : m[2], "to": "" } : null;
}

// A picture right in `dir` (not under it, not hidden)
function isShot(path, dir) {
    const name = path.startsWith(dir + "/") ? path.slice(dir.length + 1) : "";
    return name !== "" && !name.includes("/") && !name.startsWith(".") && Actions.kindOf(name) === "image";
}

// Reads one line. `seen` holds the files created since the watch started and still being
// written, and is updated. Gives the picture this line makes whole, or ""
function step(seen, line, dir) {
    const e = parse(line, dir);
    let path = "";
    if (!e)
        return "";
    if (e.event === "created")
        seen[e.path] = true;
    else if (e.event === "moved in")
        path = e.path;
    else if (seen[e.path]) {
        // A temporary name stays awaited once written: a tool closes it, then renames it
        const to = e.event === "renamed" ? e.to : e.path;
        delete seen[e.path];
        if (isShot(to, dir))
            path = to;
        else // shortcut: a non-picture made while watching stays in `seen` until the switch goes off; few in a Screenshots folder
            seen[to] = true;
    }
    return path && isShot(path, dir) ? path : "";
}
