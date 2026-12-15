import QtQuick
import qs.Common

// Stands in for DMS's DBadge offscreen: a small primary pill with its text, or with none
// M3E's small badge, a 6 px dot
Rectangle {
    property alias text: label.text
    property alias textColor: label.color

    implicitWidth: text ? Math.max(implicitHeight, label.implicitWidth + Theme.spacingS * 2) : implicitHeight
    implicitHeight: text ? Math.round(label.font.pixelSize * 1.6) : Theme.spacingXS + Theme.spacingXXS
    radius: height / 2
    color: Theme.primary

    StyledText {
        id: label
        anchors.centerIn: parent
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.primaryText
        visible: text !== ""
    }
}
