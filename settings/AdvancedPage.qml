import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// Where Shelf opens, and a fresh start.
CategoryPage {
    id: page
    category: "advanced"

    // The root puts every setting back to its default (ShelfSettings.reset)
    signal resetRequested

    SelectionSetting {
        settingKey: "host"
        visible: page.shown("host")
        label: page.label("host")
        description: page.help("host")
        defaultValue: Keys.DEFAULTS.host
        options: [
            {
                "label": I18n.trFor("shelf", "Automatic"),
                "value": "auto"
            },
            {
                "label": I18n.trFor("shelf", "Island"),
                "value": "island"
            },
            {
                "label": I18n.trFor("shelf", "Window"),
                "value": "window"
            }
        ]
    }

    NoteRow {
        settingKey: "reset"
        visible: page.shown("reset")
        icon: "restart_alt"
        label: page.label("reset")
        description: page.help("reset")
        ActionButton {
            text: I18n.trFor("shelf", "Reset")
            onClicked: page.resetRequested()
        }
    }
}
