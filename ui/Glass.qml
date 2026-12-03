import QtQuick
import QtQuick.Effects
import qs.Common

// A bar of the wide preview (Space) on frosted glass: what lies under it of the preview,
// blurred under the theme's surface, so its words read on any picture or page, in the same
// tint as the bands of the pane (Pane.qml's band) in both themes. The bars sit flush on the
// preview's card: each rounds only its outer corners (topRadius, bottomRadius). The blur is
// built only while the bar shows: nothing of it costs anything in the list.
Item {
    id: glass

    // What it lies over
    property Item look: null
    // Its words and icons, and its tint
    property color ink: Theme.surfaceText
    readonly property color tint: Theme.withAlpha(Theme.surfaceContainer, 0.88)
    // A bar's height when its pane gives none (ui/PlacePane.qml's foot)
    implicitHeight: Theme.buttonHeightS
    property real radius: height / 2
    property real topRadius: radius
    property real bottomRadius: radius
    // No glass of its own: it lies on a band that already has one (ui/Pane.qml's OCR line)
    property bool plain: false

    Loader {
        anchors.fill: parent
        active: glass.visible && !glass.plain && glass.look !== null
        sourceComponent: frost
    }

    Component {
        id: frost

        Item {
            ShaderEffectSource {
                id: under

                anchors.fill: parent
                visible: false
                sourceItem: glass.look
                live: true
                // Read again when the bar or the preview moves or changes size
                sourceRect: !glass.look ? Qt.rect(0, 0, 0, 0) : (glass.x, glass.y, glass.width, glass.height, glass.look.width, glass.look.height, glass.mapToItem(glass.look, 0, 0, glass.width, glass.height))
            }

            MultiEffect {
                anchors.fill: parent
                visible: !glass.plain
                source: under
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 32
                blur: 1
                // Its round ends
                maskEnabled: true
                maskSource: ends
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Rectangle {
                id: ends

                anchors.fill: parent
                visible: false
                layer.enabled: true
                topLeftRadius: glass.topRadius
                topRightRadius: glass.topRadius
                bottomLeftRadius: glass.bottomRadius
                bottomRightRadius: glass.bottomRadius
            }
        }
    }

    // Opaque enough that the words read over any page or picture blurred under it
    Rectangle {
        anchors.fill: parent
        visible: !glass.plain
        topLeftRadius: glass.topRadius
        topRightRadius: glass.topRadius
        bottomLeftRadius: glass.bottomRadius
        bottomRightRadius: glass.bottomRadius
        color: glass.tint
    }
}
