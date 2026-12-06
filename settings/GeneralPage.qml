import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// The keys that open Shelf, how long shelf items stay, what a click on a clipboard row does, the favourite folders "Copy to"
// offers, and where the panel's size is set.
CategoryPage {
    id: page
    category: "general"

    Shortcuts {
        settingKey: "shortcuts"
        visible: page.shown("shortcuts")
        label: page.label("shortcuts")
        description: page.help("shortcuts")
    }

    SelectionSetting {
        settingKey: "lifetime"
        visible: page.shown("lifetime")
        label: page.label("lifetime")
        description: page.help("lifetime")
        defaultValue: String(Keys.DEFAULTS.lifetime)
        options: [
            {
                "label": I18n.trFor("shelf", "1 hour"),
                "value": "1"
            },
            {
                "label": I18n.trFor("shelf", "8 hours"),
                "value": "8"
            },
            {
                "label": I18n.trFor("shelf", "1 day"),
                "value": "24"
            },
            {
                "label": I18n.trFor("shelf", "3 days"),
                "value": "72"
            },
            {
                "label": I18n.trFor("shelf", "1 week"),
                "value": "168"
            },
            {
                "label": I18n.trFor("shelf", "Unlimited"),
                "value": "0"
            }
        ]
    }

    ToggleSetting {
        settingKey: "emptyAfterDrop"
        visible: page.shown("emptyAfterDrop")
        label: page.label("emptyAfterDrop")
        description: page.help("emptyAfterDrop")
        defaultValue: Keys.DEFAULTS.emptyAfterDrop
    }

    ToggleSetting {
        settingKey: "keepAcrossReboots"
        visible: page.shown("keepAcrossReboots")
        label: page.label("keepAcrossReboots")
        description: page.help("keepAcrossReboots")
        defaultValue: Keys.DEFAULTS.keepAcrossReboots
    }

    ToggleSetting {
        settingKey: "autoShots"
        visible: page.shown("autoShots")
        label: page.label("autoShots")
        description: page.help("autoShots")
        defaultValue: Keys.DEFAULTS.autoShots
    }

    SelectionSetting {
        settingKey: "clipboardClick"
        visible: page.shown("clipboardClick")
        label: page.label("clipboardClick")
        description: page.help("clipboardClick")
        defaultValue: Keys.DEFAULTS.clipboardClick
        options: [
            {
                "label": I18n.trFor("shelf", "Paste"),
                "value": "paste"
            },
            {
                "label": I18n.trFor("shelf", "Copy only"),
                "value": "copy"
            }
        ]
    }

    ToggleSetting {
        settingKey: "typeFilters"
        visible: page.shown("typeFilters")
        label: page.label("typeFilters")
        description: page.help("typeFilters")
        defaultValue: Keys.DEFAULTS.typeFilters
    }

    FolderList {
        settingKey: "favourites"
        visible: page.shown("favourites")
        label: page.label("favourites")
        description: page.help("favourites")
        defaultValue: Keys.DEFAULTS.favourites
    }

    // A plugin cannot size the Island's sheet: DMS's clipboard size does
    NoteRow {
        settingKey: "panelSize"
        visible: page.shown("panelSize")
        icon: "aspect_ratio"
        label: page.label("panelSize")
        description: page.help("panelSize")
    }
}
