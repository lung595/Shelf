import QtQuick
import qs.Common

// Stands in for DMS's DButton offscreen: a pill with its icon and label, coloured by its variant
// as DMS's own (filled, tonal, outlined, text; danger turns each red) so a "text" button is no pill
Rectangle {
    id: button
    property string text: ""
    property string iconName: ""
    property string variant: "filled"
    property bool danger: false
    property bool busy: false
    property var tooltipText: null
    signal clicked

    implicitWidth: row.implicitWidth + Theme.spacingL * 2
    implicitHeight: Theme.buttonHeightS
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: variant === "tonal" ? (danger ? Theme.errorContainer : Theme.secondaryContainer) : variant === "outlined" || variant === "text" ? "transparent" : danger ? Theme.error : Theme.primary
    border.width: variant === "outlined" ? Theme.outlineWidth : 0
    border.color: Theme.outline

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Theme.spacingXS
        DIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: button.iconName
            size: Theme.iconSize
            color: label.color
            visible: button.iconName !== ""
        }
        StyledText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            color: button.variant === "tonal" ? (button.danger ? Theme.onErrorContainer : Theme.onSecondaryContainer) : button.variant === "outlined" || button.variant === "text" ? (button.danger ? Theme.error : Theme.primary) : button.danger ? Theme.onError : Theme.primaryText
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
