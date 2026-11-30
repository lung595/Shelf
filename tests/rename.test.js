// core/Rename.js: the batch rename's numbering (what is typed, the first number, its width,
// where it goes), each file's extension kept, the names refused, and the order of the moves
// that never needs a name still in use. Every name here is made up.
// Run from the plugin root: gjs tests/rename.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Rename = load("Rename.js");
const files = (...names) => names.map((n, i) => ({ "id": "i" + i, "path": n.startsWith("/") ? n : "/d/" + n, "folder": n.endsWith("/") })).map(f => f.folder ? Object.assign(f, { "path": f.path.slice(0, -1) }) : f);
const names = (typed, ...list) => Rename.plan(typed, files(...list))?.names ?? null;
const many = n => Array.from({ "length": n }, (_, i) => "f" + i + ".jpg");

// --- the number ---------------------------------------------------------------------
eq("x: x1, x2, x3 in row order, each its own extension", names("x", "b.jpg", "a.PNG", "c.tar.gz"), ["x1.jpg", "x2.PNG", "x3.tar.gz"]);
eq("ten files: two digits for all", [names("x", ...many(10))[0], names("x", ...many(10))[9]], ["x01.jpg", "x10.jpg"]);
eq("nine files: one digit", names("x", ...many(9))[8], "x9.jpg");
eq("a hundred files: three digits", [names("x", ...many(100))[0], names("x", ...many(100))[99]], ["x001.jpg", "x100.jpg"]);
eq("a typed number is the first one, its digits the least width", names("trip 05", "a.jpg", "b.jpg"), ["trip 05.jpg", "trip 06.jpg"]);
eq("a typed number grows when the last one needs a digit more", names("x8", "a.jpg", "b.jpg", "c.jpg"), ["x08.jpg", "x09.jpg", "x10.jpg"]);
eq("zero is a first number too", names("p0", "a.jpg", "b.jpg"), ["p0.jpg", "p1.jpg"]);
eq("a name that is only a number", names("100", "a.jpg", "b.jpg"), ["100.jpg", "101.jpg"]);
eq("what is typed stays as typed, a space before the number too", names("trip ", "a.jpg", "b.jpg"), ["trip 1.jpg", "trip 2.jpg"]);
eq("spaces in front go", names("  x", "a.jpg"), ["x1.jpg"]);
eq("# says where the number goes", names("# - trip", "a.jpg", "b.jpg"), ["1 - trip.jpg", "2 - trip.jpg"]);
eq("## asks for two digits at least", names("img_##", "a.jpg", "b.jpg"), ["img_01.jpg", "img_02.jpg"]);
eq("with #, a number typed at the end is text", names("trip 2024 #", "a.jpg", "b.jpg"), ["trip 2024 1.jpg", "trip 2024 2.jpg"]);
eq("only the first run of # counts; spaces after the name go", names("#-# ", "a.jpg", "b.jpg"), ["1-#.jpg", "2-#.jpg"]);
eq("a ten-digit number is text", names("2026113012", "a.jpg", "b.jpg"), ["20261130121.jpg", "20261130122.jpg"]);
eq("a blank name renames nothing", [Rename.plan("", files("a.jpg")), Rename.plan("   ", files("a.jpg")), Rename.parse(null)], [null, null, null]);

// --- extensions, folders ------------------------------------------------------------
eq("a folder has no extension, a hidden file neither", names("x", "v1.2/", ".bashrc", "noext", "a.b.c"), ["x1", "x2", "x3", "x4.c"]);
eq("files from several folders keep their folder", Rename.plan("x", files("/a/p.jpg", "/b/q.jpg")).moves.map(m => m.to), ["/a/x1.jpg", "/b/x2.jpg"]);
eq("two rows of one file count once", Rename.plan("x", files("a.jpg", "a.jpg", "b.jpg")).moves.map(m => [m.id, m.to]), [["i0", "/d/x1.jpg"], ["i2", "/d/x2.jpg"]]);

// --- names refused, names unchanged -------------------------------------------------
const bad = typed => { const p = Rename.plan(typed, files("a.jpg", "b.jpg")); return [p.error, p.at]; };
eq("a slash is refused, with the name it is about", bad("a/b"), ["slash", "a/b1.jpg"]);
eq("too long a name is refused", bad("é".repeat(126))[0], "long");
eq("a good name has no error", bad("x"), ["", ""]);
const again = Rename.plan("x", files("x1.jpg", "b.jpg"));
eq("a file that has its name already does not move, and keeps its number", [again.names, again.moves], [["x1.jpg", "x2.jpg"], [{ "id": "i1", "from": "/d/b.jpg", "to": "/d/x2.jpg" }]]);

