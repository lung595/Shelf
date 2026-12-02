import QtQuick
import QtQuick.Effects
import qs.Common

// The soft edges of what scrolls: what goes past an edge melts into whatever is behind it. A
// mask on the view's own alpha, never a painted colour: the panel is tinted glass, and a strip
// in a guessed surface colour (DMS's fadeEdges) shows as a grey slab over it. Each edge comes
// in with the distance scrolled past it, as Material's fading edge does, so a list at its top
// has a sharp top. On the view, beside this item (not inside it: a Flickable's children scroll):
//     layer.enabled: edges.needed
//     layer.effect: edges.effect
Item {
    id: edges

    required property Flickable target
    property real length: Theme.spacingXL
    readonly property real above: Math.min(1, Math.max(0, (target.contentY - target.originY) / length))
    readonly property real below: Math.min(1, Math.max(0, (target.originY + target.contentHeight - target.height - target.contentY) / length))
    // Only a view with something to scroll is drawn through the mask: one that fits stays as it is
    readonly property bool needed: target.contentHeight > target.height + 1
    readonly property real reach: height > 0 ? Math.min(0.5, length / height) : 0
    readonly property Component effect: Component {
        MultiEffect {
            maskEnabled: true
            maskSource: edges
            // A smooth step over the mask's whole alpha
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    x: target.x
    y: target.y
    width: target.width
    height: target.height
    visible: false
    layer.enabled: needed

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 1 - edges.above)
            }
            GradientStop {
                position: edges.reach
                color: "black"
            }
            GradientStop {
                position: 1 - edges.reach
                color: "black"
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 1 - edges.below)
            }
        }
    }
}
