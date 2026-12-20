.pragma library

.import "Flash.js" as Flash

// What the places read and run (store/Places.qml): every command as an argument array, and what
// each prints, read back. Folders through find, the files used lately through recently-used.xbel,
// the cloud drive through rclone (lsjson, about, copyto), a USB drive through lsblk and udisksctl,
// a phone through kdeconnect-cli. Pure, so tests/drive.test.js pins it on output written by hand:
// no test runs any of these programs.

// A file on the drive larger than this is not downloaded for a mere preview (Space)
const previewMax = 5 * 1024 * 1024;
// The quota is asked again only after this long (ms)
const quotaAge = 600000;
// A folder of the drive read this recently (ms) is shown as it is, not read again: rclone takes
// about 2 s to start on Proton (its keys are unlocked on each run), 4 to 5 s cold
const fresh = 30000;
// The drive's root is read ahead when the tiles show, unless it was read this recently (ms)
const warmAge = 300000;
// How many rows Recents holds
const recentCap = 20;

// rclone gives up on a dead network in seconds, not in its ten patient tries
const patient = ["--contimeout", "10s", "--timeout", "30s", "--retries", "1", "--low-level-retries", "2"];
const stats = ["--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"];

// A command that may hang on the network or on a dead drive ends after secs (exit 124)
function limited(secs, argv) {
    return ["timeout", String(secs)].concat(argv);
}

// --- the cloud drive -----------------------------------------------------------------------

function remotes() {
    return ["rclone", "listremotes", "--long"];
}

// "rclone listremotes --long" prints "name: type" per line: the first Proton Drive remote, ""
// when there is none. A name rclone itself would refuse is no remote.
// shortcut: only a protondrive remote is browsed; any rclone remote lists the same way, so widen
// this (and the tile's name) when another cloud is asked for
function protonOf(stdout) {
    for (const line of String(stdout ?? "").split("\n")) {
        const m = /^([^:]+):\s*(\S+)\s*$/.exec(line);
        if (m && m[2] === "protondrive" && !/^[-\s]/.test(m[1]) && !m[1].includes("/"))
            return m[1];
    }
    return "";
}

// A folder (path: its names under the root) or a file of the remote, as rclone names it. The
// remote's name comes first, so no path reads as an option.
function at(remote, path) {
    return remote + ":" + path.join("/");
}

function listing(remote, path) {
    return limited(60, ["rclone", "lsjson", at(remote, path), "--no-mimetype"].concat(patient));
}

// rclone lsjson's array, or rcd's { list } (listAsk), as [{ name, folder, size, time }] (time
// in ms, 0 when unknown); null when the text is not their JSON
function listed(stdout) {
    try {
        const answer = JSON.parse(stdout);
        const list = Array.isArray(answer) ? answer : answer?.list;
        if (!Array.isArray(list))
            return null;
        return list.filter(e => e && typeof e.Name === "string" && e.Name !== "").map(e => ({
            "name": e.Name,
            "folder": e.IsDir === true,
            "size": e.IsDir === true ? 0 : Math.max(0, Number(e.Size) || 0),
            "time": Date.parse(e.ModTime) || 0
        }));
    } catch (e) {
        return null;
    }
}

function about(remote) {
    return limited(30, ["rclone", "about", remote + ":", "--json"].concat(patient));
}

// rclone about --json: { used, total } in bytes, null when it tells no total
function quota(stdout) {
    try {
        const a = JSON.parse(stdout);
        return a.total > 0 ? { "used": Math.max(0, Number(a.used) || 0), "total": Number(a.total) } : null;
    } catch (e) {
        return null;
    }
}

// Why an rclone command failed, from its exit code and what it wrote: "rclone" (it could not be
// started), "missing" (the folder went), "expired" (the session ended or wants its second
// factor: only new answers to "rclone config update" mend it), else "offline" (the drive cannot be reached
// now; the last list read stays, and F5 tries again)
function failure(code, log) {
    const said = String(log ?? "");
    if (code === 127 || code === 126 || code === -1)
        return "rclone";
    if (/directory not found|object not found/i.test(said))
        return "missing";
    if (/\b401\b|\b422\b|access token|refresh token|2fa|two.factor|unauthori[sz]ed|invalid (login|password)|re-?login/i.test(said))
        return "expired";
    return "offline";
}

