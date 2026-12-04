.pragma library
.import "Actions.js" as Actions
.import "Shots.js" as Shots

// "New files": the logic of store/Arrivals.qml, kept here so gjs tests cover it. Files the user
// just made (a recording, a screenshot, a download) are offered at the top of the Shelf tab;
// what a script or a build writes is not. `gio monitor` prints one line per change of each
// watched folder (core/Shots.js reads them); a file counts once it was made since the watch
// started, is whole (see settle) and its name is no temporary one. Folders are watched one
// level only, never a tree: a project cloned into Downloads shows nothing of what is under it.

// How long after the last change a file is looked at, and again: the same size twice is whole
const quietMs = 1500;
// More than burstMax files of one folder within burstMs are a script's or an archive's: none shows
const burstMs = 10000;
const burstMax = 3;
// More files than this waiting at once are a flood: dropped before any is looked at
const pendingMax = 40;
// An offer nobody took goes after this long; the list keeps listMax, the face shows shownMax
const keepMs = 600000;
const listMax = 5;
const shownMax = 3;
// Folders watched at most: one inotify watch each
const dirsMax = 32;

// Names a program writes on its way to the real one, or beside it
const TEMP = /(?:\.(?:part|partial|crdownload|download|opdownload|filepart|unconfirmed|tmp|temp|swp|swx|lock|aria2|!qb)|~)$/i;
// A download's own temporary names: renamed to the real one when it ends. An editor's (a hidden
// ".goutputstream-…", "notes.txt.Ab12Cd", "lu123.tmp") renamed over a file saves an older one.
const LOADING = /\.(?:part|partial|crdownload|download|opdownload|filepart|unconfirmed|aria2|!qb)$/i;
// Folders a screenshot or a recording tool files its takes in: watched first
const CAPTURE = /^(?:Screenshots?|Screencasts?|Recordings?|Captures?)$/i;
// Folders that hold what tools make, not what the user made
const JUNK = /^(?:node_modules|build|dist|target|out|bin|obj|vendor|venv|__pycache__|CMakeFiles)$/;

// A file's name worth offering: not hidden, not temporary, no office lock file ("~$name.docx"),
// and on one line (the listings here are split on newlines)
function named(name) {
    return name !== "" && !/^[.~]|[\n\r/]/.test(name) && !TEMP.test(name);
}

// A folder that may be watched: an absolute path outside the system's own and temporary places,
// with no hidden or build folder on its way (a project's .git, node_modules, build...)
function watchable(dir) {
    const parts = String(dir ?? "").split("/").slice(1);
    return String(dir ?? "").startsWith("/") && parts.length > 0 && parts.every(p => p !== "" && p !== "." && p !== ".." && !p.startsWith(".") && !JUNK.test(p))
        && !/^\/(?:tmp|var|run|dev|proc|sys|etc|usr|boot|bin|sbin|lib|lib64|opt)(?:\/|$)/.test(dir);
}

// The folders to watch for the settings `values` (settings/Keys.js): [{ dir, deep }], each once.
// std: { downloads, pictures, videos }. deep: the folder's own folders are watched too, one level
// (Pictures/Screenshots, Videos/Screencasts, a recorder's own folder); Downloads and the user's
// own picks are watched flat.
function roots(values, std) {
    if (!values || values.newFiles !== true)
        return [];
    const out = [];
    const add = (dir, deep) => {
        if (watchable(dir) && !out.some(r => r.dir === dir))
            out.push({ "dir": dir, "deep": deep });
    };
    if (values.newPictures)
        add(std.pictures, true);
    if (values.newVideos)
        add(std.videos, true);
    if (values.newDownloads)
        add(std.downloads, false);
    (values.newFolders || []).forEach(dir => add(dir, false));
    return out;
}

// Which of the roots exist, and the folders of the deep ones: gio monitor dies on a missing folder
function listArgv(roots) {
    return ["find", "-H"].concat(roots.map(r => r.dir), ["-maxdepth", "1", "-type", "d", "-printf", "%d\\t%T@\\t%p\\n"]);
}

