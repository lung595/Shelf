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
    property string tooltipSide: "bottom"
    property int buttonHeight: Theme.buttonHeightS
    // As DMS's: the ink of its icon and label, a width its label elides past, less padding
    // around a small button
    property color textColor: variant === "tonal" ? (danger ? Theme.onErrorContainer : Theme.onSecondaryContainer) : variant === "outlined" || variant === "text" ? (danger ? Theme.error : Theme.primary) : danger ? Theme.onError : Theme.primaryText
    property real maximumWidth: Infinity
    readonly property real horizontalPadding: buttonHeight <= Theme.buttonHeightXS ? Theme.spacingM : Theme.spacingL
    signal clicked

    implicitWidth: Math.min(maximumWidth, row.implicitWidth + horizontalPadding * 2)
    implicitHeight: buttonHeight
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
            size: Theme.iconSize - 4
            color: label.color
            visible: button.iconName !== ""
        }
        StyledText {
            id: label
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, button.maximumWidth - button.horizontalPadding * 2 - (button.iconName !== "" ? Theme.iconSize - 4 + row.spacing : 0)))
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            text: button.text
            font.weight: Font.Medium
            color: button.textColor
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
