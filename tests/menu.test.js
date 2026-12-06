// Menu.js: what the overflow menu offers on each tab and kind (the clipboard's subset, the
// shelf's file entries, the menu-only actions), when the pane's QR code stands in for the
// devices (a secret's own menu only), the submenus (a choice each, the devices, Open with,
// Copy as, Copy to), how a level fits the panel, the apps, the favourite folders, the drag's
// Copy to tile, and the kdeconnect-cli lines.
// Run from the plugin root: gjs tests/menu.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Menu = load("Menu.js");

const phone = { "id": "a1b2_c3", "name": "Pixel 8" };
// A submenu is [label, its entries]; an action is its label and choice, a copy its id and what
const tree = list => list.map(e => e.id === "act" ? e.label + (e.choice ? " " + e.choice : "") : e.id === "sub" ? [e.label, tree(e.items)] : (e.id || "|") + (e.what ? " " + e.what : ""));
const ids = (row, on) => tree(Menu.entries(row, on));
// Every entry, those of the submenus after their submenu
const flat = list => list.reduce((all, e) => all.concat(e.id === "sub" ? [e].concat(flat(e.items)) : [e]), []);
const acts = (row, on) => flat(Menu.entries(row, on)).filter(e => e.id === "act").map(e => e.label + (e.choice ? " " + e.choice : ""));
const subOf = (row, on, key) => Menu.entries(row, on).find(e => e.id === "sub" && e.key === key);
const shelf = { "shelf": true, "real": false, "devices": [] };
const clip = { "shelf": false, "real": true, "devices": [] };

// --- the clipboard tab -------------------------------------------------------------
const has = (row, on) => flat(Menu.entries(row, on)).some(e => e.id === "translate");
const offered = Object.assign({ "translate": true, "pdf": true }, clip);
eq("Translate: a copied text, when the feature is on; never a secret, a held row, a link or code's JSON kind", [
    has({ "kind": "text" }, offered), has({ "kind": "text" }, clip), has({ "kind": "secret" }, offered), has({ "kind": "otp" }, offered),
    has({ "kind": "text", "held": true }, offered), has({ "kind": "link" }, offered), has({ "kind": "json" }, offered)],
   [true, false, false, false, false, false, false]);
const filed = Object.assign({ "translate": true, "pdf": true }, shelf);
eq("Translate: a shelf .txt or Markdown file, a PDF when pdftotext is there; no other file, no missing one", [
    has({ "kind": "doc", "name": "notes.md" }, filed), has({ "kind": "doc", "name": "LISEZ.TXT" }, filed), has({ "kind": "pdf", "name": "a.pdf" }, filed),
    has({ "kind": "pdf", "name": "a.pdf" }, Object.assign({}, filed, { "pdf": false })), has({ "kind": "image", "name": "a.png" }, filed),
    has({ "kind": "code", "name": "a.py" }, filed), has({ "kind": "doc", "name": "notes.md", "missing": true }, filed), has({ "kind": "doc", "title": "notes.md" }, filed)],
   [true, true, true, false, false, false, false, true]);
eq("while the card shows on the row, the entry closes it instead", ids({ "kind": "text", "pinned": false }, Object.assign({ "translated": true }, offered)).slice(0, 4), ["pin", "sensitive", "untranslate", "|"]);
eq("Translate sits before the actions, after Mark sensitive", ids({ "kind": "text", "pinned": false }, offered).slice(0, 4), ["pin", "sensitive", "translate", "|"]);
eq("a clipboard text: pin, sensitive, its actions (a submenu of choices each), the pane's QR code, delete", ids({ "kind": "text", "pinned": false }, clip),
   ["pin", "sensitive", "|", "Plain text", ["Case", ["Case abc", "Case ABC", "Case Abc"]], "Trim", "Sort lines", ["Encode", ["Encode URL", "Encode Base64"]], "|", "qr", "|", "delete"]);
