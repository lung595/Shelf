import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets

// The confirmation that files went on the shelf from a place or a folder's columns (Ctrl+S, the
// menu's Keep): ShelfFace.shelved(from, look, count) plays it here. from: the rect they left, in
// the face; look: a picture's url, else a Material icon's name; count: how many went.
// shortcut: a placeholder, the badge fading where the files were; the real animation is drawn next
Item {
    id: fx

    required property var face
    property rect from: Qt.rect(0, 0, 0, 0)
    property string look: ""
    property int count: 0
    readonly property bool picture: look.includes("/")

    function play(from, look, count) {
        fx.from = from;
        fx.look = look;
        fx.count = count;
        badge.opacity = 1;
        fade.restart();
    }

    anchors.fill: parent
    z: 100
    visible: badge.opacity > 0

    ClippingRectangle {
        id: badge

        x: fx.from.x + Theme.spacingS
        y: fx.from.y + (fx.from.height - height) / 2
        width: Theme.buttonHeightS
        height: width
        radius: Theme.cornerRadiusM
        color: Theme.primary
        opacity: 0

        Image {
            anchors.fill: parent
            visible: fx.picture
            source: fx.picture ? fx.look : ""
            sourceSize: Qt.size(width * 2, height * 2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        DIcon {
            anchors.centerIn: parent
            visible: !fx.picture
            name: fx.look
            size: Theme.iconSize - 4
            color: Theme.primaryText
        }
    }

    // Hand to hand with the badge, it says how many when more than one went
    StyledText {
        anchors.left: badge.right
        anchors.leftMargin: Theme.spacingXS
        anchors.verticalCenter: badge.verticalCenter
        visible: fx.count > 1
        opacity: badge.opacity
        text: "×" + fx.count
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: Theme.primary
    }

    Motion.Effect {
        id: fade

        target: badge
        property: "opacity"
        to: 0
        duration: Theme.expressiveDurations.expressiveSlowEffects
    }
}
