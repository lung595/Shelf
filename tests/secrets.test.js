// core/Vault.js's "never on disk" rule, and a static check that store/Secrets.qml hands a secret to
// no log, toast or saved state (QML's console cannot be spied on at run time).
// Run from the plugin root: gjs tests/secrets.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;
const Vault = load("Vault.js");

const fresh = { id: 7, pinned: false };
eq("a new unpinned entry with the setting on is deleted", Vault.shouldDelete(fresh, 10, 11, true), true);
eq("an entry present at load is never deleted", Vault.shouldDelete(fresh, 10, 10, true), false);
eq("an older revision is never deleted", Vault.shouldDelete(fresh, 10, 3, true), false);
eq("a pinned entry is never deleted", Vault.shouldDelete({ id: 7, pinned: true }, 10, 11, true), false);
eq("an entry without a pinned flag is never deleted", Vault.shouldDelete({ id: 7 }, 10, 11, true), false);
eq("the setting off deletes nothing", Vault.shouldDelete(fresh, 10, 11, false), false);
eq("an unknown load revision deletes nothing", [null, undefined, NaN].map(r => Vault.shouldDelete(fresh, r, 11, true)), [false, false, false]);
eq("an unknown entry revision deletes nothing", Vault.shouldDelete(fresh, 10, undefined, true), false);
eq("no entry, nothing deleted", Vault.shouldDelete(null, 10, 11, true), false);

// --- the app a secret came from, as its row says it
eq("a password manager and a browser by their names", ["proton-pass", "Proton-Pass", "org.keepassxc.KeePassXC", "firefox", "org.mozilla.firefox", "com.bitwarden.desktop"].map(Vault.appName),
   ["Proton Pass", "Proton Pass", "KeePassXC", "Firefox", "Firefox", "Bitwarden"]);
eq("another app: its id's last word, capitalised", ["kitty", "org.gnome.Console", "my-notes_app", "a.b"].map(Vault.appName), ["Kitty", "Console", "My Notes App", "A.b"]);
eq("no app, no name", [Vault.appName(""), Vault.appName(null), Vault.appName(undefined), Vault.appName("  ")], ["", "", "", ""]);

const src = new TextDecoder().decode(GLib.file_get_contents(root + "/store/Secrets.qml")[1]);
eq("Secrets.qml logs, toasts and saves nothing", src.match(/\b(?:console|log|ToastService|PluginService|savePlugin\w*|print)\b\s*[.(]/g), null);

done();
