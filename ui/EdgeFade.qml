import QtQuick
import QtQuick.Effects
import qs.Common

// The soft edges of what scrolls, as Apple's progressive blur: what nears an edge blurs, then
// melts into whatever is behind it. Drawn from the view's own picture, never a painted colour:
// the panel is tinted glass, and a strip in a guessed surface colour (DMS's fadeEdges) shows as
// a grey slab over it. Each edge comes in with the distance scrolled past it, as Material's
// fading edge does, so a list at its top has a sharp top. On the view, beside this item (not
// inside it: a Flickable's children scroll):
//     layer.enabled: edges.needed
//     layer.effect: edges.effect
Item {
    id: edges

    required property Flickable target
    property real length: Theme.spacingXL * 1.5
    // A list of short rows turns this off: a row half blurred reads as a fault of the drawing,
    // not as a hint that more scrolls. Its edges then only fade
    property bool blurred: true
    readonly property real above: Math.min(1, Math.max(0, (target.contentY - target.originY) / length))
    readonly property real below: Math.min(1, Math.max(0, (target.originY + target.contentHeight - target.height - target.contentY) / length))
    // Only a view with something to scroll is drawn through the masks: one that fits stays as it is
    readonly property bool needed: target.contentHeight > target.height + 1
    readonly property real reach: height > 0 ? Math.min(0.5, length / height) : 0
    readonly property Component effect: Component {
        // The view's picture twice: sharp in the middle, blurred toward the edges, the two
        // crossfading so the blur grows with the nearness of the edge
        Item {
            property var source

            MultiEffect {
                anchors.fill: parent
                source: parent.source
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: sharp
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            MultiEffect {
                anchors.fill: parent
                visible: edges.blurred
                source: parent.source
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 32
                blur: 1
                maskEnabled: true
                maskSource: soft
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
    }

    x: target.x
    y: target.y
    width: target.width
    height: target.height

    // Where the sharp picture shows: all of the middle, fading out over each edge
    Item {
        id: sharp

        anchors.fill: parent
        visible: false
        layer.enabled: edges.needed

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

    // Where the blurred picture shows: none in the middle, most of it near each edge, then less
    // at the very edge, so the content dissolves rather than stops
    Item {
        id: soft

        anchors.fill: parent
        visible: false
        layer.enabled: edges.needed

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.rgba(0, 0, 0, edges.above * 0.35)
                }
                GradientStop {
                    position: edges.reach * 0.4
                    color: Qt.rgba(0, 0, 0, edges.above)
                }
                GradientStop {
                    position: edges.reach
                    color: "transparent"
                }
                GradientStop {
                    position: 1 - edges.reach
                    color: "transparent"
                }
                GradientStop {
                    position: 1 - edges.reach * 0.4
                    color: Qt.rgba(0, 0, 0, edges.below)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, edges.below * 0.35)
                }
            }
        }
    }
}
