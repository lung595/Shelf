// core/Store.js: the hybrid copy rule, what survives a restart, the orphan list, and the one delete.
// The delete runs for real once, on files under a fresh temp folder with a fake cache root: an
// original's path, a ".." path and a symlink pointing out are all refused, a cache file goes. Also
// runs scripts/cache.sh and the commands ShelfStore uses, to pin the 0700 / 0600 modes.
// Run from the plugin root: gjs tests/store.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;
const Gio = imports.gi.Gio;
const Store = load("Store.js");

eq("a file:// URL becomes a path", Store.pathOf("file:///home/u/My%20Pics/a.png"), "/home/u/My Pics/a.png");
eq("a plain path stays", Store.pathOf("/home/u/a.png"), "/home/u/a.png");
eq("anything else is no path", [Store.pathOf("https://x.org/a.png"), Store.pathOf(""), Store.pathOf(null)], ["", "", ""]);
eq("a URL that does not decode is taken as it is", Store.pathOf("file:///%E0"), "/%E0");

const home = "/home/u", cache = "/home/u/.cache/dms-shelf";
eq("data without a file is copied", Store.needsCopy("", home, cache), true);
eq("a file in the home is referenced", Store.needsCopy("/home/u/Pictures/a.png", home, cache), false);
eq("/tmp, /var/tmp, /run, /dev/shm are copied", ["/tmp/a", "/var/tmp/a", "/run/user/1000/a", "/dev/shm/a"].map(p => Store.needsCopy(p, home, cache)), [true, true, true, true]);
eq("a file on a USB drive under /run/media is referenced", Store.needsCopy("/run/media/u/KEY/a.iso", home, cache), false);
eq("a browser temp file under ~/.cache is copied", Store.needsCopy("/home/u/.cache/mozilla/firefox/x/a.jpg", home, cache), true);
eq("our own cache is referenced, not copied again", Store.needsCopy(cache + "/i1-a.png", home, cache), false);
eq("a folder named tmp elsewhere is referenced", Store.needsCopy("/home/u/tmp/a", home, cache), false);

eq("cache names are flat and safe", Store.fileName("i1", "../a b\n.png"), "i1-.._a_b_.png");
eq("mime to extension", ["image/png", "image/jpeg", "image/svg+xml", "text/plain;charset=utf-8", "", "x/../"].map(Store.extOf), ["png", "jpg", "svg", "plain", "bin", "bin"]);
eq("stamp", Store.stamp(new Date(2026, 10, 29, 8, 5, 3).getTime()), "20261129-080503");

const day = 24 * 3600000, now = 10 * day;
const items = [
    { id: "a", path: "/x/a", added: now - 1000, pinned: false },
    { id: "b", path: "/x/b", added: now - 2 * day, pinned: false },
    { id: "c", path: "/x/c", added: now - 9 * day, pinned: true },
    { id: 4, path: "/x/d", added: now },
    null
];
eq("a pinned item never expires", Store.deadline(items[2], day), Infinity);
eq("Unlimited (0): no item expires, none says so, all stay in the same session", [Store.deadline(items[1], 0), Store.expiresIn({ added: now - day + 3600000 }, 0, now), Store.keep(items, now, 0, false, false).map(i => i.id), Store.keep(items, now, 0, true, false).map(i => i.id)], [Infinity, 0, ["a", "b", "c"], ["c"]]);
eq("expiry: silent until the last 2 h, then the hours left rounded up", [3, 1.5, 0.25].map(h => Store.expiresIn({ added: now - day + h * 3600000 }, day, now)), [0, 2, 1]);
eq("expiry: never for a pinned item, a row with no time, or one past its end", [Store.expiresIn(items[2], day, now), Store.expiresIn({}, day, now), Store.expiresIn(items[1], day, now)], [0, 0, 0]);
eq("same session: fresh and pinned items stay", Store.keep(items, now, day, false, false).map(i => i.id), ["a", "c"]);
eq("new session: only pinned items stay", Store.keep(items, now, day, true, false).map(i => i.id), ["c"]);
eq("new session, kept across reboots: the fresh ones too", Store.keep(items, now, day, true, true).map(i => i.id), ["a", "c"]);
eq("a broken state gives nothing", [Store.keep(null, now, day, false, false), Store.keep({}, now, day, false, false)], [[], []]);
eq("orphans are the unused names", Store.orphans(["i1-a", "i2-b", ""], [cache + "/i1-a", "/home/u/c"], cache), ["i2-b"]);
eq("a job's folder is an orphan once no item lies in it; jobs and deeper names are not", Store.orphans(["jobs", "jobs/1", "jobs/2", "jobs/3", "jobs/1/out.mp4", "i5-d/x"], [cache + "/jobs/1/out.mp4", cache + "/jobs/2"], cache), ["jobs/3"]);
eq("the places' downloads are never swept: one may hold changes not sent back", Store.orphans(["drive", "drive/0123456789abcdef", "i9-z"], [], cache), ["i9-z"]);
eq("the lyrics found online and the player's folder stay", Store.orphans(["lyrics", "music", "lyrics-old"], [], cache), ["lyrics-old"]);
eq("a name that only starts like a used one is still an orphan", Store.orphans(["jobs/1", "jobs/10"], [cache + "/jobs/1/a"], cache), ["jobs/10"]);

