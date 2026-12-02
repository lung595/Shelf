import QtQuick
import qs.Common

// Stands in for DMS's DBadge offscreen: a small primary pill with its text
Rectangle {
    property alias text: label.text

    implicitWidth: label.implicitWidth + Theme.spacingS * 2
    implicitHeight: Math.round(label.font.pixelSize * 1.6)
    radius: height / 2
    color: Theme.primary

    StyledText {
        id: label
        anchors.centerIn: parent
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surface
    }
}
