// core/Arrivals.js: "New files". Which folders are watched, which names count, a file whole
// only once its size holds, a burst and a flood never shown, offers that go by themselves.
// Run from the plugin root: gjs tests/arrivals.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const A = load("Arrivals.js");
const Keys = load("settings/Keys.js");

const D = "/home/u/Downloads", V = "/home/u/Videos", P = "/home/u/Pictures";
const std = { "downloads": D, "pictures": P, "videos": V };
const line = (dir, name, event) => dir + ": " + dir + "/" + name + ": " + event;
const found = files => files.map(f => (f[2] ? "d" : "f") + "\t" + f[1] + "\t" + f[0] + "\n").join("");

// --- Folders -------------------------------------------------------------------
eq("on out of the box: Pictures and Videos one level deep, Downloads flat", A.roots(Keys.DEFAULTS, std), [{ "dir": P, "deep": true }, { "dir": V, "deep": true }, { "dir": D, "deep": false }]);
eq("the switch off: nothing is watched", A.roots(Object.assign({}, Keys.DEFAULTS, { "newFiles": false }), std), []);
eq("a folder off leaves the others; the user's own are flat, each once", A.roots(Object.assign({}, Keys.DEFAULTS, { "newVideos": false, "newPictures": false, "newFolders": ["/home/u/Exports", D, "/home/u/code/app/node_modules"] }), std), [{ "dir": D, "deep": false }, { "dir": "/home/u/Exports", "deep": false }]);
eq("no hidden, build or system folder is watched", ["/home/u/.cache/x", "/home/u/app/build", "/home/u/app/.git", "/tmp/x", "/", "relative", "/home/u/a/../b", "/usr/share"].filter(A.watchable), []);
eq("a plain folder is", ["/home/u", "/home/u/Videos/Desktop", "/mnt/data/Exports"].filter(A.watchable).length, 3);
const roots = A.roots(Keys.DEFAULTS, std);
eq("one find lists the roots that exist and their folders", A.listArgv(roots), ["find", "-H", P, V, D, "-maxdepth", "1", "-type", "d", "-printf", "%d\\t%T@\\t%p\\n"]);
const dirs = A.dirsOf("0\t9\t" + P + "\n1\t9\t" + P + "/Screenshots\n1\t9\t" + P + "/.thumbs\n0\t9\t" + D + "\n1\t9\t" + D + "/clone\n1\t9\t" + P + "/build\n", roots);
eq("the roots there, a deep root's folders, never Downloads' own nor a hidden or build one", dirs, [P, D, P + "/Screenshots"]);
eq("a missing root is not watched", dirs.includes(V), false);
eq("at most 32 folders", A.dirsOf("0\t9\t" + V + "\n" + Array.from({ "length": 50 }, (_, i) => "1\t9\t" + V + "/d" + i + "\n").join(""), roots).length, 32);
const albums = Array.from({ "length": 40 }, (_, i) => "1\t" + (1000 + i) + ".5\t" + P + "/album" + i + "\n").join("");
const many = A.dirsOf("0\t9\t" + P + "\n0\t9\t" + V + "\n" + albums + "1\t5\t" + P + "/Screenshots\n1\t2000\t" + V + "/Game\n", roots);
eq("past 32: Screenshots and the last changed folders stay, the oldest albums go", [many.length, many.slice(0, 4), many.includes(P + "/album0")], [32, [P, V, P + "/Screenshots", V + "/Game"], false]);
eq("the watcher, folders after --", A.watchArgv([P, D]), ["gio", "monitor", "--", P, D]);

// --- Names ---------------------------------------------------------------------
eq("temporary, hidden and lock names never count", ["a.part", "b.crdownload", "c.tmp", "d.mp4~", ".e.swp", "f.swp", "g.download", ".hidden.png", "~$doc.docx", "h.PART", "i.aria2", "two\nlines.png", ""].filter(A.named), []);
eq("a real name does", ["a.mp4", "Screenshot from 2026.png", "partition.iso", "notes.txt"].filter(A.named).length, 4);

