// core/Palette.js (proto): which commands a row or the ticked rows get, and which ones a typed
// word keeps, best first. Run from the plugin root: gjs tests/palette.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Palette = load("Palette.js");
const fr = { "Move to %1": "Déplacer vers %1", "Copy to %1": "Copier vers %1", "Downloads": "Téléchargements", "Share with Proton Drive": "Partager avec Proton Drive" };
const label = c => (fr[c.label] ?? c.label).replace("%1", fr[c.arg] ?? c.arg ?? "");
const said = c => label(c) + " " + c.text + " " + c.group;
const image = { shelf: true, file: true, kind: "image", count: 0, pdf: true, phone: "Pixel 8" };
const labels = (s, scope, query) => Palette.find(Palette.commands(s), scope, query, said).map(label);

eq("accents and case do not count", [Palette.score("Téléchargements", "telech"), Palette.score("Proton Drive", "DRIVE"), Palette.score("Proton", "x")], [0, 1, -1]);
eq("every typed word must be there", [Palette.score("Déplacer vers Proton Drive", "dep pro"), Palette.score("Déplacer vers Proton Drive", "dep usb")], [1, -1]);
eq("\"pro\": Move to Proton Drive first, as the user asked", labels(image, "", "pro")[0], "Déplacer vers Proton Drive");
eq("Ctrl+M: only the places to move to, Proton Drive first, a picked folder last", [labels(image, "move", "").length, labels(image, "move", "")[0], labels(image, "move", "").pop()], [7, "Déplacer vers Proton Drive", "Déplacer vers another folder…"]);
eq("one row: nothing to group", Palette.commands(image).some(c => c.id === "group"), false);
eq("three ticked files: grouped three ways, no picture action", [Palette.commands(Object.assign({}, image, { count: 3 })).filter(c => c.id === "group").length, Palette.commands(Object.assign({}, image, { count: 3 })).some(c => c.id === "image")], [3, false]);
eq("ticked files that are not all PDFs or pictures: no merged PDF", Palette.commands(Object.assign({}, image, { count: 2, pdf: false })).filter(c => c.id === "group").length, 2);
eq("a clipboard text: no move, no cut, no share", Palette.commands({ shelf: false, file: false, kind: "text", count: 0, pdf: false, phone: "" }).map(c => c.id).filter(id => id !== "key"), []);
eq("no phone reachable: no send, and Share's tile has no phone", [Palette.commands(Object.assign({}, image, { phone: "" })).some(c => c.icon === "phonelink"), Palette.families({ kind: "pdf", count: 0, places: [], phone: "" }).share.choices], [false, ["Proton", "E-mail", "QR code"]]);
eq("the families: Picture for a picture alone, Group for ticked rows", [Object.keys(Palette.families({ kind: "image", count: 0, places: [], phone: "" })), Object.keys(Palette.families({ kind: "pdf", count: 3, places: [], phone: "" }))], [["move", "share", "image"], ["move", "share", "group"]]);
// proto(dragux): the drop map
const own = [{ icon: "transform", label: "Convert", choices: ["WebP", "JPG"] }, { icon: "compress", label: "Shrink", choices: [] }];
const one = Palette.map({ kind: "image", count: 0, pdf: true, phone: "", places: ["Proton Drive", "Downloads", "Documents", "SanDisk Ultra"], own, most: 2 });
eq("the drop map of one picture: its actions, Picture, Move to, Copy to, Share, always in that order", one.map(f => f.id), ["own", "image", "move", "copyto", "share"]);
eq("the kind's actions lie flat: one choice per format, then the actions without choices", one[0].choices.map(c => [c.label, c.act.label, c.choice]), [["WebP", "Convert", "WebP"], ["JPG", "Convert", "JPG"], ["Shrink", "Shrink", ""]]);
eq("Move to and Copy to offer the same places, the first ones then Other…, each with its icon", [one[2].choices.map(c => c.label), one[3].choices.map(c => c.icon), one[2].choices[2].pick], [["Proton Drive", "Downloads", "Other…"], ["cloud", "download", "folder_open"], true]);
eq("several rows: Group takes Picture's place, and no action of the kind when they share none", Palette.map({ kind: "image", count: 2, pdf: true, phone: "", places: [], own: [] }).map(f => f.id), ["group", "move", "copyto", "share"]);
done();
