import QtQuick
import qs.Common

// Stands in for DMS's DKeycap offscreen: a small key with its label
Rectangle {
    property alias text: label.text
    property alias textColor: label.color

    implicitWidth: Math.max(label.implicitWidth + Theme.spacingS * 2, implicitHeight)
    implicitHeight: Math.round(label.font.pixelSize * 2)
    radius: Theme.cornerRadiusXS
    color: Theme.surfaceContainerHighest

    StyledText {
        id: label
        anchors.centerIn: parent
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.secondary
    }
}
