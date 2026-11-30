import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Preview stand-in for DMS's app icon (Widgets/AppIconRenderer.qml): a "material:" icon is drawn
// as DMS does, any other (a desktop icon name) as a tonal square with fallbackText, since the
// preview has no icon theme. Not loaded by the plugin.
Item {
    id: root

    required property string iconValue
    required property int iconSize
    property string fallbackText: "A"
    property color iconColor: Theme.surfaceText

    width: iconSize
    height: iconSize
    visible: iconValue !== ""

    DIcon {
        visible: root.iconValue.startsWith("material:")
        anchors.centerIn: parent
        name: root.iconValue.slice(9)
        size: root.iconSize
        color: root.iconColor
    }
    Rectangle {
        visible: !root.iconValue.startsWith("material:")
        anchors.fill: parent
        radius: Theme.cornerRadiusS
        color: Theme.secondaryContainer
        StyledText {
            anchors.centerIn: parent
            text: root.fallbackText
            font.pixelSize: root.iconSize * 0.5
            font.weight: Font.Medium
            color: Theme.onSecondaryContainer
        }
    }
}
