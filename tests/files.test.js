// Files.js: the name an F2 rename gives (renameTarget, stem) and the folder and archive
// listings the pane shows. Every name here is made up.
// Run from the plugin root: gjs tests/files.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Files = load("Files.js");

// --- renameTarget -----------------------------------------------------------------
const to = (path, name) => Files.renameTarget(path, name);
eq("a new name stays in the same folder", to("/home/u/Documents/devis.pdf", "devis-signé.pdf"), { ok: true, path: "/home/u/Documents/devis-signé.pdf", error: "" });
eq("a file at the root", to("/notes.txt", "plan.txt"), { ok: true, path: "/plan.txt", error: "" });
eq("a folder keeps its folder", to("/home/u/Projets", "Projets 2026"), { ok: true, path: "/home/u/Projets 2026", error: "" });
eq("a leading dash is only a name: mv gets --", to("/home/u/a.txt", "-rf").path, "/home/u/-rf");
eq("tabs, newlines and unicode are allowed names", ["a\tb.txt", "two\nlines", "ünï ☃.txt"].map(n => to("/d/x", n).path), ["/d/a\tb.txt", "/d/two\nlines", "/d/ünï ☃.txt"]);
eq("empty or blank", [to("/d/x", ""), to("/d/x", "   ")].map(r => [r.ok, r.error]), [[false, "empty"], [false, "empty"]]);
eq("a slash would leave the folder", [to("/d/x", "a/b"), to("/d/x", "/"), to("/d/x", "../up")].map(r => r.error), ["slash", "slash", "slash"]);
eq("a NUL cannot be in a name", to("/d/x", "a\0b").error, "nul");
eq(". and .. are taken", [to("/d/x", "."), to("/d/x", "..")].map(r => r.error), ["reserved", "reserved"]);
eq("255 bytes fit, 256 do not", [to("/d/x", "a".repeat(255)).ok, to("/d/x", "a".repeat(256)).error], [true, "long"]);
eq("bytes, not characters: 128 two-byte letters are too long", [to("/d/x", "é".repeat(127) + "a").ok, to("/d/x", "é".repeat(128)).error], [true, "long"]);
eq("four-byte characters count as four", [to("/d/x", "😀".repeat(63) + "abc").ok, to("/d/x", "😀".repeat(64)).error], [true, "long"]);
eq("the same name changes nothing", to("/d/report.pdf", "report.pdf"), { ok: false, path: "/d/report.pdf", error: "same" });
eq("no file behind the row", [to("", "a"), to("relative/a", "b"), to("/", "b")].map(r => r.error), ["nofile", "nofile", "nofile"]);

// --- stem -------------------------------------------------------------------------
eq("the name before its extension", ["report.final.pdf", "photo.JPG", "noext", "trailing."].map(n => Files.stem(n, false)), [12, 5, 5, 8]);
eq("a hidden file has no extension to keep", [".bashrc", ".config.bak"].map(n => Files.stem(n, false)), [7, 7]);
eq("a compressed tar keeps both", ["src.tar.gz", "src.tar.zst"].map(n => Files.stem(n, false)), [3, 3]);
eq("a folder name is all name", Files.stem("v1.2", true), 4);

// --- folderEntries ----------------------------------------------------------------
// find DIR -mindepth 1 -maxdepth 1 -printf '%Y\t%s\t%f\0'
const found = "f\t2\tünï.txt\0f\t3\t.hidden\0f\t0\t-dash\0f\t2\tnew\nline\0f\t1\ta\ttab\0d\t40\tsub\0l\t7\tbroken\0";
eq("type, size and name, a NUL after each", Files.folderEntries(found), [
    { name: "ünï.txt", size: 2, folder: false }, { name: ".hidden", size: 3, folder: false },
    { name: "-dash", size: 0, folder: false }, { name: "new\nline", size: 2, folder: false },
    { name: "a\ttab", size: 1, folder: false }, { name: "sub", size: 0, folder: true },
    { name: "broken", size: 7, folder: false }]);
eq("an empty folder", [Files.folderEntries(""), Files.folderEntries("\0")], [[], []]);

// --- archiveEntries ---------------------------------------------------------------
const listed = "Path = d\nSize = 0\nAttributes = D drwxr-xr-x\n\nPath = d/-dash\nSize = 0\nAttributes = A -rw-r--r--\n\n" +
               "Path = d/ünï.txt\nSize = 2\nAttributes = A -rw-r--r--\n\nPath = d/.git/config\nSize = 92\nAttributes = A\n";
