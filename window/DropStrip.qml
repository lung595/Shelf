import QtQuick
import Quickshell
import qs.Common

// While no Island hosts the face, nothing at the top of the screen takes a drag: this thin,
// see-through strip just under the bar, one per screen, opens the shelf's window when
// something is dragged onto it, so a drag still reaches the shelf as it would the Island.
// It never takes the keyboard. Its surface is the strip itself, so it only catches the
// pointer inside those few pixels, centred above where the window opens.
Variants {
    id: root

    // The ShelfWindow to open
    required property var window
    // Off while an Island hosts the face: its own drop target does the job then
    property bool active: false

    model: active ? Quickshell.screens : []

    PanelWindow {
        required property var modelData

        screen: modelData
        anchors {
            top: true
        }
        // 0, not -1: the strip goes below the bar instead of over it
        exclusiveZone: 0
        focusable: false
        color: "transparent"
        implicitWidth: root.window.modalWidth
        implicitHeight: Theme.spacingS

        DropArea {
            anchors.fill: parent
            onEntered: root.window.dragOpen(modelData)
        }
    }
}