// Its answer as the folders to watch: the roots first, then the deep ones' folders, a capture
// folder first, then the last changed: past dirsMax, Pictures' old albums go, not Screenshots
function dirsOf(out, roots) {
    const top = [], under = [];
    for (const line of String(out).split("\n")) {
        const cut = line.split("\t");
        const dir = cut.slice(2).join("\t");
        if (cut.length < 3)
            continue;
        if (cut[0] === "0")
            top.push(dir);
        else if (roots.some(r => r.deep && dirOf(dir) === r.dir) && watchable(dir))
            under.push({ "dir": dir, "at": CAPTURE.test(nameOf(dir)) ? Infinity : Number(cut[1]) || 0 });
    }
    return top.concat(under.sort((a, b) => b.at - a.at).map(u => u.dir)).slice(0, dirsMax);
}

// The watcher, as argv: no shell, the folders after "--"
function watchArgv(dirs) {
    return ["gio", "monitor", "--"].concat(dirs);
}

function dirOf(path) {
    return path.slice(0, path.lastIndexOf("/"));
}
function nameOf(path) {
    return path.slice(path.lastIndexOf("/") + 1);
}

// A line of the watcher about a file right in one of dirs: { path, event, to }, or null.
// Shots.parse knows the lines that make a file; a write and a file going are told apart here.
// A move between two watched folders names the other end, "moved in (from /path)" and "moved
// out (to /path)": a recorder that writes in Videos and files the take in a folder of it.
function parse(line, dirs) {
    const s = String(line).replace(/\r?\n$/, "").replace(/: moved (in|out) \((?:from|to) \/.*\)$/, ": moved $1");
    const dir = dirs.find(d => s.startsWith(d + ": " + d + "/"));
    if (dir === undefined)
        return null;
    const made = Shots.parse(s, dir);
    if (made)
        return made;
    const m = /^(.+): (changed|deleted|moved out)$/.exec(s.slice(dir.length + 2));
    return m ? { "path": m[1], "event": m[2] === "changed" ? "changed" : "gone", "to": "" } : null;
}

// The offer a line ends: the path of a file deleted, moved away or renamed, "" for any other line
function left(line, dirs) {
    const e = parse(line, dirs);
    return e && (e.event === "gone" || e.event === "renamed") ? e.path : "";
}

// What the watch remembers: the files made since it started (seen), those waiting to be whole
// with their size when last looked at (-1: not yet), the folders born while watching, whose
// first file was made before they were watched, when each folder's last files showed, and the
// older files renamed away (old), whose name a new file then takes
function fresh() {
    return { "seen": {}, "pending": {}, "born": {}, "recent": {}, "old": {} };
}

// A root, or a deep root's folder
function under(dir, roots) {
    return roots.some(r => dir === r.dir || r.deep && dirOf(dir) === r.dir);
}

// A file right in one of them
function within(path, roots) {
    return under(dirOf(path), roots);
}

// What the watch keeps when the folders change: what it knows of those still watched (a
// download under way there still counts when it ends)
function keep(state, roots) {
    const out = fresh();
    for (const k of Object.keys(out))
        for (const key of Object.keys(state[k] ?? {}))
            // born and recent are by folder, the others by file
            if (under(k === "born" || k === "recent" ? key : dirOf(key), roots))
                out[k][key] = state[k][key];
    return out;
}

