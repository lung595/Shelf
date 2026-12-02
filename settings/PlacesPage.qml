import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// The tiles above the shelf: which show, in what order, whether they carry their line of detail,
// and what a USB drive does when plugged. Runs nothing.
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
}
