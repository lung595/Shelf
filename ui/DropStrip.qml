import QtQuick
import qs.Common
import qs.DCommon.Widgets

// proto(dragux), "ressort": the drop map in the header's place while a shelf file is dragged, or
// Alt is held: one band, never a second one, and the list does not move. A family is a tile;
// resting on one springs it open in place, as a folder under a held file does in the Finder:
// the tile grows into the whole band and holds its choices, its icon staying at the left; under
// the band, it closes. Families too many to all say their name keep only their icon, and the one
// aimed at says its name, as the Dock does. The band reaches the Island's top edge, so a pointer
// pushed against the screen's edge still aims.
Item {
    id: strip

    required property var face
    readonly property var map: face.dropMap
    readonly property var fam: map[face.mapOpen] ?? null
    readonly property bool keyed: face.mapByKey
    // How many places show before "Other…"
    readonly property int most: width > 560 ? 4 : 3
    readonly property real gap: Theme.spacingXS
    // How the families say their names: 2 in full, 1 in short ("Move" for "Move to") when the full
    // names do not all fit, 0 not at all: then only the one aimed at says its name, as in the Dock
    readonly property int naming: fits(f => f.label) ? 2 : fits(f => f.short) ? 1 : 0
    // Each tile's width: its name when it says it, a square otherwise, and an even share of what is left
    readonly property var sizes: {
        const fixed = map.map((f, i) => name(f, i) !== "" ? need(name(f, i)) : height);
        const spare = (width - gap * (map.length - 1) - fixed.reduce((sum, w) => sum + w, 0)) / Math.max(1, map.length);
        return fixed.map(w => w + spare);
    }
    // The open family's icon says its name too when its choices leave the room
    readonly property bool titled: fam !== null && need(fam.label) + fam.choices.reduce((sum, c) => sum + gap + lean(c.label), 0) <= width
    readonly property real stubWidth: fam === null ? 0 : titled ? need(fam.label) : height
    // Each choice's width: what it needs and a share of the rest; when they are too many, even
    // shares, the one aimed at taking what its name needs from the others (M3 button groups)
    readonly property var parts: {
        const all = fam?.choices ?? [];
        const room = width - stubWidth - gap * all.length;
        const needs = all.map(c => lean(c.label));
        const spare = room - needs.reduce((sum, w) => sum + w, 0);
        if (spare >= 0)
            return needs.map(w => w + spare / all.length);
        const lit = face.mapChoice;
        const wide = lit >= 0 ? Math.max(needs[lit], room / all.length) : 0;
        return needs.map((w, i) => i === lit ? wide : (room - wide) / (all.length - (lit >= 0 ? 1 : 0)));
    }

    function fits(said) {
        return map.reduce((sum, f) => sum + need(said(f)), 0) + gap * (map.length - 1) <= width;
    }

    // The name family i shows now, "" for its icon alone
    function name(f, i) {
        return naming === 2 ? f.label : naming === 1 ? f.short : i === face.mapHot ? f.label : "";
    }

    // The width a tile needs for its icon and that name; a choice's, smaller
    function need(label) {
        return Theme.spacingM * 2 + Theme.iconSize + Theme.spacingS + metrics.advanceWidth(I18n.trFor("shelf", label));
    }
    function lean(label) {
        return Theme.spacingS * 2 + Theme.fontSizeLarge + Theme.spacingXS + metrics.advanceWidth(I18n.trFor("shelf", label)) + (keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0);
    }

    // The cell of a row of cells under x: their widths, where the first starts; -1 past the last.
    // Counted from the widths, not read off the cells: a row lays its cells out a frame later.
    function cellAt(x, widths, from) {
        let right = from;
        for (let i = 0; i < widths.length; i++) {
            right += widths[i] + gap;
            if (x < right - gap / 2)
                return i;
        }
        return -1;
    }

    // The pointer moved: the family, or the open family's choice, under it; on the open family's
    // icon, the family itself, as a quick drop on its tile. Under the band it aims at nothing,
    // and the open family closes after a moment, as a sprung folder does when the file leaves it.
    function aim() {
        const p = mapFromItem(face, face.dragPos.x, face.dragPos.y);
        if (p.x < 0 || p.x >= width || p.y < -Theme.spacingM || p.y >= height + gap)
            return face.mapAim(-1, -1);
        if (fam === null)
            return face.mapAim(cellAt(p.x, sizes, 0), -1);
        face.mapAim(face.mapOpen, p.x < stubWidth + gap / 2 ? -1 : cellAt(p.x, parts, stubWidth + gap));
    }

    // The middle of a family's tile, or of the open family's choice, in the face
    function spot(family, choice) {
        const open = choice >= 0 && fam !== null;
        const widths = open ? parts : sizes;
        const at = open ? choice : family;
        return mapToItem(face, widths.slice(0, at).reduce((sum, w) => sum + w + gap, open ? stubWidth + gap : 0) + widths[at] / 2, height / 2);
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
        font.weight: Font.Medium
    }
    FontMetrics {
        id: metrics

        font: probe.font
    }

    // The open family grows from its tile to the whole band
    Connections {
        target: strip.face

        function onMapOpenChanged() {
            const from = tiles.itemAt(strip.face.mapOpen);
            if (!from)
                return;
            growX.from = from.x;
            growWidth.from = from.width;
            growWidth.to = strip.width;
            grow.restart();
        }
    }

    Row {
        spacing: strip.gap
        opacity: strip.fam === null ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Motion.Effect {}
        }

        Repeater {
            id: tiles

            model: strip.map

            Rectangle {
                id: tile

                required property var modelData
                required property int index
                readonly property bool lit: index === strip.face.mapHot
                readonly property string name: strip.name(modelData, index)

                width: strip.sizes[index] ?? 0
                height: strip.height
                radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                color: lit ? Theme.primary : Theme.surfaceContainerHighest

                Behavior on width {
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
                    width: parent.width * (tile.lit ? strip.face.mapDwell : 0)
                    height: parent.height
                    radius: parent.radius
                    color: Theme.withAlpha(Theme.primaryText, 0.18)
                }

                // Under Alt, its digit as a key astride its top edge ("pastille")
                DKeycap {
                    x: Theme.spacingS
                    y: -height / 3
                    visible: strip.keyed
                    text: String(tile.index + 1)
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: tile.modelData.icon
                        size: Theme.iconSize
                        filled: tile.lit
                        color: tile.lit ? Theme.primaryText : Theme.primary
                        scale: tile.lit ? 1.15 : 1

                        Behavior on scale {
                            Motion.Spatial {}
                        }
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: tile.name !== ""
                        text: I18n.trFor("shelf", tile.name)
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: tile.lit ? Theme.primaryText : Theme.surfaceText
                    }
                }
            }
        }
    }

    Rectangle {
        id: shell

        height: strip.height
        radius: Math.min(height / 2, Theme.cornerRadiusFull)
        color: Theme.withAlpha(Theme.primary, 0.1)
        opacity: strip.fam !== null ? 1 : 0
        visible: opacity > 0
        clip: true

        Behavior on opacity {
            Motion.Effect {}
        }

        ParallelAnimation {
            id: grow

            Motion.Spatial {
                id: growX

                target: shell
                property: "x"
                to: 0
            }
            Motion.Spatial {
                id: growWidth

                target: shell
                property: "width"
            }
        }

        // The family, lit: a drop on it is a quick drop on its tile
        Rectangle {
            id: stub

            width: strip.stubWidth
            height: parent.height
            radius: shell.radius
            color: Theme.primary

            Row {
                anchors.centerIn: parent
                spacing: Theme.spacingS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: strip.fam?.icon ?? ""
                    size: Theme.iconSize
                    filled: true
                    color: Theme.primaryText
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: strip.titled
                    text: I18n.trFor("shelf", strip.fam?.label ?? "")
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Font.Medium
                    color: Theme.primaryText
                }
            }
        }

        Row {
            x: strip.stubWidth + strip.gap
            spacing: strip.gap

            Repeater {
                id: segments

                model: strip.fam?.choices ?? []

                Rectangle {
                    id: segment

                    required property var modelData
                    required property int index
                    readonly property bool lit: index === strip.face.mapChoice

                    width: strip.parts[index] ?? 0
                    height: strip.height

                    Behavior on width {
                        Motion.Spatial {}
                    }
                    radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusS
                    color: lit ? Theme.primary : Theme.surfaceContainerHighest
                    opacity: 0
                    Component.onCompleted: opacity = 1

                    Behavior on opacity {
                        Motion.Effect {}
                    }
                    Behavior on radius {
                        Motion.Spatial {}
                    }
                    Behavior on color {
                        Motion.Tint {}
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        DKeycap {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: strip.keyed
                            text: String(segment.index + 1)
                        }

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: segment.modelData.icon
                            size: Theme.fontSizeLarge
                            filled: segment.lit
                            color: segment.lit ? Theme.primaryText : Theme.primary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, segment.width - Theme.spacingS * 2 - Theme.fontSizeLarge - Theme.spacingXS - (strip.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0))
                            text: I18n.trFor("shelf", segment.modelData.label)
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: segment.lit ? Font.Medium : Font.Normal
                            color: segment.lit ? Theme.primaryText : Theme.surfaceText
                        }
                    }
                }
            }
        }
    }
}
