import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// What counts as a secret (one switch per detector), how long a secret stays, "never on disk", and
// the apps whose copies the history never keeps.
CategoryPage {
    id: page
    category: "secrets"

    Repeater {
        model: ["detectTokens", "detectPrivateKeys", "detectJwt", "detectCards", "detectIban", "detectOtp", "detectPasswords", "detectPasswordManagers"]
        ToggleSetting {
            required property string modelData
            settingKey: modelData
            visible: page.shown(modelData)
            label: page.label(modelData)
            description: page.help(modelData)
            defaultValue: Keys.DEFAULTS[modelData]
        }
    }

    SelectionSetting {
        settingKey: "privateMinutes"
        visible: page.shown("privateMinutes")
        label: page.label("privateMinutes")
        description: page.help("privateMinutes")
        defaultValue: String(Keys.DEFAULTS.privateMinutes)
        options: [
            {
                "label": I18n.trFor("shelf", "5 min"),
                "value": "5"
            },
            {
                "label": I18n.trFor("shelf", "10 min"),
                "value": "10"
            },
            {
                "label": I18n.trFor("shelf", "30 min"),
                "value": "30"
            },
            {
                "label": I18n.trFor("shelf", "1 h"),
                "value": "60"
            }
        ]
    }

    SelectionSetting {
        settingKey: "otpSeconds"
        visible: page.shown("otpSeconds")
        label: page.label("otpSeconds")
        description: page.help("otpSeconds")
        defaultValue: String(Keys.DEFAULTS.otpSeconds)
        options: [
            {
                "label": I18n.trFor("shelf", "30 s"),
                "value": "30"
            },
            {
                "label": I18n.trFor("shelf", "1 min"),
                "value": "60"
            },
            {
                "label": I18n.trFor("shelf", "2 min"),
                "value": "120"
            },
            {
                "label": I18n.trFor("shelf", "5 min"),
                "value": "300"
            }
        ]
    }

    SelectionSetting {
        settingKey: "otherSeconds"
        visible: page.shown("otherSeconds")
        label: page.label("otherSeconds")
        description: page.help("otherSeconds")
        defaultValue: String(Keys.DEFAULTS.otherSeconds)
        options: [
            {
                "label": I18n.trFor("shelf", "1 min"),
                "value": "60"
            },
            {
                "label": I18n.trFor("shelf", "5 min"),
                "value": "300"
            },
            {
                "label": I18n.trFor("shelf", "15 min"),
                "value": "900"
            },
            {
                "label": I18n.trFor("shelf", "30 min"),
                "value": "1800"
            }
        ]
    }

    ToggleSetting {
        settingKey: "neverOnDisk"
        visible: page.shown("neverOnDisk")
        label: page.label("neverOnDisk")
        description: page.help("neverOnDisk")
        defaultValue: Keys.DEFAULTS.neverOnDisk
    }

    AppList {
        settingKey: "ignoreApps"
        visible: page.shown("ignoreApps")
        label: page.label("ignoreApps")
        description: page.help("ignoreApps")
        defaultValue: Keys.DEFAULTS.ignoreApps
    }
}