// --- Lines ---------------------------------------------------------------------
const W = [D, V];
eq("a line of another folder", A.parse("/x: /x/a.png: created", W), null);
eq("a write", A.parse(line(D, "a.mp4", "changed"), W), { "path": D + "/a.mp4", "event": "changed", "to": "" });
eq("a file deleted or moved away is gone", [A.parse(line(D, "a", "deleted"), W).event, A.parse(line(D, "a", "moved out"), W).event], ["gone", "gone"]);
// As gio monitor says a move between two watched folders (seen live: a recorder writes in
// Videos, then files the take in Videos/Desktop): the other end in brackets
const VD = V + "/Desktop", take = VD + "/Intense — LibreWolf - 2026-12-04 00-33-26.mp4";
eq("moved in from a watched folder: the other end is no part of the event", A.parse(VD + ": " + take + ": moved in (from " + V + "/Video_1.mp4)", [V, VD]), { "path": take, "event": "moved in", "to": "" });
eq("moved out to a watched folder: gone", A.parse(V + ": " + V + "/Video_1.mp4: moved out (to " + take + ")", [V, VD]), { "path": V + "/Video_1.mp4", "event": "gone", "to": "" });
eq("a name that ends in brackets is still its name", A.parse(line(D, "p (to q).mp4", "created"), W).path, D + "/p (to q).mp4");

let s = A.fresh();
eq("a file from before, written again: never waits", [A.step(s, line(D, "old.pdf", "changes done"), W), s.pending], [false, {}]);
eq("a file from before, renamed by hand: never waits", A.step(s, line(D, "old.pdf", "renamed to " + D + "/new.pdf"), W), false);
// An editor saves an older file: a temporary file made, then renamed over it (gedit, Qt's
// QSaveFile as Shelf's own editor, LibreOffice), or the file renamed away and made again (vim)
A.step(s, line(D, ".goutputstream-AB12", "created"), W);
A.step(s, line(D, ".goutputstream-AB12", "changes done"), W);
eq("a hidden temporary file renamed over an older one: never waits", [A.step(s, line(D, ".goutputstream-AB12", "renamed to " + D + "/notes.txt"), W), s.pending], [false, {}]);
A.step(s, line(D, "notes.txt.Xy12Ab", "created"), W);
eq("nor a named one", A.step(s, line(D, "notes.txt.Xy12Ab", "renamed to " + D + "/notes.txt"), W), false);
A.step(s, line(D, "lu123.tmp", "created"), W);
eq("nor an office one", A.step(s, line(D, "lu123.tmp", "renamed to " + D + "/report.odt"), W), false);
A.step(s, line(D, "todo.md", "renamed to " + D + "/todo.md~"), W);
A.step(s, line(D, "todo.md", "created"), W);
eq("an older file renamed away, then written again under its name: never waits", [A.step(s, line(D, "todo.md", "changes done"), W), s.pending], [false, {}]);
A.step(s, line(D, "got.zip", "created"), W);
A.step(s, line(D, "got.zip", "changes done"), W);
A.settle(s, found([[D + "/got.zip", 9]]), roots, 0);
A.settle(s, found([[D + "/got.zip", 9]]), roots, 0);
eq("a file made since, then given another name by hand: not offered again", A.step(s, line(D, "got.zip", "renamed to " + D + "/kept.zip"), W), false);
A.step(s, line(D, "a.iso.crdownload", "created"), W);
eq("a download's temporary name renamed to the real one: it waits", A.step(s, line(D, "a.iso.crdownload", "renamed to " + D + "/a.iso"), W), true);
s = A.fresh();
eq("created: not yet", A.step(s, line(V, "rec.mp4", "created"), W), false);
eq("written before it ever waited: not yet", A.step(s, line(V, "rec.mp4", "changed"), W), false);
eq("changes done: it waits", [A.step(s, line(V, "rec.mp4", "changes done"), W), s.pending], [true, { [V + "/rec.mp4"]: -1 }]);

// --- Whole only once its size holds ---------------------------------------------
eq("the files to look at", A.paths(s, 0), [V + "/rec.mp4"]);
eq("their type and size only, nothing read", A.checkArgv(["/a", "/b"]), ["find", "/a", "/b", "-maxdepth", "0", "(", "-type", "d", "-o", "-type", "f", "-size", "+0", ")", "-printf", "%y\\t%s\\t%p\\n"]);
let r = A.settle(s, found([[V + "/rec.mp4", 500]]), roots, 1000);
eq("a first look: not offered, still waits", [r.ready, r.more], [[], true]);
eq("a recording still running: written again, the quiet time restarts", A.step(s, line(V, "rec.mp4", "changed"), W), true);
r = A.settle(s, found([[V + "/rec.mp4", 900]]), roots, 2000);
r = A.settle(s, found([[V + "/rec.mp4", 1400]]), roots, 3000);
eq("it grows between looks: still not offered", [r.ready, r.more], [[], true]);
r = A.settle(s, found([[V + "/rec.mp4", 1400]]), roots, 4000);
eq("the same size twice: offered, nothing waits", [r.ready, r.more, r.flood], [[V + "/rec.mp4"], false, []]);

