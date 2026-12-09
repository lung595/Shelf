import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions

// Up to three of the ticked rows as small cards held like a hand of cards: a picture's own
// thumbnail, a colour's own tint, its kind's icon for any other (a secret is a key, never its
// text). The first ticked is in front, the next two behind on its left and right. `open` (0 to
// 1) spreads the hand. The bar's "Drag" button holds a tiny one (ui/Bar.qml), the drag's
// picture a larger one with the count on a badge.
Item {
    id: fan

    // [{ kind, src, tint }], the first ticked first
    property var rows: []
    // One card's side
    property real card: 16
    property real open: 0
    // What stands behind the hand: each card is rimmed with it, so two cards never merge
    property color rim: Theme.secondaryContainer
    // A card and the icon on it: on a tonal button, the button's own ink (a little of its
    // ground in it, to sit quieter than the words) and ground swapped, so the hand reads as its icon
    property color paper: Qt.tint(Theme.secondaryContainer, Theme.withAlpha(Theme.onSecondaryContainer, 0.82))
    property color ink: Theme.secondaryContainer
    // The count on a badge at the hand's corner; 0 for none
    property int count: 0
    readonly property var held: rows.slice(0, 3)
    // How far a side card leans and stands off: a little at rest, more when open
    readonly property real lean: 9 + 7 * open
    readonly property real off: card * (0.3 + 0.14 * open)

    implicitWidth: card + (held.length > 1 ? off * 2 : 0)
    implicitHeight: card

    Repeater {
        model: fan.held

        ClippingRectangle {
            id: sheet

            required property var modelData
            required property int index
            // -1 left, 0 middle, 1 right; two cards share the middle
            readonly property real slot: fan.held.length === 2 ? index - 0.5 : [0, -1, 1][index]

            objectName: "fanCard"
            x: (fan.width - width) / 2 + slot * fan.off
            // A side card sits a little lower, as on an arc
            y: (fan.height - height) / 2 + Math.abs(slot) * fan.card * 0.06
            z: fan.held.length - index
            width: fan.card
            height: fan.card
            radius: fan.card * 0.24
            rotation: slot * fan.lean
            transformOrigin: Item.Bottom
            color: modelData.tint ? modelData.tint : fan.paper
            border.width: Math.max(1, fan.card / 24)
            border.color: fan.rim
            antialiasing: true

            Image {
                anchors.fill: parent
                anchors.margins: sheet.border.width
                visible: (sheet.modelData.src ?? "") !== ""
                source: sheet.modelData.src ?? ""
                sourceSize: Qt.size(96, 96)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            DIcon {
                anchors.centerIn: parent
                visible: !sheet.modelData.src && !sheet.modelData.tint
                // A side card's icon is half hidden at rest: it comes with the hand's opening
                opacity: sheet.slot === 0 ? 1 : fan.open
                name: Actions.glyph[sheet.modelData.kind] ?? "draft"
                size: fan.card * 0.66
                color: fan.ink
            }
        }
    }

    Rectangle {
        objectName: "fanCount"
        visible: fan.count > 0
        z: 4
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: -width * 0.3
        anchors.topMargin: -height * 0.3
        width: Math.max(height, tally.implicitWidth + Theme.spacingS)
        height: Math.round(fan.card * 0.46)
        radius: height / 2
        color: Theme.primary
        border.width: Math.max(1, fan.card / 24)
        border.color: fan.rim

        StyledText {
            id: tally

            anchors.centerIn: parent
            text: fan.count
            // Not a token: the badge scales with the card, and the count must fill it at any size
            font.pixelSize: Math.round(parent.height * 0.62)
            font.weight: Theme.fontWeightMedium
            color: Theme.primaryText
        }
    }
}