// --- order --------------------------------------------------------------------------
const mv = (from, to) => ({ "id": from, "from": "/d/" + from, "to": "/d/" + to });
const steps = (moves, taken) => { const o = Rename.order(moves, (taken || []).map(n => "/d/" + n)); return o.clash !== "" ? "clash " + o.clash : o.steps.map(s => s.id).join(" "); };
eq("free names: row order", steps([mv("a", "x1"), mv("b", "x2")]), "a b");
eq("a name taken by a file that is not renamed: nothing moves", steps([mv("a", "x1"), mv("b", "x2")], ["x2"]), "clash x2");
eq("a name another ticked file leaves: that one first", steps([mv("a", "x1"), mv("x1", "x2"), mv("b", "x3"), mv("x2", "x4")], ["x1", "x2"]), "b x2 x1 a");
eq("two files swapping names: a clash", steps([mv("x2", "x1"), mv("x1", "x2")], ["x1", "x2"]), "clash x1");
eq("no move, no step", Rename.order([], []), { "steps": [], "clash": "" });

// --- sample -------------------------------------------------------------------------
eq("up to three names in full", Rename.sample(["a1", "a2", "a3"]), "a1, a2, a3");
eq("more: the first two and the last", Rename.sample(["a1", "a2", "a3", "a4"]), "a1, a2 … a4");

// --- the real programs, on a temp folder ---------------------------------------------
// find as Rename.probe asks it, and mv as run/Files.qml runs it (tests/qml/files.test.qml pins
// that line): mv -n -T -- FROM TO
const { GLib, Gio } = imports.gi;
// Read as bytes: communicate_utf8 would stop at the first NUL
const run = argv => new TextDecoder().decode(Gio.Subprocess.new(argv, Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE).communicate(null, null)[1].get_data() ?? new Uint8Array());
const tmp = GLib.dir_make_tmp("shelf-rename-XXXXXX");
const read = n => new TextDecoder().decode(GLib.file_get_contents(tmp + "/" + n)[1]);
const listed = () => { const d = GLib.Dir.open(tmp, 0), out = []; for (let n; (n = d.read_name()) !== null;) out.push(n); return out.sort(); };
try {
    ["b.jpg", "-a.png", "two\nlines.txt", "x2.png", "x1.jpg"].forEach(n => GLib.file_set_contents(tmp + "/" + n, "was " + n));
    GLib.mkdir_with_parents(tmp + "/dir.d", 0o700);
    Gio.File.new_for_path(tmp + "/x9").make_symbolic_link(tmp + "/nowhere", null);
    const real = (...list) => list.map((n, i) => ({ "id": n, "path": tmp + "/" + n, "folder": n === "dir.d" }));
    const asked = [tmp + "/x2.png", tmp + "/-a.png", tmp + "/two\nlines.txt", tmp + "/x9", tmp + "/none"];
    eq("find tells the paths that exist: a dash, a line break, a dangling link; not the missing one", Rename.found(run(Rename.probe(asked))), asked.slice(0, 4));
    const go = typed => {
        const plan = Rename.plan(typed, real("b.jpg", "-a.png", "two\nlines.txt", "dir.d"));
        const found = Rename.order(plan.moves, Rename.found(run(Rename.probe(plan.moves.map(m => m.to)))));
        found.steps.forEach(m => run(["mv", "-n", "-T", "--", m.from, m.to]));
        return found.clash;
    };
    const before = listed();
    eq("x1.jpg is another file's: said, and nothing moved", [go("x"), listed()], ["x1.jpg", before]);
    eq("x9 is a dangling link: in the way too", [go("x6"), listed()], ["x9", before]);
    eq("a free name: all four renamed in row order, the others untouched", [go("trip 08"), listed()], ["", ["trip 08.jpg", "trip 09.png", "trip 10.txt", "trip 11", "x1.jpg", "x2.png", "x9"]]);
    eq("each file kept its content", ["trip 08.jpg", "trip 09.png", "trip 10.txt", "x2.png"].map(read), ["was b.jpg", "was -a.png", "was two\nlines.txt", "was x2.png"]);
    // A file that appears between the check and the move: mv -n leaves both as they are
    run(["mv", "-n", "-T", "--", tmp + "/x1.jpg", tmp + "/x2.png"]);
    eq("mv -n never writes over a file", [read("x1.jpg"), read("x2.png")], ["was x1.jpg", "was x2.png"]);
} finally {
    run(["rm", "-rf", "--", tmp]);
}

done();
