import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys
import "../core/Drive.js" as Drive

// The tiles above the shelf: which show, in what order, whether they carry their line of detail,
// what a USB drive does when plugged, and the drives trusted. Runs nothing.
CategoryPage {
    id: page
    category: "places"

    TileList {
        visible: page.shown("placeOrder") || page.shown("placesHidden")
        order.label: page.label("placeOrder")
        order.description: page.help("placeOrder")
        hidden.label: page.label("placesHidden")
        hidden.description: page.help("placesHidden")
    }

    Repeater {
        model: ["tileDetails", "usbMount", "usbNotify", "usbOpen"]

        ToggleSetting {
            required property string modelData
            settingKey: modelData
            visible: page.shown(modelData)
            label: page.label(modelData)
            description: page.help(modelData)
            defaultValue: Keys.DEFAULTS[modelData]
        }
    }

    FolderList {
        settingKey: "usbTrusted"
        visible: page.shown("usbTrusted")
        label: page.label("usbTrusted")
        description: page.help("usbTrusted")
        defaultValue: Keys.DEFAULTS.usbTrusted
        picks: false
        icon: "verified_user"
        rows: v => Drive.trustedRows(v)
    }
}
