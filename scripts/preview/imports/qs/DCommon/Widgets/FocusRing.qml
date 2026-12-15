import QtQuick
import qs.Common

// Stands in for DMS's FocusRing offscreen: a ring around its parent, out by DMS's offset
Rectangle {
    anchors.fill: parent
    anchors.margins: -Theme.focusRingOffset
    radius: Math.min(Math.min(width, height) / 2, parent.radius + Theme.focusRingOffset)
    color: "transparent"
    border.width: Theme.focusRingWidth
    border.color: Theme.focusRingColor
    visible: parent.activeFocus
}