eq("7z -slt blocks become entries", Files.archiveEntries(listed), [
    { name: "d", size: 0, folder: true }, { name: "d/-dash", size: 0, folder: false },
    { name: "d/ünï.txt", size: 2, folder: false }, { name: "d/.git/config", size: 92, folder: false }]);

// --- listing ----------------------------------------------------------------------
const names = l => l.entries.map(e => e.name);
eq("by name, case aside; hidden ones last", names(Files.listing(Files.folderEntries(found))), ["-dash", "a\ttab", "broken", "new\nline", "sub", "ünï.txt", ".hidden"]);
eq("a hidden folder inside an archive goes last too", names(Files.listing(Files.archiveEntries(listed))), ["d", "d/-dash", "d/ünï.txt", "d/.git/config"]);
eq("a folder's listing: its folders first, each lot by name, hidden ones still last",
   names(Files.listing([{ name: "b.txt", folder: false }, { name: "Zed", folder: true }, { name: ".git", folder: true }, { name: "a10", folder: true }, { name: "a2", folder: true }, { name: "A.txt", folder: false }], undefined, true)),
   ["a2", "a10", "Zed", "A.txt", "b.txt", ".git"]);
eq("without the flag an archive keeps each folder above what it holds", names(Files.listing(Files.archiveEntries(listed), undefined, false)), ["d", "d/-dash", "d/ünï.txt", "d/.git/config"]);
const plain = ns => ns.map(n => ({ name: n, size: 0, folder: false }));
eq("numbers by value, accents next to their letter, case aside", names(Files.listing(plain(["f10", "Zeta", "été", "f2", "F1", "eta", "f02", "x9y10", "x9y2"]))),
   ["eta", "été", "F1", "f02", "f2", "f10", "x9y2", "x9y10", "Zeta"]);
eq("a number longer than a JS number still sorts by value", names(Files.listing(plain(["n99999999999999999999", "n100000000000000000000", "n3"]))),
   ["n3", "n99999999999999999999", "n100000000000000000000"]);
const many = Array.from({ length: 1204 }, (_, i) => ({ name: "f" + String(i).padStart(4, "0"), size: i, folder: false }));
const capped = Files.listing(many);
eq("capped at 500, the total still told", [capped.entries.length, capped.total, capped.entries[499].name], [500, 1204, "f0499"]);
eq("the entries given are left as they were", many[0].name, "f0000");

// --- placeName ----------------------------------------------------------------------
eq("a result keeps its name first, then a number before the extension",
   [1, 2, 3].map(k => Files.placeName("photo.webp", k)), ["photo.webp", "photo-2.webp", "photo-3.webp"]);
eq("a double extension and a name without one", [Files.placeName("a.tar.gz", 2), Files.placeName("page", 2), Files.placeName(".env", 2)], ["a-2.tar.gz", "page-2", ".env-2"]);
// --- a huge folder or archive: only the first `scan` entries parsed, all of them counted ----
const huge = Array.from({ length: Files.scan + 7 }, (_, i) => "f\t1\tn" + i + "\0").join("");
eq("a folder: `scan` entries parsed, every one counted", [Files.folderEntries(huge).length, Files.count(huge, false), Files.count(found, false)], [Files.scan, Files.scan + 7, 7]);
const blocks = Array.from({ length: Files.scan + 3 }, (_, i) => "Path = d/n" + i + "\nSize = 1\nAttributes = A").join("\n\n") + "\n";
eq("an archive: the same, by its Path lines", [Files.archiveEntries(blocks).length, Files.count(blocks, true), Files.count(listed, true), Files.count("", true)], [Files.scan, Files.scan + 3, 4, 0]);
const shown = Files.listing(Files.folderEntries(huge), Files.count(huge, false));
eq("the total told is every entry, the list still capped", [shown.total, shown.entries.length, shown.entries[0].name], [Files.scan + 7, 500, "n0"]);
const home = "/home/me", cache = "/home/me/.cache/dms-shelf";
eq("a file or folder of the user's may be deleted", [Files.deletable("/home/me/Downloads/a.iso", home, cache), Files.deletable("/home/me/Downloads/", home, cache), Files.deletable("/mnt/usb/b.pdf", home, cache)], [true, true, true]);
eq("never the root, the home folder, one above it, Shelf's folder or its copies", ["/", "", "/home", "/home/me", "/home/me/", cache, cache + "/x.txt", "/home/me/../me", "rel/a"].map(p => Files.deletable(p, home, cache)), [false, false, false, false, false, false, false, false, false]);
eq("the command: gio trash, rm for good, none when refused", [Files.discard("/mnt/a b", home, cache, false), Files.discard("/mnt/a b", home, cache, true), Files.discard("/home", home, cache, true)], [["gio", "trash", "--", "/mnt/a b"], ["rm", "-rf", "--one-file-system", "--", "/mnt/a b"], null]);
eq("the folder a file sits in, the home folder as ~", ["/home/me/Downloads/a.iso", "/home/me/a.iso", "/home/me/Projets/", "/mnt/usb/b.pdf", "/a", "/home/meme/x"].map(p => Files.folderOf(p, home)), ["~/Downloads", "~", "~", "/mnt/usb", "/", "/home/meme"]);

