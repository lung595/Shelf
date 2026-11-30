// Menu.js: what the overflow menu offers on each tab and kind (the clipboard's subset, the
// shelf's file entries, the menu-only actions), when the pane's QR code stands in for the
// devices (a secret's own menu only), and the kdeconnect-cli lines.
// Run from the plugin root: gjs tests/menu.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Menu = load("Menu.js");

const phone = { "id": "a1b2_c3", "name": "Pixel 8" };
const ids = (row, on) => Menu.entries(row, on).map(e => e.id === "act" ? e.label + (e.choice ? " " + e.choice : "") : e.id || "|");
const shelf = { "shelf": true, "real": false, "devices": [] };
const clip = { "shelf": false, "real": true, "devices": [] };

// --- the clipboard tab -------------------------------------------------------------
eq("a clipboard text: pin, sensitive, its actions one line per choice, the pane's QR code, delete", ids({ "kind": "text", "pinned": false }, clip),
   ["pin", "sensitive", "|", "Plain text", "Case abc", "Case ABC", "Case Abc", "Trim", "Sort lines", "Encode URL", "Encode Base64", "|", "qr", "|", "delete"]);
eq("a colour reaches each of its formats", ids({ "kind": "color" }, clip).filter(id => id.startsWith("Convert")), ["Convert RGB", "Convert HSL", "Convert HEX"]);
eq("a device reachable: send to it, the kind's own QR code comes back", ids({ "kind": "link", "pinned": true }, Object.assign({}, clip, { "devices": [phone] })),
   ["pin", "rename", "sensitive", "|", "Open", "Clean", "QR code", "|", "send", "|", "delete"]);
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
eq("a clipboard picture: no text action, no QR code", ids({ "kind": "image", "pinned": false }, clip), ["pin", "|", "delete"]);
eq("the clipboard deletes", Menu.entries({ "kind": "text" }, clip).pop().label, "Delete");

// --- the shelf tab -------------------------------------------------------------------
eq("a shelf picture: save, rename, show, its tiles, the menu-only ones", ids({ "kind": "image", "pinned": false }, shelf),
   ["pin", "save", "rename", "reveal", "|", "Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF", "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "|", "delete"]);
eq("a shelf PDF: no Merge (the stack does it)", ids({ "kind": "pdf" }, shelf).filter(id => id.startsWith("Merge")), []);
eq("a shelf document: one Pandoc entry per format", ids({ "kind": "doc" }, shelf).filter(id => id.startsWith("Pandoc")), ["Pandoc MD", "Pandoc HTML", "Pandoc DOCX"]);
eq("a menu-only action is the Catalogue's, with its choice label", Menu.entries({ "kind": "doc" }, shelf).find(e => e.label === "Pandoc").action.id, "pandoc");
eq("a folder: no save", ids({ "kind": "folder" }, shelf).includes("save"), false);
eq("a dropped text: rename, sensitive, the QR code", ids({ "kind": "text" }, shelf).filter(id => ["rename", "sensitive", "qr", "save", "reveal"].includes(id)), ["rename", "sensitive", "qr"]);
eq("a shelf file to a device", ids({ "kind": "video" }, Object.assign({}, shelf, { "devices": [phone, { "id": "b", "name": "Tab" }] })).filter(id => id === "send").length, 2);
eq("the send entry carries its device", Menu.entries({ "kind": "video" }, Object.assign({}, shelf, { "devices": [phone] })).find(e => e.id === "send").device, phone);
eq("a shelf file without a device: no QR code", ids({ "kind": "video" }, shelf).includes("qr"), false);
eq("the shelf removes, in red", [Menu.entries({ "kind": "file" }, shelf).pop().label, Menu.entries({ "kind": "file" }, shelf).pop().danger], ["Remove from the shelf", true]);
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
const greyed = (kind, on) => Menu.entries({ "kind": kind }, on).filter(e => e.enabled === false).map(e => e.id === "act" ? e.label : e.label + " " + e.pkg);
eq("an image without ffmpeg or tesseract: those greyed, then their packages", [ids({ "kind": "image" }, lacking("image", only7z)).slice(4), greyed("image", lacking("image", only7z))],
   [["|", "Convert WebP", "Convert PNG", "Convert JPG", "Convert AVIF", "Text", "Shrink", "Cloud", "Clean metadata", "Resize", "|", "install", "install", "install", "|", "delete"], ["Convert", "Convert", "Convert", "Convert", "Text", "Shrink", "Clean metadata", "Resize"]]);
eq("the install entries name their packages, once each", Menu.entries({ "kind": "image" }, lacking("image", only7z)).filter(e => e.id === "install").map(e => [e.label, e.pkg, e.enabled]),
   [["Install %1", "ffmpeg-free", true], ["Install %1", "tesseract", true], ["Install %1", "perl-Image-ExifTool", true]]);
eq("while one installs: it says so, no other install starts", Menu.entries({ "kind": "image" }, lacking("image", only7z, "tesseract")).filter(e => e.id === "install").map(e => [e.label, e.pkg, e.enabled, e.icon]),
   [["Install %1", "ffmpeg-free", false, "download"], ["Installing %1…", "tesseract", false, "downloading"], ["Install %1", "perl-Image-ExifTool", false, "download"]]);
eq("everything there: nothing greyed, no install", [greyed("archive", lacking("archive", () => true)), ids({ "kind": "archive" }, lacking("archive", () => true)).includes("install")], [[], false]);
eq("no lacks given (the clipboard tab): nothing greyed", greyed("text", clip), []);

// --- kdeconnect-cli ------------------------------------------------------------------
eq("devices: id, then the name with its spaces", Menu.devices("a1b2_c3 Pixel 8\n\n  d4 Tab S9  \n"), [phone, { "id": "d4", "name": "Tab S9" }]);
eq("a device with no name keeps its id", Menu.devices("e5\n"), [{ "id": "e5", "name": "e5" }]);
eq("no device", Menu.devices(""), []);
eq("a file, the = form", Menu.share("a1", "/home/u/-x.png"), ["kdeconnect-cli", "--device=a1", "--share=/home/u/-x.png"]);
eq("a text that looks like an option stays a value", Menu.shareText("a1", "--help"), ["kdeconnect-cli", "--device=a1", "--share-text=--help"]);

done();
