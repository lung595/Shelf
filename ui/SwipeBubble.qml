import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell

// Two fingers across the touchpad (ui/ShelfFace.qml swipe): the bubble comes in from the
// panel's edge with the fingers, as Firefox's and Android's predictive back. Its ring fills
// with the way gone; past the end it turns into a primary cookie with a little pop, and a
// release then goes back or forward. Let go short and it slides out, nothing done.
Item {
    id: bubble

    // How far the fingers went, 0 to 1 (1: a release acts)
    property real t: 0
    // Forward (the right edge), else back (the left one)
    property bool ahead: false
    // The fingers are on: it follows them as they are, else it eases out
    property bool live: false
    // The way gone, kept as the fingers left it while the bubble goes
    property real kept: 0
    readonly property real k: live ? t : kept
    readonly property bool armed: k >= 1
    // Half a button: a hint at the edge, as Firefox's 24 to 40 px circle
    readonly property real size: Theme.buttonHeightM * 0.58

    width: size
    height: size
    // In from its edge with the fingers, a little slower than they go
    x: ahead ? parent.width - shown * (size + Theme.spacingS) : -size + shown * (size + Theme.spacingS)
    anchors.verticalCenter: parent.verticalCenter
    visible: shown > 0.01
    opacity: Math.min(1, shown * 2.5)

    // 0 to 1 on screen; eased when the fingers leave, to the spot they left it at while on
    property real shown: live ? 1 - Math.pow(1 - Math.min(1, t), 2) : 0

    onTChanged: if (live)
        kept = t
    Behavior on shown {
        enabled: !bubble.live
        Motion.Spatial {}
    }

    Shell.MorphShape {
        id: shape

        anchors.centerIn: parent
        width: bubble.size
        height: width
        fromShape: "circle"
        toShape: "cookie9"
        // The cookie shows its scallops only at the end, so the turn says "it will go"
        progress: bubble.armed ? 1 : Math.pow(bubble.k, 3) * 0.35
        color: bubble.armed ? Theme.primary : Theme.surfaceContainerHighest
        rotation: bubble.k * 40 + (bubble.armed ? 20 : 0)
        scale: bubble.armed ? 1.08 : 0.7 + 0.3 * bubble.k

        Behavior on progress {
            Motion.Spatial {}
        }
        Behavior on color {
            Motion.Tint {}
        }
        Behavior on rotation {
            Motion.Spatial {}
        }
        Behavior on scale {
            Motion.Spatial {}
        }
    }

    DRingGauge {
        anchors.centerIn: parent
        width: bubble.size * 0.86
        height: width
        strokeWidth: 1.5
        value: Math.min(1, bubble.k)
        ringColor: Theme.primary
        opacity: bubble.armed ? 0 : 1

        Behavior on opacity {
            Motion.Effect {}
        }
    }

    DIcon {
        anchors.centerIn: parent
        name: bubble.ahead ? "arrow_forward" : "arrow_back"
        size: Theme.iconSizeSmall
        color: bubble.armed ? Theme.primaryText : Theme.surfaceText

        Behavior on color {
            Motion.Tint {}
        }
    }
}
