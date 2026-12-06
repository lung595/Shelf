// The settings page's data: the keys and defaults (settings/Keys.js), the search index
// (settings/SettingsIndex.js) and the search over it (settings/SettingsSearch.js, copied from
// orbitBluetooth and tested there in full: only a sample here). The index must follow the pages.
// Run from the plugin root: gjs tests/settings.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, load, eq, done, GLib } = imports.lib;

const Keys = load("settings/Keys.js");
const Index = load("settings/SettingsIndex.js");
const S = load("settings/SettingsSearch.js");
const View = load("settings/SettingsView.js");
const Catalogue = load("Catalogue.js");

const read = path => new TextDecoder().decode(GLib.file_get_contents(root + "/" + path)[1]);
function listQml(sub) {
    const dir = GLib.Dir.open(root + "/" + sub, 0), names = [];
    for (let n; (n = dir.read_name()) !== null;)
        if (n.endsWith(".qml"))
            names.push(n);
    return names.sort();
}

const ids = (list, q) => S.search(list, q).map(r => r.id);
const first = (list, q) => ids(list, q)[0];

// --- Keys and defaults ---------------------------------------------------------
const keys = Object.keys(Keys.SETTINGS);
eq("the defaults the stores use today", [Keys.DEFAULTS.lifetime, Keys.DEFAULTS.emptyAfterDrop, Keys.DEFAULTS.keepAcrossReboots, Keys.DEFAULTS.otpSeconds, Keys.DEFAULTS.otherSeconds, Keys.DEFAULTS.neverOnDisk], [24, false, false, 60, 300, true]);
eq("every detector is on out of the box", keys.filter(k => k.startsWith("detect") && Keys.DEFAULTS[k] !== true), []);
eq("every default is one of its choices", keys.filter(k => Keys.SETTINGS[k].choices && !Keys.SETTINGS[k].choices.includes(Keys.DEFAULTS[k])), []);
eq("choices have the type of their default", keys.filter(k => (Keys.SETTINGS[k].choices || []).some(c => typeof c !== typeof Keys.DEFAULTS[k])), []);
eq("Unlimited is a lifetime of 0", [Keys.value("lifetime", "0"), Keys.value("lifetime", 0)], [0, 0]);
eq("a saved string comes back in the default's type", [Keys.value("lifetime", "72"), Keys.value("otpSeconds", 30), Keys.value("neverOnDisk", "false"), Keys.value("cloudShare", true), Keys.value("host", "window")], [72, 30, false, true, "window"]);
eq("a value outside the choices is the default", [Keys.value("lifetime", "25"), Keys.value("host", "moon"), Keys.value("checksum", "SHA256")], [24, "auto", "sha256"]);
eq("junk is the default", [Keys.value("lifetime", ""), Keys.value("lifetime", "abc"), Keys.value("lifetime", null), Keys.value("neverOnDisk", "yes"), Keys.value("neverOnDisk", 1), Keys.value("host", 3), Keys.value("host", {})], [24, 24, 24, true, true, "auto", "auto"]);
eq("an unknown key is undefined", Keys.value("nope", "x"), undefined);
eq("favourite folders: absolute paths, each once, five at most; anything else none", [Keys.value("favourites", ["/a", "b", 3, "/a", "/c"]), Keys.value("favourites", ["/1", "/2", "/3", "/4", "/5", "/6"]).length, Keys.value("favourites", "/a"), Keys.value("favourites", null), Keys.DEFAULTS.favourites],
   [["/a", "/c"], 5, [], [], []]);
eq("the default list is never handed out to be changed", Keys.value("favourites", null) === Keys.DEFAULTS.favourites, false);
eq("trusted drives: \"serial|uuid|name\" each once, twenty at most; USB drives wait for a click by default", [Keys.value("usbTrusted", ["S1|U1|Key", "S1|U1|Key", "/a", "||x", "S|U", "S|U|N\nx", 4, "|U2|"]), Keys.value("usbTrusted", Array.from({ "length": 25 }, (_, i) => "S|" + i + "|n")).length, Keys.DEFAULTS.usbMount, Keys.DEFAULTS.usbOpen], [["S1|U1|Key", "|U2|"], 20, false, false]);
eq("tile lists: known ids each once; the order gets the missing ones at its end", [Keys.value("placeOrder", ["usb", "x", "usb", "proton"]), Keys.value("placeOrder", null), Keys.value("placesHidden", ["phone", "/a", "phone"]), Keys.value("placesHidden", "usb")],
   [["usb", "proton", "recents", "downloads", "screenshots", "phone"], Keys.DEFAULTS.placeOrder, ["phone"], []]);
eq("languages never translated: codes of the Argos index, each once; my language: one of them or auto", [Keys.value("neverTranslate", ["en", "de", "en", "xx", "EN", "../x", 3]), Keys.value("neverTranslate", "en"), Keys.value("myLanguage", "fr"), Keys.value("myLanguage", "klingon"), Keys.value("myLanguage", 3), Keys.DEFAULTS.translate],
   [["en", "de"], [], "fr", "auto", "auto", true]);
