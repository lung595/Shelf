import QtQuick
import qs.Common
import qs.DCommon.Widgets

// proto(dragux), "volet": the drop map in the pane's place while a shelf file is dragged, or Alt
// is held, on the surface the row shares with the pane: where the Ctrl+K palette shows, in its
// words and its order. Nothing is added and the list does not move; a dragged row has its
// targets beside it. A family is a line that says what a drop on it does now; resting on it
// opens its choices under it, as a folder under a held file does in the Finder, and the other
// families step back to one thin line each.
Item {
    id: pane

    required property var face
    readonly property var map: face.dropMap
    readonly property bool keyed: face.mapByKey
    // The pane has the room for every place, a short one for four
    readonly property int most: height > Theme.listItemHeight * 7.5 ? 6 : 4
    readonly property real line: Theme.listItemHeight - Theme.spacingS
    // A family's line while another one is open
    readonly property real thin: Theme.buttonHeightS - Theme.spacingXS

    // The pointer moved: the family whose line or choices it is on, and the choice
    function aim() {
        const p = column.mapFromItem(face, face.dragPos.x, face.dragPos.y);
        if (p.x < -Theme.spacingS || p.x >= column.width + Theme.spacingS)
            return face.mapAim(-1, -1);
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            if (p.y >= card.y - column.spacing / 2 && p.y < card.y + card.height + column.spacing / 2)
                return face.mapAim(i, card.choiceAt(p.x, p.y - card.y));
        }
        face.mapAim(-1, -1);
    }

    // The middle of a family's line, or of the open family's choice, in the face
    function spot(family, choice) {
        const card = cards.itemAt(family);
        if (!card)
            return Qt.point(-1, -1);
        const chip = choice >= 0 ? card.chipAt(choice) : null;
        return chip ? chip.mapToItem(face, chip.width / 2, chip.height / 2) : card.mapToItem(face, card.width / 2, card.lineHeight / 2);
    }

    opacity: face.mapOn ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        Motion.Effect {}
    }

    StyledText {
        id: probe

        visible: false
        font.pixelSize: Theme.fontSizeMedium
    }
    FontMetrics {
        id: metrics

        font: probe.font
    }

    Column {
        id: column

        x: Theme.spacingS
        y: Theme.spacingS
        width: parent.width - Theme.spacingS * 2
        spacing: Theme.spacingXS

        Repeater {
            id: cards

            model: pane.map

            Rectangle {
                id: card

                required property var modelData
                required property int index
                readonly property bool open: index === pane.face.mapOpen
                readonly property bool lit: index === pane.face.mapHot && (!open || pane.face.mapChoice < 0)
                // Its line: thin while another family is open
                readonly property real lineHeight: pane.face.mapOpen >= 0 && !open ? pane.thin : pane.line
                // What a drop does now: the choice under the pointer, else the first one
                readonly property var aimed: modelData.choices[open && index === pane.face.mapHot && pane.face.mapChoice >= 0 ? pane.face.mapChoice : 0]
                // Three choices abreast when the longest fits a third, else two
                readonly property int abreast: modelData.choices.every(c => Theme.spacingS * 2 + Theme.fontSizeLarge + Theme.spacingXS + metrics.advanceWidth(I18n.trFor("shelf", c.label)) + (pane.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0) <= (grid.width - grid.spacing * 2) / 3) ? 3 : 2

                // The choice at x, y of the card, -1 on its line or between two
                function choiceAt(x, y) {
                    for (let i = 0; open && i < chips.count; i++) {
                        const chip = chips.itemAt(i);
                        if (x >= grid.x + chip.x && x < grid.x + chip.x + chip.width && y >= grid.y + chip.y && y < grid.y + chip.y + chip.height)
                            return i;
                    }
                    return -1;
                }
                function chipAt(i) {
                    return open ? chips.itemAt(i) : null;
                }

                width: column.width
                height: lineHeight + (open ? grid.height + Theme.spacingS : 0)
                radius: lit && !open ? Math.min(lineHeight / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                color: lit && !open ? Theme.primary : open ? Theme.withAlpha(Theme.primary, 0.14) : Theme.surfaceContainerHighest
                clip: true

                Behavior on height {
                    Motion.Spatial {}
                }
                Behavior on radius {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }

                // It fills while the pointer rests: full, the family opens
                Rectangle {
                    width: parent.width * (card.lit && !card.open ? pane.face.mapDwell : 0)
                    height: card.lineHeight
                    color: Theme.withAlpha(Theme.primaryText, 0.18)
                }

                Row {
                    x: Theme.spacingM
                    height: card.lineHeight
                    spacing: Theme.spacingS

                    DKeycap {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pane.keyed && pane.face.mapOpen < 0
                        text: String(card.index + 1)
                    }

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: card.modelData.icon
                        size: Theme.iconSize
                        filled: card.lit || card.open
                        color: card.lit && !card.open ? Theme.primaryText : Theme.primary
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter

                        StyledText {
                            text: I18n.trFor("shelf", card.modelData.label)
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: card.lit && !card.open ? Theme.primaryText : Theme.surfaceText
                        }

                        StyledText {
                            visible: card.lineHeight === pane.line
                            text: pane.face.mapChoiceText(card.aimed)
                            font.pixelSize: Theme.fontSizeSmall
                            color: card.lit ? Theme.primaryText : Theme.surfaceVariantText
                            opacity: card.lit ? 0.8 : 1
                        }
                    }
                }

                DIcon {
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM
                    y: (card.lineHeight - height) / 2
                    visible: card.modelData.choices.length > 1
                    name: "keyboard_arrow_down"
                    size: Theme.fontSizeLarge
                    color: card.lit && !card.open ? Theme.primaryText : Theme.surfaceVariantText
                    rotation: card.open ? 180 : 0

                    Behavior on rotation {
                        Motion.Spatial {}
                    }
                }

                Grid {
                    id: grid

                    x: Theme.spacingS
                    y: card.lineHeight
                    width: parent.width - Theme.spacingS * 2
                    columns: card.abreast
                    spacing: Theme.spacingXS

                    Repeater {
                        id: chips

                        model: card.open ? card.modelData.choices : []

                        Rectangle {
                            id: chip

                            required property var modelData
                            required property int index
                            readonly property bool lit: card.open && index === pane.face.mapChoice && card.index === pane.face.mapHot

                            width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                            height: Theme.buttonHeightS - Theme.spacingXS
                            radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusS
                            color: lit ? Theme.primary : Theme.surfaceContainerHighest

                            Behavior on radius {
                                Motion.Spatial {}
                            }
                            Behavior on color {
                                Motion.Tint {}
                            }

                            Row {
                                x: Theme.spacingS
                                height: parent.height
                                spacing: Theme.spacingXS

                                DKeycap {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: pane.keyed
                                    text: String(chip.index + 1)
                                }

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: chip.modelData.icon
                                    size: Theme.fontSizeLarge
                                    filled: chip.lit
                                    color: chip.lit ? Theme.primaryText : Theme.primary
                                }

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, chip.width - Theme.spacingS * 2 - Theme.fontSizeLarge - Theme.spacingXS - (pane.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0))
                                    text: I18n.trFor("shelf", chip.modelData.label)
                                    wrapMode: Text.NoWrap
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: chip.lit ? Font.Medium : Font.Normal
                                    color: chip.lit ? Theme.primaryText : Theme.surfaceText
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
