// core/Drive.js: what the places run and read. The cloud drive's commands and answers (remotes,
// lsjson, about, why a command failed, where a download lands, a copy changed here), the folders
// a file can be put in, a folder of this computer through find, recently-used.xbel, Recents,
// the Downloads tile's counts, a USB drive from lsblk and its eject, the phone's listing.
// Every output is written by hand: no program runs.
// Run from the plugin root: gjs tests/drive.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Drive = load("Drive.js");

// --- the cloud drive
eq("the first Proton Drive remote is the place", [Drive.protonOf("kDrive:  webdav\nProton: protondrive\nOther: protondrive\n"), Drive.protonOf("gdrive: drive\n"), Drive.protonOf(""), Drive.protonOf("-x: protondrive\n")], ["Proton", "", "", ""]);
eq("the remotes are listed with their types", Drive.remotes(), ["rclone", "listremotes", "--long"]);
eq("a folder is listed with a deadline, and gives up on a dead network", Drive.listing("Proton", ["Documents", "Factures 2026"]), ["timeout", "60", "rclone", "lsjson", "Proton:Documents/Factures 2026", "--no-mimetype", "--contimeout", "10s", "--timeout", "30s", "--retries", "1", "--low-level-retries", "2"]);
eq("the root is the remote alone", Drive.listing("Proton", [])[4], "Proton:");
eq("a folder named like an option stays a path", Drive.listing("Proton", ["--delete"])[4], "Proton:--delete");
const json = JSON.stringify([{ "Path": "Documents", "Name": "Documents", "Size": -1, "ModTime": "2026-03-04T21:33:47+01:00", "IsDir": true, "ID": "x" }, { "Path": "a.pdf", "Name": "a.pdf", "Size": 2048, "ModTime": "2026-12-01T10:00:00Z", "IsDir": false }, { "Name": "" }, null]);
eq("lsjson: folders and files, sizes and times", Drive.listed(json), [{ "name": "Documents", "folder": true, "size": 0, "time": Date.parse("2026-03-04T20:33:47Z") }, { "name": "a.pdf", "folder": false, "size": 2048, "time": Date.parse("2026-12-01T10:00:00Z") }]);
eq("an empty folder is a list, a broken answer is none", [Drive.listed("[]"), Drive.listed("[\n"), Drive.listed("{}"), Drive.listed("")], [[], null, null, null]);
eq("the quota is asked with a deadline", Drive.about("Proton").slice(0, 6), ["timeout", "30", "rclone", "about", "Proton:", "--json"]);
eq("about: used and total", [Drive.quota('{"total": 429496729600, "used": 280944968418, "free": 1}'), Drive.quota('{"used": 5}'), Drive.quota("nope")], [{ "used": 280944968418, "total": 429496729600 }, null, null]);
eq("why rclone failed", [Drive.failure(3, "ERROR : error listing: directory not found"), Drive.failure(1, "couldn't initialize a new proton drive instance: 401 Unauthorized"), Drive.failure(1, "Invalid refresh token (Code=10013, Status=422)"), Drive.failure(1, "dial tcp: lookup mail.proton.me: no such host"), Drive.failure(124, ""), Drive.failure(127, ""), Drive.failure(-1, "")], ["missing", "expired", "expired", "offline", "offline", "rclone", "rclone"]);
eq("the session is mended in a terminal", [Drive.reconnect("kitty", "Proton"), Drive.reconnect("", "Proton")[0]], [["kitty", "-e", "rclone", "config", "update", "Proton", "--all"], "xterm"]);
eq("a download names its file and where it lands, with progress", Drive.download("Proton", ["Documents", "a.pdf"], "/c/drive/x/a.pdf"), ["rclone", "copyto", "Proton:Documents/a.pdf", "/c/drive/x/a.pdf", "--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"]);
eq("a folder comes down whole as the drive's mirror, with progress", Drive.pull("Proton", ["Documents", "Contrats"], "/c/drive/x/Contrats"), ["rclone", "sync", "Proton:Documents/Contrats", "/c/drive/x/Contrats", "--create-empty-src-dirs", "--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"]);
eq("Send back replaces the file on the drive", Drive.sendBack("/c/drive/x/a.pdf", "Proton", ["Documents", "a.pdf"]).slice(0, 4), ["rclone", "copyto", "/c/drive/x/a.pdf", "Proton:Documents/a.pdf"]);
eq("a folder's downloads have their own folder, named by nothing readable", [/^\/c\/drive\/[0-9a-f]{16}$/.test(Drive.drop("/c", "Proton", ["Documents"])), Drive.drop("/c", "Proton", ["Documents"]) === Drive.drop("/c", "Proton", ["Documents"]), Drive.drop("/c", "Proton", ["Documents"]) === Drive.drop("/c", "Proton", ["Photos"]), Drive.drop("/c", "Proton", []).includes("Proton")], [true, true, false, false]);
eq("a file lands under its folder's own, a name that could climb out nowhere", [Drive.landing("/c", "Proton", ["Documents"], "a.pdf") === Drive.drop("/c", "Proton", ["Documents"]) + "/a.pdf", Drive.landing("/c", "Proton", [], ".."), Drive.landing("/c", "Proton", [], "a/b"), Drive.landing("/c", "Proton", [], "")], [true, "", "", ""]);
eq("the folder is made private, the cache's own folders too", Drive.room("/c", "/c/drive/ab"), ["install", "-d", "-m", "700", "--", "/c", "/c/drive", "/c/drive/ab"]);

