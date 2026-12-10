import QtQuick

// Stands in for DMS's ElevationShadow offscreen: the surface it is given (targetColor,
// targetRadius), over a few dark rounded boxes each a little larger and lower, where DMS
// blurs one in a shader
Item {
    id: root

    property var level: null
    property real fallbackOffset: 4
    property color targetColor: Theme.surface
    property real targetRadius: 0
    property real shadowOpacity: 1
    property bool shadowEnabled: true

    Repeater {
        model: root.shadowEnabled ? 4 : 0

        Rectangle {
            required property int index
            readonly property real grown: (index + 1) * (root.level?.blurPx ?? 8) / 8

            x: -grown
            y: -grown + (root.level?.offsetY ?? root.fallbackOffset) * (index + 1) / 4
            width: root.width + grown * 2
            height: root.height + grown * 2
            radius: root.targetRadius + grown
            color: Theme.withAlpha(Theme.scrimColor, (root.level?.alpha ?? 0.25) * root.shadowOpacity / 4)
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.targetRadius
        color: root.targetColor
    }
}
