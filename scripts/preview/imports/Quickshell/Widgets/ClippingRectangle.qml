import QtQuick
import QtQuick.Effects

// Preview stand-in for Quickshell's ClippingRectangle: clips to its rounded corners on the GPU
// (face.sh renders there), to its square box under the software renderer, which draws no effect
Rectangle {
    id: box

    clip: true
    layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && radius > 0
    layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: corners
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }

    Rectangle {
        id: corners

        anchors.fill: parent
        radius: box.radius
        visible: false
        layer.enabled: true
    }
}
