import QtQuick
import Quickshell.Widgets
import qs.Common

// Behind the wide preview (Space): an even darkened scrim over the whole pane with a light wash
// of the item's accent, so the margin around the preview and the bars over it read as frosted
// glass. No copy of the picture: blurred, its words showed as ghosts in the empty bands.
ClippingRectangle {
    id: ambient

    // The item's accent (ShelfFace.accent), and whether the pane is wide
    property color accent: Theme.primary
    property bool on: false

    radius: Theme.cornerRadiusL
    // Even all over, a little see-through: the preview stands out in both themes
    color: Qt.tint(Theme.withAlpha(Theme.scrimColor, 0.72), Theme.withAlpha(accent, 0.12))
    opacity: on ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        id: fade

        Motion.Fade {
            out: fade.targetValue === 0
        }
    }
}
