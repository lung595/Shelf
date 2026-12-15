import QtQuick
import qs.Common

// Stands in for DMS's DLoadingIndicator offscreen: its active shape (38 of its 48) as a still
// disc, on its container when contained
Item {
    id: root
    property real size: 48
    property bool contained: false
    property color containerColor: Theme.primaryContainer
    property color color: Theme.primary
    property bool running: visible

    implicitWidth: size
    implicitHeight: size

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        visible: root.contained
        color: root.containerColor
    }
    Rectangle {
        anchors.centerIn: parent
        width: root.size * 38 / 48
        height: width
        radius: width / 2
        color: root.color
    }
}
