import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Stands in for DMS's SettingsRow (DCommon/Settings) offscreen: an icon, a title and its subtitle,
// and the trailing controls at the end, on its own rounded surface outside a group
Item {
    id: root

    readonly property bool isSettingsRow: true
    property string settingKey: ""
    property string title: ""
    property string subtitle: ""
    property string iconName: ""
    property bool iconBox: false
    property bool paintBackground: !(parent?.isSettingsGroupHost ?? false)
    property real paddingH: Theme.spacingL + Theme.spacingXS
    property real paddingV: Theme.spacingL
    property real minHeight: subtitle !== "" ? 72 : Theme.listItemHeight
    default property alias trailing: trailingSlot.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(minHeight, Math.max(texts.implicitHeight, trailingSlot.height) + paddingV * 2)
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        visible: root.paintBackground
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer
    }
    DIcon {
        id: glyph
        x: root.paddingH
        anchors.verticalCenter: parent.verticalCenter
        visible: root.iconName !== ""
        name: root.iconName
        size: Theme.iconSize
        color: Theme.primary
    }
    Column {
        id: texts
        anchors.left: glyph.visible ? glyph.right : parent.left
        anchors.leftMargin: glyph.visible ? Theme.spacingL : root.paddingH
        anchors.right: trailingSlot.left
        anchors.rightMargin: trailingSlot.width > 0 ? Theme.spacingL : 0
        anchors.verticalCenter: parent.verticalCenter
        StyledText {
            width: parent.width
            text: root.title
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }
        StyledText {
            width: parent.width
            visible: text !== ""
            text: root.subtitle
            wrapMode: Text.WordWrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
    Row {
        id: trailingSlot
        anchors.right: parent.right
        anchors.rightMargin: root.paddingH
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingS
    }
}
