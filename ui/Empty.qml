import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell

// What the body shows with no row: how to fill the shelf, the empty history, a search that
// found nothing, a browsed folder with nothing in it (ui/Places.qml), or a path typed whose
// folder is not there. A Material shape turns into the next one every few seconds, only while the face
// moves (face.moving: on screen, DMS animations on, Reduce motion off); held still otherwise.
// No drop zone at rest: the dashed landing shows only while something is dragged (ShelfFace.qml).
Item {
    id: empty

    required property var face
    readonly property string query: empty.face.search.text
    // A path typed whose folder cannot be read says so rather than that nothing matched
    readonly property bool lost: empty.face.address !== null && empty.face.daemon.places.fault
    readonly property string mode: query !== "" && !lost ? "search" : empty.face.browsing ? (empty.face.placing && query !== "" ? "search" : empty.face.daemon.places.offline ? "offline" : empty.face.daemon.places.fault ? "fault" : "folder") : empty.face.onShelf ? "shelf" : "clipboard"
    readonly property var shapes: ["cookie9", "clover4", "sunny", "gem", "flower", "arch"]
    property int step: 0

    // Ambient timing (one shape held this long), not motion: the morph itself follows DMS's speed
    Timer {
        interval: 2600
        repeat: true
        running: empty.visible && empty.face.moving
        onTriggered: {
            empty.step = (empty.step + 1) % empty.shapes.length;
            turn.restart();
        }
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - Theme.spacingL * 2
        spacing: Theme.spacingM

        Shell.MorphShape {
            id: morph

            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(Math.min(empty.width, empty.height) * 0.3)
            height: width
            fromShape: empty.shapes[(empty.step + empty.shapes.length - 1) % empty.shapes.length]
            toShape: empty.shapes[empty.step]
            progress: 1
            color: Theme.withAlpha(Theme.primary, 0.2)

            Motion.Spatial {
                id: turn

                target: morph
                property: "progress"
                from: 0
                to: 1
            }

            DIcon {
                anchors.centerIn: parent
                name: ({
                        "search": "search_off",
                        "folder": "folder_open",
                        "offline": "cloud_off",
                        "fault": "folder_off",
                        "shelf": "inventory_2",
                        "clipboard": "content_paste"
                    })[empty.mode]
                size: Math.round(morph.width * 0.4)
                color: Theme.primary
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            text: empty.mode === "search" ? I18n.trFor("shelf", "Nothing for “%1”").arg(empty.query) : empty.mode === "folder" ? I18n.trFor("shelf", "This folder is empty.") : empty.mode === "offline" ? I18n.trFor("shelf", "Offline, and this folder was not read before.") : empty.mode === "fault" ? (empty.lost ? I18n.trFor("shelf", "No folder “%1”").arg(empty.face.address.dir) : I18n.trFor("shelf", "This folder cannot be read")) : empty.mode === "shelf" ? I18n.trFor("shelf", "Drop files, links or text on the Island to keep them here a while.") : I18n.trFor("shelf", "What you copy shows up here.")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.surfaceVariantText
        }

        // The keys that help here, as the foot shows them
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingXS
            visible: empty.mode !== "clipboard"

            DKeycap {
                anchors.verticalCenter: parent.verticalCenter
                text: empty.mode === "search" || empty.lost ? I18n.trFor("shelf", "Esc") : empty.mode === "folder" || empty.mode === "fault" ? "⌫" : empty.mode === "offline" ? "F5" : "+"
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: empty.mode === "search" || empty.lost ? I18n.trFor("shelf", "clears the search") : empty.mode === "folder" || empty.mode === "fault" ? I18n.trFor("shelf", "goes back") : empty.mode === "offline" ? I18n.trFor("shelf", "tries again") : I18n.trFor("shelf", "picks files")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
