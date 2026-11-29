import QtQuick
import qs.Common

// Stands in for DMS's M3WaveProgress offscreen: a flat bar (no wave), track then fill
Item {
    id: bar
    property real value: 0
    property bool isPlaying: false
    property color fillColor: Theme.primary
    property color playheadColor: Theme.primary

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 2
        radius: 1
        color: Theme.withAlpha(Theme.surfaceText, 0.16)
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * Math.max(0, Math.min(1, bar.value))
        height: 2
        radius: 1
        color: bar.fillColor
    }
}
