import QtQuick
import "Keys.js" as Keys

// One list setting with no widget of its own (TileList draws two of them as one card): it loads
// and saves itself as FolderList does, through the PluginSettings above it, and the reset sets
// `value` like any widget's.
Item {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property var value: defaultValue
    property bool loading: false

    function findSettings() {
        for (let item = list.parent; item; item = item.parent)
            if (item.saveValue !== undefined && item.loadValue !== undefined)
                return item;
        return null;
    }
    // Each save makes DMS reload the page: only a different list is taken, so no save follows
    function loadValue() {
        const settings = findSettings();
        if (!settings || !settings.pluginService)
            return;
        const saved = Keys.value(settingKey, settings.loadValue(settingKey, defaultValue));
        if (JSON.stringify(saved) === JSON.stringify(value))
            return;
        loading = true;
        value = saved;
        loading = false;
    }

    Component.onCompleted: Qt.callLater(loadValue)
    onValueChanged: {
        const settings = loading ? null : findSettings();
        if (settings)
            settings.saveValue(settingKey, value);
    }
}
