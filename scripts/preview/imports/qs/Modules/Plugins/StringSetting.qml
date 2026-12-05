import QtQuick
import qs.Common
import qs.DCommon.Widgets

// DMS's StringSetting offscreen: its label and help over a one-line field, which loads once
// built and saves what was typed when Enter is pressed or the field loses the keys, as the
// shell's does
Column {
    id: root

    required property string settingKey
    required property string label
    property string description: ""
    property string placeholder: ""
    property string defaultValue: ""
    property string value: defaultValue
    property bool isInitialized: false

    function findSettings() {
        for (let item = root.parent; item; item = item.parent)
            if (item.saveValue !== undefined && item.loadValue !== undefined)
                return item;
        return null;
    }
    function loadValue() {
        const settings = findSettings();
        if (settings && settings.pluginService) {
            value = settings.loadValue(settingKey, defaultValue);
            field.text = value;
            isInitialized = true;
        }
    }
    function commit() {
        if (!isInitialized || field.text === value)
            return;
        value = field.text;
        const settings = findSettings();
        if (settings)
            settings.saveValue(settingKey, value);
    }

    width: parent ? parent.width : 0
    spacing: Theme.spacingS
    Component.onCompleted: Qt.callLater(loadValue)

    StyledText {
        text: root.label
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.Medium
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        visible: root.description !== ""
        text: root.description
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }
    DTextField {
        id: field

        width: parent.width
        placeholderText: root.placeholder
        onAccepted: root.commit()
        onInputFocusedChanged: {
            if (!inputFocused)
                root.commit();
        }
    }
}
