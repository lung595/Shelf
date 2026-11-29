import QtQuick
import qs.Common

// Stands in for DMS's DButton offscreen: a pill with its icon and label, tonal
// colours and the danger variant the header's "Clear all?" uses
Rectangle {
    id: button
    property string text: ""
    property string iconName: ""
    property string variant: "filled"
    property bool danger: false
    property var tooltipText: null
    signal clicked

    implicitWidth: row.implicitWidth + Theme.spacingL * 2
    implicitHeight: Theme.buttonHeightS
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    color: danger ? Theme.errorContainer : Theme.secondaryContainer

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
            color: button.danger ? Theme.onErrorContainer : Theme.onSecondaryContainer
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