// The session is mended in a terminal, by rclone's own questions (as Cloud.setup). Not
// "config reconnect": Proton Drive has no reconnect ("backend doesn't support reconnect or
// authorize"); "config update --all" asks again for the password and the 2FA code, Enter keeps each
function reconnect(terminal, remote) {
    return [terminal || "xterm", "-e", "rclone", "config", "update", remote, "--all"];
}

// rclone makes no public link on Proton Drive, and a folder's page there is named by ids no
// listing gives: the drive's own site, at its root
const site = "https://drive.proton.me/";

// A file of the drive comes down to dest, a path in Shelf's cache (drop()); the copy takes the
// drive's modification time, which changed() then compares
function download(remote, path, dest) {
    return ["rclone", "copyto", at(remote, path), dest].concat(stats);
}

// A folder of the drive comes down whole to dest, its mirror in Shelf's cache (landing()): sync,
// so a file gone from the drive is gone from the copy too; it deletes only inside dest
function pull(remote, path, dest) {
    return ["rclone", "sync", at(remote, path), dest, "--create-empty-src-dirs"].concat(stats);
}

// "Send back to Proton", after its yes: the local copy replaces the file on the drive
function sendBack(src, remote, path) {
    return ["rclone", "copyto", src, at(remote, path)].concat(stats);
}

// The drive's own changes to its files, each with a deadline: a file or a folder (with all it
// holds) deleted, one renamed or moved (to: its new path), a new folder
function remove(remote, path, folder) {
    if (path.length === 0)
        return null;
    return limited(120, ["rclone", folder ? "purge" : "deletefile", at(remote, path)].concat(patient));
}

// Never over a file already there: --ignore-existing leaves both as they were
function move(remote, from, to) {
    return limited(120, ["rclone", "moveto", at(remote, from), at(remote, to), "--ignore-existing"].concat(patient));
}

function mkdir(remote, path) {
    return limited(60, ["rclone", "mkdir", at(remote, path)].concat(patient));
}

// A folder of the drive only when empty: rclone refuses one with anything in it
function rmdir(remote, path) {
    return limited(60, ["rclone", "rmdir", at(remote, path)].concat(patient));
}

// --- the same through rclone rcd (run/Rclone.qml) ------------------------------------------------
// One rcd kept running answers in 0.1 s what a plain rclone takes 0.7 to 3.5 s for: its Proton
// session stays unlocked between asks. Each ask is [method, params, secs], the twin of the plain
// command above; the remote's name and the path travel in JSON, so none reads as an option.

// The server on its unix socket. setpriv ends it with the shell's process, should that die
// before the daemon's teardown; an Fs (the Proton login) is kept a day after its last use
function rcd(sock) {
    return ["setpriv", "--pdeathsig", "TERM", "--", "rclone", "rcd", "--rc-addr", "unix://" + sock, "--fs-cache-expire-duration", "24h"].concat(patient);
}

// rclone refuses every operations/* ask without a login, short of --rc-no-auth (which would also
// open config/* and core/command): a password made in memory at each start, given to both ends
// through their environment, never in argv (which any user may read) nor in a file
function rcEnv(pass, server) {
    return server ? { "RCLONE_RC_USER": "shelf", "RCLONE_RC_PASS": pass } : { "RCLONE_USER": "shelf", "RCLONE_PASS": pass };
}

function rc(sock, ask) {
    return limited(ask[2], ["rclone", "rc", "--unix-socket", sock, ask[0], "--json", JSON.stringify(ask[1])]);
}

const noop = ["rc/noop", {}, 5];
// The Fs rcd keeps are let go, so the next ask reads the session rclone config update just wrote
const uncache = ["fscache/clear", {}, 10];

function listAsk(remote, path) {
    return ["operations/list", { "fs": remote + ":", "remote": path.join("/"), "opt": { "noMimeType": true } }, 60];
}

function aboutAsk(remote) {
    return ["operations/about", { "fs": remote + ":" }, 30];
}

function removeAsk(remote, path, folder) {
    if (path.length === 0)
        return null;
    return [folder ? "operations/purge" : "operations/deletefile", { "fs": remote + ":", "remote": path.join("/") }, 120];
}

// movefile moves a file only: a folder goes by plain moveto (null). IgnoreExisting, as
// --ignore-existing, leaves both as they were when the name is taken
function moveAsk(remote, from, to, folder) {
    if (folder)
        return null;
    return ["operations/movefile", { "srcFs": remote + ":", "srcRemote": from.join("/"), "dstFs": remote + ":", "dstRemote": to.join("/"), "_config": { "IgnoreExisting": true } }, 120];
}

