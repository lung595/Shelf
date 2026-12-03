.pragma library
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
    return ["find", "-H"].concat(roots.map(r => r.dir), ["-maxdepth", "1", "-type", "d", "-printf", "%d\\t%p\\n"]);
}

// Its answer as the folders to watch: the roots first, then the deep ones' folders
function dirsOf(out, roots) {
    const top = [], under = [];
    for (const line of String(out).split("\n")) {
        const tab = line.indexOf("\t");
        const dir = line.slice(tab + 1);
        if (tab < 0)
            continue;
        if (line.slice(0, tab) === "0")
            top.push(dir);
        else if (roots.some(r => r.deep && dirOf(dir) === r.dir) && watchable(dir))
            under.push(dir);
    }
    return top.concat(under).slice(0, dirsMax);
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
function parse(line, dirs) {
    const s = String(line).replace(/\r?\n$/, "");
    const dir = dirs.find(d => s.startsWith(d + ": " + d + "/"));
    if (dir === undefined)
        return null;
    const made = Shots.parse(s, dir);
    if (made)
        return made;
    const m = /^(.+): (changed|deleted|moved out)$/.exec(s.slice(dir.length + 2));
    return m ? { "path": m[1], "event": m[2] === "changed" ? "changed" : "gone", "to": "" } : null;
}

// What the watch remembers: the files made since it started (seen), those waiting to be whole
// with their size when last looked at (-1: not yet), the folders born while watching, whose
// first file was made before they were watched, and when each folder's last files showed
function fresh() {
    return { "seen": {}, "pending": {}, "born": {}, "recent": {} };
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
        if (Object.keys(state.seen).length > 5000)
            state.seen = {};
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
    if (!state.seen[e.path] && !state.born[dirOf(e.path)])
        return false;
    if (e.event === "done") {
        state.seen[e.path] = true;
        return wait(e.path);
    }
    // Renamed: a temporary name becomes the real one, which stays known for a later write
    delete state.seen[e.path];
    delete state.pending[e.path];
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

// Reads its answer `out`; `state` is updated. A file is whole once two looks in a row find the
// same size: GLib says "changes done" two seconds after any write, also for a recording still
// running or a download that stalls, so the line alone proves nothing. Gives
// { ready: the files to offer, dirs: folders born under a deep root (to watch from now on),
//   flood: folders whose files came as a burst (their offers go), more: files still wait }
function settle(state, out, roots, now) {
    const found = {};
    for (const line of String(out).split("\n")) {
        const cut = line.split("\t");
        if (cut.length >= 3)
            found[cut.slice(2).join("\t")] = { "dir": cut[0] === "d", "size": Number(cut[1]) };
    }
    const whole = [], dirs = [];
    for (const path of Object.keys(state.pending)) {
        const f = found[path];
        if (f && !f.dir && state.pending[path] !== f.size) {
            state.pending[path] = f.size;
            continue;
        }
        delete state.pending[path];
        if (f && f.dir && roots.some(r => r.deep && r.dir === dirOf(path)) && watchable(path)) {
            state.born[path] = true;
            dirs.push(path);
        } else if (f && !f.dir)
            whole.push(path);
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
    return { "ready": ready, "dirs": dirs, "flood": flood, "more": Object.keys(state.pending).length > 0 };
}

// The offers, newest first: [{ path, name, at }]. A file offered again moves to the top.
function add(list, paths, now) {
    const made = paths.map(path => ({ "path": path, "name": nameOf(path), "at": now }));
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