eq("a colour reaches each of its formats in its submenu", ids({ "kind": "color" }, clip).find(e => Array.isArray(e) && e[0] === "Convert"), ["Convert", ["Convert RGB", "Convert HSL", "Convert HEX"]]);
const caseSub = subOf({ "kind": "text" }, clip, "act:match_case:Case");
eq("a choice's line shows the choice as is and acts with it; the submenu keeps the action's icon", [caseSub.icon, caseSub.items.map(e => [e.text, e.choice, e.action.key])],
   ["match_case", [["abc", "abc", "case"], ["ABC", "ABC", "case"], ["Abc", "Abc", "case"]]]);
eq("a device reachable: send to it, the kind's own QR code comes back", ids({ "kind": "link", "pinned": true }, Object.assign({}, clip, { "devices": [phone] })),
   ["pin", "rename", "sensitive", "|", "Open", "Clean", "QR code", "|", "send", "|", "delete"]);
eq("two texts ticked, this one of them: Compare after the row's own entries", [ids({ "kind": "text" }, Object.assign({}, clip, { "compare": true })).slice(0, 4), ids({ "kind": "text" }, clip).includes("compare")],
   [["pin", "sensitive", "compare", "|"], false]);
eq("a pinned row offers to unpin", Menu.entries({ "kind": "text", "pinned": true }, clip)[0].label, "Unpin");
const naming = (row, on) => Menu.entries(row, on).filter(e => e.id === "rename").map(e => e.label);
eq("a pinned entry of the real history can be named; one not pinned, a secret, a held one, a made-up one cannot",
   [naming({ "kind": "text", "pinned": true }, clip), naming({ "kind": "text", "pinned": false }, clip), naming({ "kind": "secret", "pinned": true }, clip),
    naming({ "kind": "text", "pinned": true, "held": true }, clip), naming({ "kind": "text", "pinned": true }, Object.assign({}, clip, { "real": false }))],
   [["Name…"], [], [], [], []]);
eq("a held secret: not sensitive, the QR code from its own menu, delete; no pin", ids({ "kind": "secret", "held": true }, clip),
   ["Not sensitive", "|", "qr", "|", "delete"]);
eq("a held secret never goes to a device: its QR code stands in", [ids({ "kind": "secret", "held": true }, Object.assign({}, clip, { "devices": [phone] })), ids({ "kind": "text", "held": true }, Object.assign({}, shelf, { "devices": [phone] })).includes("send")],
   [["Not sensitive", "|", "qr", "|", "delete"], false]);