// A browser: an empty placeholder, a .part beside it, renamed over it at the end
s = A.fresh();
A.step(s, line(D, "film.mkv", "created"), W);
A.step(s, line(D, "film.mkv", "changes done"), W);
A.step(s, line(D, "film.mkv.part", "created"), W);
eq("a .part never waits, however often it is written", [A.step(s, line(D, "film.mkv.part", "changes done"), W), Object.keys(s.pending)], [false, [D + "/film.mkv"]]);
r = A.settle(s, "", roots, 1000);
eq("the empty placeholder is dropped", [r.ready, r.more, s.pending], [[], false, {}]);
eq("the .part renamed to the real name: it waits", A.step(s, line(D, "film.mkv.part", "renamed to " + D + "/film.mkv"), W), true);
A.settle(s, found([[D + "/film.mkv", 7000]]), roots, 2000);
eq("and is offered once whole", A.settle(s, found([[D + "/film.mkv", 7000]]), roots, 3000).ready, [D + "/film.mkv"]);

s = A.fresh();
A.step(s, line(D, "a.zip", "created"), W);
A.step(s, line(D, "a.zip", "changes done"), W);
eq("deleted before it settled: forgotten", [A.step(s, line(D, "a.zip", "deleted"), W), s.pending, s.seen], [false, {}, {}]);
eq("moved in: it waits", A.step(s, line(D, "in.pdf", "moved in"), W), true);
eq("a hidden file moved in does not", A.step(s, line(D, ".in.pdf", "moved in"), W), false);
A.settle(s, "", roots, 0);

// A recorder's take: written in Videos, moved into its folder when the recording stops
s = A.fresh();
const VW = [V, VD];
A.step(s, line(V, "Video_1.mp4", "created"), VW);
A.step(s, line(V, "Video_1.mp4", "changed"), VW);
eq("the take closed: it waits", A.step(s, line(V, "Video_1.mp4", "changes done"), VW), true);
eq("moved out to its folder: nothing waits under the old name", [A.step(s, V + ": " + V + "/Video_1.mp4: moved out (to " + take + ")", VW), s.pending], [false, {}]);
eq("moved in there: it waits under its real name", [A.step(s, VD + ": " + take + ": moved in (from " + V + "/Video_1.mp4)", VW), Object.keys(s.pending)], [true, [take]]);
A.settle(s, found([[take, 1006639]]), roots, 1000);
r = A.settle(s, found([[take, 1006639]]), roots, 3000);
eq("and is offered once whole, with its size", [r.ready, r.sizes[take]], [[take], 1006639]);

// A file that begins to wait while find looks at others waits for the next look
s = A.fresh();
A.step(s, line(D, "x.png", "created"), W);
A.step(s, line(D, "x.png", "changes done"), W);
const looked = A.paths(s, 0);
A.step(s, line(D, "y.png", "created"), W);
A.step(s, line(D, "y.png", "changes done"), W);
r = A.settle(s, found([[D + "/x.png", 5]]), roots, 0, looked);
eq("a file that began to wait while find ran still waits", [Object.keys(s.pending), r.more], [[D + "/x.png", D + "/y.png"], true]);
A.step(s, line(D, "x.png", "deleted"), W);
eq("one gone while find ran is not looked for", A.settle(s, found([[D + "/x.png", 5]]), roots, 0, looked).ready, []);

// A folder is never offered; one born under a deep root joins the watch, its first file counts
s = A.fresh();
A.step(s, line(V, "Desktop", "created"), W);
A.step(s, line(V, "Desktop", "changes done"), W);
A.step(s, line(D, "clone", "created"), W);
A.step(s, line(D, "clone", "changes done"), W);
r = A.settle(s, found([[V + "/Desktop", 0, true], [D + "/clone", 0, true]]), roots, 0);
eq("a recorder's new folder is watched from now on; a folder in Downloads is not", [r.ready, r.dirs, r.more], [[], [V + "/Desktop"], false]);
const W2 = W.concat(r.dirs);
eq("its first file, made before the folder was watched, counts when it closes", A.step(s, line(V + "/Desktop", "first.mp4", "changes done"), W2), true);
eq("the files written in it before it was watched: those of the last minute", A.bornArgv([V + "/Desktop"]), ["find", V + "/Desktop", "-mindepth", "1", "-maxdepth", "1", "-type", "f", "-mmin", "-1", "-printf", "%p\\n"]);
s = A.fresh();
eq("they wait as any other; a temporary or hidden one does not", [A.adopt(s, V + "/Desktop/first.mp4\n" + V + "/Desktop/.x.mp4\n" + V + "/Desktop/y.part\n", [V + "/Desktop"]), Object.keys(s.pending)], [true, [V + "/Desktop/first.mp4"]]);
eq("none there: nothing waits", A.adopt(A.fresh(), "", [V + "/Desktop"]), false);
A.settle(s, found([[V + "/Desktop/first.mp4", 8]]), roots, 0);
eq("and are offered once whole", A.settle(s, found([[V + "/Desktop/first.mp4", 8]]), roots, 1000).ready, [V + "/Desktop/first.mp4"]);
eq("a file under a watched folder's own folder is no line of ours", A.parse(V + "/Desktop/sub: " + V + "/Desktop/sub/x.mp4: created", W2), null);

