import QtQuick

// Stands in for DMS's DActionButton offscreen: a round hit area with its icon
Item {
    id: button
    property string iconName: ""
    property int iconSize: 24
    property color iconColor: "white"
    property int buttonSize: 32
    property var tooltipText: null
    readonly property alias pressed: area.pressed
    signal clicked

    width: buttonSize
    height: buttonSize

    DIcon {
        anchors.centerIn: parent
        name: button.iconName
        size: button.iconSize
        color: button.iconColor
    }
    MouseArea {
        id: area
        anchors.fill: parent
        onClicked: button.clicked()
    }
}
