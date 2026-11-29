import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// Sending files with rclone: share by default, and where the accounts come from. Runs nothing.
CategoryPage {
    id: page
    category: "cloud"

    ToggleSetting {
        settingKey: "cloudShare"
        visible: page.shown("cloudShare")
        label: page.label("cloudShare")
        description: page.help("cloudShare")
        defaultValue: Keys.DEFAULTS.cloudShare
    }

    // Shelf lists rclone's remotes; adding one is rclone's own dialogue, in a terminal
    NoteRow {
        settingKey: "remotes"
        visible: page.shown("remotes")
        icon: "cloud"
        label: page.label("remotes")
        description: page.help("remotes")
    }
}