eq("text languages typed by hand: tesseract's codes joined by \"+\", each once, in small letters; a language's name, the script detection and anything else left out; none by default (the system's language and English)",
   [Keys.value("ocrLangs", "jpn, Vie  jpn"), Keys.value("ocrLangs", "fra+eng"), Keys.value("ocrLangs", "chi_sim;x;$(rm) ../a"), Keys.value("ocrLangs", "french japanese osd chi_tra_vert"), Keys.value("ocrLangs", 3), Keys.value("ocrLangs", null), Keys.DEFAULTS.ocrLangs],
   ["jpn+vie", "fra+eng", "chi_sim", "chi_tra_vert", "", "", ""]);
eq("ignored apps: app ids, each once, twenty at most; anything else none", [Keys.value("ignoreApps", ["org.keepassxc.KeePassXC", "kitty", "kitty", "a b", "/bin/sh", "x;rm", "", 3]), Keys.value("ignoreApps", Array.from({ length: 25 }, (_, i) => "app" + i)).length, Keys.value("ignoreApps", "kitty"), Keys.DEFAULTS.ignoreApps],
    [["org.keepassxc.KeePassXC", "kitty"], 20, [], []]);
eq("read without a loader is every default", Keys.read(), Keys.DEFAULTS);
const saved = { "lifetime": "168", "detectCards": false, "host": "island", "otpSeconds": "999" };
eq("read takes what was saved and keeps the defaults for the rest", Keys.read((k, d) => k in saved ? saved[k] : d), Object.assign({}, Keys.DEFAULTS, { "lifetime": 168, "detectCards": false, "host": "island" }));
const loaded = [];
Keys.read((k, d) => { loaded.push([k, d]); return d; });
eq("read hands the loader each key with its default", loaded, keys.map(k => [k, Keys.DEFAULTS[k]]));

