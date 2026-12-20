import QtQuick
import qs.Common

// Stands in for DMS's StateLayer offscreen: a MouseArea that tints its parent's shape with
// stateColor at M3's hover, focus and press opacities, under what the use site declares.
// No ripple and no tooltip.
MouseArea {
    id: root

    property bool disabled: false
    property bool hovered: containsMouse
    property bool focused: false
    property color stateColor: Theme.surfaceText
    property real cornerRadius: parent && parent.radius !== undefined ? parent.radius : Theme.cornerRadius
    property var tooltipText: null
    property string tooltipSide: "bottom"
    property bool isPressed: pressed
    property int enabledCursorShape: Qt.PointingHandCursor
    readonly property real stateOpacity: disabled ? 0 : isPressed ? Theme.stateLayerPressed : focused ? Theme.stateLayerFocus : hovered ? Theme.stateLayerHover : 0

    anchors.fill: parent
    cursorShape: disabled ? Qt.ArrowCursor : enabledCursorShape
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton

    Rectangle {
        anchors.fill: parent
        z: -1
        radius: root.cornerRadius
        color: Theme.withAlpha(root.stateColor, root.stateOpacity)
    }
}
