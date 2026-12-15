import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "Keys.js" as Keys

// The apps whose copies leave the clipboard history (Secrets, Ignore copies from), saved as their
// app ids. Like FolderList: a card with its label and help, a field and Add, then each app with
// its Remove button. It loads and saves itself as DMS's setting widgets do.
Rectangle {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property var value: []
    readonly property alias field: field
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
    // Keys.value() drops what is not an app id, and a second copy
    function add() {
        value = Keys.value(settingKey, value.concat([field.text.trim()]));
        field.text = "";
    }
    function remove(app) {
        value = value.filter(a => a !== app);
    }

    Component.onCompleted: Qt.callLater(loadValue)
    onValueChanged: {
        const settings = loading ? null : findSettings();
        if (settings)
            settings.saveValue(settingKey, value);
    }

    width: parent ? parent.width : 0
    height: visible ? column.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    Column {
        id: column
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        spacing: Theme.spacingS

        Item {
            width: parent.width
            height: texts.implicitHeight

            DIcon {
                id: glyph
                anchors.verticalCenter: parent.verticalCenter
                name: "block"
                size: Theme.iconSizeMedium
                color: Theme.primary
            }
            Column {
                id: texts
                anchors.left: glyph.right
                anchors.leftMargin: Theme.spacingM
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXXS
                StyledText {
                    width: parent.width
                    text: list.label
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }
                StyledText {
                    width: parent.width
                    text: list.description
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }

        Item {
            width: parent.width
            height: Math.max(field.height, adder.height)

            DTextField {
                id: field
                anchors.left: parent.left
                anchors.leftMargin: glyph.size + Theme.spacingM
                anchors.right: adder.left
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                placeholderText: "org.keepassxc.KeePassXC"
                onAccepted: list.add()
            }
            ActionButton {
                id: adder
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Add")
                enabled: list.value.length < Keys.SETTINGS[list.settingKey].max
                onClicked: list.add()
            }
        }

        Repeater {
            model: list.value

            Item {
                id: app
                required property string modelData
                width: column.width
                height: Math.max(name.implicitHeight, drop.height)

                StyledText {
                    id: name
                    anchors.left: parent.left
                    anchors.leftMargin: glyph.size + Theme.spacingM
                    anchors.right: drop.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    text: app.modelData
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }
                ActionButton {
                    id: drop
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.trFor("shelf", "Remove")
                    onClicked: list.remove(app.modelData)
                }
            }
        }
    }
}
