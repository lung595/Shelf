import QtQuick
import Quickshell.Widgets
import qs.Common

// Copied: one light crosses what it fills (a row of the list, the contact card's address), in
// its colour, in place of a toast while the panel shows (still under reduced motion, as M3's
// effects: it moves nothing)
ClippingRectangle {
    id: sheen

    required property color tint

    function restart() {
        cross.restart();
    }

    anchors.fill: parent
    color: "transparent"
    visible: cross.running

    Rectangle {
        id: glint

        width: parent.width * 0.5
        height: parent.height
        gradient: Gradient {
            orientation: Gradient.Horizontal

            GradientStop {
                position: 0
                color: Theme.withAlpha(sheen.tint, 0)
            }
            GradientStop {
                position: 0.5
                color: Theme.withAlpha(sheen.tint, 0.26)
            }
            GradientStop {
                position: 1
                color: Theme.withAlpha(sheen.tint, 0)
            }
        }

        NumberAnimation {
            id: cross

            target: glint
            property: "x"
            from: -glint.width
            to: sheen.width
            duration: Theme.expressiveDurations.expressiveDefaultSpatial * 1.2
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
        }
    }
}
