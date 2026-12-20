import QtQuick

// Stands in for DMS's PluginSettings offscreen: saves and loads go through
// pluginService.savePluginData / loadPluginData as in the shell, and, as there,
// the service is handed over after the page is built.
// Adapted from orbitBluetooth/tests/qml/stubs/qs/Modules/Plugins/PluginSettings.qml (same author).
Item {
    property string pluginId: ""
    property var pluginService: null
    readonly property bool hasPermission: true
    readonly property var log: console
    signal settingChanged
    // The settings page puts its widgets here, as DMS's own does
    default property alias content: column.data

    function loadValue(key, defaultValue) {
        return pluginService && pluginService.loadPluginData ? pluginService.loadPluginData(pluginId, key, defaultValue) : defaultValue;
    }
    function saveValue(key, value) {
        if (pluginService && pluginService.savePluginData) {
            pluginService.savePluginData(pluginId, key, value);
            settingChanged();
        }
    }

    implicitHeight: column.implicitHeight
    height: implicitHeight
    Column {
        id: column
        width: parent.width
    }
}