// Reads one line; `state` is updated. True when a file waits (again): the quiet time restarts.
// A file there before the watch started, written or renamed since, is never offered.
function step(state, line, dirs) {
    const e = parse(line, dirs);
    if (!e)
        return false;
    const wait = path => {
        if (!named(nameOf(path)) || !dirs.includes(dirOf(path)))
            return false;
        state.pending[path] = -1;
        return true;
    };
    if (e.event === "created") {
        // shortcut: the names of a huge run are forgotten whole, with any file still being written then; count per folder if that shows
        if (Object.keys(state.seen).length > 5000) {
            state.seen = {};
            state.old = {};
        }
        if (!state.old[e.path])
            state.seen[e.path] = true;
        return false;
    }
    if (e.event === "gone") {
        delete state.seen[e.path];
        delete state.pending[e.path];
        return false;
    }
    // Written again while it waited: not whole yet
    if (e.event === "changed")
        return e.path in state.pending && wait(e.path);
    if (e.event === "moved in") {
        state.seen[e.path] = true;
        return wait(e.path);
    }
    if (!state.seen[e.path] && !state.born[dirOf(e.path)]) {
        // An older file renamed away (vim keeps it as file~): the file then made under its name saves it
        if (e.event === "renamed")
            state.old[e.path] = true;
        return false;
    }
    if (e.event === "done") {
        state.seen[e.path] = true;
        return wait(e.path);
    }
    // Renamed: a download's temporary name becomes the real one (or a name made since, a
    // browser's empty placeholder), which stays known for a later write. Anything else renamed
    // is a file saved over an older one, or one given a new name by hand: no new file.
    const made = state.seen[e.to] || LOADING.test(nameOf(e.path));
    delete state.seen[e.path];
    delete state.pending[e.path];
    if (!made)
        return false;
    state.seen[e.to] = true;
    return wait(e.to);
}

// The files to look at now. A flood (more than pendingMax waiting) is dropped whole instead,
// and its folders count as bursting.
function paths(state, now) {
    const all = Object.keys(state.pending);
    if (all.length <= pendingMax)
        return all;
    for (const path of all)
        state.recent[dirOf(path)] = Array(burstMax + 1).fill(now);
    state.pending = {};
    return [];
}

// What each is now: a file with something in it, or a folder; a file gone, empty or of another
// sort prints nothing. Nothing of a file is read but its size.
function checkArgv(paths) {
    return ["find"].concat(paths, ["-maxdepth", "0", "(", "-type", "d", "-o", "-type", "f", "-size", "+0", ")", "-printf", "%y\\t%s\\t%p\\n"]);
}

// Reads its answer `out` for `checked` (paths' answer; every file waiting when not given);
// `state` is updated. A file that began to wait while find ran is left for the next look. A file is whole once two looks in a row find the
// same size: GLib says "changes done" two seconds after any write, also for a recording still
// running or a download that stalls, so the line alone proves nothing. Gives
// { ready: the files to offer, sizes: their sizes by path, dirs: folders born under a deep root
//   (to watch from now on), flood: folders whose files came as a burst (their offers go),
//   more: files still wait }
function settle(state, out, roots, now, checked) {
    const found = {};
    for (const line of String(out).split("\n")) {
        const cut = line.split("\t");
        if (cut.length >= 3)
            found[cut.slice(2).join("\t")] = { "dir": cut[0] === "d", "size": Number(cut[1]) };
    }
    const whole = [], dirs = [], sizes = {};
    for (const path of checked ?? Object.keys(state.pending)) {
        // Gone while find ran
        if (!(path in state.pending))
            continue;
        const f = found[path];
        if (f && !f.dir && state.pending[path] !== f.size) {
            state.pending[path] = f.size;
            continue;
        }
        delete state.pending[path];
        if (f && f.dir && roots.some(r => r.deep && r.dir === dirOf(path)) && watchable(path)) {
            state.born[path] = true;
            dirs.push(path);
        } else if (f && !f.dir) {
            whole.push(path);
            sizes[path] = f.size;
        }
    }
    const flood = [];
    const ready = [];
    for (const dir of whole.map(dirOf).filter((d, i, a) => a.indexOf(d) === i)) {
        const mine = whole.filter(p => dirOf(p) === dir);
        state.recent[dir] = (state.recent[dir] || []).filter(t => t > now - burstMs).concat(mine.map(() => now));
        if (state.recent[dir].length > burstMax)
            flood.push(dir);
        else
            mine.forEach(p => ready.push(p));
    }
    return { "ready": ready, "sizes": sizes, "dirs": dirs, "flood": flood, "more": Object.keys(state.pending).length > 0 };
}

// The files already in folders just born (settle's dirs): a first screenshot is written with
// its folder, before the folder is watched. Only those of the last minute: an older folder
// moved in brings no new file.
function bornArgv(dirs) {
    return ["find"].concat(dirs, ["-mindepth", "1", "-maxdepth", "1", "-type", "f", "-mmin", "-1", "-printf", "%p\\n"]);
}

