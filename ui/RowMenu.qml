import QtQuick
import qs.Common
import qs.Widgets
import "../core/Menu.js" as Entries

// The overflow menu of a row on DMS's own context menu: what core/Menu.js offers for it, each
// entry handed back to the face (ShelfFace.picked). Opened by the three dots, a right click,
// the Menu key or Shift+F10. The face routes the keys to it while it is open: like DMS's
// clipboard menu it never takes the keyboard, so the Island keeps it. An action whose tool is
// missing is a disabled item (DMS greys it and the keys skip it); its "Install" entry follows.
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
        "devices": face.daemon.devices,
        "lacks": (action, choice) => face.daemon.lacking(model, row.kind, action, choice),
        "installing": face.daemon.tools.installing
    }).map(entry => entry.id === "" ? {
            "type": "separator"
        } : {
            "type": "item",
            "icon": entry.icon,
            "text": (entry.device ? I18n.trFor("shelf", entry.label).arg(entry.device.name) : entry.pkg ? I18n.trFor("shelf", entry.label).arg(entry.pkg) : I18n.trFor("shelf", entry.label)) + (entry.choice && (entry.action?.id || entry.action?.choices.length > 1) ? " · " + entry.choice : ""),
            "enabled": entry.enabled !== false,
            "isDestructive": entry.danger === true,
            "action": () => face.picked(model, row.id, entry)
        })
    onBackdropRightClicked: hide()
}
