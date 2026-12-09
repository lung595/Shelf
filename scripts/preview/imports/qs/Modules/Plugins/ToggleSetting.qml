import QtQuick
import qs.Common

// DMS's ToggleSetting offscreen: loads a moment after it is built, saves each
// change once it has loaded. Adapted from orbitBluetooth's test stub (same author).
SettingRow {
    id: toggle
    property bool defaultValue: false
    property bool value: defaultValue
    property bool isInitialized: false

    function loadValue() {
        const settings = findSettings();
        if (settings && settings.pluginService) {
            value = settings.loadValue(settingKey, defaultValue);
            isInitialized = true;
        }
    }
    Component.onCompleted: Qt.callLater(loadValue)
    onValueChanged: {
        const settings = isInitialized ? findSettings() : null;
        if (settings)
            settings.saveValue(settingKey, value);
    }

    Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 52
        height: 30
        radius: height / 2
        color: toggle.value ? Theme.primary : Theme.surfaceContainerHighest
        border.width: toggle.value ? 0 : 2
        border.color: Theme.outline
        Rectangle {
            width: toggle.value ? 22 : 16
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: toggle.value ? 26 : 7
            color: toggle.value ? Theme.primaryText : Theme.outline
        }
    }
}
