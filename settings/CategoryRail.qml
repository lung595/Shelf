import QtQuick
import qs.Common

// The categories of the settings page, left of the content: one calm tonal card
// with a pill per category, the look of Shelf's face. 160 px wide, 48 px with
// icons only when the page is narrow. Static: no timer, no animation of its own.
// Restyled from orbitBluetooth/components/settings/CategoryRail.qml (same author),
// which draws the categories as bodies on an orbit.
Rectangle {
    id: rail

    required property var view

    readonly property int rowHeight: 44

    width: view.compact ? 48 : 160
    height: entries.implicitHeight + Theme.spacingXS * 2
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer
    Accessible.role: Accessible.PageTabList

    Column {
        id: entries
        x: Theme.spacingXS
        y: Theme.spacingXS
        width: parent.width - Theme.spacingXS * 2
        Repeater {
            model: rail.view.categories
            RailEntry {
                width: entries.width
                height: rail.rowHeight
                view: rail.view
            }
        }
    }
}
