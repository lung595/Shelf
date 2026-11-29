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
const Index = load("settings/SettingsIndex.js");

const shown = new Set();
for (const file of ["ShelfDaemon.qml", "ShelfSettings.qml", ...listDir("ui"), ...listDir("store"), ...listDir("run"), ...listDir("settings")])
    for (const m of read(file).matchAll(/I18n\.trFor\("shelf", "((?:[^"\\]|\\.)*)"\)/g))
        shown.add(JSON.parse('"' + m[1] + '"'));
// Marked with tr() in Actions.js: pill texts, kind names, captions of the real rows
for (const m of read("core/Actions.js").matchAll(/\btr\("((?:[^"\\]|\\.)*)"\)/g))
    shown.add(JSON.parse('"' + m[1] + '"'));
// Read through a variable by the face and the daemon: labels, running labels, results, captions, badges
for (const kind in Actions.quick)
    for (const action of Actions.actions(kind))
        [action.label, action.run, action.done].filter(s => s !== "").forEach(s => shown.add(s));
for (const kind in Actions.stats)
    Actions.stats[kind].forEach(figure => shown.add(figure[1]));
for (const kind in Actions.badge)
    shown.add(Actions.badge[kind][0]);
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

const fr = JSON.parse(read("translations/fr.json"));
eq("every shown string has its French entry", [...shown].filter(s => !fr[s]?.[s]).sort(), []);
eq("no French entry is left over", Object.keys(fr).filter(k => !shown.has(k)).sort(), []);
eq("the face found its strings", shown.size > 50, true);

done();