function mkdirAsk(remote, path) {
    return ["operations/mkdir", { "fs": remote + ":", "remote": path.join("/") }, 60];
}

// A local file as rc names it: its folder as the Fs, its name inside; null for a path that is
// not absolute (rc would read it against rcd's own folder)
function local(file) {
    const s = String(file ?? ""), cut = s.lastIndexOf("/");
    return !s.startsWith("/") || cut === s.length - 1 ? null : { "fs": s.slice(0, Math.max(cut, 1)), "remote": s.slice(cut + 1) };
}

// The transfers, twins of download, pull and sendBack, run as rcd jobs (run/Rclone.qml job()):
// the ask starts one and returns at once, its progress is polled. null where rc cannot name the
// local side: plain rclone then
function downloadAsk(remote, path, dest) {
    const to = local(dest);
    return to && ["operations/copyfile", { "srcFs": remote + ":", "srcRemote": path.join("/"), "dstFs": to.fs, "dstRemote": to.remote }, 30];
}

function pullAsk(remote, path, dest) {
    return String(dest).startsWith("/") ? ["sync/sync", { "srcFs": at(remote, path), "dstFs": dest, "createEmptySrcDirs": true }, 30] : null;
}

function sendBackAsk(src, remote, path) {
    const from = local(src);
    return from && ["operations/copyfile", { "srcFs": from.fs, "srcRemote": from.remote, "dstFs": remote + ":", "dstRemote": path.join("/") }, 30];
}

// A transfer's ask as a job: rclone rc answers { jobid } at once
function async(ask) {
    return [ask[0], Object.assign({}, ask[1], { "_async": true }), ask[2]];
}

// The job's number from that answer, null when there is none
function jobOf(stdout) {
    try {
        const id = JSON.parse(stdout).jobid;
        return Number.isInteger(id) ? id : null;
    } catch (e) {
        return null;
    }
}

function jobStatus(id) {
    return ["job/status", { "jobid": id }, 10];
}

// The job's own stats group: its bytes and transfers apart from any other job's
function jobStats(id) {
    return ["core/stats", { "group": "job/" + id }, 10];
}

function jobStop(id) {
    return ["job/stop", { "jobid": id }, 10];
}

// job/status's answer as { finished, ok, error }; null when the text is not its JSON
function status(stdout) {
    try {
        const s = JSON.parse(stdout);
        return typeof s?.finished === "boolean" ? { "finished": s.finished, "ok": s.success === true, "error": String(s.error ?? "") } : null;
    } catch (e) {
        return null;
    }
}

// core/stats of a job's group as { fraction (0..1, null before its size is known), transfers };
// null when the text is not its JSON
function progress(stdout) {
    try {
        const s = JSON.parse(stdout);
        const total = Number(s?.totalBytes) || 0;
        return { "fraction": total > 0 ? Math.min(1, Math.max(0, (Number(s.bytes) || 0) / total)) : null, "transfers": Number(s?.transfers) || 0 };
    } catch (e) {
        return null;
    }
}

// Whether rclone rc failed to reach rcd at all (its socket went, the server died or wants
// another password), not the drive: the same ask then runs as plain rclone. A refused ask of
// the drive says 'Failed to rc: operation "…" failed', which failure() reads as plain rclone's
function rcDown(log) {
    return /Failed to rc: (connection failed|failed to (decode|read) response)/.test(String(log ?? ""));
}

// Two FNV-1a hashes of a string as 16 hex digits: a folder's name in the cache that says nothing
// of the folder it mirrors
function tag(s) {
    let a = 2166136261, b = 3339675911;
    for (let i = 0; i < s.length; i++) {
        const c = s.charCodeAt(i);
        a = Math.imul(a ^ c, 16777619);
        b = Math.imul(b ^ c, 2246822519);
    }
    return (a >>> 0).toString(16).padStart(8, "0") + (b >>> 0).toString(16).padStart(8, "0");
}

// Where the files of a drive's folder come down: one folder of the cache per folder of the
// drive, so a name never meets the same name from elsewhere, and a listing finds its downloaded
// files again after a restart with nothing written about them
function drop(cache, remote, path) {
    return cache + "/drive/" + tag(at(remote, path));
}

// Where one file of that folder lands; "" for a name that could leave its folder (the drive
// never lists one, and none is trusted to)
function landing(cache, remote, path, name) {
    return name === "" || name === "." || name === ".." || name.includes("/") ? "" : drop(cache, remote, path) + "/" + name;
}