// --- the same through rclone rcd
const sock = "/run/user/1000/dms-shelf/rclone.sock";
eq("rcd on its unix socket, ended with the shell's process, without --rc-no-auth", [Drive.rcd(sock).slice(0, 10), Drive.rcd(sock).includes("--rc-no-auth"), Drive.rcd(sock).includes("--timeout")], [["setpriv", "--pdeathsig", "TERM", "--", "rclone", "rcd", "--rc-addr", "unix://" + sock, "--fs-cache-expire-duration", "24h"], false, true]);
eq("the password rides in the environment, server and client", [Drive.rcEnv("p", true), Drive.rcEnv("p", false)], [{ "RCLONE_RC_USER": "shelf", "RCLONE_RC_PASS": "p" }, { "RCLONE_USER": "shelf", "RCLONE_PASS": "p" }]);
eq("an ask is one JSON argument, its deadline kept", Drive.rc(sock, Drive.listAsk("Proton", ["Documents", "Factures 2026"])), ["timeout", "60", "rclone", "rc", "--unix-socket", sock, "operations/list", "--json", '{"fs":"Proton:","remote":"Documents/Factures 2026","opt":{"noMimeType":true}}']);
eq("a name holding '=' or a leading '-' is carried whole in the JSON", JSON.parse(Drive.rc(sock, Drive.mkdirAsk("Proton", ["-x=y", "--delete"]))[8]), { "fs": "Proton:", "remote": "-x=y/--delete" });
eq("the root of the drive, and its quota", [Drive.listAsk("Proton", [])[1].remote, Drive.rc(sock, Drive.aboutAsk("Proton")).slice(0, 2), Drive.aboutAsk("Proton")[1]], ["", ["timeout", "30"], { "fs": "Proton:" }]);
eq("a file is deleted, a folder purged, the root never", [Drive.removeAsk("Proton", ["a.pdf"], false)[0], Drive.removeAsk("Proton", ["Docs"], true)[0], Drive.removeAsk("Proton", [], true)], ["operations/deletefile", "operations/purge", null]);
eq("a file moves never over another; a folder goes by plain moveto", [Drive.moveAsk("Proton", ["a", "b.pdf"], ["c.pdf"], false), Drive.moveAsk("Proton", ["a"], ["b"], true)], [["operations/movefile", { "srcFs": "Proton:", "srcRemote": "a/b.pdf", "dstFs": "Proton:", "dstRemote": "c.pdf", "_config": { "IgnoreExisting": true } }, 120], null]);
eq("rcd's list is read as lsjson's", Drive.listed(JSON.stringify({ "list": [{ "Path": "Docs/a.pdf", "Name": "a.pdf", "Size": 3, "ModTime": "2026-12-01T10:00:00Z", "IsDir": false, "ID": "x" }] })), [{ "name": "a.pdf", "folder": false, "size": 3, "time": Date.parse("2026-12-01T10:00:00Z") }]);
eq("rcd's about is read as about's", Drive.quota('{\n\t"free": 1,\n\t"total": 200,\n\t"used": 12\n}'), { "used": 12, "total": 200 });
const dial = 'NOTICE: Failed to rc: connection failed: Post "http://localhost:5572/operations/list": dial unix ' + sock + ": connect: no such file or directory";
const gone = 'NOTICE: Failed to rc: operation "operations/list" failed: error in ListJSON: directory not found';
const refused = "NOTICE: Failed to rc: failed to decode response: json: cannot unmarshal number into Go value of type rc.Params: 401 Unauthorized";
eq("rcd unreachable or refusing its password is rcd down, not the drive", [Drive.rcDown(dial), Drive.rcDown(refused), Drive.rcDown(gone), Drive.rcDown('NOTICE: Failed to rc: operation "operations/about" failed: 401 Unauthorized'), Drive.rcDown("")], [true, true, false, false, false]);
eq("a folder gone through rcd is still missing", Drive.failure(1, gone), "missing");
eq("a download as an rcd job: the drive's file into its landing's folder", Drive.downloadAsk("Proton", ["Documents", "a b.pdf"], "/c/drive/x/a b.pdf"), ["operations/copyfile", { "srcFs": "Proton:", "srcRemote": "Documents/a b.pdf", "dstFs": "/c/drive/x", "dstRemote": "a b.pdf" }, 30]);
eq("a folder pulled as sync/sync, its empty folders too", Drive.pullAsk("Proton", ["Documents", "Contrats"], "/c/drive/x/Contrats"), ["sync/sync", { "srcFs": "Proton:Documents/Contrats", "dstFs": "/c/drive/x/Contrats", "createEmptySrcDirs": true }, 30]);
eq("Send back as a copyfile onto the drive's file", Drive.sendBackAsk("/c/drive/x/a.pdf", "Proton", ["Documents", "a.pdf"])[1], { "srcFs": "/c/drive/x", "srcRemote": "a.pdf", "dstFs": "Proton:", "dstRemote": "Documents/a.pdf" });
eq("no job for a local side rc cannot name: plain rclone then", [Drive.downloadAsk("Proton", ["a"], "rel/a"), Drive.pullAsk("Proton", ["a"], "x"), Drive.sendBackAsk("/c/", "Proton", ["a"]), Drive.local("/a.pdf")], [null, null, null, { "fs": "/", "remote": "a.pdf" }]);
eq("a job starts async, its ask left as it was", [JSON.parse(Drive.rc(sock, Drive.async(Drive.pullAsk("Proton", [], "/c/d")))[8])._async, Drive.pullAsk("Proton", [], "/c/d")[1]._async], [true, undefined]);
eq("the job's number from rc's answer", [Drive.jobOf('{\n\t"jobid": 7\n}'), Drive.jobOf("{}"), Drive.jobOf("nope")], [7, null, null]);
eq("a job is polled by number, its stats by its own group, stopped by number", [Drive.jobStatus(7), Drive.jobStats(7), Drive.jobStop(7)], [["job/status", { "jobid": 7 }, 10], ["core/stats", { "group": "job/7" }, 10], ["job/stop", { "jobid": 7 }, 10]]);
eq("job/status: running, done, failed with rclone's words", [Drive.status('{"finished": false, "success": false, "error": ""}'), Drive.status('{"finished": true, "success": true, "error": ""}'), Drive.status('{"finished": true, "success": false, "error": "directory not found"}'), Drive.status("{}")], [{ "finished": false, "ok": false, "error": "" }, { "finished": true, "ok": true, "error": "" }, { "finished": true, "ok": false, "error": "directory not found" }, null]);
eq("a job's progress from its stats; none before its size is known", [Drive.progress('{"bytes": 512, "totalBytes": 2048, "transfers": 0}'), Drive.progress('{"bytes": 0, "totalBytes": 0, "transfers": 0}'), Drive.progress('{"bytes": 9, "totalBytes": 3, "transfers": 1}'), Drive.progress("x")], [{ "fraction": 0.25, "transfers": 0 }, { "fraction": null, "transfers": 0 }, { "fraction": 1, "transfers": 1 }, null]);
eq("a copy against the drive's file", [Drive.copyState(10000, undefined), Drive.copyState(10000, { "time": 10400 }), Drive.copyState(10000, { "time": 99000 }), Drive.copyState(99000, { "time": 10000 })], ["online", "local", "changed", "online"]);
const seen = { "": [{ "name": "Documents", "folder": true }, { "name": "a.pdf", "folder": false }], "Documents": [{ "name": "Factures", "folder": true }, { "name": "Contrats", "folder": true }] };
eq("where a file can be put: the recent folders first, then those already read", Drive.folders([["Documents", "Factures"], ["Photos"]], seen, "").map(f => [f.path.join("/"), f.recent]), [["Documents/Factures", true], ["Photos", true], ["Documents", false], ["Documents/Contrats", false]]);
eq("typed words must all be in the path", [Drive.folders([["Photos"]], seen, "doc fact").map(f => f.path.join("/")), Drive.folders([["Photos"]], seen, "  PHO ").map(f => f.path.join("/")), Drive.folders([], seen, "zzz")], [["Documents/Factures"], ["Photos"], []]);
eq("the last destinations: newest first, each once, four", [Drive.recalled([["a"], ["b"]], ["b"]), Drive.recalled([["a"], ["b"], ["c"], ["d"]], ["e"]).length, Drive.recalled([], [])], [[["b"], ["a"]], 4, [[]]]);

