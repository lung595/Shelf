import QtQuick
import qs.Common
import qs.Services
import "settings/Keys.js" as Keys
import "core/Translate.js" as Translate

// ShelfSettings.qml against a fake PluginService, handed over after the page is built as DMS
// does: every key of settings/Keys.js has its widget and nothing else, the defaults and the
// choices match the table, the nested widgets load what was saved, a search filters the pages,
// a change saves, the favourite folders add, forget and stop at five, and the reset puts every
// setting back. With the daemon's probe, the Programs page greys a package that misses a command
// and offers Install, one at a time. Made-up values only.
// Run with tests/qml/run.sh.
Item {
    id: h

    width: 560
    height: 900

    QtObject {
        id: service
        property var data: ({
                "lifetime": "168",
                "detectCards": false,
                "host": "window",
                "favourites": ["/home/u/Documents"],
                "usbTrusted": ["4C53|1A2B-3C4D|KEY"]
            })
        property var saves: []
        // The daemon as DMS lists it, with a fake probe: only 7z found, nothing installed for real
        property var pluginDaemonInstances: ({
                "shelf": {
                    "tools": fakeTools,
                    "translator": fakeTranslator
                }
            })
        signal pluginDataChanged(string pluginId)
        function loadPluginData(pluginId, key, defaultValue) {
            return pluginId === "shelf" && key in data ? data[key] : defaultValue;
        }
        function savePluginData(pluginId, key, value) {
            data[key] = value;
            saves = saves.concat([[key, value]]);
            pluginDataChanged(pluginId);
        }
    }

    // The daemon's translator as the Translation page reads it: nothing is installed for real
    QtObject {
        id: fakeTranslator
        property bool probed: true
        property bool engine: false
        property bool jail: true
        property var pairs: []
        property var working: null
        property string installError: ""
        property var asked: []
        function install(from) {
            asked = asked.concat(["install " + from]);
            return true;
        }
        function remove() {
            asked = asked.concat(["remove"]);
            return true;
        }
    }

    QtObject {
        id: fakeTools
        property var present: null
        property string installing: ""
        readonly property string all: "*"
        readonly property var missing: present === null ? [] : ["a", "b"]
        property var asked: []
        property var scripts: []
        property string langs: "fra+eng"
        property string typed: ""
        function has(tool) {
            return present?.[tool] === true;
        }
        function can(pkg) {
            return pkg !== "bat";
        }
        function nameOf(pkg) {
            return pkg;
        }
        function install(pkg) {
            asked = asked.concat([pkg]);
            installing = pkg;
            return true;
        }
        function installAll() {
            return install(all);
        }
        function installLangs(codes) {
            asked = asked.concat([codes.join("+")]);
            installing = "tesseract-langpack-" + codes[0];
            return true;
        }
    }

    ShelfSettings {
        id: settings
        width: h.width
    }
    Tally {
        id: tally
    }

    // The widgets as ShelfSettings' reload and reset see them: a widget's own parts (a ListSetting
    // inside a card) are not widgets of the page
    function outer(item, out) {
        for (const child of item.children) {
            if (child.settingKey !== undefined && child.defaultValue !== undefined)
                out.push(child);
            else
                outer(child, out);
        }
        return out;
    }
    // Places' tile card, up from one of its two lists (DMS's SettingsGroup holds them in its host)
    function tileList() {
        let at = widget("placeOrder");
        while (at && typeof at.move !== "function")
            at = at.parent;
        return at;
    }
    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    // Read when a step runs: the Repeaters build their rows after this file's bindings
    property var widgets: []
    property var pages: []
    property var view: null
    function widget(key) {
        return widgets.find(w => w.settingKey === key);
    }
    function shown() {
        return pages.filter(p => p.visible).map(p => p.category);
    }
    function load(key, defaultValue) {
        return service.loadPluginData("shelf", key, defaultValue);
    }

    readonly property var steps: [() => {
            widgets = outer(settings, []);
            pages = walk(settings, c => c.category !== undefined && c.view !== undefined, []);
            view = pages[0].view;
            tally.check("eight pages, in the order of the rail", pages.map(p => p.category), ["general", "places", "secrets", "actions", "translation", "cloud", "tools", "advanced"]);
            tally.check("every key has one widget, and no widget is unknown", widgets.map(w => w.settingKey).sort(), Object.keys(Keys.SETTINGS).sort());
            tally.check("every widget starts at its default", widgets.filter(w => JSON.stringify(w.defaultValue) !== JSON.stringify(typeof Keys.DEFAULTS[w.settingKey] === "boolean" || Array.isArray(Keys.DEFAULTS[w.settingKey]) ? Keys.DEFAULTS[w.settingKey] : String(Keys.DEFAULTS[w.settingKey]))).map(w => w.settingKey), []);
            tally.check("the choices offered are the table's", widgets.filter(w => w.options !== undefined && JSON.stringify(w.options.map(o => o.value)) !== JSON.stringify(Keys.SETTINGS[w.settingKey].choices.map(String))).map(w => w.settingKey), []);
            tally.check("every widget has a label and a help line", widgets.filter(w => !w.label || !w.description).map(w => w.settingKey), []);
            tally.check("opens on General", shown(), ["general"]);
            // DMS hands the service over after the page is built
            settings.pluginService = service;
        }, () => {
            tally.check("the nested widgets load what was saved", [widget("lifetime").value, widget("detectCards").value, widget("host").value, widget("favourites").value], ["168", false, "window", ["/home/u/Documents"]]);
            tally.check("loading writes back nothing new", service.saves.filter(([k, v]) => String(v) !== String(service.data[k])), []);
            // DMS reloads a launcher plugin, Shelf whole, on each save its settings page makes
            tally.check("loading saves nothing", service.saves.map(([k]) => k), []);
            tally.check("the daemon reads the saved values typed", [Keys.read(load).lifetime, Keys.read(load).detectCards, Keys.read(load).host, Keys.read(load).otpSeconds], [168, false, "window", 60]);
            // The panel's settings button: it saves the page to open, then opens the settings
            service.savePluginData("shelf", "settingsPage", "places");
        }, () => {
            tally.check("the panel's settings button opens Places, and the ask is forgotten", [shown(), service.data.settingsPage], [["places"], ""]);
            const tiles = tileList();
            tiles.move("proton", -1);
            tiles.show("recents", false);
        }, () => {
            const tiles = tileList();
            tally.check("the arrows move a tile, a switch hides it and it stays listed", [Keys.read(load).placeOrder.slice(0, 4), Keys.read(load).placesHidden, tiles.order.value.length], [["recents", "downloads", "proton", "screenshots"], ["recents"], 6]);
            tiles.show("recents", true);
            tiles.move("proton", 1);
            view.query = "secret";
        }, () => {
            tally.check("a search shows only the pages with a match", shown().includes("secrets") && !shown().includes("tools"), true);
            tally.check("inside a page only the matches show", widget("lifetime").visible, false);
            view.query = "zzzzqq";
        }, () => {
            tally.check("no match hides every page", shown(), []);
            view.query = "";
            view.open("cloud");
        }, () => {
            tally.check("a category opens alone", shown(), ["cloud"]);
            widget("emptyAfterDrop").value = true;
            widget("otpSeconds").value = "30";
        }, () => {
            tally.check("a change saves", [service.data.emptyAfterDrop, Keys.read(load).otpSeconds], [true, 30]);
            view.open("places");
        }, () => {
            const trusted = widget("usbTrusted");
            tally.check("Places lists the trusted drives, each with Remove and no Add", [buttons(trusted).filter(b => b.visible).map(b => b.text), trusted.rows(trusted.value)[0].detail], [["Remove"], "4C53 · 1A2B-3C4D"]);
            buttons(trusted).filter(b => b.visible)[0].clicked();
            tally.check("Remove forgets the drive", Keys.read(load).usbTrusted, []);
            view.open("general");
            widget("favourites").picker.accepted(["file:///srv/My%20Share"]);
        }, () => {
            const folders = widget("favourites");
            tally.check("a picked folder is saved as its path, and listed with its Remove button", [Keys.read(load).favourites, buttons(folders).map(b => b.text)], [["/home/u/Documents", "/srv/My Share"], ["Add a folder", "Remove", "Remove"]]);
            folders.picker.accepted(["/home/u/Documents"]);
            tally.check("a folder already there is not added twice", Keys.read(load).favourites.length, 2);
            buttons(folders)[1].clicked();
        }, () => {
            const folders = widget("favourites");
            tally.check("Remove forgets its folder only", Keys.read(load).favourites, ["/srv/My Share"]);
            buttons(folders)[0].clicked();
            tally.check("Add opens DMS's picker in folder mode", [folders.picker.opens, folders.picker.folderMode], [1, true]);
            ["/a", "/b", "/c", "/d"].forEach(p => folders.picker.accepted([p]));
        }, () => {
            const folders = widget("favourites");
            tally.check("five at most: then Add is greyed", [Keys.read(load).favourites.length, buttons(folders)[0].enabled], [5, false]);
            const apps = widget("ignoreApps");
            apps.field.text = " org.keepassxc.KeePassXC ";
            buttons(apps)[0].clicked();
            apps.field.text = "x; rm -rf ~";
            apps.field.accepted();
            tally.check("Ignore copies from: an app id typed is saved trimmed, anything else dropped, the field emptied", [Keys.read(load).ignoreApps, apps.field.text, buttons(apps).map(b => b.text)], [["org.keepassxc.KeePassXC"], "", ["Add", "Remove"]]);
            pages[7].resetRequested();
        }, () => {
            tally.check("the reset puts every setting back", Keys.read(load), Keys.DEFAULTS);
            tally.check("the widgets show the defaults again", [widget("lifetime").value, widget("emptyAfterDrop").value, widget("host").value], ["24", false, "auto"]);
            const keys = shortcuts();
            tally.check("Keyboard shortcuts: Super+S and Super+V unbound, DMS's clipboard on Super+V, each with Bind and one Bind all",
                        [keys.unbound.length, keys.takenBy(keys.rows[0]), keys.takenBy(keys.rows[1]), buttons(keys).filter(b => b.visible).map(b => b.text)],
                        [2, "", "Clipboard Manager", ["Bind all (2)", "Bind", "Bind"]]);
            tally.check("an unbound key shows the keycaps Bind would set", caps(keys), ["Super", "S", "Super", "V"]);
            buttons(keys)[0].clicked();
        }, () => {
            const keys = shortcuts();
            tally.check("Bind all writes both keys into DMS's keybinds, one after the other",
                        KeybindsService.saved.map(b => [b.key, b.action, b.desc]),
                        [["Mod+S", "spawn dms ipc call shelf toggle shelf", "Shelf"], ["Mod+V", "spawn sh -c \"dms ipc call shelf toggle clipboard 2>&1 | grep -qi 'target not found' && dms ipc call clipboard toggle\"", "Shelf Clipboard"]]);
            tally.check("once bound: no button, the keycaps of the bind", [buttons(keys).filter(b => b.visible).length, caps(keys), KeybindsService.refs], [0, ["Super", "S", "Super", "V"], 1]);
            h.width = 360;
        }, () => {
            tally.check("a narrow page keeps the rail's icons only", view.compact, true);
            h.width = 560;
            view.open("tools");
        }, () => {
            tally.check("before the probe answers, no Install button", installs().map(b => b.visible).filter(v => v).length, 0);
            fakeTools.present = {
                "7z": true
            };
        }, () => {
            const shown = installs().filter(b => b.visible);
            tally.check("each package with a missing command offers Install; 7zip does not, nor bat the manager cannot bring, nor tesseract's language packs while tesseract is not there", [shown.length, shown.map(b => b.text)[0], installs().length - shown.length], [25, "Install", 3]);
            tally.check("bat says how to get it instead", walk(pages[6], c => c.text === "Install bat with your package manager", []).length, 1);
            shown[0].clicked();
        }, () => {
            const shown = installs().filter(b => b.visible);
            tally.check("its package installs; while it runs, it says so and no button starts another", [fakeTools.asked, shown[0].text, shown.every(b => !b.enabled)], [["ffmpeg-free"], "Installing…", true]);
            fakeTools.installing = "";
            fakeTools.present = {
                "7z": true,
                "ffmpeg": true,
                "ffprobe": true,
                "ffplay": true
            };
        }, () => {
            tally.check("the probe after it takes the button away", [installs().filter(b => b.visible).length, installs().every(b => b.enabled)], [24, true]);
            const all = walk(pages[6], c => c.text === "Install all (2)" && c.clicked !== undefined, []);
            tally.check("several missing: one Install all button", all.map(b => b.visible), [true]);
            all[0].clicked();
        }, () => {
            const shown = installs().filter(b => b.visible);
            tally.check("install all asks for the lot; every button says Installing and none starts another", [fakeTools.asked[fakeTools.asked.length - 1], shown.every(b => b.text === "Installing…" && !b.enabled), walk(pages[6], c => c.text === "Installing all…" && c.clicked !== undefined, []).length], ["*", true, 1]);
            fakeTools.installing = "";
            // tesseract there: its script detection's pack, then those of each script Live Text met
            fakeTools.present = {
                "tesseract": true,
                "lang:eng": true,
                "lang:osd": true
            };
            fakeTools.scripts = ["Japanese", "Vietnamese"];
        }, () => {
            const packs = installs().filter(b => b.visible && walk(b.parent, c => c.text === "jpn, jpn_vert" || c.text === "vie" || c.text === "osd", []).length > 0);
            tally.check("tesseract there: the script detection's pack is listed, installed; each script met offers its packs", [walk(pages[6], c => c.text === "osd" && c.visible, []).length, walk(pages[6], c => c.text === "Text in pictures: Japanese" && c.visible, []).length, packs.length], [1, 1, 2]);
            packs[0].clicked();
            tally.check("Install brings all of a script's packs in one prompt", fakeTools.asked[fakeTools.asked.length - 1], "jpn+jpn_vert");
            fakeTools.installing = "";
            fakeTools.scripts = [];
            // Languages typed in Actions: those beside the system's own are offered
            fakeTools.typed = "eng+kor+chi_sim_vert";
        }, () => {
            const typed = installs().filter(b => b.visible && walk(b.parent, c => c.text === "kor, chi_sim_vert", []).length > 0);
            tally.check("the languages typed that are not the system's are listed and offered", [walk(pages[6], c => c.text === "Text in pictures: the languages you typed" && c.visible, []).length, typed.length], [1, 1]);
            typed[0]?.clicked();
            tally.check("Install brings them in one prompt", fakeTools.asked[fakeTools.asked.length - 1], "kor+chi_sim_vert");
            fakeTools.installing = "";
            fakeTools.typed = "";
            // The page's fade-in and the found setting's highlight follow DMS's animation speed
            SettingsData.motionDuration = 4;
            view.open("secrets");
        }, () => {
            const page = pages[2];
            const anims = page.data.filter(o => o.duration !== undefined || o.animations !== undefined);
            const enter = anims.find(a => a.property === "opacity" && a.from === 0);
            const fade = anims.find(a => a.animations !== undefined);
            tally.check("at speed 1000 ms: a page fades in over 300 ms, a highlight holds 600 ms and fades over 600 ms",
                        [enter?.duration, fade?.animations[0].duration, fade?.animations[1].duration], [300, 600, 600]);
            SettingsData.motionDuration = 2;
            view.open("translation");
        }, () => {
            const never = widget("neverTranslate");
            const named = name => walk(never, c => c.objectName === name, [])[0];
            // A chip of DMS's filter chips, by the language's code: the chosen ones, or the found
            const chips = (group, code) => walk(named(group), c => typeof c.activate === "function" && (code === undefined || c.value === code) && c.visible && named(group).visible, []);
            const chip = code => chips("langChosen", code)[0];
            const pick = code => chips("langPicks", code)[0];
            const visible = prefix => chips(prefix === "lang-" ? "langChosen" : "langPicks").length;
            tally.check("Translation: my language follows the system until picked, and the help line says which that is now", [widget("myLanguage").value, widget("myLanguage").options[0].label, widget("myLanguage").options.length, widget("myLanguage").description.endsWith("(now " + I18n.trFor("shelf", Translate.names[never.my]) + ")")], ["auto", "Automatic", 51, true]);
            tally.check("Never translate: no wall of languages, only an Add chip until one is chosen", [visible("lang-"), visible("pick-"), named("langAdd").visible, named("langSearch").visible], [0, 0, true, false]);
            named("langAdd").clicked();
            tally.check("Add opens the search over every other language, mine left out", [named("langSearch").visible, pick("de") !== undefined, pick(never.my) === undefined, never.found.length], [true, true, true, 49]);
            named("langSearch").text = "germ";
            tally.check("a few letters find it, by its name here or in English", never.found.map(l => l.code), ["de"]);
            pick("de").activate();
            tally.check("a click adds it as a chip and closes the search", [chip("de").visible, never.adding, named("langSearch").text], [true, false, ""]);
            named("langAdd").clicked();
            named("langSearch").text = "span";
            named("langSearch").accepted();
            named("langAdd").clicked();
            named("langSearch").text = "xyzzy";
            tally.check("Enter takes the first one found; a name nobody has says so", [never.value, named("langNone").visible], [["de", "es"], true]);
            named("langAdd").clicked();
            chip("de").activate();
            const engine = walk(pages[4], c => c.objectName === "engineButton", [])[0];
            const state = walk(pages[4], c => c.objectName === "engineState", [])[0];
            tally.check("no engine: the row offers the install and says its size", [engine.visible, engine.text, state.text.includes("1.4")], [true, "Install translation", true]);
            engine.clicked();
            fakeTranslator.working = {
                "step": "engine",
                "share": 0.5,
                "done": 30,
                "total": 60
            };
            tally.check("Install asks the daemon's translator; while it runs the row says where it is and starts nothing else", [fakeTranslator.asked, engine.text, engine.enabled, state.text], [["install "], "Installing…", false, "Fetching Argos Translate… 50 %"]);
            fakeTranslator.working = null;
            fakeTranslator.engine = true;
            fakeTranslator.pairs = [["en", "fr"]];
            tally.check("installed: its models as chips, the network said blocked, and Remove", [engine.text, state.text, walk(pages[4], c => c.word === "EN → FR" && c.visible, []).length], ["Remove", "Installed. The translator runs with its network blocked.", 1]);
            engine.clicked();
            tally.check("Remove asks the translator", fakeTranslator.asked, ["install ", "remove"]);
        }, () => {
            tally.check("a click picks a language never to translate, another lets it go; the list saves itself", Keys.read(load).neverTranslate, ["es"]);
        }]

    // The buttons of the favourite folders' card: Add, then one Remove per folder
    function buttons(card) {
        return walk(card, c => c.text !== undefined && c.clicked !== undefined && c.radius !== undefined, []);
    }
    // General's Keyboard shortcuts card, and the words of its keycaps
    function shortcuts() {
        return walk(pages[0], c => c.settingKey === "shortcuts" && c.rows !== undefined, [])[0];
    }
    function caps(card) {
        return walk(card, c => c.textColor !== undefined && c.text !== undefined && c.clicked === undefined, []).map(c => c.text);
    }
    // The Programs page's Install buttons, one per package row
    function installs() {
        return walk(pages[6], c => c.text !== undefined && c.clicked !== undefined && c.radius !== undefined && (c.text === "Install" || c.text === "Installing…"), []);
    }

    Timer {
        property int step: 0
        interval: 100
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
