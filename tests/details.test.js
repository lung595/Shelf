// Details.js: what the pane's action card says of one action. The done line names the outcome,
// never the copy; a failure is one plain sentence; the stderr tail stays bounded; before and after
// show only what is known; an ISO's facts; the daemon's map finds a record from the item and from
// its result, and lets it go with them. Made-up values only.
// Run from the plugin root: gjs tests/details.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Details = load("Details.js");

// --- the done line ------------------------------------------------------------------
eq("checksum: the copied hash matches", Details.said({ "action": "checksum", "verdict": "identical", "algo": "sha256" }), ["Checksum verified"]);
eq("checksum: the copied hash differs", Details.said({ "action": "checksum", "verdict": "different", "algo": "md5" }), ["Does not match"]);
eq("checksum: nothing to compare with names the hash, not the copy", Details.said({ "action": "checksum", "verdict": "", "algo": "sha256", "choice": "SHA-256" }), ["%1 computed", "SHA-256"]);
eq("checksum: SHA-512 by its name", Details.said({ "action": "checksum", "verdict": "", "algo": "sha512" }), ["%1 computed", "SHA-512"]);
eq("convert names the format", Details.said({ "action": "convert", "choice": "WebP" }), ["Converted to %1", "WebP"]);
eq("a video's audio names its format, MP3 for an older record", [Details.said({ "action": "audio", "choice": "FLAC" }), Details.said({ "action": "audio" })], [["Audio saved as %1", "FLAC"], ["Audio saved as %1", "MP3"]]);
eq("a flash names the drive, its Verify the outcome", [Details.said({ "action": "flash", "flash": { "name": "SanDisk Ultra" } }), Details.said({ "action": "verify", "verdict": "identical" }), Details.said({ "action": "verify", "verdict": "different" })], [["Written to %1", "SanDisk Ultra"], ["Verified"], ["Does not match"]]);
eq("To GIF and To PDF name theirs", [Details.said({ "action": "gif", "choice": "GIF" }), Details.said({ "action": "pdf", "choice": "To PDF" })], [["Converted to %1", "GIF"], ["Converted to %1", "PDF"]]);
eq("extract counts the files", [12, 1, -1].map(count => Details.said({ "action": "extract", count })),
   [["Extracted %1 files", "12"], ["Extracted 1 file"], ["Archive extracted"]]);
eq("OCR and a PDF's text say they were read, not copied", [Details.said({ "action": "ocr" }), Details.said({ "action": "text" })], [["Text read (OCR)"], ["Text read from the PDF"]]);
eq("a stack's job goes by its choice", [Details.said({ "action": "", "choiceId": "zip" }), Details.said({ "action": "", "choiceId": "merge" })], [["ZIP archive made"], ["PDFs merged"]]);
eq("a listing counts its entries", [Details.said({ "action": "list", "count": 14 }), Details.said({ "action": "list", "count": -1 })], [["Listed %1 items", "14"], ["Contents listed"]]);
eq("an unknown action is done", Details.said({ "action": "who" }), ["Done"]);
eq("no done line speaks of a copy", ["checksum", "convert", "ocr", "text", "zip", "extract", "list", "mount", "shrink", "audio", "pages", "merge", "clean", "resize"]
   .map(action => Details.said({ action, "verdict": "", "count": 3, "choice": "PNG" })[0]).filter(s => /cop(y|ied)/i.test(s)), []);
eq("what still goes to the clipboard: a text read, a listing, an uncompared hash", ["ocr", "text", "list", "convert", "mount"].map(action => Details.copies({ action }))
   .concat([Details.copies({ "action": "checksum", "verdict": "" }), Details.copies({ "action": "checksum", "verdict": "identical" })]), [true, true, true, false, false, true, false]);

// --- the card's heading -------------------------------------------------------------
eq("heading: action and choice", Details.heading({ "label": "Convert", "choice": "WebP" }), ["Convert", "WebP"]);
eq("heading: a checksum names the hash it compared", Details.heading({ "label": "Checksum", "choice": "SHA-256", "algo": "sha512" }), ["Checksum", "SHA-512"]);
eq("heading: a lone choice repeating its action, a stack", [Details.heading({ "label": "Text", "choice": "Text" }), Details.heading({ "label": "ZIP", "choice": "ZIP", "kind": "stack" })], [["Text", ""], ["ZIP", ""]]);

// --- failures in plain words --------------------------------------------------------
eq("a tool that did not start", [Details.plain(127, []), Details.plain(-1, ["x"])], ["The tool could not be started.", "The tool could not be started."]);
eq("a hybrid ISO's whole device", Details.plain(1, ["Error mounting /dev/loop0: GDBus.Error:org.freedesktop.UDisks2.Error.NotSupported: Object /org/freedesktop/UDisks2/block_devices/loop0 is not a mountable filesystem."]), "The file is not a valid ISO image.");
eq("7z on something else", Details.plain(2, ["ERROR: /x/a.zip", "Cannot open the file as archive"]), "The file is not a valid archive.");
eq("a full disk", Details.plain(1, ["write error: No space left on device"]), "The disk is full.");
eq("anything else stays general", Details.plain(1, ["segfault"]), "The action stopped with an error.");

