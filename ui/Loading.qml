import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A folder of the cloud drive listed for the first time (Proton: about 4 s): the rows to come as soft
// shapes that breathe, and a line that says what is being waited for. The breath runs only
// while the face moves (face.moving); held still otherwise. A folder listed before never shows
// this: its rows are there at once (ShelfFace's thin line says it is being read again).
Item {
    id: loading

    required property var face
    // Where the list ends and the pane starts, as the body splits them
    required property real split
    property real breath: 0
    // The rows already there (a file sent to a folder not read yet): the shapes wait under
    // them, and the pane, which shows that row, keeps its place
    readonly property int taken: loading.face.items.count

    // A folder of this computer is read in a few milliseconds: nothing flashes for it
    visible: loading.face.browsing && loading.face.daemon.places.loading && loading.face.daemon.places.at === "proton"

    FrameAnimation {
        running: loading.visible && loading.face.moving
        // One breath in 1.6 s at DMS's medium speed (extraLongDuration 1 s), scaled with it
        onTriggered: loading.breath = (loading.breath + frameTime * 1000 / (Theme.extraLongDuration * 1.6)) % 1
    }

    Column {
        y: loading.taken * loading.face.rowHeight
        width: loading.split

        Repeater {
            model: Math.max(0, Math.min(6, Math.floor(loading.height / loading.face.rowHeight)) - loading.taken)

            Item {
                id: ghost

                required property int index
                // Each row a little behind the one above: the breath travels down the list
                readonly property real glow: 0.07 + 0.05 * Math.sin((loading.breath - index * 0.09) * Math.PI * 2)

                width: parent.width
                height: loading.face.rowHeight

                Rectangle {
                    id: lead

                    x: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.buttonHeightS
                    height: width
                    radius: Theme.cornerRadiusM
                    color: Theme.withAlpha(Theme.surfaceText, ghost.glow)
                }

                Column {
                    anchors.left: lead.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS

                    Rectangle {
                        width: (ghost.width - lead.width - Theme.spacingM * 3) * [0.7, 0.5, 0.85, 0.6, 0.75, 0.45][ghost.index % 6]
                        height: Theme.fontSizeSmall
                        radius: height / 2
                        color: Theme.withAlpha(Theme.surfaceText, ghost.glow)
                    }

                    Rectangle {
                        width: (ghost.width - lead.width - Theme.spacingM * 3) * 0.35
                        height: Theme.spacingS
                        radius: height / 2
                        color: Theme.withAlpha(Theme.surfaceText, ghost.glow * 0.7)
                    }
                }
            }
        }
    }

    Column {
        anchors.left: parent.left
        anchors.leftMargin: loading.split + Theme.spacingL
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingL
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingM
        visible: loading.taken === 0

        // M3E's loading indicator for a wait of a few seconds, its shapes still with motion off
        DLoadingIndicator {
            anchors.horizontalCenter: parent.horizontalCenter
            size: Theme.buttonHeightM
            running: loading.visible && loading.face.moving
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: I18n.trFor("shelf", "Reading %1…").arg(loading.face.daemon.places.names[loading.face.daemon.places.at] ?? "")
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: I18n.trFor("shelf", "The first reading takes a few seconds. After that, a folder shows at once.")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