// --- Bursts --------------------------------------------------------------------
function make(state, dir, names) {
    names.forEach(n => {
        A.step(state, line(dir, n, "created"), W);
        A.step(state, line(dir, n, "changes done"), W);
    });
    const sizes = found(names.map(n => [dir + "/" + n, 10]));
    A.settle(state, sizes, roots, 0);
    return sizes;
}
s = A.fresh();
let sizes = make(s, D, ["1.png", "2.png", "3.png"]);
eq("three files at once are still the user's", A.settle(s, sizes, roots, 1000).ready.length, 3);
sizes = make(s, D, ["4.png"]);
r = A.settle(s, sizes, roots, 5000);
eq("a fourth within 10 s makes it a burst: not offered, its folder said", [r.ready, r.flood], [[], [D]]);
sizes = make(s, V, ["v.mp4"]);
eq("another folder is not part of it", A.settle(s, sizes, roots, 5000).ready, [V + "/v.mp4"]);
sizes = make(s, D, ["5.png"]);
eq("10 s of quiet later the folder shows again", A.settle(s, sizes, roots, 16000).ready, [D + "/5.png"]);

s = A.fresh();
Array.from({ "length": 300 }, (_, i) => "out" + i + ".o.txt").forEach(n => {
    A.step(s, line(D, n, "created"), W);
    A.step(s, line(D, n, "changes done"), W);
});
eq("a script's 300 files: dropped before any is looked at", [A.paths(s, 1000), s.pending], [[], {}]);
sizes = make(s, D, ["after.txt"]);
eq("and the next file of that folder is still part of the burst", A.settle(s, sizes, roots, 2000).ready, []);

// --- Other folders ---------------------------------------------------------------
s = A.fresh();
A.step(s, line(D, "film.mkv.part", "created"), W);
A.step(s, line(V, "rec.mp4", "created"), W);
A.step(s, line(V, "rec.mp4", "changes done"), W);
s.born[V + "/Desktop"] = true;
const kept = A.keep(s, [{ "dir": D, "deep": false }]);
eq("folders changed: what is known of those still watched stays, of the others goes", [Object.keys(kept.seen), kept.pending, kept.born], [[D + "/film.mkv.part"], {}, {}]);
eq("a download under way when the folders changed still counts when it ends", A.step(kept, line(D, "film.mkv.part", "renamed to " + D + "/film.mkv"), W), true);
eq("a file right in a root, or in a deep root's folder", [A.within(D + "/a", roots), A.within(V + "/Desktop/a", roots), A.within(D + "/clone/a", roots), A.within("/x/a", roots)], [true, true, false, false]);

// --- Offers --------------------------------------------------------------------
let list = A.add([], ["/d/a.png", "/d/b.mp4"], 1000);
eq("newest first, with their names", list.map(e => [e.name, e.at]), [["b.mp4", 1000], ["a.png", 1000]]);
eq("and their sizes, 0 where none is known", A.add([], ["/d/a.png", "/d/b.mp4"], 0, { "/d/a.png": 42 }).map(e => e.size), [0, 42]);
list = A.add(list, ["/d/a.png"], 2000);
eq("offered again: once, on top", list.map(e => e.name), ["a.png", "b.mp4"]);
eq("five at most", A.add(list, ["/d/1", "/d/2", "/d/3", "/d/4"], 3000).map(e => e.name), ["4", "3", "2", "1", "a.png"]);
eq("taken or dismissed: it goes", A.drop(list, "/d/a.png").map(e => e.name), ["b.mp4"]);
eq("a burst takes its first files back, not an older offer nor another folder's", A.unflood(A.add(A.add([], ["/d/old.png", "/e/x.png"], 0), ["/d/new.png"], 20000), ["/d"], 21000).map(e => e.name), ["old.png", "x.png"].reverse());
eq("an offer goes after ten minutes", [A.alive(list, 600000).length, A.alive(list, 601000).map(e => e.name), A.alive(list, 602000)], [2, ["a.png"], []]);
eq("the timer aims at the oldest offer's end; none with no offer", [A.wakeIn(list, 1000), A.wakeIn(list, 700000), A.wakeIn([], 0)], [600000, 1000, 0]);