// --- folders of this computer
eq("a folder is read one level deep, NUL between entries", [Drive.folder("/home/u/Downloads").slice(0, 7), Drive.folder("/d").slice(-1)], [["find", "-H", "/home/u/Downloads", "-mindepth", "1", "-maxdepth", "1"], ["%Y\\t%s\\t%T@\\t%f\\0"]]);
const out = "r\td\t4096\t1796151877.4947380840\tsub\0-\td\t40\t1796151877.5\tlocked\0r\tf\t2\t1796151000.25\ttab\there.md\0r\tl\t9\t1.0\tlink\0bad\0";
eq("find's entries: type, size, time, a name with a tab, one that may not be read", Drive.entries(out), [{ "name": "sub", "folder": true, "size": 0, "time": 1796151877495, "denied": false }, { "name": "locked", "folder": true, "size": 0, "time": 1796151877500, "denied": true }, { "name": "tab\there.md", "folder": false, "size": 2, "time": 1796151000250, "denied": false }, { "name": "link", "folder": false, "size": 9, "time": 1000, "denied": false }]);
eq("files are asked about by path, never none", [Drive.stat(["/a/b.pdf", "relative", "/c d"]).slice(0, 5), Drive.stat(["/a"]).slice(-1), Drive.stat([]), Drive.stat(["x"])], [["find", "/a/b.pdf", "/c d", "-maxdepth", "0"], ["%Y\\t%s\\t%T@\\t%p\\0"], null, null]);
eq("the list of files used lately is read as it is", Drive.read("/home/u/.local/share/recently-used.xbel"), ["cat", "--", "/home/u/.local/share/recently-used.xbel"]);
const marks = Drive.xbel('<?xml version="1.0"?>\n<xbel version="1.0">\n  <bookmark href="file:///home/u/Rapport%20final%20&amp;%20co.pdf" added="2026-11-10T19:38:23Z" modified="2026-11-12T08:00:00Z" visited="2026-11-10T19:38:23Z">\n    <info/>\n  </bookmark>\n  <bookmark href="https://example.org/x" modified="2026-11-12T08:00:00Z" visited="2026-11-12T08:00:00Z"/>\n  <bookmark href="file:///home/u/b.png" added="2026-11-01T00:00:00Z" modified="2026-11-01T00:00:00Z" visited="2026-11-20T00:00:00Z">\n  <bookmark href="file:///home/u/b.png" modified="2026-11-01T00:00:00Z" visited="2026-11-01T00:00:00Z">\n  <bookmark href="file:///home/u/%E0%A4%A.txt" modified="2026-11-01T00:00:00Z" visited="2026-11-01T00:00:00Z">\n</xbel>');
eq("recently-used.xbel: local files, decoded, each once, at their last use", marks, [{ "path": "/home/u/Rapport final & co.pdf", "time": Date.parse("2026-11-12T08:00:00Z") }, { "path": "/home/u/b.png", "time": Date.parse("2026-11-20T00:00:00Z") }]);
eq("no list, no mark", [Drive.xbel(""), Drive.xbel(null)], [[], []]);
eq("the newest marks are the ones asked about", [Drive.candidates(marks), Drive.candidates(Array.from({ "length": 260 }, (_, i) => ({ "path": "/f" + i, "time": i }))).length], [["/home/u/b.png", "/home/u/Rapport final & co.pdf"], 200]);
const file = (path, time, more) => Object.assign({ "path": path, "name": path.slice(path.lastIndexOf("/") + 1), "folder": false, "size": 1, "time": time, "denied": false }, more);
const recent = Drive.recents([[file("/d/new.pdf", 300), file("/d/dir", 900, { "folder": true }), file("/d/.hidden", 950), file("/d/big.iso.part", 990)], [file("/s/shot.png", 200), file("/d/new.pdf", 300)], [file("/h/old.odt", 50)]], { "/h/old.odt": 400, "/h/gone.pdf": 250 });
eq("Recents: each file once, the newest use first, no folder, no dot file, no download on its way", recent.map(e => [e.name, e.time]), [["old.odt", 400], ["new.pdf", 300], ["shot.png", 200]]);
eq("Recents holds twenty rows", Drive.recents([Array.from({ "length": 30 }, (_, i) => file("/d/f" + i, i))], {}).length, 20);
eq("Downloads: today's files, and those still on their way", Drive.downloads([file("/d/a.pdf", 1000), file("/d/b.pdf", 10), file("/d/c.iso.part", 1000), file("/d/e.zip.crdownload", 5), file("/d/dir", 1000, { "folder": true })], 500), { "today": 1, "running": 2 });

