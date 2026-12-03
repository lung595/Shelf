// Pure logic of core/peek/Misc.js: the fixed argv of fc-scan, du, file and od (the path last,
// after "--"), fc-scan's names read, a font's path as a URL, du's total, a folder's counts from
// the daemon's listing, file's line and od's lines, each bounded. Every name is made up.
// Run from the plugin root: gjs tests/peek-misc.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Misc = load("peek/Misc.js");

// --- argv --------------------------------------------------------------------------------
const odd = "/home/u/-x $(rm) \"y\".ttf";
eq("fc-scan: one line per face, the path after --", Misc.fontArgv(odd), ["fc-scan", "--format", "%{family}|%{style}|%{fullname}|%{fontversion}\n", "--", odd]);
eq("du: one total in bytes", Misc.duArgv(odd), ["du", "-sb", "--", odd]);
eq("file: the mime type, then the description", [Misc.mimeArgv(odd), Misc.aboutArgv(odd)], [["file", "-b", "--mime-type", "--", odd], ["file", "-b", "--", odd]]);
eq("od: the first 256 bytes, hex and text, nothing squeezed", Misc.hexArgv(odd), ["od", "-v", "-A", "x", "-t", "x1z", "-N", "256", "--", odd]);
eq("no argv holds the path before its \"--\"", [Misc.fontArgv(odd), Misc.duArgv(odd), Misc.mimeArgv(odd), Misc.aboutArgv(odd), Misc.hexArgv(odd)].every(a => a.indexOf("--") > 0 && a.indexOf(odd) === a.length - 1 && a.indexOf("--") === a.length - 2), true);

// --- a font --------------------------------------------------------------------------------
eq("the first face's names, its version from 16.16", Misc.fontNames("Made Sans|Bold|Made Sans Bold|65536\nMade Sans|Italic|Made Sans Italic|65536\n"),
   { "family": "Made Sans", "style": "Bold", "full": "Made Sans Bold", "version": "1.0" });
eq("names in several languages: the first; versions as fonts write them", [Misc.fontNames("Made,Fait|Regular,Normal|Made,Fait|140050").family, Misc.fontNames("A|R|A|140050").version, Misc.fontNames("A|R|A|2233466").version],
   ["Made", "2.137", "34.08"]);
eq("no full name falls back to the family; no version is none", Misc.fontNames("\nA|R||0\n"), { "family": "A", "style": "R", "full": "A", "version": "" });
eq("nothing named is null", [Misc.fontNames(""), Misc.fontNames("|||"), Misc.fontNames(undefined)], [null, null, null]);
eq("a long answer is read only so far", Misc.fontNames("x".repeat(5000) + "|R|F|1").family.length, 4096);
eq("a path as a URL Qt reads back whole", [Misc.fileUrl("/f/a b#1?.ttf"), Misc.fileUrl("/f/100%.otf")], ["file:///f/a%20b%231%3F.ttf", "file:///f/100%25.otf"]);

// --- a folder ------------------------------------------------------------------------------
eq("du's total, else -1", [Misc.weighed("175573204\t/d/fonts"), Misc.weighed("du: cannot read"), Misc.weighed("")], [175573204, -1, -1]);
eq("folders and files of the listing, those only counted beside", [Misc.counts({ "total": 3, "entries": [{ "name": "a", "folder": true }, { "name": "b" }, { "name": "c" }] }),
                                                                   Misc.counts({ "total": 900, "entries": [{ "name": "a", "folder": true }] })],
   [{ "folders": 1, "files": 2, "more": 0 }, { "folders": 1, "files": 0, "more": 899 }]);
eq("no listing, or one that failed: no counts", [Misc.counts(null), Misc.counts({ "error": "Cannot read" })], [null, null]);

// --- any other file ------------------------------------------------------------------------
eq("file's first line, at most 300 characters", [Misc.about("ELF 64-bit LSB\nsecond\n"), Misc.about("y".repeat(400)).length], ["ELF 64-bit LSB", 300]);
const line = "000000 7f 45 4c 46 02 01 01 00 00 00 00 00 00 00 00 00  >.ELF............<";
eq("od's lines, not its last offset alone", Misc.hex(line + "\n000010 00  >.<\n000011\n"), line + "\n000010 00  >.<");
eq("16 lines at most", Misc.hex((line + "\n").repeat(40)).split("\n").length, 16);

done();
