import QtQuick
import QtQuick.Window
import qs.Common
import "../.."

// Offscreen renders of the real settings page (rail, search, pages) with the
// stand-ins of imports/ for DMS's setting widgets, at their defaults.
// Usage: QT_QPA_PLATFORM=offscreen qml-qt6 -I imports settings.qml -- <state> <out.png> [light] [fr]
// States: general, secrets, actions, tools, advanced (a category open), search ("secret"),
//         none (nothing matches), narrow (a small window: the rail keeps its icons),
//         translation (two languages never translated, the engine there with a model, both
//         made up), translation-add (its search for a language to add, open)
// "fr" shows the plugin's French (translations/fr.json, read with QML_XHR_ALLOW_FILE_READ=1).
// Adapted from orbitBluetooth/scripts/preview/settings.qml (same author).
Window {
    id: win
    readonly property var opts: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string state: opts[0]
    readonly property string out: opts[1]

    // 550 px is the width of the plugin page in DMS, 328 a small window's
    width: state === "narrow" ? 328 : 550 + Theme.spacingL * 2
    height: 760
    visible: true

    // The search field is the item that holds the view and can take the focus
    function findField(item) {
        if (item.focusField && item.view)
            return item;
        for (const child of item.children) {
            const found = findField(child);
            if (found)
                return found;
        }
        return null;
    }

    // The picture is taken from the content, which has no background of its own
    Rectangle {
        anchors.fill: parent
        color: Theme.surface
    }
    Item {
        x: Theme.spacingL
        y: Theme.spacingL
        width: parent.width - Theme.spacingL * 2
        ShelfSettings {
            id: page
            width: parent.width
        }
    }

    // DMS's plugin service for the Translation states: two languages never translated, and a
    // translator that has its engine and one model. Nothing is read from the disk or installed
    QtObject {
        id: service
        property var data: ({
                "neverTranslate": ["en", "de"]
            })
        property var pluginDaemonInstances: ({
                "shelf": {
                    "tools": null,
                    "translator": {
                        "probed": true,
                        "engine": true,
                        "jail": true,
                        "pairs": [["en", "fr"]],
                        "working": null,
                        "installError": ""
                    }
                }
            })
        signal pluginDataChanged(string pluginId)
        function loadPluginData(pluginId, key, defaultValue) {
            return key in data ? data[key] : defaultValue;
        }
        function savePluginData(pluginId, key, value) {
            data[key] = value;
        }
    }

    Component.onCompleted: {
        // Only the Translation states have saved values and a daemon: the others picture the
        // defaults. Handed over once the page is built, as DMS does
        if (state.startsWith("translation"))
            page.pluginService = service;
        if (opts.indexOf("fr") < 0)
            return;
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../../translations/fr.json"), false);
        xhr.send();
        I18n.table = JSON.parse(xhr.responseText);
    }

    Timer {
        interval: 400
        running: true
        onTriggered: {
            const view = win.findField(page).view;
            if (win.state === "search")
                view.query = "secret";
            else if (win.state === "none")
                view.query = "xylophone synth";
            else if (win.state === "narrow")
                view.open("secrets", "");
            else if (win.state === "translation-add") {
                view.open("translation", "");
                adder.start();
            } else if (win.state !== "general")
                view.open(win.state, "");
            snap.start();
        }
    }
    // Once the page is there, its Add chip is clicked and three letters typed
    Timer {
        id: adder
        interval: 300
        onTriggered: {
            const find = (item, name) => {
                if (item.objectName === name)
                    return item;
                for (const child of item.children) {
                    const found = find(child, name);
                    if (found)
                        return found;
                }
                return null;
            };
            find(page, "langAdd").clicked();
            find(page, "langSearch").text = "ita";
        }
    }
    Timer {
        id: snap
        interval: 600
        onTriggered: win.contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        })
    }
}