// Its answer: those files wait as any other. True when one does.
function adopt(state, out, dirs) {
    let any = false;
    for (const path of String(out).split("\n"))
        if (dirs.includes(dirOf(path)) && named(nameOf(path))) {
            state.seen[path] = true;
            state.pending[path] = -1;
            any = true;
        }
    return any;
}

// The offers, newest first: [{ path, name, at, size }]. A file offered again moves to the top.
// sizes: bytes by path (settle's), 0 where unknown.
function add(list, paths, now, sizes) {
    const made = paths.map(path => ({ "path": path, "name": nameOf(path), "at": now, "size": sizes?.[path] ?? 0 }));
    return made.reverse().concat(list.filter(e => !paths.includes(e.path))).slice(0, listMax);
}

function drop(list, path) {
    return list.filter(e => e.path !== path);
}

// A burst in `dirs`: its first files, offered before it showed as one, go too
function unflood(list, dirs, now) {
    return list.filter(e => !(dirs.includes(dirOf(e.path)) && e.at > now - burstMs));
}

function alive(list, now) {
    return list.filter(e => e.at > now - keepMs);
}

// How long until the oldest offer goes, for a single-shot timer; 0 with none
function wakeIn(list, now) {
    return list.length === 0 ? 0 : Math.max(1000, Math.min.apply(null, list.map(e => e.at)) + keepMs - now);
}

// A file its card renamed (ui/NewCard.qml): its offer follows under the new name, where it
// was; with no offer left (the watcher saw the old name go first) it is offered anew
function renamed(list, from, to, now, size) {
    if (!list.some(e => e.path === from))
        return add(list, [to], now, { [to]: size });
    return list.filter(e => e.path !== to).map(e => e.path === from ? Object.assign({}, e, { "path": to, "name": nameOf(to) }) : e);
}

// The Island's card for a new file (ui/NewCard.qml): three buttons with words at most, the first the one
// most wanted for its kind. A screenshot is made to be pasted: Copy first. A recording is
// checked before it is sent: Open first, then Copy. Anything else (a download) is opened or
// looked for in its folder. "Keep on shelf" is always there: the card's own reason to be.
// shelved: the file is on the shelf already ("Put new screenshots on the shelf" added it), and
// the card says so: Copy, Open, and Remove from shelf for the shot that was not meant to stay.
// Then, always and last, the two that are an icon alone: "trash" (the file to the Trash) and
// "more" (the menu with the rest, core/Menu.js cardEntries).
function cardChoices(name, shelved) {
    const kind = Actions.kindOf(name);
    const own = shelved ? ["copy", "open", "remove"] : kind === "image" ? ["copy", "keep", "open"] : kind === "video" ? ["open", "copy", "keep"] : ["open", "reveal", "keep"];
    return own.concat(["trash", "more"]);
}

// How the card stands. card.trashed: "" (or none), "going" while the move to the Trash runs,
// "done" once there, "back" while it is restored; held: the paths the removal that still waits
// for undo took to the Trash. "trashed": the card says "Moved to Trash" with Undo; "gone": the
// wait is over, the file stays in the Trash and the card has nothing left to say.
function cardState(card, held) {
    if (!card || !card.trashed)
        return "normal";
    return card.trashed !== "done" || held.includes(card.path) ? "trashed" : "gone";
}

// The folder a file landed in, as the card says it: from the home folder down
function folderOf(path, home) {
    const dir = dirOf(path);
    return home && dir.startsWith(home + "/") ? dir.slice(home.length + 1) : dir;
}

// Where the card's menu opens on a screen `tall` pixels high (0: not known): under the card's
// buttons (`under`), or above the card (`top`) where there is more room over it than under it,
// as on an Island at the foot of the screen, whose card the menu would cover.
// { y, from, to }: the open point, and the span the menu stays in (ui/RowMenu.qml show, which
// raises a menu that would end past `to`)
function menuSpan(top, under, tall) {
    return tall > 0 && top > tall - under ? { "y": top, "from": 0, "to": top } : { "y": under, "from": under, "to": tall };
}
