import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "Keys.js" as Keys

// The apps whose copies leave the clipboard history (Secrets, Ignore copies from), saved as their
// app ids: a card around DMS's ListSetting, which loads, lists and saves them; its inputs are a
// field and Add, each app has its Remove button. What is not an app id, a second copy or one past
// the most is dropped (Keys.value), when added and when loaded.
Rectangle {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property alias value: setting.items
    readonly property alias field: field

    function loadValue() {
        setting.loadValue();
        const clean = Keys.value(settingKey, setting.items);
        if (JSON.stringify(clean) !== JSON.stringify(setting.items))
            setting.items = clean;
    }
    function add() {
        setting.items = Keys.value(settingKey, setting.items.concat([field.text.trim()]));
        field.text = "";
    }

    width: parent ? parent.width : 0
    height: visible ? setting.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    ListSetting {
        id: setting
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        settingKey: list.settingKey
        label: list.label
        description: list.description
        defaultValue: list.defaultValue

        inputs: Item {
            width: setting.width
            height: Math.max(field.height, adder.height)

            DTextField {
                id: field
                anchors.left: parent.left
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

        delegate: Item {
            id: app
            required property string modelData
            required property int index
            width: setting.width
            height: Math.max(name.implicitHeight, drop.height)

            StyledText {
                id: name
                anchors.left: parent.left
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
                onClicked: setting.removeItem(app.index)
            }
        }
    }
}