const fake = "/tmp/t/dms-shelf";
eq("a cache file is inside", Store.inside(fake + "/i1-a", fake), true);
eq("the root itself is not", Store.inside(fake, fake), false);
eq("an original's path is refused", Store.inside("/home/u/Pictures/a.png", fake), false);
eq("a '..' path is refused", Store.inside(fake + "/../a", fake), false);
eq("a sibling with the same prefix is refused", Store.inside(fake + "-x/a", fake), false);
eq("a root not named dms-shelf is refused", Store.inside("/home/u/a", "/home/u"), false);
eq("missing answers are refused", [Store.inside(undefined, fake), Store.inside(fake + "/a", undefined)], [false, false]);

// The real delete path, with real programs, on a temp folder
function run(argv, input, cb) {
    const p = Gio.Subprocess.new(argv, Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
    const [, out] = p.communicate_utf8(input, null);
    cb(p.get_exit_status(), out ?? "");
}
const tmp = GLib.dir_make_tmp("shelf-store-XXXXXX");
const dir = tmp + "/dms-shelf";
const exists = p => GLib.file_test(p, GLib.FileTest.EXISTS) || GLib.file_test(p, GLib.FileTest.IS_SYMLINK);
const mode = p => (Gio.File.new_for_path(p).query_info("unix::mode", Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS, null).get_attribute_uint32("unix::mode") & 0o777).toString(8);
const answers = [];
const ask = p => Store.remove(p, dir, run, ok => answers.push(ok));
try {
    run(["install", "-d", "-m", "700", "--", dir], null, () => {});
    eq("the cache folder is 0700", mode(dir), "700");
    GLib.file_set_contents(tmp + "/original.txt", "made-up");
    GLib.file_set_contents(dir + "/i1-copy.txt", "made-up");
    Gio.File.new_for_path(dir + "/link").make_symbolic_link(tmp + "/original.txt", null);
    ask(tmp + "/original.txt");
    ask(dir + "/../original.txt");
    ask(dir + "/link");
    ask(dir + "/i1-copy.txt");
    ask(dir + "/nothing-here");
    ask("relative/path");
    eq("original, '..', symlink out refused; cache file deleted; missing and relative refused", answers, [false, false, false, true, false, false]);
    eq("the original and the symlink survive, the cache file is gone", [exists(tmp + "/original.txt"), exists(dir + "/link"), exists(dir + "/i1-copy.txt")], [true, true, false]);
    // A job's folder with what it holds, and a symlink in it pointing out: the folder goes, the
    // original it points at stays
    run(["install", "-d", "-m", "700", "--", dir + "/jobs/7/private"], null, () => {});
    GLib.file_set_contents(dir + "/jobs/7/private/a.txt", "made-up");
    Gio.File.new_for_path(dir + "/jobs/7/out").make_symbolic_link(tmp + "/original.txt", null);
    let jobs = "";
    run(["find", dir, "-mindepth", "1", "-maxdepth", "2", "-printf", "%P\n"], null, (c, out) => jobs = out);
    eq("the sweep's listing reaches each job's folder", jobs.split("\n").filter(n => n.startsWith("jobs")).sort(), ["jobs", "jobs/7"]);
    ask(dir + "/jobs/7");
    eq("a job's folder is deleted whole, the original behind its symlink survives", [answers[6], exists(dir + "/jobs/7"), exists(dir + "/jobs"), exists(tmp + "/original.txt")], [true, false, true, true]);

    run(["install", "-m", "600", "-T", "--", tmp + "/original.txt", dir + "/i2-c.txt"], null, () => {});
    eq("a copied file is 0600", mode(dir + "/i2-c.txt"), "600");
    const script = root + "/scripts/cache.sh";
    let code = null;
    run(["sh", script, dir, "i3-t.txt"], "made-up text", c => code = c);
    eq("cache.sh writes a text file 0600", [code, mode(dir + "/i3-t.txt"), new TextDecoder().decode(GLib.file_get_contents(dir + "/i3-t.txt")[1])], [0, "600", "made-up text"]);
    run(["sh", script, dir, "i4-p.png", "base64"], GLib.base64_encode(new Uint8Array([137, 80, 78, 71, 0, 255])), c => code = c);
    eq("cache.sh decodes base64 bytes", [code, [...GLib.file_get_contents(dir + "/i4-p.png")[1]]], [0, [137, 80, 78, 71, 0, 255]]);
    run(["sh", script, dir, "i3-t.txt"], "other", c => code = c);
    eq("cache.sh never overwrites", [code !== 0, new TextDecoder().decode(GLib.file_get_contents(dir + "/i3-t.txt")[1])], [true, "made-up text"]);
    run(["sh", script, dir, "../escape.txt"], "x", c => code = c);
    eq("cache.sh refuses a name with a slash", [code, exists(tmp + "/escape.txt")], [2, false]);
    let listing = "";
    run(["find", dir, "-mindepth", "1", "-maxdepth", "2", "-printf", "%P\n"], null, (c, out) => listing = out);
    eq("the sweep's listing gives names under the cache", listing.split("\n").filter(n => n).sort(), ["i2-c.txt", "i3-t.txt", "i4-p.png", "jobs", "link"]);
    let stat = "";
    run(["stat", "-L", "-c", "%s %F", "--", dir], null, (c, out) => stat = out);
    eq("stat tells a folder", / directory\s*$/.test(stat), true);
} finally {
    run(["rm", "-rf", "--", tmp], null, () => {});
}

const src = new TextDecoder().decode(GLib.file_get_contents(root + "/store/ShelfStore.qml")[1]);
eq("ShelfStore.qml logs and toasts nothing", src.match(/\b(?:console|ToastService|print)\b\s*[.(]/g), null);
// No QML file starts rm itself: Shelf's own files go through Store.remove (run/Jobs.qml too), a
// file of the user's the row menu deletes through core/Files.js's discard, which refuses the rest
const qmlFiles = ["ShelfDaemon.qml", "Ipc.qml", "run/Jobs.qml", "run/Flash.qml", "run/Files.qml", "run/Cloud.qml", "run/Ocr.qml", "run/Tools.qml", "store/ShelfStore.qml"];
eq("no QML file spawns rm", qmlFiles.filter(f => /"rm"|"unlink"|"rmdir"/.test(new TextDecoder().decode(GLib.file_get_contents(root + "/" + f)[1]))), []);
eq("ShelfStore.qml deletes only through Store.remove", [src.match(/"rm"|"unlink"|"rmdir"/g), (src.match(/Store\.remove\(/g) ?? []).length], [null, 1]);

done();
