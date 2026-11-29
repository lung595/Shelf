// core/Watch.js: the wl-paste command lines (content never in argv, types only from the watcher),
// the hint line, and the restart backoff of store/Watch.qml.
// Run from the plugin root: gjs tests/watch.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;
const Watch = load("Watch.js");

eq("the watcher lists types on each change", Watch.watchArgv(false), ["wl-paste", "--watch", "wl-paste", "--list-types"]);
eq("the primary watcher lists the primary's types", Watch.watchArgv(true),
    ["wl-paste", "--primary", "--watch", "wl-paste", "--primary", "--list-types"]);
eq("the read asks for text without a newline", Watch.readArgv(false), ["wl-paste", "--no-newline", "--type", "text"]);
eq("the primary read", Watch.readArgv(true), ["wl-paste", "--primary", "--no-newline", "--type", "text"]);

eq("the hint line", Watch.isHint("x-kde-passwordManagerHint"), true);
eq("the hint line with its line end", Watch.isHint("x-kde-passwordManagerHint\r"), true);
eq("a text type is no hint", Watch.isHint("text/plain;charset=utf-8"), false);
eq("a longer type naming the hint is no hint", Watch.isHint("x-kde-passwordManagerHint-other"), false);
eq("an empty line is no hint", Watch.isHint(""), false);

eq("1 s after a healthy run", Watch.backoff(0), 1000);
eq("doubles after quick deaths", [1, 2, 3].map(Watch.backoff), [2000, 4000, 8000]);
eq("capped at a minute", Watch.backoff(20), 60000);
eq("a quick death counts", Watch.failsAfter(2, 500), 3);
eq("a healthy run resets the count", Watch.failsAfter(5, 30000), 0);

// Static: the store hands the text to sensitive() only, never to a log, toast or saved state
const [, bytes] = GLib.file_get_contents(root + "/store/Watch.qml");
const qml = new TextDecoder().decode(bytes);
eq("no log, toast or saved state in store/Watch.qml", /console\.|log\.|ToastService|savePlugin|print\(/.test(qml), false);
eq("the text goes to sensitive()", /watch\.sensitive\(text\)/.test(qml), true);
done();
