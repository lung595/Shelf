import QtQuick
import qs.Common
import qs.DCommon.Widgets

// proto(dragux), "corolle": the drop map around the pointer. Nothing shows while a file moves;
// where the pointer rests, the families open on an arc around it, each as far as the others
// (a pie menu's reach), turned towards the middle of the Island. Resting on a family opens its
// choices as a short list beyond it, as a Material 3 FAB menu opens. Moving away closes it all,
// and the next rest opens it again there. Under Alt it opens in the middle of the pane.
Item {
    id: bloom

    required property var face
    readonly property var map: face.dropMap
    readonly property bool keyed: face.mapByKey
    readonly property int most: 4
    readonly property bool shown: face.mapOn && (keyed || face.mapOrigin !== null)
    // Where it opened, kept while it closes
    property point at: Qt.point(0, 0)
    // Far enough for two names side by side
    readonly property real reach: Theme.buttonHeightM * 1.65
    readonly property real size: Theme.buttonHeightS + Theme.spacingXS
    // Upwards from the lower half, downwards from the upper one, leaning to the middle
    readonly property bool up: at.y > height * 0.45
    readonly property real lean: Math.max(-1, Math.min(1, (width / 2 - at.x) / (width / 2))) * 0.35
    readonly property real middle: up ? -Math.PI / 2 + lean : Math.PI / 2 - lean
    readonly property real step: 0.74
    readonly property var fam: map[face.mapOpen] ?? null

    // The middle of family i: left to right on its arc, kept inside the face
    function centre(i) {
        const a = middle + (i - (map.length - 1) / 2) * step * (up ? 1 : -1);
        return Qt.point(Math.max(size / 2 + Theme.spacingXS, Math.min(width - size / 2 - Theme.spacingXS, at.x + reach * Math.cos(a))), Math.max(size / 2 + Theme.spacingXS, Math.min(height - size - Theme.spacingXS, at.y + reach * Math.sin(a))));
    }

    // The pointer moved: a choice of the open list, else the family whose circle it is nearest;
    // far from them all, the whole map closes
    function aim() {
        if (!shown || keyed)
            return;
        const p = mapFromItem(face, face.dragPos.x, face.dragPos.y);
        if (fam !== null && p.x >= menu.x - Theme.spacingS && p.x < menu.x + menu.width + Theme.spacingS && p.y >= menu.y - Theme.spacingS && p.y < menu.y + menu.height + Theme.spacingS)
            return face.mapAim(face.mapOpen, Math.max(0, Math.min(fam.choices.length - 1, Math.floor((p.y - menu.y - menu.pad) / (menu.row + menu.gap)))));
        let best = -1;
        let near = size * 0.85;
        for (let i = 0; i < map.length; i++) {
            const c = centre(i);
            const d = Math.hypot(p.x - c.x, p.y - c.y);
            if (d < near) {
                near = d;
                best = i;
            }
        }
        face.mapAim(best, -1);
        if (best < 0 && fam === null && Math.hypot(p.x - at.x, p.y - at.y) > reach + size * 1.5)
            face.mapOrigin = null;
    }

    // The middle of a family's circle, or of the open family's choice, in the face
    function spot(family, choice) {
        if (choice >= 0 && fam !== null)
            return mapToItem(face, menu.x + menu.width / 2, menu.y + menu.pad + (menu.row + menu.gap) * choice + menu.row / 2);
        const c = centre(family);
        return mapToItem(face, c.x, c.y);
    }

    onShownChanged: {
        if (shown)
            at = keyed ? face.mapKeySpot : face.mapOrigin;
    }

    // The ground the families stand on: the rows and the preview under them would cross their names
    Rectangle {
        x: bloom.at.x - width / 2
        y: bloom.at.y - height / 2
        width: (bloom.reach + bloom.size) * 2
        height: width
        radius: width / 2
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.94)
        border.width: 1
        border.color: Theme.outlineHeavy
        scale: bloom.shown ? 1 : 0
        opacity: bloom.shown ? 1 : 0
        visible: opacity > 0

        Behavior on scale {
            Motion.Spatial {}
        }
        Behavior on opacity {
            Motion.Effect {}
        }
    }

    Repeater {
        model: bloom.map

        Item {
            id: petal

            required property var modelData
            required property int index
            readonly property bool lit: index === bloom.face.mapHot || index === bloom.face.mapOpen
            readonly property point c: bloom.centre(index)

            x: c.x - width / 2
            y: c.y - bloom.size / 2
            width: bloom.size
            height: bloom.size + name.height
            scale: bloom.shown ? 1 : 0
            opacity: bloom.shown ? (bloom.fam !== null && !lit ? 0.4 : 1) : 0
            visible: opacity > 0
            transformOrigin: Item.Top

            Behavior on scale {
                Motion.Spatial {}
            }
            Behavior on opacity {
                Motion.Effect {}
            }

            Rectangle {
                id: disc

                width: bloom.size
                height: bloom.size
                radius: petal.lit ? width / 2 : Theme.cornerRadiusL
                color: petal.lit ? Theme.primary : Theme.surfaceContainerHighest
                clip: true

                Behavior on radius {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }

                // It fills while the pointer rests: full, the family opens
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height * (petal.index === bloom.face.mapHot ? bloom.face.mapDwell : 0)
                    color: Theme.withAlpha(Theme.primaryText, 0.18)
                }

                DIcon {
                    anchors.centerIn: parent
                    name: petal.modelData.icon
                    size: Theme.iconSize
                    filled: petal.lit
                    color: petal.lit ? Theme.primaryText : Theme.primary
                }
            }

            DKeycap {
                x: -width / 3
                y: -height / 3
                visible: bloom.keyed && bloom.fam === null
                text: String(petal.index + 1)
            }

            StyledText {
                id: name

                anchors.top: disc.bottom
                anchors.horizontalCenter: disc.horizontalCenter
                text: I18n.trFor("shelf", petal.modelData.short)
                font.pixelSize: Theme.fontSizeSmall
                font.weight: petal.lit ? Font.Medium : Font.Normal
                color: petal.lit ? Theme.primary : Theme.surfaceText
            }
        }
    }

    // The open family's choices, beyond its circle: above it on an arc that goes up, under it on
    // one that goes down
    Rectangle {
        id: menu

        readonly property real row: Theme.buttonHeightS - Theme.spacingXS
        readonly property real gap: Theme.spacingXXS
        readonly property real pad: Theme.spacingXS
        readonly property point c: bloom.fam !== null ? bloom.centre(bloom.face.mapOpen) : Qt.point(0, 0)
        readonly property int count: bloom.fam?.choices.length ?? 0

        x: Math.max(Theme.spacingXS, Math.min(bloom.width - width - Theme.spacingXS, c.x - width / 2))
        y: Math.max(Theme.spacingXS, Math.min(bloom.height - height - Theme.spacingXS, bloom.up ? c.y - bloom.size / 2 - Theme.spacingXS - height : c.y + bloom.size / 2 + Theme.fontSizeSmall * 1.6))
        width: Theme.buttonHeightM * 3 + pad * 2
        height: count * (row + gap) - gap + pad * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.outlineHeavy
        opacity: bloom.fam !== null && bloom.shown ? 1 : 0
        scale: bloom.fam !== null && bloom.shown ? 1 : 0.8
        visible: opacity > 0
        transformOrigin: bloom.up ? Item.Bottom : Item.Top

        Behavior on opacity {
            Motion.Effect {}
        }
        Behavior on scale {
            Motion.Spatial {}
        }

        Column {
            x: menu.pad
            y: menu.pad
            spacing: menu.gap

            Repeater {
                model: bloom.fam?.choices ?? []

                Rectangle {
                    id: choice

                    required property var modelData
                    required property int index
                    readonly property bool lit: index === bloom.face.mapChoice

                    width: menu.width - menu.pad * 2
                    height: menu.row
                    radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                    color: lit ? Theme.primary : "transparent"

                    Behavior on radius {
                        Motion.Spatial {}
                    }
                    Behavior on color {
                        Motion.Tint {}
                    }

                    Row {
                        x: Theme.spacingS
                        height: parent.height
                        spacing: Theme.spacingS

                        DKeycap {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: bloom.keyed
                            text: String(choice.index + 1)
                        }

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: choice.modelData.icon
                            size: Theme.fontSizeLarge
                            filled: choice.lit
                            color: choice.lit ? Theme.primaryText : Theme.primary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, choice.width - Theme.spacingS * 3 - Theme.fontSizeLarge - (bloom.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingS : 0))
                            text: I18n.trFor("shelf", choice.modelData.label)
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: choice.lit ? Font.Medium : Font.Normal
                            color: choice.lit ? Theme.primaryText : Theme.surfaceText
                        }
                    }
                }
            }
        }
    }
}
