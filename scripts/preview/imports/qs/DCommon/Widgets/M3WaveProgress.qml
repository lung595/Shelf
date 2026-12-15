import QtQuick
import qs.Common

// Stands in for DMS's M3WaveProgress offscreen: a flat bar (no wave), track then fill, and
// DMS's seek handle with its gap when showHandle is on
Item {
    id: bar
    property real value: 0
    property bool isPlaying: false
    property color fillColor: Theme.primary
    property color playheadColor: Theme.primary
    property color trackColor: Theme.withAlpha(Theme.surfaceText, 0.16)
    property real lineWidth: 2
    property bool showHandle: false
    property real handleWidth: 0
    property real handleHeight: 0
    property color handleColor: "transparent"
    property real handleGap: 0
    readonly property real handleX: (width - handleWidth) * Math.max(0, Math.min(1, value))
    readonly property real gap: showHandle ? handleGap : 0

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: bar.showHandle ? bar.handleX + bar.handleWidth + bar.gap : 0
        width: Math.max(0, parent.width - x)
        height: bar.lineWidth
        radius: height / 2
        color: bar.trackColor
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: bar.showHandle ? Math.max(0, bar.handleX - bar.gap) : parent.width * Math.max(0, Math.min(1, bar.value))
        height: bar.lineWidth
        radius: height / 2
        color: bar.fillColor
    }
    Rectangle {
        visible: bar.showHandle
        anchors.verticalCenter: parent.verticalCenter
        x: bar.handleX
        width: bar.handleWidth
        height: bar.handleHeight
        radius: width / 2
        color: bar.handleColor
    }
}