// --- Detectors -----------------------------------------------------------------
eq("every detector key is a setting", Object.keys(Keys.DETECTORS).filter(k => !(k in Keys.SETTINGS)), []);
const patterned = [...read("core/Detect.js").matchAll(/^\s*\["(\w+)", "[^"]*", \//gm)].map(m => m[1]).concat(["jwt", "card", "iban", "otp", "password"]);
eq("every Detect type has its switch", patterned.filter(t => !Object.values(Keys.DETECTORS).some(list => list.includes(t))), []);
eq("each type has a single switch", patterned.filter(t => Object.values(Keys.DETECTORS).filter(list => list.includes(t)).length !== 1), []);
const off = Object.assign({}, Keys.DEFAULTS, { "detectOtp": false });
eq("a switch off stops its type only", [Keys.detects(Keys.DEFAULTS, "otp"), Keys.detects(off, "otp"), Keys.detects(off, "card"), Keys.detects(off, "github")], [true, false, true, true]);
eq("a type no switch names stays detected", [Keys.detects(off, "new"), Keys.detects({}, "otp")], [true, true]);

// --- Action defaults follow the catalogue -----------------------------------------
const choiceIds = (kind, action) => Catalogue.quick[kind].find(a => a.id === action).choices.map(c => c.id);
eq("the picture formats are the Convert choices", Keys.SETTINGS.imageFormat.choices, choiceIds("image", "convert"));
eq("the audio formats are the Convert choices", Keys.SETTINGS.audioFormat.choices, choiceIds("audio", "convert"));
eq("the hashes are the Checksum choices", Keys.SETTINGS.checksum.choices, choiceIds("file", "checksum"));
eq("firstChoice gives the setting of the tile", [Keys.firstChoice(Keys.DEFAULTS, "image", "convert"), Keys.firstChoice(Keys.DEFAULTS, "audio", "convert"), Keys.firstChoice(Keys.DEFAULTS, "iso", "checksum"), Keys.firstChoice(Keys.DEFAULTS, "pdf", "shrink"), Keys.firstChoice(Keys.DEFAULTS, "doc", "convert"), Keys.firstChoice(Object.assign({}, Keys.DEFAULTS, { "quality": "smaller" }), "video", "shrink")], ["webp", "mp3", "sha256", "", "", "smaller"]);

// --- Search: a sample of the copied engine ---------------------------------------
eq("a typo is forgiven from 5 letters", first(Index.ENTRIES, "clipbaord"), "clipboardClick");
eq("every word must match", ids(Index.ENTRIES, "secret zzzz"), []);
eq("'secret' finds every row of the Secrets page", Index.ENTRIES.filter(e => e.category === "secrets").every(e => ids(Index.ENTRIES, "secret").includes(e.id)), true);
eq("an empty query finds nothing", ids(Index.ENTRIES, "  "), []);
eq("the label range covers the word", S.search(Index.ENTRIES, "reboots")[0].label, [[22, 29]]);

// --- The real index --------------------------------------------------------------
eq("'size' finds the panel size note", first(Index.ENTRIES, "size"), "panelSize");
eq("'expire' finds how long items stay", first(Index.ENTRIES, "expire"), "lifetime");
eq("'2fa' finds the 2FA detector", first(Index.ENTRIES, "2fa"), "detectOtp");
eq("'rclone' finds the cloud rows", ["cloudShare", "remotes"].every(id => ids(Index.ENTRIES, "rclone").includes(id)), true);
eq("'install' finds the tools", first(Index.ENTRIES, "install"), "tools");
eq("'window' finds where Shelf opens", first(Index.ENTRIES, "window"), "host");
eq("'default' finds the reset", ids(Index.ENTRIES, "default").includes("reset"), true);
eq("'argos' finds the translation engine, 'french' my language", [first(Index.ENTRIES, "argos"), ids(Index.ENTRIES, "french").includes("myLanguage"), ids(Index.ENTRIES, "translate").includes("translate")], ["translateEngine", true, true]);
eq("'bitwarden' finds the password manager switch", first(Index.ENTRIES, "bitwarden"), "detectPasswordManagers");

// --- The index, the keys and the pages agree ----------------------------------------
const inIndex = new Map(Index.ENTRIES.map(e => [e.id, e]));
const keyless = ["shortcuts", "panelSize", "translateEngine", "remotes", "tools", "reset"];
eq("every index id is unique", inIndex.size, Index.ENTRIES.length);
eq("every setting is in the index", keys.filter(k => !inIndex.has(k)), []);
eq("the index lists only settings and the keyless rows", Index.ENTRIES.map(e => e.id).filter(id => !(id in Keys.SETTINGS) && !keyless.includes(id)), []);
eq("every entry has a label, a help line and keywords", Index.ENTRIES.filter(e => !e.label || !e.help || !e.keywords.length).map(e => e.id), []);
eq("every help is one short line", Index.ENTRIES.filter(e => e.help.length > 100).map(e => e.id), []);

const cats = Index.CATEGORIES.map(c => c.id);
eq("eight categories in the order of the brief", cats, ["general", "places", "secrets", "actions", "translation", "cloud", "tools", "advanced"]);
eq("each category has an icon, a name and a help line", Index.CATEGORIES.every(c => c.icon && c.name && c.help), true);
eq("every entry sits in a known category", Index.ENTRIES.filter(e => !cats.includes(e.category)).map(e => e.id), []);
eq("every category has entries", cats.filter(c => !Index.ENTRIES.some(e => e.category === c)), []);
eq("entries are listed in the order of the rail", Index.ENTRIES.map(e => cats.indexOf(e.category)).every((n, i, a) => i === 0 || a[i - 1] <= n), true);

const qml = listQml("settings");
const pageOf = file => { const m = /^(\w+)Page\.qml$/.exec(file); return m && m[1] !== "Category" ? m[1].toLowerCase() : null; };
eq("every category has its page file", cats.filter(c => !qml.includes(c[0].toUpperCase() + c.slice(1) + "Page.qml")), []);
const onPage = {};
for (const name of qml.filter(pageOf)) {
    const src = read("settings/" + name);
    for (const m of src.matchAll(/settingKey: "(\w+)"|shown\("(\w+)"\)/g))
        onPage[m[1] || m[2]] = pageOf(name);
    // A Repeater of switches: its model lists the keys (a page may hold several)
    if (src.includes("settingKey: modelData"))
        for (const list of src.matchAll(/model: \[([^\]]*)\]/g))
            for (const m of list[1].matchAll(/"(\w+)"/g))
                onPage[m[1]] = pageOf(name);
    // Label and help are worded once, in the index: a page that spells its own would drift from what a search matches
    eq(name + " takes its words from the index", /^\s*(label|description|text): "/m.test(src), false);
}
eq("every index entry is on its page", Index.ENTRIES.filter(e => onPage[e.id] !== e.category).map(e => e.id), []);
eq("every row of the pages is in the index", Object.keys(onPage).filter(k => !inIndex.has(k)), []);

eq("every package of the catalogue says what it is for", [...new Set(Object.values(Catalogue.pkgs))].sort(), Object.keys(Index.TOOL_USES).sort());

// --- The view of a search ------------------------------------------------------------
const where = View.byId(Index.ENTRIES);
const g = View.group(S.search(Index.ENTRIES, "secret"), where);
eq("a search groups its matches by category", [g.counts.secrets > 0, g.first.id], [true, S.search(Index.ENTRIES, "secret")[0].id]);
eq("a category is found by id", [View.find(Index.CATEGORIES, "cloud").name, View.find(Index.CATEGORIES, "x")], ["Cloud", null]);

// --- Speed -----------------------------------------------------------------------
const prepared = S.prepare(Index.ENTRIES);
const t0 = GLib.get_monotonic_time();
for (let i = 0; i < 100; i++)
    S.search(prepared, "forget secret after");
const per = (GLib.get_monotonic_time() - t0) / 100 / 1000;
eq("a search over the whole index takes under 1 ms (" + per.toFixed(3) + " ms)", per < 1, true);

done();
