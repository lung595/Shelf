import QtQuick
import qs.Common
import qs.Modules.Plugins
import "Keys.js" as Keys

// What a quick drop on a tile does before you pick a choice, the quality of what it makes, and where results go.
CategoryPage {
    id: page
    category: "actions"

    SelectionSetting {
        settingKey: "imageFormat"
        visible: page.shown("imageFormat")
        label: page.label("imageFormat")
        description: page.help("imageFormat")
        defaultValue: Keys.DEFAULTS.imageFormat
        options: [
            {
                "label": "WebP",
                "value": "webp"
            },
            {
                "label": "PNG",
                "value": "png"
            },
            {
                "label": "JPG",
                "value": "jpg"
            },
            {
                "label": "AVIF",
                "value": "avif"
            }
        ]
    }

    SelectionSetting {
        settingKey: "audioFormat"
        visible: page.shown("audioFormat")
        label: page.label("audioFormat")
        description: page.help("audioFormat")
        defaultValue: Keys.DEFAULTS.audioFormat
        options: [
            {
                "label": "MP3",
                "value": "mp3"
            },
            {
                "label": "FLAC",
                "value": "flac"
            },
            {
                "label": "Ogg",
                "value": "ogg"
            },
            {
                "label": "WAV",
                "value": "wav"
            }
        ]
    }

    SelectionSetting {
        settingKey: "checksum"
        visible: page.shown("checksum")
        label: page.label("checksum")
        description: page.help("checksum")
        defaultValue: Keys.DEFAULTS.checksum
        options: [
            {
                "label": "SHA-256",
                "value": "sha256"
            },
            {
                "label": "SHA-1",
                "value": "sha1"
            },
            {
                "label": "MD5",
                "value": "md5"
            }
        ]
    }

    SelectionSetting {
        settingKey: "quality"
        visible: page.shown("quality")
        label: page.label("quality")
        description: page.help("quality")
        defaultValue: Keys.DEFAULTS.quality
        options: [
            {
                "label": I18n.trFor("shelf", "Smaller files"),
                "value": "smaller"
            },
            {
                "label": I18n.trFor("shelf", "Balanced"),
                "value": "balanced"
            },
            {
                "label": I18n.trFor("shelf", "Better quality"),
                "value": "better"
            }
        ]
    }

    SelectionSetting {
        settingKey: "results"
        visible: page.shown("results")
        label: page.label("results")
        description: page.help("results")
        defaultValue: Keys.DEFAULTS.results
        options: [
            {
                "label": I18n.trFor("shelf", "On the shelf"),
                "value": "shelf"
            },
            {
                "label": I18n.trFor("shelf", "Next to the original"),
                "value": "beside"
            }
        ]
    }
}
