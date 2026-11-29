import QtQuick
import "settings/Keys.js" as Keys

// ShelfSettings.qml against a fake PluginService, handed over after the page is built as DMS
// does: every key of settings/Keys.js has its widget and nothing else, the defaults and the
// choices match the table, the nested widgets load what was saved, a search filters the pages,
// a change saves, and the reset puts every setting back. Made-up values only.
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
                "host": "window"
            })
        property var saves: []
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

    ShelfSettings {
        id: settings
        width: h.width
    }
    Tally {
        id: tally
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
            widgets = walk(settings, c => c.settingKey !== undefined && c.defaultValue !== undefined, []);
            pages = walk(settings, c => c.category !== undefined && c.view !== undefined, []);
            view = pages[0].view;
            tally.check("six pages, in the order of the rail", pages.map(p => p.category), ["general", "secrets", "actions", "cloud", "tools", "advanced"]);
            tally.check("every key has one widget, and no widget is unknown", widgets.map(w => w.settingKey).sort(), Object.keys(Keys.SETTINGS).sort());
            tally.check("every widget starts at its default", widgets.filter(w => w.defaultValue !== (typeof Keys.DEFAULTS[w.settingKey] === "boolean" ? Keys.DEFAULTS[w.settingKey] : String(Keys.DEFAULTS[w.settingKey]))).map(w => w.settingKey), []);
            tally.check("the choices offered are the table's", widgets.filter(w => w.options !== undefined && JSON.stringify(w.options.map(o => o.value)) !== JSON.stringify(Keys.SETTINGS[w.settingKey].choices.map(String))).map(w => w.settingKey), []);
            tally.check("every widget has a label and a help line", widgets.filter(w => !w.label || !w.description).map(w => w.settingKey), []);
            tally.check("opens on General", shown(), ["general"]);
            // DMS hands the service over after the page is built
            settings.pluginService = service;
        }, () => {
            tally.check("the nested widgets load what was saved", [widget("lifetime").value, widget("detectCards").value, widget("host").value], ["168", false, "window"]);
            tally.check("loading writes back nothing new", service.saves.filter(([k, v]) => String(v) !== String(service.data[k])), []);
            tally.check("the daemon reads the saved values typed", [Keys.read(load).lifetime, Keys.read(load).detectCards, Keys.read(load).host, Keys.read(load).otpSeconds], [168, false, "window", 60]);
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
            pages[5].resetRequested();
        }, () => {
            tally.check("the reset puts every setting back", Keys.read(load), Keys.DEFAULTS);
            tally.check("the widgets show the defaults again", [widget("lifetime").value, widget("emptyAfterDrop").value, widget("host").value], ["24", false, "auto"]);
            h.width = 360;
        }, () => {
            tally.check("a narrow page keeps the rail's icons only", view.compact, true);
        }]

    Timer {
        property int step: 0
        interval: 100
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
