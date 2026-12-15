import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A row of the settings page that is not a setting: an icon, the label and the help
// line of its index entry, and an optional control at its end (a child). A calm tonal
// card, the look of Shelf's face. `settingKey` names its index entry, so a search
// lights it like any setting.
Rectangle {
    id: note

    required property string settingKey
    property string icon: "info"
    property string label: ""
    property string description: ""
    default property alias control: slot.data

    width: parent ? parent.width : 0
    height: visible ? Math.max(56, texts.implicitHeight + Theme.spacingM * 2) : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    DIcon {
        id: glyph
        x: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        name: note.icon
        size: Theme.iconSizeMedium
        color: Theme.primary
    }
    Column {
        id: texts
        anchors.left: glyph.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: slot.left
        anchors.rightMargin: slot.width > 0 ? Theme.spacingM : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXXS
        StyledText {
            width: parent.width
            text: note.label
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }
        StyledText {
            width: parent.width
            text: note.description
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
    Item {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: childrenRect.width > 0 ? Theme.spacingM : 0
        anchors.verticalCenter: parent.verticalCenter
        width: childrenRect.width
        height: childrenRect.height
    }
}
