// Clip.js: what a copied file offers the other apps (job) and what Ctrl+V takes of the live
// clipboard (pick, uris, portal paths, the checks). Every name here is made up.
// Run from the plugin root: gjs tests/clip.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const Clip = load("Clip.js");
const texts = ["text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "STRING", "TEXT"];

// --- job: the copy ------------------------------------------------------------------
eq("one picture: the real URI for file managers, the path for a terminal, itself as the picture", Clip.job(["/home/u/Pictures/été #1.jpg"]), {
    primary: false,
    paths: ["/home/u/Pictures/été #1.jpg"],
    image: "/home/u/Pictures/été #1.jpg",
    offers: [
        { types: ["x-special/gnome-copied-files"], text: "copy\nfile:///home/u/Pictures/%C3%A9t%C3%A9%20%231.jpg" },
        { types: ["text/uri-list"], text: "file:///home/u/Pictures/%C3%A9t%C3%A9%20%231.jpg\r\n" },
        { types: texts, text: "/home/u/Pictures/été #1.jpg" }]
});
const video = Clip.job(["/home/u/Videos/Desktop - 2026-12-04.mp4"]);
eq("a video is never a picture", [video.image, video.offers.map(o => o.types[0])], ["", ["x-special/gnome-copied-files", "text/uri-list", "text/plain;charset=utf-8"]]);
eq("no offer names a picture type: only clip.py adds one, after reading the file", Clip.job(["/d/a.png"]).offers.some(o => o.types.some(t => t.startsWith("image/"))), false);
const many = Clip.job(["/d/a.png", "/d/b c.mp4", "/d/d.pdf"], true);
eq("several files: every URI, one path per line, no picture, no newline after the last path", [many.primary, many.image, many.offers[0].text, many.offers[1].text, many.offers[2].text],
    [true, "", "copy\nfile:///d/a.png\nfile:///d/b%20c.mp4\nfile:///d/d.pdf", "file:///d/a.png\r\nfile:///d/b%20c.mp4\r\nfile:///d/d.pdf\r\n", "/d/a.png\n/d/b c.mp4\n/d/d.pdf"]);
eq("a name with %, ?, a newline: encoded in the URI, as it is in the path", Clip.job(["/d/100% sûr?\nb.txt"]).offers.slice(1).map(o => o.text), ["file:///d/100%25%20s%C3%BBr%3F%0Ab.txt\r\n", "/d/100% sûr?\nb.txt"]);
eq("a path under /tmp or the portal's is offered as it is: nothing is rewritten", Clip.job(["/tmp/x.png"]).offers[1].text, "file:///tmp/x.png\r\n");
eq("a relative or empty path is dropped", Clip.job(["rel/a.png", "", null, "/d/b.txt"]).paths, ["/d/b.txt"]);
eq("nothing to copy", [Clip.job([]), Clip.job(["a"]), Clip.job(null)], [null, null, null]);
eq("the helper runs isolated", Clip.copyArgv("/p/scripts/clip.py"), ["python3", "-I", "/p/scripts/clip.py"]);

// --- pick: what Ctrl+V takes --------------------------------------------------------
const pick = types => Clip.pick(types.join("\n") + "\n");
eq("a file manager's copy of a photo means the file", pick(["x-special/gnome-copied-files", "text/uri-list", "text/plain", "image/jpeg"]), { kind: "files", type: "text/uri-list" });
eq("a file manager that offers its own list only", pick(["x-special/gnome-copied-files", "text/plain;charset=utf-8"]), { kind: "files", type: "x-special/gnome-copied-files" });
eq("a browser's copied picture comes with its HTML: the picture", pick(["text/html", "image/webp", "image/png"]), { kind: "image", type: "image/png" });
eq("a rare picture type is still a picture", pick(["image/x-xcf", "text/plain"]), { kind: "image", type: "image/x-xcf" });
eq("plain text, its UTF-8 type first", pick(["TEXT", "text/plain", "text/plain;charset=utf-8", "text/html"]), { kind: "text", type: "text/plain;charset=utf-8" });
eq("an old X11 app's text", pick(["STRING"]), { kind: "text", type: "STRING" });
eq("a password manager's copy is a secret before anything is read", pick(["text/plain", "x-kde-passwordManagerHint"]), { kind: "secret", type: "" });
eq("nothing copied, or nothing the shelf takes", [Clip.pick(""), Clip.pick(null), pick(["application/x-custom"])].map(p => p.kind), ["empty", "empty", "empty"]);

// --- the reads ----------------------------------------------------------------------
eq("the types", [Clip.listArgv(), Clip.listArgv(true)], [["timeout", "5", "wl-paste", "--list-types"], ["timeout", "5", "wl-paste", "--primary", "--list-types"]]);
eq("a text read ends by itself and stops one byte past the cap", Clip.readArgv("text/uri-list"), ["sh", "-c", "exec 3>&1; s=$({ { timeout 10 wl-paste \"$@\"; echo $? >&4; } | head -c 1048577 >&3; } 4>&1); exit \"${s:-1}\"", "sh", "--no-newline", "--type", "text/uri-list"]);
eq("its own cap, the primary selection", Clip.readArgv("TEXT", true, 9), ["sh", "-c", "exec 3>&1; s=$({ { timeout 10 wl-paste \"$@\"; echo $? >&4; } | head -c 10 >&3; } 4>&1); exit \"${s:-1}\"", "sh", "--primary", "--no-newline", "--type", "TEXT"]);
eq("a picture goes straight to its private file, never over one", Clip.saveArgv("image/png", "/c/i1-image.png"), ["sh", "-c", "umask 077; set -C; timeout 30 wl-paste \"$@\" > \"$0\" && [ -s \"$0\" ]", "/c/i1-image.png", "--type", "image/png"]);

eq("the cap counts bytes: 8 letters fit in 8, an accent or an emoji takes more", [Clip.tooLong("abcdefgh", 8), Clip.tooLong("abcdefghi", 8), Clip.tooLong("éééé", 8), Clip.tooLong("ééééa", 8), Clip.tooLong("😀😀", 8), Clip.tooLong("😀😀a", 8), Clip.tooLong("€€a", 8), Clip.tooLong("€€€", 8)], [false, true, false, true, false, true, false, true]);
eq("the shelf's own cap: 1 MiB", [Clip.tooLong("x".repeat(1048576)), Clip.tooLong("x".repeat(1048577)), Clip.tooLong("é".repeat(524289))], [false, true, true]);

// --- uris ---------------------------------------------------------------------------
eq("a uri-list: CRLF lines, comments and blanks left out", Clip.uris("# made up\r\nfile:///d/a%20b.txt\r\n\r\nhttps://example.org/x\r\n"), ["file:///d/a%20b.txt", "https://example.org/x"]);
eq("a file manager's list: its first word is not a file", [Clip.uris("copy\nfile:///d/a\nfile:///d/b"), Clip.uris("cut\nfile:///d/a\n")], [["file:///d/a", "file:///d/b"], ["file:///d/a"]]);
eq("file://localhost/ is this computer: the plain form", Clip.uris("file://localhost/d/a%20b.txt\r\n"), ["file:///d/a%20b.txt"]);
eq("nothing", [Clip.uris(""), Clip.uris(null)], [[], []]);

// --- portal paths -------------------------------------------------------------------
eq("the document portal's paths", ["/run/user/1000/doc/EpU8Rt0J/made up.mp4", "/run/user/1000/doc/by-app/org.example.App/EpU8Rt0J/a.png"].map(Clip.portal), [true, true]);
eq("anything else is a real path", ["/home/u/run/user/1000/doc/x/a.png", "/run/user/1000/doc/EpU8Rt0J", "/run/user/1000/gvfs/x/a", "/run/media/u/KEY/a.png", ""].map(Clip.portal), [false, false, false, false, false]);
eq("one host path per portal path", Clip.hosts("/home/u/a b.mp4\0/home/u/c.png\0", ["/run/user/1000/doc/1/a b.mp4", "/run/user/1000/doc/2/c.png"]), ["/home/u/a b.mp4", "/home/u/c.png"]);
eq("no answer (no python3), or a wrong count: the paths as they came", [Clip.hosts("", ["/p/a"]), Clip.hosts("/x\0", ["/p/a", "/p/b"]), Clip.hosts("oops\0", ["/p/a"])], [["/p/a"], ["/p/a", "/p/b"], ["/p/a"]]);

// --- checked ------------------------------------------------------------------------
eq("each file by its line; a link is never checked", Clip.checked("ok\ngone\ndenied\nok\n", ["/d/a", "/d/b", "https://example.org", "/d/c", "file:///d/d%20e"]), { ok: ["/d/a", "https://example.org", "file:///d/d%20e"], gone: 1, denied: 1 });
eq("no answer at all: every file counts as gone", Clip.checked("", ["/d/a", "/d/b"]), { ok: [], gone: 2, denied: 0 });

// --- the two small programs, run for real on made-up files --------------------------
const dir = GLib.dir_make_tmp("shelf-clip-XXXXXX");
const run = argv => {
    const [, out, , status] = GLib.spawn_sync(null, argv, null, GLib.SpawnFlags.SEARCH_PATH, null);
    return [new TextDecoder().decode(out), status];
};
GLib.file_set_contents(dir + "/a b #1.txt", "made up");
GLib.file_set_contents(dir + "/locked", "made up");
run(["chmod", "000", dir + "/locked"]);
run(["ln", "-s", dir + "/nowhere", dir + "/dangling"]);
const real = [dir + "/a b #1.txt", dir + "/locked", dir + "/gone\nfile", dir + "/dangling"];
eq("readable, unreadable, gone (a newline in its name), a dangling link is gone too", run(Clip.checkArgv(real)), ["ok\ndenied\ngone\ngone\n", 0]);
// The read's pipe, with made-up programs in wl-paste's place: the exit code is the reader's
// own, not head's, and the text still comes out, cut one byte past the cap
const piped = body => run(["sh", "-c", "wl_paste() { " + body + "; }; " + Clip.readArgv("text/plain", false, 4)[2].replace("timeout 10 wl-paste", "wl_paste"), "sh"]);
eq("a read that worked, one that failed with nothing, one that timed out half way", [piped("printf abc"), piped("return 1"), piped("printf ab; return 124")], [["abc", 0], ["", 256], ["ab", 124 * 256]]);
eq("a text past the cap is cut one byte after it", piped("printf abcdefgh")[0], "abcde");
// scripts/clip.py's header sniff, without a Wayland session: the true type whatever the name
const sniffed = run(["python3", "-I", "-c", "import importlib.util as u, sys\nsys.dont_write_bytecode = True\ns = u.spec_from_file_location('clip', sys.argv[1]); m = u.module_from_spec(s); s.loader.exec_module(m)\nprint([m.sniff(h) for h in (b'\\x89PNG\\r\\n\\x1a\\n', b'\\xff\\xd8\\xff\\xe0', b'GIF89a', b'RIFF\\0\\0\\0\\0WEBP', b'BM\\0\\0\\0\\0\\0\\0\\0\\0', b'\\0\\0\\0\\x20ftypisom', b'RIFF\\0\\0\\0\\0AVI ', b'')], m.picture(sys.argv[2]))", GLib.get_current_dir() + "/scripts/clip.py", dir])[0];
eq("clip.py: a picture by its first bytes, never a video; a folder gives no offer", sniffed, "['image/png', 'image/jpeg', 'image/gif', 'image/webp', 'image/bmp', '', '', ''] []\n");
// spawn_sync cuts its answer at the first NUL: tr carries each one through as a "|"
const answer = run(["sh", "-c", "\"$@\" | tr '\\0' '|'", "sh"].concat(Clip.hostArgv(real.slice(0, 3))))[0].replace(/\|/g, "\0");
eq("a file the portal did not make is its own host", Clip.hosts(answer, ["x", "y", "z"]), real.slice(0, 3));
run(["rm", "-rf", "--", dir]);

done();