// --- The Island's card -----------------------------------------------------------
const own = name => A.cardChoices(name).slice(0, -2);
eq("a screenshot is pasted first; a recording is watched first; a download is opened or looked for", [own("shot.PNG"), own("rec.mp4"), own("facture.pdf")], [["copy", "keep", "open"], ["open", "copy", "keep"], ["open", "reveal", "keep"]]);
eq("three buttons with words at most, Keep on shelf always; then the bin and the three dots, always last", ["a.png", "a.mkv", "a.zip", "noext"].every(n => A.cardChoices(n).length === 5 && own(n).includes("keep") && A.cardChoices(n).slice(-2).join() === "trash,more"), true);
eq("on the shelf already (a screenshot added by itself): Copy, Open, Remove from shelf, the bin, the dots", A.cardChoices("shot.png", true), ["copy", "open", "remove", "trash", "more"]);
// The card's bin and its Undo
const inTrash = how => ({ "path": D + "/a.zip", "trashed": how });
eq("a card says Moved to Trash while the move runs, while its file is held for undo, and while it comes back", [A.cardState(inTrash("going"), []), A.cardState(inTrash("done"), [D + "/a.zip"]), A.cardState(inTrash("back"), [])], ["trashed", "trashed", "trashed"]);
eq("the wait over, or another removal held in its place: nothing left to say", [A.cardState(inTrash("done"), []), A.cardState(inTrash("done"), [D + "/b.zip"])], ["gone", "gone"]);
eq("a card not trashed, one whose Trash refused the file, and no card: as usual", [A.cardState({ "path": D + "/a.zip" }, [D + "/a.zip"]), A.cardState(inTrash(""), []), A.cardState(null, [])], ["normal", "normal", "normal"]);
// Its rename
const offers = [{ "path": D + "/b.png", "name": "b.png", "at": 9, "size": 2 }, { "path": D + "/a.png", "name": "a.png", "at": 5, "size": 7 }];
eq("a file renamed on its card: its offer follows where it was, its age and size kept", A.renamed(offers, D + "/a.png", D + "/c.png", 50, 7), [offers[0], { "path": D + "/c.png", "name": "c.png", "at": 5, "size": 7 }]);
eq("its offer gone first (the watcher saw the old name leave): offered anew under the new name", A.renamed([offers[0]], D + "/a.png", D + "/c.png", 50, 7), [{ "path": D + "/c.png", "name": "c.png", "at": 50, "size": 7 }, offers[0]]);
eq("never two offers of one path", A.renamed(offers, D + "/a.png", D + "/b.png", 50, 7).map(e => e.path), [D + "/b.png"]);
eq("a line that ends an offer names its file: deleted, moved away, renamed; no other line does", [A.left(line(D, "a.png", "deleted"), W), A.left(V + ": " + V + "/a.mp4: moved out (to " + VD + "/b.mp4)", [V, VD]), A.left(line(D, "a.part", "renamed to " + D + "/a.mkv"), W), A.left(line(D, "a.png", "changed"), W), A.left("/x: /x/a: deleted", W)], [D + "/a.png", V + "/a.mp4", D + "/a.part", "", ""]);
eq("the folder from the home folder down, whole elsewhere", [A.folderOf("/home/u/Videos/Desktop/a.mp4", "/home/u"), A.folderOf("/mnt/data/a.mp4", "/home/u")], ["Videos/Desktop", "/mnt/data"]);
eq("the card's menu opens under its buttons on an Island at the top, within what is left of the screen; and with no screen known", [A.menuSpan(0, 180, 1080), A.menuSpan(0, 180, 0)], [{ "y": 180, "from": 180, "to": 1080 }, { "y": 180, "from": 180, "to": 0 }]);
eq("on an Island at the foot of the screen it opens above the card, never over it", A.menuSpan(880, 1060, 1080), { "y": 880, "from": 0, "to": 880 });

done();