// --- the stderr tail ----------------------------------------------------------------
const many = Array.from({ "length": 25 }, (_, i) => "line " + i).join("\n");
eq("the tail keeps the last 10 lines", Details.tail([], many), Array.from({ "length": 10 }, (_, i) => "line " + (i + 15)));
eq("the tail cuts a long line", Details.tail([], "x".repeat(5000))[0].length, 240);
eq("the tail drops blank lines and 7z's redraws", Details.tail(["a"], "\n  \r 12% 3\b\b\b\b 15% 4\r\n"), ["a", "12% 3", "15% 4"]);
let log = [];
for (let i = 0; i < 1000; i++)
    log = Details.tail(log, "y".repeat(400) + "\n" + i);
eq("the tail stays a few KB, however much a tool prints", [log.length, log.join("").length <= 10 * 240], [10, true]);

// --- time ---------------------------------------------------------------------------
eq("time left from the share done", [Details.left(10000, 0.5), Details.left(30000, 0.25)], [10, 90]);
eq("no time left while it cannot be told", [Details.left(500, 0.5), Details.left(10000, 0), Details.left(10000, -1), Details.left(10000, 1)], [-1, -1, -1, -1]);
eq("time taken", [Details.took(1400), Details.took(12300), Details.took(65000)], ["1.4 s", "12 s", "1:05"]);

// --- the hash -----------------------------------------------------------------------
eq("a hash cut in the middle", Details.middle("0123456789abcdef" + "0".repeat(32) + "fedcba9876543210"), "01234567…76543210");
eq("a short one stays whole", Details.middle("abc"), "abc");

// --- before and after ---------------------------------------------------------------
eq("size, type, pixels: before and after", Details.changes({ "name": "a.png", "size": 2097152, "w": 1920, "h": 1080 }, { "name": "a.webp", "size": 524288, "w": 1920, "h": 1080 }),
   [["Size", "2 MiB", "512 KiB", "−75 %"], ["File type", "PNG", "WEBP", ""], ["Pixels", "1920 × 1080", "1920 × 1080", ""]]);
eq("a grown file and a length", Details.changes({ "name": "a.mp4", "size": 100, "duration": 65 }, { "name": "a.mp4", "size": 150, "duration": 65 }),
   [["Size", "100 B", "150 B", "+50 %"], ["Length", "1:05", "1:05", ""]]);
eq("only what is known", [Details.changes({}, {}), Details.changes({ "size": -1 }, { "size": 10 }), Details.changes({ "name": "a.pdf" }, { "name": "j3" })],
   [[], [["Size", "", "10 B", ""]], []]);
eq("ffprobe's JSON: a picture's pixels, no length", Details.probed('{"streams":[{"width":640,"height":480}],"format":{"size":"1234","duration":"0.04"}}', false), { "w": 640, "h": 480, "size": 1234 });
eq("ffprobe's JSON: a sound's length", Details.probed('{"streams":[{}],"format":{"duration":"61.5"}}', true), { "duration": 61.5 });
eq("ffprobe's JSON: anything else", Details.probed("nope", true), {});
eq("stat's sizes: plain files only", Details.sizes("2048 regular file\n0 regular empty file\n4096 directory\n"), [2048, 0, -1]);

// --- what the tools printed ---------------------------------------------------------
eq("7z's summary: files, one file, nothing", [Details.extracted("Everything is Ok\n\nFolders: 2\nFiles: 12\nSize:       3\n"), Details.extracted("Everything is Ok\n\nSize:       3\n"), Details.extracted("")], [12, 1, -1]);
eq("udisksctl's mount point", [Details.mountPoint("Mounted /dev/loop0p1 at /run/media/u/DISK 1"), Details.mountPoint("Mapped file a.iso as /dev/loop0.")], ["/run/media/u/DISK 1", ""]);
eq("an ISO: label, date, bootable", Details.iso("ISO 9660 CD-ROM filesystem data (DOS/MBR boot sector) 'Fedora-WS-Live-45' (bootable)\n", "2026103112051500"),
   { "label": "Fedora-WS-Live-45", "bootable": true, "date": "2026-10-31 12:05" });
eq("an ISO with no date, not bootable", Details.iso("ISO 9660 CD-ROM filesystem data 'DATA'", "0000000000000000"), { "label": "DATA", "bootable": false, "date": "" });
eq("not an ISO", [Details.iso("ASCII text", "2026103112051500"), Details.iso("", "")], [null, null]);

// --- the daemon's map ---------------------------------------------------------------
const rec = { "id": "j1", "action": "convert" };
let map = Details.put({}, ["s1"], rec);
map = Details.put(map, ["r1", ""], rec);
eq("the record is found from the item and from its result", [map.s1 === rec, map.r1 === rec, Object.keys(map)], [true, true, ["s1", "r1"]]);
const next = { "id": "j2", "action": "shrink" };
eq("a new action on the item replaces its record, not its result's", [Details.put(map, ["s1"], next).s1 === next, Details.put(map, ["s1"], next).r1 === rec], [true, true]);
eq("an item leaving the shelf takes its id along; the other keeps the record", [Object.keys(Details.drop(map, ["s1"])), Details.drop(map, ["s1"]).r1 === rec, Object.keys(map)], [["r1"], true, ["s1", "r1"]]);
eq("both gone: nothing kept", Details.drop(map, ["s1", "r1", "x"]), {});

done();