// --- a USB drive, a phone
const disks = extra => JSON.stringify({ "blockdevices": [{ "name": "nvme0n1", "path": "/dev/nvme0n1", "size": 4e12, "tran": "nvme", "rm": false, "hotplug": false, "type": "disk", "mountpoints": [], "children": [{ "name": "nvme0n1p3", "path": "/dev/nvme0n1p3", "size": 3e12, "label": "fedora", "type": "part", "mountpoints": ["/", "/home"] }] }].concat(extra) });
const stick = mounts => ({ "name": "sda", "path": "/dev/sda", "size": 30.8e9, "label": null, "model": "Ultra", "vendor": "SanDisk ", "tran": "usb", "rm": true, "hotplug": true, "type": "disk", "mountpoints": [], "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 30.7e9, "label": "VACANCES", "type": "part", "mountpoints": mounts }] });
eq("a mounted stick: its label, its size, where it is", Drive.usb(disks([stick(["/run/media/u/VACANCES"])])), { "name": "VACANCES", "make": "SanDisk Ultra", "size": 30.7e9, "mount": "/run/media/u/VACANCES", "dev": "/dev/sda1", "disk": "/dev/sda", "fstype": "", "serial": "", "uuid": "", "tran": "usb" });
eq("no label: the drive's make", Drive.usb(disks([Object.assign(stick([]), { "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 1, "label": "", "type": "part", "mountpoints": ["/mnt/x"] }] })])).name, "SanDisk Ultra");
eq("no drive, the system's own disk, a broken answer: no tile", [Drive.usb(disks([])), Drive.usb(disks([Object.assign(stick(["/boot"]), {})])), Drive.usb("nope")], [null, null, null]);
const blank = Drive.usb(disks([stick([null])]));
eq("a USB stick with no file system still is a drive, by its partition: blank, to format", [blank.dev, blank.disk, blank.mount, blank.fstype, blank.tran, Drive.bare(blank), Drive.allowed(blank), Drive.mount(blank, true)], ["/dev/sda1", "/dev/sda", "", "", "usb", "blank", false, null]);
const raw = Drive.usb(disks([Object.assign(stick([]), { "children": undefined })]));
eq("no partition table at all: the disk itself, under its make", [raw.dev, raw.name], ["/dev/sda", "SanDisk Ultra"]);
eq("never for a drive that is not on USB, an empty card reader, or the system's", [Drive.usb(disks([Object.assign(stick([null]), { "tran": "sata" })])), Drive.usb(disks([Object.assign(stick([null]), { "tran": "mmc" })])), Drive.usb(disks([Object.assign(stick([]), { "children": undefined, "size": 0 })])), Drive.usb(disks([Object.assign(stick([null]), { "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 1, "type": "part", "mountpoints": ["/home"] }, { "name": "sda2", "path": "/dev/sda2", "size": 1, "type": "part", "mountpoints": [null] }] })]))], [null, null, null, null]);
eq("a drive with a file system is not bare, mounted or not", [Drive.bare(Drive.usb(disks([stick(["/run/media/u/VACANCES"])]))), Drive.bare({ "mount": "", "fstype": "exfat" }), Drive.bare({ "mount": "", "fstype": "btrfs" }), Drive.bare(null)], ["", "", "", ""]);
const live = { "name": "sda", "path": "/dev/sda", "size": 15.4e9, "label": "Bazzite-Live", "fstype": "iso9660", "model": "DataTraveler 3.0", "vendor": "Kingston", "tran": "usb", "rm": true, "hotplug": true, "type": "disk", "mountpoints": [null], "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 15.4e9, "label": "FWUPDATE", "fstype": "vfat", "type": "part", "mountpoints": [null] }] };
eq("plugged, not mounted yet: its first partition with a file system, to mount (never the partitioned disk)", Drive.usb(disks([live])), { "name": "FWUPDATE", "make": "Kingston DataTraveler 3.0", "size": 15.4e9, "mount": "", "dev": "/dev/sda1", "disk": "/dev/sda", "fstype": "vfat", "serial": "", "uuid": "", "tran": "usb" });
eq("a mounted drive wins over one waiting", Drive.usb(disks([live, Object.assign(stick(["/run/media/u/VACANCES"]), { "name": "sdb" })])).mount, "/run/media/u/VACANCES");
const sealed = Drive.usb(disks([Object.assign(stick([null]), { "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 1, "fstype": "", "type": "part", "mountpoints": [null] }, { "name": "sda2", "path": "/dev/sda2", "size": 1, "fstype": "crypto_LUKS", "uuid": "L1", "type": "part", "mountpoints": [null] }] })]));
eq("an encrypted volume alone: nothing to mount, the locked partition is the drive's", [sealed.dev, sealed.fstype, Drive.bare(sealed), Drive.mount(sealed, true)], ["/dev/sda2", "crypto_LUKS", "locked", null]);
eq("a drive with something to mount comes before a bare one", Drive.usb(disks([stick([null]), Object.assign({}, live, { "name": "sdb", "path": "/dev/sdb" })])).fstype, "vfat");
eq("lsblk names the stick's serial and its file system's UUID", Drive.lsblk[4].split(",").filter(c => c === "SERIAL" || c === "UUID"), ["SERIAL", "UUID"]);
const known = Drive.usb(disks([Object.assign({}, live, { "serial": "AA01", "children": [Object.assign({}, live.children[0], { "uuid": "1234-ABCD" })] })]));
eq("serial from the disk, UUID from the file system", [known.serial, known.uuid], ["AA01", "1234-ABCD"]);
eq("only vfat, exfat, ntfs, ntfs3 and ext4 are mounted", ["vfat", "exfat", "ntfs", "ntfs3", "ext4", "iso9660", "udf", "btrfs", "hfsplus", ""].map(t => Drive.allowed({ "fstype": t })), [true, true, true, true, true, false, false, false, false, false]);
eq("an unknown drive mounts read-only, never runs a program, never follows a symlink out", Drive.mount({ "dev": "/dev/sda1", "fstype": "vfat" }, false), ["udisksctl", "mount", "-b", "/dev/sda1", "-o", "ro,noexec,nosymfollow", "--no-user-interaction"]);
eq("a trusted drive mounts read-write, still noexec and nosymfollow", Drive.mount({ "dev": "/dev/sda1", "fstype": "exfat" }, true)[5], "noexec,nosymfollow");
eq("a file system not on the list: no mount command at all", [Drive.mount({ "dev": "/dev/sda1", "fstype": "iso9660" }, true), Drive.mount({ "dev": "/dev/sda1" }, false)], [null, null]);
const shown = Drive.usb(disks([Object.assign(stick([null]), { "model": "<b>Evil</b>\nModel", "children": [{ "name": "sda1", "path": "/dev/sda1", "size": 1, "label": "PHOTOS\n\u202eFake & co " + "x".repeat(60), "fstype": "vfat", "type": "part", "mountpoints": [null] }] })]));
eq("a label loses its newlines and direction marks, and stops at 40 characters", [shown.name.length, /[\n\u202e]/.test(shown.name), shown.name.slice(0, 18)], [40, false, "PHOTOS Fake & co x"]);
eq("a make is one line too", shown.make, "SanDisk <b>Evil</b> Model");
eq("markup in a notification is escaped", Drive.markup("<b>A</b> & <i>"), "&lt;b&gt;A&lt;/b&gt; &amp; &lt;i&gt;");
const mine = { "serial": "AA01", "uuid": "1234-ABCD", "name": "FW|UP" };
const list = Drive.trust([], mine);
eq("a trusted drive is kept by serial and UUID, with its name", list, ["AA01|1234-ABCD|FW UP"]);
eq("trusted: the same serial and UUID; another UUID, another serial or no UUID is not", [Drive.trusted(list, mine), Drive.trusted(list, Object.assign({}, mine, { "uuid": "1234-ABCE" })), Drive.trusted(list, Object.assign({}, mine, { "serial": "AA0" })), Drive.trusted(["||x"], { "serial": "", "uuid": "" }), Drive.trusted(undefined, mine)], [true, false, false, false, false]);
eq("trusted once; a file system with no UUID cannot be trusted", [Drive.trust(list, mine).length, Drive.trust([], { "serial": "S", "uuid": "" })], [1, []]);
eq("the Places page lists each trusted drive by name, serial and UUID", Drive.trustedRows(list), [{ "name": "FW UP", "path": "AA01|1234-ABCD|FW UP", "detail": "AA01 · 1234-ABCD" }]);
eq("udev: a drive plugged or pulled, not a change", ["UDEV  [12.3] add      /devices/x/block/sda (block)", "UDEV  [12.4] remove   /devices/x/block/sda1 (block)", "UDEV  [12.5] change   /devices/x/block/sda (block)", "monitor will print the received events for:"].map(Drive.plugged), [true, true, false, false]);
eq("a file of the drive is deleted, a folder purged with all it holds", [Drive.remove("Proton", ["Documents", "a.pdf"], false).slice(0, 5), Drive.remove("Proton", ["Vieux"], true).slice(2, 5)], [["timeout", "120", "rclone", "deletefile", "Proton:Documents/a.pdf"], ["rclone", "purge", "Proton:Vieux"]]);
eq("never the drive's root, and a name like an option stays a path", [Drive.remove("Proton", [], true), Drive.remove("Proton", ["--x"], false)[4]], [null, "Proton:--x"]);
eq("an empty folder of the drive goes by rmdir, which leaves one with anything in it", Drive.rmdir("Proton", ["shelf-test"]).slice(2, 5), ["rclone", "rmdir", "Proton:shelf-test"]);
eq("a rename is a move on the drive, a new folder its mkdir", [Drive.move("Proton", ["a.pdf"], ["Documents", "b.pdf"]).slice(2, 6), Drive.mkdir("Proton", ["Documents", "Neuf"]).slice(2, 5)], [["rclone", "moveto", "Proton:a.pdf", "Proton:Documents/b.pdf"], ["rclone", "mkdir", "Proton:Documents/Neuf"]]);
eq("eject unmounts, then powers the drive off", Drive.eject({ "dev": "/dev/sda1", "disk": "/dev/sda", "mount": "/run/media/demo/SANDISK" }), [["udisksctl", "unmount", "-b", "/dev/sda1", "--no-user-interaction"], ["udisksctl", "power-off", "-b", "/dev/sda", "--no-user-interaction"]]);
eq("a drive not mounted (a live ISO's stick) is only powered off", Drive.eject({ "dev": "/dev/sda1", "disk": "/dev/sda", "mount": "" }), [["udisksctl", "power-off", "-b", "/dev/sda", "--no-user-interaction"]]);
eq("the phones are listed with a deadline", Drive.phones(), ["timeout", "5", "kdeconnect-cli", "-a", "--id-name-only"]);
eq("a preview comes down only under 5 MB", [Drive.previewMax, Drive.quotaAge], [5242880, 600000]);
eq("a folder read in the last 30 s is not read again; the root is read ahead after 5 min", [Drive.fresh, Drive.warmAge], [30000, 300000]);

const twoParts = { "blockdevices": [{ "name": "sdb", "path": "/dev/sdb", "size": 8e9, "tran": "usb", "rm": true, "type": "disk", "mountpoints": [], "children": [
    { "name": "sdb1", "path": "/dev/sdb1", "size": 1e8, "label": "EFI", "fstype": "hfsplus", "type": "part", "mountpoints": [] },
    { "name": "sdb2", "path": "/dev/sdb2", "size": 7.9e9, "label": "DATA", "fstype": "exfat", "type": "part", "mountpoints": [] }] }] };
eq("an allowed partition wins over an unsupported one before it", Drive.usb(JSON.stringify(twoParts))?.dev, "/dev/sdb2");

done();