// That folder made, private as the cache is (each folder on the way gets the mode, not only the last)
function room(cache, dir) {
    return ["install", "-d", "-m", "700", "--", cache, cache + "/drive", dir];
}

// A file of the drive against its downloaded copy ({ time } in ms, or none): "online" (not
// here, or the drive's is newer: it comes down again), "local", or "changed" (edited here since)
function copyState(time, local) {
    if (!local || local.time < time - 2000)
        return "online";
    return local.time > time + 2000 ? "changed" : "local";
}

// The folders a file can be put in without asking the drive: the recent destinations first,
// then every folder of the listings read since the shell started. recent: [path]; seen:
// { "a/b": [entry] }. Each as { path, recent }. With words typed, only those whose path holds
// every word ("doc fact" finds Documents › Factures).
function folders(recent, seen, query) {
    const out = [], had = {};
    const add = (path, late) => {
        const key = path.join("/");
        if (path.length === 0 || had[key])
            return;
        had[key] = true;
        out.push({ "path": path, "recent": late });
    };
    recent.forEach(path => add(path, true));
    Object.keys(seen).sort().forEach(key => {
        const base = key === "" ? [] : key.split("/");
        add(base, false);
        seen[key].filter(e => e.folder).forEach(e => add(base.concat([e.name]), false));
    });
    const words = String(query ?? "").trim().toLowerCase().split(/\s+/).filter(w => w !== "");
    return out.filter(f => words.every(w => f.path.join(" ").toLowerCase().includes(w)));
}

// The destinations kept as recent: the newest first, each once, four at most
function recalled(recent, path) {
    return [path.slice()].concat(recent.filter(r => r.join("/") !== path.join("/"))).slice(0, 4);
}

// --- folders of this computer ---------------------------------------------------------------

// One level of a folder: whether it may be read, its type, size, modification time and name.
// A name may hold tabs and newlines, never a NUL: the NUL ends an entry. -H: a place that is a
// symlink lists the folder it leads to. dir is absolute, so it never reads as an option.
function folder(dir) {
    return ["find", "-H", dir, "-mindepth", "1", "-maxdepth", "1", "(", "-readable", "-printf", "r\\t", "-o", "-printf", "-\\t", ")", "-printf", "%Y\\t%s\\t%T@\\t%f\\0"];
}

// The same about files named one by one (those of recently-used.xbel): one that went prints
// nothing. null with no absolute path to ask about: find with no path would walk the current folder.
function stat(paths) {
    const real = paths.filter(p => typeof p === "string" && p.startsWith("/"));
    return real.length === 0 ? null : ["find"].concat(real, ["-maxdepth", "0", "(", "-readable", "-printf", "r\\t", "-o", "-printf", "-\\t", ")", "-printf", "%Y\\t%s\\t%T@\\t%p\\0"]);
}

// What folder() and stat() print, as [{ name, folder, size, time, denied }] (time in ms). For
// stat() the name is the whole path.
function entries(stdout) {
    return String(stdout ?? "").split("\0").filter(s => s !== "").map(s => {
        const cut = [];
        for (let at = s.indexOf("\t"); at !== -1 && cut.length < 4; at = s.indexOf("\t", at + 1))
            cut.push(at);
        if (cut.length < 4)
            return null;
        const dir = s.slice(cut[0] + 1, cut[1]) === "d";
        return {
            "name": s.slice(cut[3] + 1),
            "folder": dir,
            "size": dir ? 0 : Number(s.slice(cut[1] + 1, cut[2])) || 0,
            "time": Math.round(Number(s.slice(cut[2] + 1, cut[3])) * 1000) || 0,
            "denied": s.slice(0, cut[0]) !== "r"
        };
    }).filter(e => e !== null);
}

// A small text file read whole (recently-used.xbel), once, through the runner the tests fake
function read(path) {
    return ["cat", "--", path];
}

// recently-used.xbel, the list GTK and Qt apps keep of the files they opened: each local file
// once as { path, time } (the later of "modified" and "visited", ms)
function xbel(text) {
    const out = [], had = {};
    const plain = s => s.replace(/&(amp|lt|gt|quot|apos);/g, (_, n) => ({ "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'" })[n]);
    // (a loop on exec: the shell's JavaScript engine has no matchAll)
    const mark = /<bookmark\s([^>]*)>/g;
    for (let m = mark.exec(String(text ?? "")); m !== null; m = mark.exec(String(text ?? ""))) {
        const attr = name => new RegExp("\\b" + name + "=\"([^\"]*)\"").exec(m[1])?.[1] ?? "";
        const href = plain(attr("href"));
        if (!href.startsWith("file:///"))
            continue;
        let path = "";
        try {
            path = decodeURIComponent(href.slice(7));
        } catch (e) {
            continue;
        }
        if (had[path])
            continue;
        had[path] = true;
        out.push({ "path": path, "time": Math.max(Date.parse(attr("modified")) || 0, Date.parse(attr("visited")) || 0) });
    }
    return out;
}

