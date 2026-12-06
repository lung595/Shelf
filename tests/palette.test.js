// core/Palette.js: which commands a row, the ticked rows or the panel get, and which ones a typed
// word keeps, best first. Run from the plugin root: gjs tests/palette.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Palette = load("Palette.js");
const fr = { "Move to %1": "Déplacer vers %1", "Copy to %1": "Copier vers %1", "Downloads": "Téléchargements" };
const label = c => c.choice ? c.label + " › " + c.choice : (fr[c.label] ?? c.label).replace("%1", c.place ? c.arg : fr[c.arg] ?? c.arg ?? "");
const said = c => label(c) + " " + c.text + " " + c.group;
const places = [{ key: "downloads", name: "Téléchargements", icon: "download", dir: "/d" }, { key: "cloud:proton", name: "Proton", icon: "cloud", cloud: true, remote: "proton" }];
const menu = [
    { id: "with", label: "Firefox", icon: "web" },
    { id: "sub", label: "Convert", items: [{ id: "act", label: "Convert", text: "JPG", icon: "image" }, { id: "act", label: "Convert", text: "WebP", icon: "image", enabled: false }] },
    { id: "send", label: "Send to %1", device: { name: "Pixel 8" }, icon: "phonelink" },
    { id: "pin", label: "Pin" },
    { id: "trash", label: "Move to Trash", danger: true }
];
const image = { shelf: true, file: true, many: false, kind: "image", places, menu, link: "", usb: "", priv: false, queue: false };
const at = more => Object.assign({}, image, more);
const clip0 = () => Palette.commands(at({ shelf: false, file: false, kind: "text", places: [], menu: [] }));
const labels = (s, scope, query) => Palette.find(Palette.commands(s), scope, query, said).map(label);

eq("accents and case do not count", [Palette.score("Téléchargements", "telech"), Palette.score("Proton Drive", "DRIVE"), Palette.score("Proton", "x")], [0, 1, -1]);
eq("every typed word must be there", [Palette.score("Déplacer vers Proton Drive", "dep pro"), Palette.score("Déplacer vers Proton Drive", "dep usb")], [1, -1]);
eq("Ctrl+M: each place to move to, the first with the key, a picked folder last", [labels(image, "move", ""), Palette.commands(image).find(c => c.id === "move").keys], [["Déplacer vers Téléchargements", "Déplacer vers Proton", "Déplacer vers another folder…"], "Ctrl+M"]);
eq("\"pro\" finds the move to Proton first", labels(image, "", "dep pro")[0], "Déplacer vers Proton");
eq("the row menu: an app, a submenu's choice, a device; never pin nor a greyed choice", Palette.fromMenu(menu).map(c => [c.group, c.choice, c.arg, c.plain]), [["Open with", "", undefined, true], ["Actions", "JPG", undefined, false], ["Share", "", "Pixel 8", false], ["File", "", undefined, false]]);
eq("the row menu's Translate is a command of the row", Palette.fromMenu([{ "id": "translate", "icon": "translate", "label": "Translate" }]).map(c => [c.id, c.group, c.label, c.entry.id]), [["menu", "Row", "Translate", "translate"]]);
eq("the Trash stays marked as a danger", Palette.fromMenu(menu).pop().danger, true);
eq("a clipboard text: no move or copy to; private mode and the queue", Palette.commands(at({ shelf: false, file: false, kind: "text", places: [], menu: [] })).filter(c => c.id !== "key" && c.id !== "copy").map(c => c.what), ["private", "queue", "clear", "settings"]);
eq("a QR code shown: its menu's entries, a device's inside a submenu too, under QR code", Palette.commands(at({ shelf: false, file: false, kind: "link", places: [], menu: [], qr: [{ id: "qrimage", icon: "image", label: "Copy image" }, { id: "", label: "" }, { id: "sub", label: "Send to", items: [{ id: "send", icon: "phonelink", label: "Send to %1", device: { name: "Pixel 8" } }] }] })).filter(c => c.id === "qr").map(c => [c.group, label(c), c.entry.id]), [["QR code", "Copy image", "qrimage"], ["QR code", "Send to Pixel 8", "send"]]);
eq("no row: only the panel's own", Palette.commands(at({ kind: "", file: false, places: [], menu: [] })).map(c => c.id), ["do", "do"]);
eq("a video the pane can play: Play or pause, with its key; nothing for another row", [Palette.commands(at({ kind: "video", video: true })).filter(c => c.label === "Play or pause").map(c => [c.id, c.keys]), Palette.commands(image).some(c => c.label === "Play or pause")],
   [[["key", "Shift+Space"]], false]);
eq("a sent file copies its link again; ticked rows do not", [Palette.commands(at({ link: "proton" })).some(c => c.id === "link"), Palette.commands(at({ link: "proton", many: true })).some(c => c.id === "link")], [true, false]);
eq("unscoped: the keys first, then the file's own actions, then Move to and Copy to", [...new Set(Palette.commands(image).map(c => c.id))], ["copy", "key", "menu", "scope", "move", "copyto", "do"]);
eq("nothing typed: one Move to… and one Copy to… line with their keys, each opening its list, no place", Palette.find(Palette.commands(image), "", "", said).filter(c => c.id === "scope" || c.id === "move" || c.id === "copyto").map(c => [c.label, c.what, c.keys]),
   [["Move to…", "move", "Ctrl+M"], ["Copy to…", "copyto", "Ctrl+Shift+M"]]);
