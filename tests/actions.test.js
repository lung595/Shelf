// Pure logic of Actions.js: masking secrets, the kind of a file name, the secret
// countdown, the tiles of a drag, and the geometry the face draws and aims with.
// Run from the plugin root: gjs tests/actions.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Actions = load("Actions.js");

// --- mask -------------------------------------------------------------------------
eq("a secret shows eight dots, then its last three characters", Actions.mask("ghp_a1b2c3d4e5f6g7h83f", "secret"), "••••••••83f");
eq("one too short to spare three is hidden whole", [Actions.mask("abcdefg", "secret"), Actions.mask("abcdefghijk", "secret")], ["••••••••", "••••••••"]);
eq("a one-time code is hidden whole", [Actions.mask("482916", "otp"), Actions.mask("12345678", "otp")], ["••••••", "••••••••"]);
eq("a held row's mask stays as it is, a code's too", [Actions.mask("••••••••x7Q", "secret"), Actions.mask("••••••••", "secret"), Actions.mask("••••••", "otp")], ["••••••••x7Q", "••••••••", "••••••"]);

// --- shell ------------------------------------------------------------------------
const span = s => `<span style="white-space:pre-wrap">${s}</span>`;
eq("the program in bold, its flags in the accent, spaces kept",
   Actions.shell("git  push --force-with-lease", "#f00"), span(`<b>git</b>  push <font color="#f00">--force-with-lease</font>`));
eq("each line's program in bold, a flag after a line break coloured, indents and tabs kept",
   Actions.shell("sudo dnf \\\n  --flag\tx\r\n", "#f00"), span(`<b>sudo</b> dnf \\<br>  <font color="#f00">--flag</font>\tx<br>`));
eq("a line that goes on after a trailing backslash has no program, a new line has one",
   Actions.shell("sudo dnf \\\n  fprintd-pam\nls", "#f00"), span(`<b>sudo</b> dnf \\<br>  fprintd-pam<br><b>ls</b>`));
eq("markup in the command is escaped", Actions.shell("a <b> && c", "#f00"), span("<b>a</b> &lt;b&gt; &amp;&amp; c"));

// --- kindOf -----------------------------------------------------------------------
eq("kinds by extension, whatever the case",
   ["capture.PNG", "devis.pdf", "rapport.docx", "Fedora.iso", "sources.tar.gz", "demo.mkv", "song.opus"].map(Actions.kindOf),
   ["image", "pdf", "doc", "iso", "archive", "video", "audio"]);
eq("an unknown or missing extension is a plain file", ["notes.xyz", "Makefile", "trailing."].map(Actions.kindOf), ["file", "file", "file"]);

// --- countdown --------------------------------------------------------------------
eq("minutes and padded seconds", [252, 61, 3600].map(Actions.countdown), ["4:12", "1:01", "60:00"]);
eq("a part of a second still counts as one", Actions.countdown(59.2), "1:00");
eq("never below zero", [0, -5].map(Actions.countdown), ["0:00", "0:00"]);

// --- tiles ------------------------------------------------------------------------
const icons = kind => Actions.tiles(kind).map(a => a.icon);
eq("a file gets its three actions, then the cloud", icons("image"), ["transform", "document_scanner", "compress", "cloud_upload"]);
eq("a text kind gets no cloud", icons("command"), ["play_arrow"]);
eq("a folder opens, zips and goes to the cloud", icons("folder"), ["folder_open", "folder_zip", "cloud_upload"]);
eq("\"see\" is held, not dropped on", [icons("secret"), icons("otp")], [["lock_open"], []]);
eq("no kind, no tiles", icons(""), []);
eq("a quick drop applies the first choice", Actions.tiles("image")[0].choices[0], "WebP");
const copyTo = { "icon": "folder_copy", "label": "Copy to", "choices": ["ISOs"] };
const iso = Actions.tiles("iso").concat([copyTo]);
const labels = list => list.map(t => t.label);
eq("roomy: a wide strip keeps every tile", labels(Actions.roomy(iso, () => true)), labels(iso));
eq("roomy: a narrow strip drops Folder first", labels(Actions.roomy(iso, list => list.length <= 5)), ["Checksum", "Mount", "Flash to USB…", "Cloud", "Copy to"]);
eq("roomy: then Copy to", labels(Actions.roomy(iso, list => list.length <= 4)), ["Checksum", "Mount", "Flash to USB…", "Cloud"]);
eq("roomy: never an action of its own kind", labels(Actions.roomy(Actions.tiles("image"), () => false)), labels(Actions.tiles("image")));

// --- outline ----------------------------------------------------------------------
eq("a narrow pane is a plain rounded rectangle", Actions.outline(100, 50, 10, 0, 0, 8),
   "M 8 0 L 92 0 A 8 8 0 0 1 100 8 L 100 42 A 8 8 0 0 1 92 50 L 8 50 A 8 8 0 0 1 0 42 L 0 8 A 8 8 0 0 1 8 0 Z");
eq("the row flows into the pane, inner corners curved the other way", Actions.outline(300, 200, 100, 40, 96, 16),
   "M 116 0 L 284 0 A 16 16 0 0 1 300 16 L 300 184 A 16 16 0 0 1 284 200 L 116 200 A 16 16 0 0 1 100 184 " +
   "L 100 112 A 16 16 0 0 0 84 96 L 16 96 A 16 16 0 0 1 0 80 L 0 56 A 16 16 0 0 1 16 40 " +
   "L 84 40 A 16 16 0 0 0 100 24 L 100 16 A 16 16 0 0 1 116 0 Z");
const top = Actions.outline(300, 200, 100, 0, 56, 16);
eq("a row at the very top meets the pane with straight lines, no zero arc", [top.startsWith("M 100 0 "), top.includes("A 0 ")], [true, false]);
eq("a row near the top bends no more than half the room above it", Actions.outline(300, 200, 100, 10, 66, 16).startsWith("M 105 0 "), true);

// --- cell -------------------------------------------------------------------------
// Four tiles across 400 px, the band from y 60 to 116
const at = (x, y) => Actions.cell(x, y, 400, 60, 56, 4);
eq("equal cells from the left", [at(0, 60), at(99.9, 80), at(100, 80), at(399, 115)], [0, 0, 1, 3]);
eq("outside the band is no cell", [at(-1, 80), at(400, 80), at(10, 59), at(10, 116)], [-1, -1, -1, -1]);
eq("a band still opening, or with nothing in it, holds nothing", [Actions.cell(10, 65, 400, 60, 19, 4), Actions.cell(10, 80, 400, 60, 56, 0)], [-1, -1]);

eq("a colour with a broken number gives no colour", [Actions.rgbOf("rgb(., ., .)"), Actions.rgbOf("rgb(1..2, 3, 4)")], [null, null]);

eq("every kind's hue is one of DMS's accent slots", Object.values(Actions.hue).filter(h => !["red", "orange", "yellow", "green", "teal", "blue", "purple", "pink"].includes(h)), []);

eq("a file's line: its format and size, a picture's pixels between them, nothing for a folder", [Actions.fileLine("image", "cover.jpg", 482304), Actions.fileLine("image", "cover.jpg", 482304, "1200 × 1200"), Actions.fileLine("folder", "a.b", 0, "")], ["JPG · 471 KiB", "JPG · 1200 × 1200 · 471 KiB", ""]);

done();
