import QtQuick
import qs.Common
import qs.DCommon.Widgets

// DMS's SelectionSetting offscreen: a string value, options as {label, value},
// loads once built and saves every change, as the shell's does.
// Adapted from orbitBluetooth's test stub (same author).
SettingRow {
    id: sel
    property var options: []
    property string defaultValue: ""
    property string value: defaultValue
    controlWidth: 130

    function loadValue() {
        const settings = findSettings();
        if (settings && settings.pluginService)
            value = settings.loadValue(settingKey, defaultValue);
    }
    Component.onCompleted: loadValue()
    onValueChanged: {
        const settings = findSettings();
        if (settings)
            settings.saveValue(settingKey, value);
    }

    readonly property string shown: {
        const o = options.find(x => String(x.value !== undefined ? x.value : x) === value);
        return o === undefined ? value : (o.label !== undefined ? o.label : String(o));
    }
    Rectangle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 130
        height: 36
        radius: Theme.cornerRadiusS
        color: Theme.surfaceContainerHigh
        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM
            anchors.right: chevron.left
            anchors.verticalCenter: parent.verticalCenter
            text: sel.shown
            wrapMode: Text.NoWrap
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.surfaceText
        }
        DIcon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            name: "expand_more"
            size: 18
            color: Theme.surfaceVariantText
        }
    }
}
