// core/Path.js: a path typed in the shelf's search, read as an address bar reads it. What is a
// path, the folder it names and the last name typed; which entries match that name and in what
// order; Tab's completion.
// Run from the plugin root: gjs tests/path.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Path = load("Path.js");
const home = "/home/u";
const at = text => Path.parse(text, home);

// --- parse ------------------------------------------------------------------------
eq("words are no path; neither is ~user nor a path after a space", ["notes", "", " /home", "~u/x", "a/b", "file:/x", "file://host/x"].map(at), [null, null, null, null, null, null, null]);
eq("a path: its folder and the last name typed", at("/home/u/Music/purelyrics-demo"), { "dir": "/home/u/Music", "parts": ["home", "u", "Music"], "name": "purelyrics-demo" });
eq("a / at the end: every entry of that folder", at("/home/u/Music/"), { "dir": "/home/u/Music", "parts": ["home", "u", "Music"], "name": "" });
eq("the root", [at("/"), at("/et")], [{ "dir": "/", "parts": [], "name": "" }, { "dir": "/", "parts": [], "name": "et" }]);
eq("~ is the home folder, alone or as ~/", [at("~/Mu"), at("~/"), at("~")], [{ "dir": "/home/u", "parts": ["home", "u"], "name": "Mu" }, { "dir": "/home/u", "parts": ["home", "u"], "name": "" }, { "dir": "/home", "parts": ["home"], "name": "u" }]);
eq("a file:// address is decoded, localhost too", [at("file:///home/u/My%20Music/a%23b"), at("file://localhost/tmp/x")], [{ "dir": "/home/u/My Music", "parts": ["home", "u", "My Music"], "name": "a#b" }, { "dir": "/tmp", "parts": ["tmp"], "name": "x" }]);
eq("a lone % in a file:// address stays as typed", at("file:///tmp/100%/x").dir, "/tmp/100%");
eq("double slashes, . and .. are resolved, never above the root", [at("/home//u/./Music/../Videos/a").dir, at("/../../etc/").dir, at("/home/u/..").name], ["/home/u/Videos", "/etc", ".."]);

// --- matches ----------------------------------------------------------------------
const e = (name, folder) => ({ "name": name, "folder": folder === true });
const folder = [e("purelyrics-demo", true), e("Purelyrics-old.zip"), e("purelyrics-notes.md"), e("my-purelyrics", true), e("pure", true), e("player-demo.mp3"), e(".purelyrics", true), e("Videos", true)];
const names = list => list.map(x => x.name);
eq("the exact name first, then those that start with it, those that hold it, those that hold its letters in order", names(Path.matches(folder, "purelyrics-demo")), ["purelyrics-demo"]);
eq("prefix before substring before letters in order, folders first in each lot, case aside", names(Path.matches(folder, "pure")), ["pure", "purelyrics-demo", "purelyrics-notes.md", "Purelyrics-old.zip", "my-purelyrics"]);
eq("letters in order find what no prefix does, folders first", names(Path.matches(folder, "pldm")), ["purelyrics-demo", "player-demo.mp3"]);
eq("the exact name comes before a folder; in another case it is only a prefix", [names(Path.matches([e("Musical", true), e("Music")], "Music")), names(Path.matches([e("Musical", true), e("Music")], "music"))], [["Music", "Musical"], ["Musical", "Music"]]);
eq("nothing typed: every entry, folders first, by name as a person sorts them; hidden ones left out", names(Path.matches([e("b10"), e("b9"), e("A", true), e(".x")], "")), ["A", "b9", "b10"]);
eq("a dot typed shows the hidden entries", names(Path.matches(folder, ".pu")), [".purelyrics"]);
eq("no match: nothing", Path.matches(folder, "zzz"), []);

// --- complete ---------------------------------------------------------------------
eq("Tab: a folder gets its /, a file none", [Path.complete("/home/u/Mu", "/home/u", "Music", true), Path.complete("/home/u/no", "/home/u", "notes.md", false)], ["/home/u/Music/", "/home/u/notes.md"]);
eq("the way it was typed stays: ~, a / at the end", [Path.complete("~/Mu", "/home/u", "Music", true), Path.complete("/home/u/", "/home/u", "a b", false)], ["~/Music/", "/home/u/a b"]);
eq("a file:// address gets the name encoded", Path.complete("file:///home/u/My%20M", "/home/u", "My Music#2", true), "file:///home/u/My%20Music%232/");
eq("~ alone: the folder's own path", Path.complete("~", "/home", "u", true), "/home/u/");
eq("and what Tab wrote reads back as that folder", at(Path.complete("/home/u/Mu", "/home/u", "Music", true)), { "dir": "/home/u/Music", "parts": ["home", "u", "Music"], "name": "" });

done();
