.pragma library

// The shelf's file rules, kept pure so gjs tests pin them: which drops get a copy in the cache,
// what survives a restart, which cache files are orphans, and the one delete, which refuses
// anything whose real path is not inside the cache folder.

// A file:// URL or a plain path, as a path; "" for anything else. The plugin's only reader of
// file URLs (core/Drag.js passes it on). QML prints a file URL half decoded (spaces and accents
// plain, "%" still "%25"), so decoding it once gives the name on disk.
function pathOf(url) {
    const s = String(url ?? "").trim();
    if (s.startsWith("/"))
        return s;
    if (!s.startsWith("file://"))
        return "";
    const path = s.replace(/^file:\/\/(?:localhost)?/, "");
    try {
        return decodeURIComponent(path);
    } catch (e) {
        return path; // a lone "%": the URL was never encoded
    }
}

// Hybrid rule: reference the original, copy only what has no stable file. No path means image data
// or text dropped from an app; /tmp, /run and ~/.cache hold the browsers' drag and temp files,
// but /run/media holds the drives UDisks mounts (Fedora, Arch): a file there is referenced.
function needsCopy(path, home, cache) {
    if (!path)
        return true;
    if (path.startsWith(cache + "/"))
        return false;
    return /^\/(?:tmp|var\/tmp|run(?!\/media\/)|dev\/shm)\//.test(path) || (!!home && path.startsWith(home + "/.cache/"));
}

// A name safe for the cache folder and for a listing split on newlines
function fileName(id, name) {
    return id + "-" + String(name).replace(/[^\w.-]/g, "_").slice(-80);
}

function extOf(mime) {
    const sub = String(mime ?? "").split("/")[1]?.split(/[;+]/)[0].toLowerCase() ?? "";
    return sub === "jpeg" ? "jpg" : /^[a-z0-9]{1,8}$/.test(sub) ? sub : "bin";
}

// "20261129-183005": names a dropped text or picture without saying anything about its content
function stamp(ms) {
    const d = new Date(ms);
    const p = n => String(n).padStart(2, "0");
    return d.getFullYear() + p(d.getMonth() + 1) + p(d.getDate()) + "-" + p(d.getHours()) + p(d.getMinutes()) + p(d.getSeconds());
}

// When an item leaves the shelf: never for a pinned one, nor with no lifetime (Unlimited, 0)
function deadline(item, lifetimeMs) {
    return item.pinned || !(lifetimeMs > 0) ? Infinity : item.added + lifetimeMs;
}

// The hours left, rounded up, once an unpinned item is in the last 2 h before its deadline; 0
// before that, for a pinned item and for a row with no time (a made-up one). A session end has
// no clock to count down to.
function expiresIn(item, lifetimeMs, now) {
    const left = deadline(item, lifetimeMs) - now;
    return left > 0 && left <= 7200000 ? Math.ceil(left / 3600000) : 0;
}

// The saved items that come back at load: a pinned one always; the others only before their
// deadline, and after a session end only when "keep across reboots" is on. Bad entries are dropped.
function keep(items, now, lifetimeMs, newSession, acrossReboots) {
    return (Array.isArray(items) ? items : []).filter(it => it && typeof it.id === "string" && typeof it.path === "string"
        && typeof it.added === "number" && (it.pinned === true || ((!newSession || acrossReboots) && now < deadline(it, lifetimeMs))));
}

// Cache entries that no item and no write in progress uses. names are paths under root as
// find -maxdepth 2 -printf %P gives them: the top level, and jobs/<id> for each job's folder,
// which goes whole once no item lies in it. "jobs" itself stays; deeper names are left to
// their top-level folder. "drive" stays too, with all it holds: the files of the cloud drive
// downloaded from the places (core/Drive.js, drop), one of which may hold changes not sent back.
// shortcut: those copies are never swept; sweep the unchanged ones when the folder grows.
// "lyrics" (the answers of LRCLIB, run/Lyrics.qml) and "music" (the player's socket when the
// session has no runtime folder, core/Music.js) stay as well.
// shortcut: the lyrics are never trimmed (a few KiB a song); cap them by age if the folder grows
function orphans(names, paths, root) {
    const used = n => paths.some(p => p === root + "/" + n || p.startsWith(root + "/" + n + "/"));
    return names.filter(n => n && !["jobs", "drive", "lyrics", "music"].includes(n) && (!n.includes("/") || /^jobs\/[^/]+$/.test(n)) && !used(n));
}

// realRoot and real are realpath answers. Only a file strictly inside a folder named dms-shelf
// passes; a path that is not canonical (".", "..", "//") is refused rather than trusted.
function inside(real, realRoot) {
    return typeof real === "string" && typeof realRoot === "string" && /^\/.+\/dms-shelf$/.test(realRoot)
        && real.startsWith(realRoot + "/") && !/(?:^|\/)\.\.?(?:\/|$)|\/\//.test(real.slice(realRoot.length));
}

// The only delete of the plugin. run(argv, input, done(code, stdout)) runs a program. Both paths are
// resolved by the system first, so a symlink pointing out or a ".." path is judged by where it lands.
// A folder (an extracted archive, a job's folder) goes with what it holds: rm -r never follows
// a symlink inside it.
function remove(path, root, run, done) {
    if (typeof path !== "string" || !path.startsWith("/") || typeof root !== "string" || !root.startsWith("/"))
        return done(false);
    run(["realpath", "-e", "--", root, path], null, (code, out) => {
        const [realRoot, real] = String(out).split("\n");
        if (code !== 0 || !inside(real, realRoot))
            return done(false);
        run(["rm", "-rf", "--", real], null, c => done(c === 0));
    });
}