// The xbel files worth asking the disk about: the newest 200 (most went since: temporary files)
function candidates(marks) {
    return marks.slice().sort((a, b) => b.time - a.time).slice(0, 200).map(m => m.path);
}

// Recents: the files of the given lists ([{ path, name, size, time, ... }]; folders, dot files
// and downloads still on their way left out), each path once, the newest first. A file used lately (uses: path -> time)
// counts from that use when it is later than its last change.
function recents(lists, uses) {
    const by = {};
    for (const list of lists)
        for (const e of list)
            if (!e.folder && !e.name.startsWith(".") && !/\.(part|crdownload)$/i.test(e.name) && !by[e.path])
                by[e.path] = Object.assign({}, e, { "time": Math.max(e.time, uses[e.path] ?? 0) });
    return Object.keys(by).map(p => by[p]).sort((a, b) => b.time - a.time).slice(0, recentCap);
}

// What the Downloads tile says, from its folder's entries: how many files came today (since
// `midnight`, ms) and how many are still on their way
function downloads(list, midnight) {
    const files = list.filter(e => !e.folder);
    return {
        "today": files.filter(e => e.time >= midnight && !/\.(part|crdownload)$/i.test(e.name)).length,
        "running": files.filter(e => /\.(part|crdownload)$/i.test(e.name)).length
    };
}

// --- a USB drive ------------------------------------------------------------------------------

const lsblk = ["lsblk", "-J", "-b", "-o", "NAME,PATH,SIZE,LABEL,MODEL,VENDOR,SERIAL,UUID,TRAN,RM,HOTPLUG,TYPE,FSTYPE,MOUNTPOINTS"];

// File systems udisks cannot mount for us: a node holding one is no drive to browse
const unmountable = ["", "swap", "crypto_LUKS", "LVM2_member", "linux_raid_member", "zfs_member"];
// The only file systems Shelf mounts: those of sticks, and ext4. Any other (iso9660, udf,
// hfsplus, btrfs...) is shown as not supported and never mounted: less kernel code a forged
// stick can reach.
const filesystems = ["vfat", "exfat", "ntfs", "ntfs3", "ext4"];

// A label or a make as the drive gives it, safe to show: no control or direction-changing
// characters (a newline or an RTL override could fake another name), no "|" (trust() splits on
// it), one line, 40 characters at most
function clean(s) {
    const one = String(s ?? "").replace(/[\u0000-\u001f\u007f-\u009f​-‏‪-‮⁦-⁩|]/g, " ").replace(/\s+/g, " ").trim();
    return one.length > 40 ? one.slice(0, 39) + "…" : one;
}

