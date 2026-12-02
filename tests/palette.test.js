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
const labels = (s, scope, query) => Palette.find(Palette.commands(s), scope, query, said).map(label);

eq("accents and case do not count", [Palette.score("Téléchargements", "telech"), Palette.score("Proton Drive", "DRIVE"), Palette.score("Proton", "x")], [0, 1, -1]);
eq("every typed word must be there", [Palette.score("Déplacer vers Proton Drive", "dep pro"), Palette.score("Déplacer vers Proton Drive", "dep usb")], [1, -1]);
eq("Ctrl+M: each place to move to, the first with the key, a picked folder last", [labels(image, "move", ""), Palette.commands(image).find(c => c.id === "move").keys], [["Déplacer vers Téléchargements", "Déplacer vers Proton", "Déplacer vers another folder…"], "Ctrl+M"]);
eq("\"pro\" finds the move to Proton first", labels(image, "", "dep pro")[0], "Déplacer vers Proton");
eq("the row menu: an app, a submenu's choice, a device; never pin nor a greyed choice", Palette.fromMenu(menu).map(c => [c.group, c.choice, c.arg, c.plain]), [["Open with", "", undefined, true], ["Actions", "JPG", undefined, false], ["Share", "", "Pixel 8", false], ["File", "", undefined, false]]);
eq("the Trash stays marked as a danger", Palette.fromMenu(menu).pop().danger, true);
eq("a clipboard text: no move or copy to; private mode and the queue", Palette.commands(at({ shelf: false, file: false, kind: "text", places: [], menu: [] })).filter(c => c.id !== "key" && c.id !== "copy").map(c => c.what), ["private", "queue", "clear", "settings"]);
eq("no row: only the panel's own", Palette.commands(at({ kind: "", file: false, places: [], menu: [] })).map(c => c.id), ["do", "do"]);
eq("a sent file copies its link again; ticked rows do not", [Palette.commands(at({ link: "proton" })).some(c => c.id === "link"), Palette.commands(at({ link: "proton", many: true })).some(c => c.id === "link")], [true, false]);
eq("unscoped: the file's own actions come before Move to and Copy to", Palette.commands(image).map(c => c.id).slice(0, 6), ["menu", "menu", "menu", "menu", "move", "move"]);
const clip = Palette.commands(at({ shelf: false, file: false, kind: "text", places: [], menu: [] }));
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
done();
