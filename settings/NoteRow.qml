import QtQuick
import qs.Common
import qs.Modules.Settings.Widgets

// A row of the settings page that is not a setting: DMS's SettingsRow with an icon, the label and
// the help line of its index entry, and an optional control at its end (a child). `settingKey`
// names its index entry, so Shelf's search lights it like any setting; it stays on this wrapper,
// not on the SettingsRow, which would enter DMS's own search and offer to reset DMS's setting of
// that name.
Item {
    id: note

    required property string settingKey
    property string icon: "info"
    property string label: ""
    property string description: ""
    default property alias control: row.trailing

    width: parent ? parent.width : 0
    height: visible ? row.implicitHeight : 0

    SettingsRow {
        id: row
        width: parent.width
        iconName: note.icon
        title: note.label
        subtitle: note.description
    }
}
