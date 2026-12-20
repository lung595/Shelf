import QtQuick
import qs.Common
import qs.Modules.Plugins
import "settings"

// Shelf's settings: a search field on top, the categories on the left as calm
// tonal pills, one category at a time on the right. Typing turns the page into
// the answer (only the matching settings, editable in place); Esc gives the page
// back. Every setting works out of the box (settings/Keys.js holds the keys and
// defaults the daemon reads); each has a label and one short help line, both read
// from the search index. Pattern of orbitBluetooth/OrbitBluetoothSettings.qml (same author).
PluginSettings {
    id: root

    pluginId: "shelf"

    // Below this width the rail keeps its icons only
    readonly property int narrowWidth: 400

    // DMS hands the service over after the page is built and reloads only its direct
    // children: the widgets inside the pages load again from here
    onPluginServiceChanged: {
        reload(pages);
        openAsked();
    }
    Connections {
        target: root.pluginService
        enabled: root.pluginService !== null
        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId !== root.pluginId)
                return;
            root.reload(pages);
            root.openAsked();
        }
    }

    // The panel's settings button saves "settingsPage" (a category) before it opens this page:
    // that category opens, and the ask is forgotten so the next opening is as usual
    function openAsked() {
        const asked = pluginService ? loadValue("settingsPage", "") : "";
        if (!asked)
            return;
        saveValue("settingsPage", "");
        if (view.info(asked))
            view.open(asked);
    }

    // DMS's own saveValue, less the saves of a value already stored: a widget loading its value
    // writes it back, and DMS reloads a launcher plugin, Shelf whole, on each save of its page
    function saveValue(key, value) {
        if (!pluginService || JSON.stringify(loadValue(key, null)) === JSON.stringify(value))
            return;
        if (!hasPermission) {
            log.warn("Plugin", pluginId, "does not have settings_write permission");
            return;
        }
        pluginService.savePluginData(pluginId, key, value);
        settingChanged();
    }

    function reload(item) {
        for (const child of item.children) {
            if (child.settingKey !== undefined && typeof child.loadValue === "function")
                child.loadValue();
            else
                reload(child);
        }
    }

    // Every widget back to its default: each saves itself, as when clicked
    function reset(item) {
        for (const child of item.children) {
            if (child.settingKey !== undefined && child.defaultValue !== undefined)
                child.value = child.defaultValue;
            else
                reset(child);
        }
    }

    FocusScope {
        id: page
        width: parent ? parent.width : 0
        implicitHeight: column.implicitHeight

        SettingsView {
            id: view
            pluginId: root.pluginId
            compact: page.width < root.narrowWidth
        }

        // Ctrl+F reaches the field from anywhere in the window; "/" only
        // arrives here when no text field has taken it, so a slash typed into
        // a field still works
        Shortcut {
            sequence: "Ctrl+F"
            enabled: page.visible
            onActivated: search.focusField()
        }
        Keys.onPressed: event => {
            if (event.text === "/" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                search.focusField();
                event.accepted = true;
            } else if (event.key === Qt.Key_Escape && view.filtering) {
                view.query = "";
                event.accepted = true;
            }
        }
        // A click on the page gives it the keys ("/", Esc); the controls keep their own clicks
        TapHandler {
            gesturePolicy: TapHandler.ReleaseWithinBounds
            grabPermissions: PointerHandler.ApprovesTakeOverByAnything
            onTapped: page.forceActiveFocus()
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.spacingS

            SearchField {
                id: search
                width: parent.width
                view: view
                onReleased: page.forceActiveFocus()
            }

            Row {
                width: parent.width
                spacing: Theme.spacingM

                CategoryRail {
                    id: rail
                    // Above the content, so a narrow rail's tooltips overlap it
                    z: 1
                    view: view
                }

                Item {
                    width: parent.width - rail.width - Theme.spacingM
                    height: Math.max(pages.implicitHeight, none.implicitHeight)

                    NoResults {
                        id: none
                        width: parent.width
                        visible: view.filtering && !view.hasResults
                        query: view.query
                    }

                    // Every page is built once; only the open one (or those with a match) shows
                    Column {
                        id: pages
                        width: parent.width
                        spacing: view.filtering ? Theme.spacingL : 0

                        GeneralPage {
                            view: view
                        }
                        PlacesPage {
                            view: view
                        }
                        SecretsPage {
                            view: view
                        }
                        ActionsPage {
                            view: view
                        }
                        TranslationPage {
                            view: view
                            // The running daemon's translator, so the engine installs from here
                            translator: root.pluginService?.pluginDaemonInstances?.[root.pluginId]?.translator ?? null
                        }
                        CloudPage {
                            view: view
                        }
                        ToolsPage {
                            view: view
                            // The running daemon's probe and installer, so a missing package installs from here
                            tools: root.pluginService?.pluginDaemonInstances?.[root.pluginId]?.tools ?? null
                        }
                        AdvancedPage {
                            view: view
                            onResetRequested: root.reset(pages)
                        }
                    }
                }
            }
        }
    }
}