// Text for a notification: its body is markup, and the Island decodes the summary's entities too
function markup(s) {
    return String(s ?? "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// The first mounted file system of a removable drive that is not the system's own:
// { name (its label, else the drive's make), make, size, mount, dev, disk, fstype, serial, uuid,
// tran (its bus, "usb": the only one "Format…" is offered on) }.
// With none mounted, the first file system one holds, mount "" (mount() mounts it). With none
// to mount at all, a drive on USB that holds a medium is still given, by its encrypted
// partition, else its first partition, else the disk itself: blank, wiped or locked, it has its
// tile and can be formatted (bare() says which). null when there is no drive
// shortcut: one drive at a time, the first lsblk lists; give each its tile when two are plugged
function usb(stdout) {
    let idle = null, empty = null;
    const drive = (disk, node, mount) => {
        const make = clean(Flash.title(disk.vendor, disk.model));
        return {
            "name": clean(node.label) || make,
            "make": make,
            "size": Flash.count(node.size),
            "mount": mount,
            "dev": node.path,
            "disk": disk.path,
            "fstype": String(node.fstype ?? ""),
            "serial": clean(disk.serial),
            "uuid": clean(node.uuid),
            "tran": String(disk.tran ?? "").toLowerCase()
        };
    };
    for (const disk of Flash.parse(stdout) ?? []) {
        const away = String(disk.tran ?? "").toLowerCase() === "usb" || Flash.yes(disk.rm) || Flash.yes(disk.hotplug);
        if (!away || Flash.holdsSystem(disk))
            continue;
        for (const node of Flash.family(disk)) {
            const mount = Flash.mounts(node).find(m => m.startsWith("/"));
            if (mount)
                return drive(disk, node, mount);
            // A disk with partitions mounts by them, even when it carries a file system itself
            // (a live ISO's iso9660): udisks refuses the disk
            // An allowed file system wins over one Shelf will not mount, which only shows as unsupported
            if (!(node.children?.length > 0) && !unmountable.includes(String(node.fstype ?? ""))
                && (!idle || !allowed(idle) && filesystems.includes(String(node.fstype ?? ""))))
                idle = drive(disk, node, "");
        }
        // An empty card reader is no drive; only USB, the one bus "Format…" takes
        if (!empty && String(disk.tran ?? "").toLowerCase() === "usb" && Flash.count(disk.size) > 0) {
            const ends = Flash.family(disk).filter(node => !(node.children?.length > 0));
            empty = drive(disk, ends.find(node => node.fstype === "crypto_LUKS") ?? ends[0], "");
        }
    }
    return idle ?? empty;
}

// What a drive with nothing to mount is: "locked" (encrypted; Shelf does not unlock it), "blank"
// (no file system, or none that is a volume); "" for a drive with a file system
function bare(drive) {
    if (!drive || drive.mount !== "" || !unmountable.includes(drive.fstype ?? ""))
        return "";
    return drive.fstype === "crypto_LUKS" ? "locked" : "blank";
}

// Whether Shelf may mount the drive's file system at all
function allowed(drive) {
    return filesystems.includes(drive?.fstype);
}

// A trusted drive is kept as "serial|uuid|name": the stick's serial and its file system's UUID.
// Both are written by whoever made the stick and can be copied onto another one: trust is a
// convenience (mounted read-write, without a click when the settings say so), never proof of
// which stick this is.
function key(drive) {
    return (drive?.serial ?? "") + "|" + (drive?.uuid ?? "");
}

function trusted(list, drive) {
    return (drive?.uuid ?? "") !== "" && (list ?? []).some(e => String(e).startsWith(key(drive) + "|"));
}

// The list with the drive added, once; unchanged for a file system with no UUID to tell it by
function trust(list, drive) {
    if ((drive?.uuid ?? "") === "" || trusted(list, drive))
        return list.slice();
    return list.concat([key(drive) + "|" + clean(drive.name)]);
}

// The trusted list as the Places page shows it: { name, path (the entry, for Remove), detail }
function trustedRows(list) {
    return list.map(e => {
        const p = String(e).split("|");
        return { "name": p[2] || p[1], "path": e, "detail": (p[0] !== "" ? p[0] + " · " : "") + p[1] };
    });
}

// Mounts a drive's file system where udisks puts it (/run/media/<user>/<label>); lsblk tells
// where. No program runs from it and no symlink is followed out of it (udisks adds nosuid and
// nodev itself); read-only unless trusted. null for a file system Shelf does not mount.
function mount(drive, trusted) {
    if (!allowed(drive))
        return null;
    return ["udisksctl", "mount", "-b", drive.dev, "-o", (trusted ? "" : "ro,") + "noexec,nosymfollow", "--no-user-interaction"];
}

// Block devices that come and go, one line per udev event: "UDEV [12.3] add /devices/… (block)".
// Into a pipe udevadm holds its lines back until 4 KB: stdbuf makes it say each at once.
const watch = ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=block"];

// Whether a line of watch is a drive plugged or pulled (not a change of an existing one)
function plugged(line) {
    return /\s(add|remove)\s/.test(String(line ?? ""));
}

// Eject: the file system is unmounted (its writes are flushed first), then the drive powered
// off; the second runs only when the first worked. A drive never mounted (a live ISO's stick)
// is only powered off: udisks refuses to unmount what is not mounted.
function eject(drive) {
    const off = ["udisksctl", "power-off", "-b", drive.disk, "--no-user-interaction"];
    return (drive.mount ?? "") === "" ? [off] : [["udisksctl", "unmount", "-b", drive.dev, "--no-user-interaction"], off];
}

// --- a phone ----------------------------------------------------------------------------------

// The devices KDE Connect reaches now; core/Menu.js reads the answer (devices) and sends (share)
function phones() {
    return limited(5, ["kdeconnect-cli", "-a", "--id-name-only"]);
}
