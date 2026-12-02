import QtQuick
import qs.Common

// Stands in for DMS's M3WaveProgress offscreen: a flat bar (no wave), track then fill
Item {
    id: bar
    property real value: 0
    property bool isPlaying: false
    property color fillColor: Theme.primary
    property color playheadColor: Theme.primary
    property color trackColor: Theme.withAlpha(Theme.surfaceText, 0.16)
    property real lineWidth: 2

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: bar.lineWidth
        radius: height / 2
        color: bar.trackColor
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * Math.max(0, Math.min(1, bar.value))
        height: bar.lineWidth
        radius: height / 2
        color: bar.fillColor
    }
}