eq("an OTP is never marked sensitive again", ids({ "kind": "otp", "held": true }, clip), ["qr", "|", "delete"]);
eq("a clipboard picture: Convert and Shrink, no text action, no QR code", ids({ "kind": "image", "pinned": false }, clip),
   ["pin", "|", ["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Shrink", "|", "delete"]);
eq("the clipboard deletes", Menu.entries({ "kind": "text" }, clip).pop().label, "Delete");

// --- the shelf tab -------------------------------------------------------------------
eq("a shelf picture: save, rename, show, open with, copy as, its tiles, the menu-only ones", ids({ "kind": "image", "pinned": false }, shelf),
   ["pin", "save", "rename", "reveal", ["Open with", []], ["Copy as", ["copy path", "copy name", "copy image"]], "|", ["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "Ready to share", "Print", "|", "delete"]);
eq("a shelf PDF: no Merge (the stack does it)", acts({ "kind": "pdf" }, shelf).filter(id => id.startsWith("Merge")), []);
eq("a shelf document: a Pandoc submenu, one entry per format", ids({ "kind": "doc" }, shelf).find(e => Array.isArray(e) && e[0] === "Pandoc"), ["Pandoc", ["Pandoc MD", "Pandoc HTML", "Pandoc DOCX"]]);
eq("a menu-only action is the Catalogue's, with its choice label", flat(Menu.entries({ "kind": "doc" }, shelf)).find(e => e.id === "act" && e.label === "Pandoc").action.id, "pandoc");
eq("an action with one choice or none stays one line", [ids({ "kind": "image" }, shelf).includes("Resize"), ids({ "kind": "text" }, clip).includes("Trim")], [true, true]);
eq("a folder: no save", ids({ "kind": "folder" }, shelf).includes("save"), false);
eq("a dropped text: rename, sensitive, the QR code", ids({ "kind": "text" }, shelf).filter(id => ["rename", "sensitive", "qr", "save", "reveal"].includes(id)), ["rename", "sensitive", "qr"]);
const two = Object.assign({}, shelf, { "devices": [phone, { "id": "b", "name": "Tab" }] });
eq("two devices: one Send to submenu, each named as is and carrying its device", [ids({ "kind": "video" }, two).includes("send"), subOf({ "kind": "video" }, two, "send").items.map(e => [e.id, e.text, e.device.id])],
   [false, [["send", "Pixel 8", "a1b2_c3"], ["send", "Tab", "b"]]]);
eq("the send entry carries its device", Menu.entries({ "kind": "video" }, Object.assign({}, shelf, { "devices": [phone] })).find(e => e.id === "send").device, phone);
eq("a shelf file without a device: no QR code", ids({ "kind": "video" }, shelf).includes("qr"), false);
eq("the shelf only removes the row: neither red nor a bin; the clipboard deletes, in red", [Menu.entries({ "kind": "file" }, shelf).pop(), Menu.entries({ "kind": "text" }, clip).pop()].map(e => [e.icon, e.label, e.danger === true]), [["playlist_remove", "Remove from the shelf", false], ["delete", "Delete", true]]);
const mine = Object.assign({}, shelf, { "own": true });
const last = (row, on) => Menu.entries(row, on).slice(-4).map(e => [e.id, e.icon, e.label, e.danger === true]);
eq("a file of the user's: Remove, then its own section to move the file itself to the Trash", last({ "kind": "pdf" }, mine), [["", "", "", false], ["delete", "playlist_remove", "Remove from the shelf", false], ["", "", "", false], ["trash", "delete", "Move file to Trash…", true]]);
const tall = { "row": 40, "line": 5, "gap": 2, "pad": 4, "card": 52 };
eq("the file's entry is a card, as high as the menu says; the level's height counts it", [Menu.entries({ "kind": "pdf" }, mine).pop().span, Menu.entries({ "kind": "pdf" }, Object.assign({}, mine, { "shift": true })).pop().span, Menu.height(Menu.entries({ "kind": "pdf" }, mine).slice(-2), tall) - Menu.height(Menu.entries({ "kind": "pdf" }, shelf).slice(-2), tall)], ["card", "card", 12]);
eq("Shift held: delete it for good instead; a folder says folder", [last({ "kind": "pdf" }, Object.assign({}, mine, { "shift": true }))[3], last({ "kind": "folder" }, mine)[3][2]], [["erase", "delete_forever", "Delete file permanently…", true], "Move folder to Trash…"]);
eq("never for Shelf's own copy, a missing file or the clipboard", [ids({ "kind": "pdf" }, shelf).includes("trash"), ids({ "kind": "pdf", "missing": true }, mine).includes("trash"), ids({ "kind": "text" }, Object.assign({}, clip, { "own": true })).includes("trash")], [false, false, false]);
const gone = Menu.entries({ "kind": "pdf", "missing": true }, Object.assign({}, shelf, { "devices": [phone] })).filter(e => e.id !== "");
eq("a file gone missing: every entry greyed but Remove, even with a device", [gone.filter(e => e.enabled !== false).map(e => e.id), gone.some(e => e.id === "send")], [["delete"], true]);
eq("no line first or twice in a row", [clip, shelf].every(on => ["text", "secret", "image", "otp"].every(kind => {
    const list = Menu.entries({ "kind": kind, "held": kind === "secret" || kind === "otp" }, on).map(e => e.id);
    return list[0] !== "" && list.every((id, i) => id !== "" || list[i + 1] !== "");
})), true);

// --- a missing tool: the action greyed, one install entry per package ----------------------
const Cat = load("Catalogue.js");
const lacking = (kind, has, installing) => Object.assign({}, shelf, { "lacks": (a, c) => Cat.lacks(kind, a, c, has), "installing": installing ?? "" });
const only7z = tool => tool === "7z" || tool === "rclone";
const greyed = (kind, on) => flat(Menu.entries({ "kind": kind }, on)).filter(e => e.enabled === false && (e.id === "act" || e.id === "install")).map(e => e.id === "act" ? e.label : e.label + " " + e.pkg);
eq("an image without ffmpeg or tesseract: those greyed, then their packages", [ids({ "kind": "image" }, lacking("image", only7z)).slice(6), greyed("image", lacking("image", only7z))],
   [["|", ["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "Ready to share", "Print", "|", "install", "install", "install", "install", "|", "delete"], ["Convert", "Convert", "Convert", "Convert", "Text", "Shrink", "Clean metadata", "Resize", "Ready to share", "Print"]]);
eq("a submenu with nothing it can do is greyed; one with an action left is not", [subOf({ "kind": "image" }, lacking("image", only7z), "act:transform:Convert").enabled, subOf({ "kind": "image" }, lacking("image", () => true), "act:transform:Convert").enabled], [false, true]);
eq("the install entries name their packages, once each", Menu.entries({ "kind": "image" }, lacking("image", only7z)).filter(e => e.id === "install").map(e => [e.label, e.pkg, e.enabled]),
   [["Install %1", "ffmpeg-free", true], ["Install %1", "tesseract", true], ["Install %1", "perl-Image-ExifTool", true], ["Install %1", "cups-client", true]]);
eq("while one installs: it says so, no other install starts", Menu.entries({ "kind": "image" }, lacking("image", only7z, "tesseract")).filter(e => e.id === "install").map(e => [e.label, e.pkg, e.enabled, e.icon]),
   [["Install %1", "ffmpeg-free", false, "download"], ["Installing %1…", "tesseract", false, "downloading"], ["Install %1", "perl-Image-ExifTool", false, "download"], ["Install %1", "cups-client", false, "download"]]);
const noTesseract = Object.assign({}, lacking("image", only7z), { "lacks": (a, c) => { const n = Cat.lacks("image", a, c, only7z); return n && Object.assign(n, { "can": n.pkg !== "tesseract" }); } });
eq("a package the manager cannot install: a greyed hint in place of its Install", Menu.entries({ "kind": "image" }, noTesseract).filter(e => e.id === "install").map(e => [e.label, e.pkg, e.enabled]),
   [["Install %1", "ffmpeg-free", true], ["Install %1 with your package manager", "tesseract", false], ["Install %1", "perl-Image-ExifTool", true], ["Install %1", "cups-client", true]]);
eq("everything there: nothing greyed, no install", [greyed("archive", lacking("archive", () => true)), ids({ "kind": "archive" }, lacking("archive", () => true)).includes("install")], [[], false]);
eq("no lacks given (the clipboard tab): nothing greyed", greyed("text", clip), []);

// --- Open with, Copy as, Copy to --------------------------------------------------------
const gimp = { "id": "org.gimp.GIMP.desktop", "name": "GNU Image Manipulation Program", "icon": "org.gimp.GIMP" };
const eog = { "id": "org.gnome.eog.desktop", "name": "Image Viewer", "icon": "org.gnome.eog" };
const withApps = Object.assign({}, shelf, { "apps": [eog, gimp] });
eq("Open with: each app named as is, with its icon, carrying it", subOf({ "kind": "image" }, withApps, "with").items.map(e => [e.id, e.text, e.icon, e.app.id]),
   [["with", "Image Viewer", "org.gnome.eog", "org.gnome.eog.desktop"], ["with", "GNU Image Manipulation Program", "org.gimp.GIMP", "org.gimp.GIMP.desktop"]]);
eq("Open with stays greyed until apps are known; a clipboard row has none", [subOf({ "kind": "image" }, shelf, "with").enabled, subOf({ "kind": "image" }, withApps, "with").enabled, subOf({ "kind": "text" }, clip, "with")], [false, true, undefined]);
eq("Copy as: a text file's contents, a folder only its path and name; a dropped text nothing",
   [tree(subOf({ "kind": "file", "name": "notes.md" }, shelf, "copy").items), tree(subOf({ "kind": "file", "name": "build.log" }, shelf, "copy").items), tree(subOf({ "kind": "folder", "name": "notes.txt" }, shelf, "copy").items), subOf({ "kind": "text" }, shelf, "copy")],
   [["copy path", "copy name", "copy contents"], ["copy path", "copy name", "copy contents"], ["copy path", "copy name"], undefined]);
eq("Copy as: a binary file no contents, a picture its image", [tree(subOf({ "kind": "archive", "name": "a.zip" }, shelf, "copy").items), tree(subOf({ "kind": "image", "name": "a.png" }, shelf, "copy").items)],
   [["copy path", "copy name"], ["copy path", "copy name", "copy image"]]);
const docs = [{ "path": "/home/u/Documents", "name": "Documents" }, { "path": "/srv/share", "name": "share" }];
const faved = Object.assign({}, shelf, { "folders": docs });
eq("Copy to: each favourite folder named as is, carrying its path", subOf({ "kind": "pdf" }, faved, "copyto").items.map(e => [e.id, e.text, e.folder]),
   [["copyto", "Documents", "/home/u/Documents"], ["copyto", "share", "/srv/share"]]);
eq("no Copy to without favourites, for a folder, a dropped text or the clipboard", [subOf({ "kind": "pdf" }, shelf, "copyto"), subOf({ "kind": "folder" }, faved, "copyto"), subOf({ "kind": "text" }, faved, "copyto"), subOf({ "kind": "text" }, Object.assign({}, clip, { "folders": docs }), "copyto")],
   [undefined, undefined, undefined, undefined]);
eq("a file gone missing: every submenu greyed too", flat(Menu.entries({ "kind": "pdf", "missing": true }, Object.assign({}, faved, { "apps": [eog], "devices": [phone, phone] }))).filter(e => e.id !== "" && e.enabled !== false).map(e => e.id), ["delete"]);

// --- a level fitted to the panel ------------------------------------------------------------
const size = { "row": 40, "line": 5, "gap": 2, "pad": 4 };
const big = Menu.entries({ "kind": "image" }, faved);
eq("the height of a level: padding, rows, lines, gaps", Menu.height([{ "id": "pin" }, { "id": "" }, { "id": "delete" }], size), 4 * 2 + 40 + 5 + 40 + 2 * 2);
eq("a level that fits is shown whole", Menu.fit(big, 10000, size, null), big);
const cut = Menu.fit(big, 400, size, null);
const trashed = Menu.fit(Menu.entries({ "kind": "image" }, Object.assign({}, faved, { "own": true })), 400, size, null);
eq("cut short, Remove and the Trash both stay at the end, each after its line", trashed.slice(-4).map(e => e.id), ["", "delete", "", "trash"]);
eq("past the room, the last entries go into More; Remove stays last and the level fits", [tree(cut), Menu.height(cut, size) <= 400],
   [["pin", "save", "rename", "reveal", ["Open with", []], ["Copy as", ["copy path", "copy name", "copy image"]], ["Copy to", ["copyto", "copyto"]], ["More", [["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "Ready to share", "Print"]], "|", "delete"], true]);
eq("a submenu's level starts with its back row, named after it", tree(Menu.fit(subOf({ "kind": "image" }, faved, "copyto").items, 400, size, subOf({ "kind": "image" }, faved, "copyto"))), ["back", "copyto", "copyto"]);
eq("the back row keeps a submenu's own text", Menu.fit([], 400, size, { "label": "Send to", "text": "Pixel 8" })[0], { "id": "back", "icon": "arrow_back", "label": "Send to", "text": "Pixel 8" });
eq("a trail of keys leads into nested submenus, More's too", [tree(Menu.level(big, ["more", "act:transform:Convert"], 400, size).items), Menu.level(big, ["more", "act:transform:Convert"], 400, size).trail],
   [["back", "Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"], ["more", "act:transform:Convert"]]);
eq("a trail whose submenu is gone or greyed stops where it was", [Menu.level(big, ["send", "x"], 400, size).trail, Menu.level(big, ["with"], 400, size).trail, Menu.level(big, [], 400, size).items.length],
   [[], [], cut.length]);
const many = Array.from({ "length": 20 }, (_, i) => ({ "id": "with", "icon": "", "label": "App " + i }));
const nested = Menu.fit(many, 300, size, { "label": "Open with" });
eq("a long submenu nests its own More and fits", [nested[0].id, nested[nested.length - 1].key, Menu.height(nested, size) <= 300, flat(nested).filter(e => e.id === "with").length], ["back", "more", true, 20]);
const dead = Array.from({ "length": 20 }, (_, i) => ({ "id": "act", "icon": "", "label": "Step " + i, "enabled": false })).concat([{ "id": "", "icon": "", "label": "" }, { "id": "delete", "icon": "", "label": "Remove" }]);
eq("a More with nothing to do inside is greyed too", Menu.fit(dead, 300, size, null).filter(e => e.key === "more").map(e => e.enabled), [false]);

// --- apps, favourite folders, the drag's tile -----------------------------------
eq("apps: once each (with or without .desktop), none without an id or a name, the default first, then by name",
   Menu.apps([gimp, eog, { "id": "org.gimp.GIMP", "name": "GIMP again" }, { "id": "", "name": "x" }, { "id": "y.desktop", "name": "  " }, { "id": "a.desktop", "name": "Ark", "icon": null }], "org.gnome.eog.desktop").map(a => [a.id, a.name, a.icon]),
   [["org.gnome.eog.desktop", "Image Viewer", "org.gnome.eog"], ["a.desktop", "Ark", ""], ["org.gimp.GIMP.desktop", "GNU Image Manipulation Program", "org.gimp.GIMP"]]);
eq("apps: no answer, no app", [Menu.apps(undefined, ""), Menu.apps("x", "")], [[], []]);
eq("favourite folders: named by the folder, the parent too for twins, a trailing slash dropped, a relative path left out",
   Menu.folders(["/home/u/Documents/", "/home/u/work/notes", "/srv/notes", "Pictures", 3, "/"]),
   [{ "path": "/home/u/Documents", "name": "Documents" }, { "path": "/home/u/work/notes", "name": "work/notes" }, { "path": "/srv/notes", "name": "srv/notes" }, { "path": "/", "name": "/" }]);
eq("no favourites, no tile; else the Copy to tile, the names its choices", [Menu.copyTile([]), Menu.copyTile(["Documents", "share"])],
   [null, { "icon": "folder_copy", "label": "Copy to", "key": "copyto", "run": "", "done": "", "ok": true, "choices": ["Documents", "share"] }]);

eq("Copy image's type: from the extension, any case; none for a name without one or a type a page does not take",
   ["a.PNG", "b.jpeg", "/d/c.svg", "/d.x/png", "notes.tiff", ""].map(Menu.imageMime),
   ["image/png", "image/jpeg", "image/svg+xml", "", "", ""]);

// --- kdeconnect-cli ------------------------------------------------------------------
eq("devices: id, then the name with its spaces", Menu.devices("a1b2_c3 Pixel 8\n\n  d4 Tab S9  \n"), [phone, { "id": "d4", "name": "Tab S9" }]);
eq("a device with no name keeps its id", Menu.devices("e5\n"), [{ "id": "e5", "name": "e5" }]);
eq("no device", Menu.devices(""), []);
eq("a file, the = form", Menu.share("a1", "/home/u/-x.png"), ["kdeconnect-cli", "--device=a1", "--share=/home/u/-x.png"]);
eq("a text that looks like an option stays a value", Menu.shareText("a1", "--help"), ["kdeconnect-cli", "--device=a1", "--share-text=--help"]);

// --- "Apply to all…" of the ticked rows: the shared actions, greyed with Install as a row's ------
const all = (kinds, has) => Menu.batch(kinds, { "clouds": { "choices": [], "note": "" }, "lacks": (a, c) => kinds.map(k => Cat.lacks(k, a, c, has)).find(n => n) ?? null, "installing": "" });
eq("two pictures: the shared actions, then the packages a greyed one needs", tree(all(["image", "image"], t => t === "ffmpeg")),
   [["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Shrink", "Cloud", "Clean metadata", "Resize", "Ready to share", "|", "install", "install"]);
eq("Ready to share greys without exiftool or rclone; the others stay", flat(all(["image"], t => t === "ffmpeg")).filter(e => e.id === "act" && e.enabled === false).map(e => e.label),
   ["Cloud", "Clean metadata", "Ready to share"]);
eq("its installs once each, in the order of the actions: rclone (Cloud), then exiftool", all(["image"], t => t === "ffmpeg").filter(e => e.id === "install").map(e => e.pkg), ["rclone", "perl-Image-ExifTool"]);
eq("nothing shared: an empty menu", all(["image", "text"], () => true), []);

// --- a new file's card on the Island -------------------------------------------------
const none = { "choices": [], "note": "" };
const card = (kind, buttons, on) => tree(Menu.cardEntries({ "kind": kind, "buttons": buttons }, Object.assign({ "clouds": none, "devices": [] }, on)));
eq("a recording's dots: Rename first, the plain verb its buttons lack, its Shelf actions with their choices",
   card("video", ["open", "copy", "keep", "trash", "more"]),
   ["rename", "reveal", "|", ["To GIF", ["To GIF 480 px", "To GIF 320 px", "To GIF 720 px"]], ["Shrink", ["Shrink Smaller files", "Shrink Balanced", "Shrink Better quality"]], ["Audio", ["Audio MP3", "Audio FLAC", "Audio OGG", "Audio WAV", "Audio M4A", "Audio Opus"]], "Cloud"]);
eq("a screenshot's: Show in folder, then Convert, Text, Shrink, Cloud and the menu-only ones",
   card("image", ["copy", "keep", "open", "trash", "more"]),
   ["rename", "reveal", "|", ["Convert", ["Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF"]], "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "Ready to share", "Print"]);
eq("a PDF's: Copy, since its buttons are Open, Show in folder and Keep; never Merge (it needs other PDFs)",
   card("pdf", ["open", "reveal", "keep", "trash", "more"]),
   ["rename", "copy", "|", "Shrink", ["To images", ["To images PNG", "To images JPG"]], "Text", "Cloud", "Clean metadata", ["Extract pages", ["Extract pages First page", "Extract pages Last page", "Extract pages Odd pages", "Extract pages Even pages"]], "Print"]);
eq("any other file: its Open tile would say Open twice", card("file", ["open", "reveal", "keep", "trash", "more"]), ["rename", "copy", "|", ["Checksum", ["Checksum SHA-256", "Checksum SHA-1", "Checksum MD5"]], "ZIP", "Cloud"]);
const flatCard = (kind, on) => flat(Menu.cardEntries({ "kind": kind, "buttons": ["open", "copy", "keep", "trash", "more"] }, Object.assign({ "clouds": none, "devices": [] }, on)));
eq("no entry is the bin's, nor one of the buttons'", ["video", "image", "pdf", "file", "archive", "audio"].every(k => flatCard(k, {}).every(e => !["trash", "erase", "delete", "keep", "open", "copy", "more"].includes(e.id))), true);
eq("one device: Send to it; two: a submenu; none: no entry", [card("file", [], { "devices": [phone] }).slice(-2), card("file", [], { "devices": [phone, { "id": "t", "name": "Tab" }] }).slice(-2), flatCard("file", {}).some(e => e.id === "send")], [["|", "send"], ["|", ["Send to", ["send", "send"]]], false]);
eq("several accounts: Cloud is a submenu of them; no rclone: its fixes are its choices", [card("file", [], { "clouds": { "choices": ["proton", "drive"], "note": "" } }).find(e => Array.isArray(e) && e[0] === "Cloud"), card("file", [], { "clouds": { "choices": ["Install rclone", "Set up in a terminal"], "note": "x" } }).find(e => Array.isArray(e) && e[0] === "Cloud")], [["Cloud", ["Cloud proton", "Cloud drive"]], ["Cloud", ["Cloud Install rclone", "Cloud Set up in a terminal"]]]);
const lackingCard = flatCard("video", { "lacks": (a, c) => Cat.lacks("video", a, c, () => false), "installing": "" });
eq("a tool missing: its actions greyed, one Install entry for its package", [lackingCard.filter(e => e.id === "act" && e.enabled === false).length > 0, lackingCard.filter(e => e.id === "install").map(e => e.pkg)], [true, ["ffmpeg-free", "rclone"]]);

// A place's row or a column's entry: a file manager's menu
const place = (row, on) => tree(Menu.placeEntries(row, Object.assign({ "apps": [{ "name": "Viewer", "icon": "v" }], "devices": [] }, on)));
eq("a file of this computer: open, show, open with, copy, path, keep, rename, Trash", place({ "kind": "pdf", "rename": true, "trash": true }), ["open", "reveal", ["Open with", ["with"]], "|", "copyfile", "copy path", "keep", "rename", "|", "trash"]);
eq("what it shares with the shelf's menu has the shelf's words and icons", (() => {
    const shelf = Menu.entries({ "kind": "pdf", "name": "a.pdf" }, { "shelf": true, "own": true, "apps": [] });
    const here = Menu.placeEntries({ "kind": "pdf", "rename": true, "trash": true }, { "apps": [], "devices": [] });
    const said = (list, id) => list.filter(e => e.id === id || e.key === id).map(e => [e.icon, e.label])[0];
    return ["rename", "reveal", "with", "trash"].map(id => JSON.stringify(said(here, id)) === JSON.stringify(said(shelf, id)));
})(), [true, true, true, true]);
eq("a folder: no Open with; a phone gets no folder", place({ "kind": "folder", "folder": true }, { "devices": [phone] }), ["open", "reveal", "|", "copyfile", "copy path", "keep"]);
eq("a file with a phone near: Send to it", place({ "kind": "pdf" }, { "devices": [phone] }).slice(-2), ["|", "send"]);
const drive = Menu.placeEntries({ "kind": "pdf", "online": true, "trash": true, "drive": true }, { "apps": [], "devices": [phone] });
eq("on the drive only: what needs its path is greyed, nothing is sent, the Trash is a delete there", [drive.filter(e => e.enabled === false).map(e => e.id === "sub" ? e.key : e.id + (e.what ? " " + e.what : "")), drive.some(e => e.id === "send"), drive[drive.length - 1].label], [["reveal", "with", "copy path"], false, "Delete from the drive…"]);
eq("Keep greyed where nothing can come down (a column's entry on the drive only)", Menu.placeEntries({ "kind": "pdf", "online": true, "keep": false }, { "apps": [], "devices": [] }).find(e => e.id === "keep").enabled, false);
eq("a folder on the drive only: its copy waits too (it never comes down for a copy)", Menu.placeEntries({ "kind": "folder", "folder": true, "online": true }, { "apps": [], "devices": [] }).find(e => e.id === "copyfile").enabled, false);
eq("the QR code's menu: its picture copied, saved, put on the shelf; its text copied, a link opened; no device, no Send",
   [tree(Menu.qrEntries("https://duck.ai", [])), tree(Menu.qrEntries("made up words", [])), tree(Menu.qrEntries("", undefined))],
   [["qrimage", "qrsave", "qrtext", "qrlink", "qrshelf"], ["qrimage", "qrsave", "qrtext", "qrshelf"], ["qrimage", "qrsave", "qrtext", "qrshelf"]]);
eq("a device reachable: Send to it after a line; two: a submenu", [tree(Menu.qrEntries("x", [phone])).slice(-2), tree(Menu.qrEntries("x", [phone, { "id": "t", "name": "Tab" }])).slice(-2)], [["|", "send"], ["|", ["Send to", ["send", "send"]]]]);

done();
