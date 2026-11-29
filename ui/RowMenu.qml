import QtQuick
import qs.Common
import qs.Widgets
import "../core/Menu.js" as Entries

// The overflow menu of a row on DMS's own context menu: what core/Menu.js offers for it, each
// entry handed back to the face (ShelfFace.picked). Opened by the three dots, a right click,
// the Menu key or Shift+F10. The face routes the keys to it while it is open: like DMS's
// clipboard menu it never takes the keyboard, so the Island keeps it.
DContextMenu {
    id: menu

    required property var face
    // The row it was opened on: its model and a plain copy { id, kind, pinned, held }
    property var model: null
    property var row: null

    layerNamespace: "dms:shelf-menu"
    menuItems: !row ? [] : Entries.entries(row, {
        "shelf": model === face.daemon.shelfItems,
        "real": model === face.daemon.feed.rows,
        "clouds": face.daemon.clouds,
        "devices": face.daemon.devices
    }).map(entry => entry.id === "" ? {
            "type": "separator"
        } : {
            "type": "item",
            "icon": entry.icon,
            "text": (entry.device ? I18n.trFor("shelf", entry.label).arg(entry.device.name) : I18n.trFor("shelf", entry.label)) + (entry.choice && entry.action?.id ? " · " + entry.choice : ""),
            "isDestructive": entry.danger === true,
            "action": () => face.picked(model, row.id, entry)
        })
    onBackdropRightClicked: hide()
}
