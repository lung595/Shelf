import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Places.js" as Rules

// The header's left side while a place is browsed, where the tabs were: a way back to the
// shelf, then the breadcrumb as pills, "Proton › Documents › Factures". The place is the filled
// pill the Shelf tab was; the folder shown is the tonal one; the folders between are words to
// click. A path too long for the header folds its middle into "…" (core/Places.js, crumbs).
// A new folder's pill pops in; the others do not move.
Item {
    id: crumbs

    required property var face
    readonly property var source: crumbs.face.daemon.places
    readonly property var tile: source.tiles.find(t => t.id === source.at) ?? null
    // The width the header leaves it
    property real room: 0
    readonly property real arrow: Theme.fontSizeLarge
    // The place's pill, as wide as the tab it replaces would be for that word
    readonly property real rootWidth: Theme.fontSizeLarge + 2 + Theme.spacingS + words.advanceWidth(source.names[source.at] ?? "") + Theme.spacingL * 2
    // Where that pill is in this item: the hop lands on it (ShelfFace)
    readonly property real rootX: back.width + Theme.spacingXS
    // False while the hop draws it on its way
    property bool rootShown: true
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
        font.weight: Font.Medium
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
            tooltipText: I18n.trFor("shelf", "Back to the shelf (Esc)")
            onClicked: crumbs.face.closePlace()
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

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !crumb.root
                    name: "chevron_right"
                    size: crumbs.arrow
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    id: pill

                    anchors.verticalCenter: parent.verticalCenter
                    width: crumb.root ? crumbs.rootWidth : crumbs.widthOf(crumb.label)
                    height: crumb.root ? Theme.buttonHeightS : Theme.buttonHeightS - Theme.spacingS
                    radius: Math.min(height / 2, Theme.cornerRadiusFull)
                    color: crumb.root ? (crumb.off ? Theme.surfaceContainerHighest : Theme.primary) : crumb.last ? Theme.withAlpha(Theme.primary, 0.14) : Theme.withAlpha(Theme.surfaceText, over.hovered ? Theme.stateLayerHover : 0)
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
                            name: crumbs.tile?.icon ?? "folder"
                            size: Theme.fontSizeLarge + 2
                            color: text.color
                        }

                        StyledText {
                            id: text

                            anchors.verticalCenter: parent.verticalCenter
                            text: crumb.label
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: crumb.root || crumb.last ? Font.Medium : Font.Normal
                            color: crumb.root ? (crumb.off ? Theme.surfaceText : Theme.primaryText) : crumb.last ? Theme.primary : Theme.surfaceVariantText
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