const fam = [{ id: "sub", label: "Open with", items: [{ id: "with", label: "Firefox", icon: "web" }, { id: "with", label: "GIMP", icon: "brush" }] }, { id: "save", label: "Save a copy…", icon: "save" }];
eq("a family of several is one Open with… line while nothing is typed; a lone entry stays", labels(at({ menu: fam }), "", "").filter(l => /Firefox|GIMP|Open with|Save/.test(l)), ["Open with…", "Save a copy…"]);
eq("that line opens the family alone; a typed word finds its entries", [labels(at({ menu: fam }), "Open with", ""), labels(at({ menu: fam }), "", "gimp")], [["Firefox", "GIMP"], ["GIMP"]]);
eq("Ctrl+M's list has the places, not its own Move to… line", labels(image, "move", "").includes("Move to…"), false);
const pathMenu = [{ id: "sub", label: "Copy as", items: [{ id: "copy", label: "Copy path", icon: "route" }, { id: "copy", label: "Copy name", icon: "label" }] }];
eq("Copy path comes once, with its key; Copy name stays in Copy as", Palette.commands(at({ menu: pathMenu })).filter(c => c.label === "Copy path" || c.label === "Copy name").map(c => [c.id, c.keys]), [["key", "Ctrl+Alt+C"], ["menu", ""]]);
// The sections (Palette.sectioned): the row's, the panel's, then the dangerous ones, apart
const sec = list => Palette.sectioned(list).map(c => Palette.section(c) + ":" + (c.what ?? label(c)));
eq("sections: the row's, the panel's, then Remove, the Trash, Format and the clear last", sec(Palette.commands(at({ usb: "KEY", format: true }))).filter(s => !s.startsWith("item:")),
   ["panel:eject", "panel:settings", "danger:Remove", "danger:Move to Trash", "danger:format", "danger:clear"]);
eq("a search keeps its best first inside each section, and drops the empty ones", sec(Palette.find(Palette.commands(at({ usb: "KEY" })), "", "e", said)).map(s => s.split(":")[0]).filter((s, i, a) => s !== a[i - 1]), ["item", "panel", "danger"]);
eq("a search found nothing of the panel: no panel section", sec(Palette.find(Palette.commands(image), "", "rename", said)), ["item:Rename"]);
eq("the clipboard's Clear N matching sits with the full clear, in Danger", sec(Palette.withMatching(clip0(), 3)).filter(s => !s.startsWith("item:")), ["panel:private", "panel:queue", "panel:settings", "danger:Remove", "danger:clearMatching", "danger:clear"]);
const clip = clip0();
eq("a clipboard search offers Clear N matching just before the full clear; none for no match", [Palette.withMatching(clip, 3).filter(c => c.id === "do").map(c => [c.what, c.arg]), Palette.withMatching(clip, 0)],
   [[["private", undefined], ["queue", undefined], ["clearMatching", "3"], ["clear", undefined], ["settings", undefined]], clip]);
eq("a plugged drive can be ejected", Palette.commands(at({ usb: "KEY" })).find(c => c.what === "eject").arg, "KEY");
eq("a blank or locked drive has no Eject, and still its Format", [Palette.commands(at({ usb: "KEY", bare: true, format: true })).filter(c => c.what === "eject" || c.what === "format").map(c => c.what)], [["format"]]);
const formats = s => Palette.commands(at(s)).filter(c => c.what === "format").map(c => [c.label, c.arg, c.danger]);
eq("Format only for the drive browsed or under the keys, never without a drive", [formats({ usb: "KEY" }), formats({ usb: "KEY", format: true }), formats({ usb: "", format: true })], [[], [["Format %1…", "KEY", true]], []]);
eq("ticked rows: one Remove for all, no Rename", [labels(at({ many: true }), "", "").includes("Remove these items"), labels(at({ many: true }), "", "").includes("Rename")], [true, false]);
// The drop pane (Palette.choices, Palette.map)
const convert = { label: "Convert", icon: "transform", choices: ["WebP", "PNG", "AVIF"] };
const text = { label: "Text", icon: "document_scanner", choices: [] };
eq("each action and choice once, the one used last first", Palette.choices([convert, text], a => a === convert ? "AVIF" : "").map(c => [c.label, c.choice]), [["AVIF", "AVIF"], ["WebP", "WebP"], ["PNG", "PNG"], ["Text", ""]]);
const own = Palette.choices([text], null);
const pane = more => Palette.map(Object.assign({ own, image: own, share: own, places, most: 1 }, more));
eq("a picture: Actions, Image, Send to; the first places, where it is shared, then Other…", [pane({}).map(f => f.id), pane({}).find(f => f.id === "send").choices.map(c => c.label), pane({}).find(f => f.id === "send").verbs], [["own", "image", "send"], ["Téléchargements", "Text", "Other…"], true]);
eq("no places: Send to is only where it is shared, with no Copy | Move", [pane({ places: null }).find(f => f.id === "send").choices.map(c => c.label), pane({ places: null }).find(f => f.id === "send").verbs], [["Text"], undefined]);
eq("another kind's extras are named More", pane({ more: true })[1].label, "More");
eq("several rows: Group in Image's place; no places, no Move to; an empty family is left out", pane({ group: [{ label: "ZIP", stack: "zip" }], places: null, share: [] }).map(f => f.id), ["own", "group"]);
// In a place Ctrl+S puts the row on the shelf; its menu's Trash and Send to come with it
const placed = Palette.commands(at({ browse: true, file: false, places: [], menu: [{ "id": "send", "icon": "phonelink", "label": "Send to %1", "device": { "name": "Pixel" } }, { "id": "trash", "icon": "delete", "label": "Delete from the drive…", "danger": true }] }));
eq("in a place: Ctrl+S keeps, its menu's Send to and delete are there", [placed.find(c => c.keys === "Ctrl+S").label, placed.filter(c => c.id === "menu").map(c => c.entry.id)], ["Keep on the shelf", ["send", "trash"]]);
done();
