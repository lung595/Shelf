// Pure logic of core/peek/Box.js: the argv of file, 7z, rpm, ar, tar, head and scripts/hash.py
// (the path last, after "--" where the program takes one), what rpm, a deb's control and an ini
// file say, an archive's listing read within bounds and made a tree whose folders fold. Every
// name is made up. Run from the plugin root: gjs tests/peek-box.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Box = load("peek/Box.js");

// --- argv ------------------------------------------------------------------------------
const p = "/made/up/-x.iso";
eq("every argv ends with the path, after --", [Box.fileArgv(p), Box.listArgv(p), Box.rpmInfoArgv(p), Box.rpmFilesArgv(p), Box.arArgv(p), Box.headArgv(p)].map(a => a.slice(-2)),
   Array(6).fill(["--", p]));
eq("7z never asks for a password", Box.listArgv(p).includes("-p"), true);
eq("the hash helper gets only an absolute path, last", [Box.hashArgv("/s/hash.py", p), Box.hashArgv("/s/hash.py", "-rf")], [["python3", "-I", "/s/hash.py", p], null]);
eq("a deb's control member from ar t, only a known name", [Box.debMember("debian-binary\ncontrol.tar.xz\ndata.tar.xz\n"), Box.debMember("debian-binary\ncontrol.tar.zst\n"), Box.debMember("x;rm -rf ~\n")],
   [{ "member": "control.tar.xz", "flag": "-J" }, { "member": "control.tar.zst", "flag": "--zstd" }, null]);
const deb = Box.debArgv(p, "control.tar.xz", "-J");
eq("sh only joins ar and tar: the script is fixed, the path its last parameter", [deb.slice(0, 2), deb.slice(3), deb[2].includes(p), deb[2].includes("ar p -- \"$3\"")],
   [["sh", "-c"], ["sh", "control.tar.xz", "-J", p], false, true]);
eq("the package's sort by its name", ["a.rpm", "b.DEB", "c.flatpakref", "d.flatpakrepo", "e.flatpak", "f.AppImage"].map(Box.sort), ["rpm", "deb", "ref", "ref", "blob", "blob"]);

// --- what they say ---------------------------------------------------------------------
const rpm = "Name         : hello\nVersion      : 2.12\nRelease      : 1.fc45\nArchitecture : x86_64\nInstall Date : (not installed)\nSize         : 5817\nLicense      : GPL-3.0\nSignature    :\n" +
            "               RSA/SHA256, Key ID e0\nURL          : https://example.org\nSummary      : Says hello\nDescription  :\nName: not this one\n";
eq("rpm -qi: the keys asked for, in order, first one wins", Box.pick(rpm, Box.rpmKeys).map(f => f.key + "=" + f.value),
   ["Name=hello", "Version=2.12", "Release=1.fc45", "Architecture=x86_64", "Summary=Says hello", "Size=5817", "License=GPL-3.0", "URL=https://example.org"]);
eq("a deb's control: a continued line is not a key, the first line of a value is kept",
   Box.pick("Package: hello\nVersion: 1.0-1\nArchitecture: amd64\nDepends: libc6 (>= 2.34)\nDescription: says hello\n Name: a longer line\n", Box.debKeys).map(f => f.value),
   ["hello", "1.0-1", "amd64", "says hello", "libc6 (>= 2.34)"]);
eq("an ini file: its section ignored, an empty value left out",
   Box.pick("[Flatpak Ref]\nName=org.example.App\nBranch=stable\nTitle=\nUrl=https://dl.example.org/repo/\nGPGKey=abc\n", Box.refKeys).map(f => f.key),
   ["Name", "Branch", "Url"]);
eq("a value is bounded", Box.pick("Summary : " + "x".repeat(1000), ["Summary"])[0].value.length, 300);
const many = Array.from({ "length": 600 }, (_, i) => "/usr/f" + i).join("\n") + "\n";
eq("rpm -qlp's list is bounded and said cut", [Box.fileList(many).files.length, Box.fileList(many).cut, Box.fileList("/a\n/b\n").cut], [500, true, false]);

// --- archives --------------------------------------------------------------------------
const slt = "Path = top\nFolder = +\nSize = 0\n\nPath = top/b.txt\nFolder = -\nSize = 10\nEncrypted = -\n\nPath = top/sub/a10.txt\nSize = 5\n\nPath = top/sub/a9.txt\nSize = 7\n\nPath = top/.hidden\nSize = 1\n";
const a = Box.archive(slt, false);
eq("count, unpacked size, nothing encrypted, nothing cut", [a.total, a.size, a.encrypted, a.cut], [5, 23, false, false]);
eq("an encrypted entry is said, a cut read too", [Box.archive("Path = x\nSize = 1\nEncrypted = +\n", false).encrypted, Box.archive(slt, true).cut], [true, true]);
eq("7z's words for encrypted names", [Box.locked("ERROR: x.7z\nCan not open encrypted archive. Wrong password?"), Box.locked("ERROR: not an archive")], [true, false]);
const t = Box.tree(a.entries);
eq("a folder 7z never listed is made from the paths under it; folders hold their sizes", [t.kids.map(k => k.name), t.kids[0].size, t.kids[0].kids.map(k => k.name + ":" + k.size)],
   [["top"], 23, ["sub:12", ".hidden:1", "b.txt:10"]]);
eq("digits sort by value", t.kids[0].kids[0].kids.map(k => k.name), ["a9.txt", "a10.txt"]);
eq("a lone top folder opens first", Box.opened(t), { "top": true });
eq("the rows on view: only open folders show their kids",
   [Box.rows(t, {}).map(r => r.name), Box.rows(t, Box.opened(t)).map(r => r.depth + r.name), Box.rows(t, { "top": true, "top/sub": true }).length],
   [["top"], ["0top", "1sub", "1.hidden", "1b.txt"], 6]);
eq("./ and a trailing slash and Windows' \\ fold into one path", Box.tree([{ "name": "./d\\e", "size": 2, "folder": false }, { "name": "d/", "size": 0, "folder": true }]).kids.map(k => [k.name, k.folder, k.kids[0].name]),
   [["d", true, "e"]]);
const wide = Box.tree(Array.from({ "length": 503 }, (_, i) => ({ "name": "f" + i, "size": 1, "folder": false })));
const r = Box.rows(wide, {});
eq("past 500 kids, one row says how many are left out", [r.length, r[500].more], [501, 3]);

done();
