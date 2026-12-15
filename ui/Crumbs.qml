import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Places.js" as Rules

// The header's left side while a place is browsed, where the tabs were: back and forward, then
// the breadcrumb as a file manager draws it, "Proton / Documents / Factures". The place has its
// tile's icon; the folder shown is the tonal pill; every other one is a word to click.
// Back goes up a folder (out of the place from its root), forward back down the folder left. A path too long for the header folds its middle into "…" (core/Places.js, crumbs).
// A new folder's pill pops in; the others do not move.
Item {
    id: crumbs

    required property var face
    readonly property var source: crumbs.face.daemon.places
    readonly property var tile: source.tiles.find(t => t.id === source.at) ?? null
    // The width the header leaves it
    property real room: 0
    // The room a "/" between two crumbs takes
    readonly property real arrow: words.advanceWidth("/") + Theme.spacingS * 2
    // The place's pill, as wide as the tab it replaces would be for that word
    readonly property real rootWidth: Theme.iconSizeSmall + Theme.spacingS + words.advanceWidth(source.names[source.at] ?? "") + Theme.spacingL * 2
    // Where that pill is in this item: the hop lands on it (ShelfFace)
    readonly property real rootX: back.width + ahead.width + Theme.spacingXS
    // False while the hop draws it on its way
    property bool rootShown: true
    // The back arrow, for a held drag resting on it (ShelfFace.springAim)
    readonly property alias backButton: back
    readonly property bool backSprung: face.springAt === -2
    // The crumbs drawn: `list`, changed row by row (sync). A property, not a child: a model in
    // the tree would stand among the face's items
    readonly property ListModel shown: ListModel {}
    readonly property var list: source.at === "" ? [] : Rules.crumbs(source.names[source.at] ?? "", source.path, fits)

    function widthOf(label) {
        return words.advanceWidth(label) + Theme.spacingM * 2;
    }

    function fits(labels) {
        return rootX + rootWidth + labels.slice(1).reduce((sum, l) => sum + arrow + widthOf(l), 0) <= room;
    }

    // The crumbs that stay are kept as they are, so only what changes moves
    function sync() {
        let same = 0;
        while (same < shown.count && same < list.length && shown.get(same).label === list[same].label && shown.get(same).depth === list[same].depth)
            same++;
        while (shown.count > same)
            shown.remove(shown.count - 1);
        for (let i = same; i < list.length; i++)
            shown.append(list[i]);
    }

    implicitWidth: line.implicitWidth
    height: Theme.buttonHeightS
    onListChanged: sync()

    StyledText {
        id: probe

        visible: false
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
    }
    FontMetrics {
        id: words

        font: probe.font
    }

    Row {
        id: line

        height: parent.height

        DActionButton {
            id: back

            objectName: "placeBack"
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "arrow_back"
            iconColor: Theme.surfaceVariantText
            tooltipText: crumbs.source.path.length > 0 ? I18n.trFor("shelf", "Up one folder (Backspace)") : I18n.trFor("shelf", "Back to the shelf (Esc)")
            onClicked: crumbs.source.path.length > 0 ? crumbs.source.up() : crumbs.face.closePlace()

            // A held drag rests on it: a tonal disc swells under the arrow, the arrow leans the
            // way it goes, and a ring fills as the folder rows' does; full, it goes back
            Rectangle {
                z: -1
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Theme.withAlpha(Theme.primary, 0.16)
                scale: crumbs.backSprung ? 1 : 0.4
                opacity: crumbs.backSprung ? 1 : 0

                Behavior on scale {
                    Motion.Spatial {}
                }

                Behavior on opacity {
                    Motion.Effect {}
                }
            }

            DRingGauge {
                anchors.fill: parent
                visible: crumbs.backSprung
                strokeWidth: 2
                value: crumbs.face.springT
                ringColor: Theme.primary
            }

            transform: Translate {
                x: crumbs.backSprung ? -Theme.spacingXS : 0

                Behavior on x {
                    Motion.Spatial {}
                }
            }
        }

        DActionButton {
            id: ahead

            objectName: "placeForward"
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "arrow_forward"
            iconColor: Theme.surfaceVariantText
            enabled: crumbs.source.canForward
            opacity: enabled ? 1 : 0.38
            tooltipText: I18n.trFor("shelf", "Forward (Alt+→)")
            onClicked: crumbs.source.forward()
        }

        Item {
            width: Theme.spacingXS
            height: 1
        }

        Repeater {
            model: crumbs.shown

            Row {
                id: crumb

                required property string label
                required property int depth
                required property int index
                readonly property bool root: index === 0
                readonly property bool last: index === crumbs.shown.count - 1
                readonly property bool off: crumbs.source.offline

                height: line.height
                // A folder just entered pops in, its arrow with it; the place's own pill is
                // brought by the hop
                Component.onCompleted: {
                    if (!crumb.root && crumbs.face.moving)
                        pop.start();
                }

                ParallelAnimation {
                    id: pop

                    Motion.Spatial {
                        target: pill
                        property: "scale"
                        from: 0.7
                        to: 1
                    }
                    Motion.Effect {
                        target: crumb
                        property: "opacity"
                        from: 0
                        to: 1
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !crumb.root
                    width: crumbs.arrow
                    horizontalAlignment: Text.AlignHCenter
                    text: "/"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    id: pill

                    anchors.verticalCenter: parent.verticalCenter
                    width: crumb.root ? crumbs.rootWidth : crumbs.widthOf(crumb.label)
                    height: Theme.buttonHeightS - Theme.spacingS
                    radius: Math.min(height / 2, Theme.cornerRadiusFull)
                    color: crumb.last ? (crumb.off ? Theme.withAlpha(Theme.surfaceText, 0.14) : Theme.selectedContainer) : Theme.withAlpha(Theme.surfaceText, over.hovered ? Theme.stateLayerHover : 0)
                    opacity: crumb.root && !crumbs.rootShown ? 0 : 1

                    Behavior on color {
                        Motion.Tint {}
                    }

                    HoverHandler {
                        id: over
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: crumb.root
                            name: crumbs.tile?.icon ?? (crumbs.source.at === "folder" ? "computer" : "folder")
                            size: Theme.iconSizeSmall
                            color: text.color
                        }

                        StyledText {
                            id: text

                            anchors.verticalCenter: parent.verticalCenter
                            text: crumb.label
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: crumb.last ? Theme.fontWeightMedium : Theme.fontWeight
                            color: crumb.last && !crumb.off ? Theme.onSelectedContainer : crumb.last ? Theme.surfaceText : Theme.surfaceVariantText
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !crumb.last
                        cursorShape: Qt.PointingHandCursor
                        onClicked: crumbs.source.jump(crumb.depth)
                    }
                }
            }
        }
    }
}
