import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys
import "../core/Drive.js" as Drive

// The tiles above the shelf: which show, in what order, whether they carry their line of detail,
// what a USB drive does when plugged, the drives trusted, and where new files are looked for. Runs nothing.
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

    // New files (core/Arrivals.js): the switch, the three usual folders, then the user's own
    Repeater {
        model: ["newFiles", "newNotify", "newPictures", "newVideos", "newDownloads"]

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
        settingKey: "newFolders"
        visible: page.shown("newFolders")
        label: page.label("newFolders")
        description: page.help("newFolders")
        defaultValue: Keys.DEFAULTS.newFolders
        icon: "create_new_folder"
    }
}
