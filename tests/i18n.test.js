// translations/fr.json against the strings the plugin shows: every literal
// I18n.trFor("shelf", ...) in the QML files and every word of Actions.js's tables
// has its French entry, and no entry is left over. A missing one would fall back to
// DMS's own table, and could change the user's wording.
// Run from the plugin root: gjs tests/i18n.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const read = path => new TextDecoder().decode(GLib.file_get_contents(root + "/" + path)[1]);
const Actions = load("Actions.js");
const Cloud = load("Cloud.js");
const Catalogue = load("Catalogue.js");
const Index = load("settings/SettingsIndex.js");

const shown = new Set();
for (const file of ["ShelfDaemon.qml", "Ipc.qml", "ShelfSettings.qml", ...listDir("ui"), ...listDir("ui/peek"), ...listDir("store"), ...listDir("run"), ...listDir("settings"), ...listDir("window")])
    for (const m of read(file).matchAll(/I18n\.trFor\("shelf", "((?:[^"\\]|\\.)*)"\)/g))
        shown.add(JSON.parse('"' + m[1] + '"'));
const literal = new Set(shown);
// Marked with tr(): Actions.js's pill texts, kind names and captions; the stack's actions; the queue's counter; the row menu;
// the code view's JSON errors; the action card; the key hints and the F1 sheet; Flash to USB's reasons and errors;
// the places' tiles and notes; Format…'s reasons, steps and errors; the translator's language names and install steps; the scripts Live Text reads; the audio sheet's units
for (const file of ["core/Actions.js", "core/Stack.js", "core/Queue.js", "core/Menu.js", "core/Code.js", "core/Details.js", "core/Help.js", "core/Flash.js", "core/Places.js", "core/Palette.js", "core/Format.js", "core/Translate.js", "core/Ocr.js", "core/peek/Audio.js"])
    for (const m of read(file).matchAll(/\btr\("((?:[^"\\]|\\.)*)"\)/g))
        shown.add(JSON.parse('"' + m[1] + '"'));
// Read through a variable by the face and the daemon: labels, running labels, results, captions, badges
for (const kind in Actions.quick)
    for (const action of Actions.actions(kind))
        [action.label, action.run, action.done].filter(s => s !== "").forEach(s => shown.add(s));
// The menu-only actions (Catalogue.js), shown by the row menu and on the running row; Merge is
// left to the stack ("Merge PDFs")
for (const kind in Catalogue.extra)
    Catalogue.menu(kind).filter(action => action.id !== "merge").forEach(action => shown.add(action.label));
// Choices in words, which the row menu translates (a format's name stays as it is)
Catalogue.menu("pdf").find(action => action.id === "pages").choices.forEach(c => shown.add(c.label));
Catalogue.tiles("video").find(action => action.id === "shrink").choices.forEach(c => shown.add(c.label));
for (const kind in Actions.stats)
    Actions.stats[kind].forEach(figure => shown.add(figure[1]));
for (const kind in Actions.badge)
    shown.add(Actions.badge[kind][0]);
// A held secret's label, shown as its pill: Detect's names, and Secrets.qml's own when none fits
for (const m of read("core/Detect.js").matchAll(/^\s*\["\w+", "([^"]+)", \/|label: "([^"]+)"/gm))
    shown.add(m[1] ?? m[2]);
for (const m of read("store/Secrets.qml").matchAll(/hit\.label : "([^"]+)"/g))
    shown.add(m[1]);
// run/Cloud.qml translates the cloud's choice labels and failure sentences through a variable
Object.values(Cloud.labels).concat(Object.values(Cloud.errors)).forEach(s => shown.add(s));
// The settings page reads its words from its index through a variable: names, labels, help lines, tool uses
Index.CATEGORIES.forEach(c => [c.name, c.help].forEach(s => shown.add(s)));
Index.ENTRIES.forEach(e => [e.label, e.help].forEach(s => shown.add(s)));
Object.values(Index.TOOL_USES).forEach(s => shown.add(s));

function listDir(sub) {
    const dir = GLib.Dir.open(root + "/" + sub, 0);
    const names = [];
    for (let name; (name = dir.read_name()) !== null;)
        if (name.endsWith(".qml"))
            names.push(sub + "/" + name);
    return names;
}

// Every string read through a variable is written in i18n/Strings.qml as a literal
// I18n.trFor("shelf", ...), the only form DMS's extraction finds; and nothing else is
const listed = new Set([...read("i18n/Strings.qml").matchAll(/I18n\.trFor\("shelf", "((?:[^"\\]|\\.)*)"\)/g)].map(m => JSON.parse('"' + m[1] + '"')));
eq("every string read through a variable is in i18n/Strings.qml", [...shown].filter(s => !literal.has(s) && !listed.has(s)).sort(), []);
eq("i18n/Strings.qml holds no other string", [...listed].filter(s => !shown.has(s) || literal.has(s)).sort(), []);

const fr = JSON.parse(read("translations/fr.json"));
eq("every shown string has its French entry", [...shown].filter(s => !fr[s]?.[s]).sort(), []);
eq("no French entry is left over", Object.keys(fr).filter(k => !shown.has(k)).sort(), []);
eq("the face found its strings", shown.size > 50, true);

done();