// --- Ctrl+Z after the Trash, Ctrl+C on several files, Ctrl+D ----------------------------------
const list = "trash:///a%20b.txt\t/home/me/a b.txt\ntrash:///c.pdf\t/home/me/c.pdf\ntrash:///a%20b.2.txt\t/home/me/a b.txt\n";
eq("the Trash's URI of a path, the last line of it, none for a path not there", [Files.trashed(list, "/home/me/c.pdf"), Files.trashed(list, "/home/me/a b.txt"), Files.trashed(list, "/home/me/d"), Files.trashed("", "/x")], ["trash:///c.pdf", "trash:///a%20b.2.txt", "", ""]);
eq("a line whose tab is in the name is not taken for another path", Files.trashed("trash:///x\t/home/me/a\tb\n", "/home/me/a"), "");
eq("restore: gio, never --force, only a trash:/// URI", [Files.untrash("trash:///c.pdf"), Files.untrash("file:///c.pdf"), Files.untrash("trash:///"), Files.untrash("--force")], [["gio", "trash", "--restore", "trash:///c.pdf"], null, null, null]);
const infos = "/h/.local/share/Trash/info/a b.txt.trashinfo:Path=/home/me/a%20b.txt\n/h/.local/share/Trash/info/a b.txt.trashinfo:DeletionDate=2026-12-01T10:00:00\n/h/.local/share/Trash/info/a b.2.txt.trashinfo:Path=/home/me/a%20b.txt\n/h/.local/share/Trash/info/a b.2.txt.trashinfo:DeletionDate=2026-12-01T11:00:00\n/h/.local/share/Trash/info/bad.trashinfo:Path=/home/me/%zz\n/h/.local/share/Trash/info/x:y.trashinfo:Path=/home/me/x%3Ay\n";
eq("the home Trash's name of a path: decoded, the latest deleted, none when absent or undecodable", [Files.infoName(infos, "/home/me/a b.txt"), Files.infoName(infos, "/home/me/x:y"), Files.infoName(infos, "/home/me/%zz"), Files.infoName(infos, "/home/me/c"), Files.infoName("", "/x")], ["a b.2.txt", "x:y", "", "", ""]);
eq("reading it: grep over the info folder; taking it back: mv -n, then its .trashinfo", [Files.trashInfos("/home/me/"), Files.unhome("/home/me", "a b.2.txt", "/home/me/a b.txt")], [["grep", "-rH", "-e", "^Path=", "-e", "^DeletionDate=", "--", "/home/me/.local/share/Trash/info"], [["mv", "-n", "-T", "--", "/home/me/.local/share/Trash/files/a b.2.txt", "/home/me/a b.txt"], ["rm", "-f", "--", "/home/me/.local/share/Trash/info/a b.2.txt.trashinfo"]]]);
eq("several files on the clipboard: one uri-list, CRLF lines, names encoded", Files.copyFiles(["/x/a #1.pdf", "/y/b"]), ["wl-copy", "--type", "text/uri-list", "--", "file:///x/a%20%231.pdf\r\nfile:///y/b\r\n"]);
eq("a duplicate's names: (copy), then (copy 2)…, before the extension", [1, 2, 3].map(k => Files.copyName("photo.webp", k, false)), ["photo (copy).webp", "photo (copy 2).webp", "photo (copy 3).webp"]);
eq("a double extension, none, a hidden file and a folder with a dot", [Files.copyName("a.tar.gz", 1, false), Files.copyName("page", 2, false), Files.copyName(".env", 1, false), Files.copyName("v1.2", 1, true)], ["a (copy).tar.gz", "page (copy 2)", ".env (copy)", "v1.2 (copy)"]);
eq("the copy: cp -n, a folder with -R", [Files.duplicate("/x/a", "/x/a (copy)", false), Files.duplicate("/x/d", "/x/d (copy)", true)], [["cp", "-n", "-T", "--", "/x/a", "/x/a (copy)"], ["cp", "-n", "-T", "-R", "--", "/x/d", "/x/d (copy)"]]);
eq("whether a copy's name is taken: test -e on its path", Files.there("/x/a (copy)"), ["test", "-e", "/x/a (copy)"]);

done();
