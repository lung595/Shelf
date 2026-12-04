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

    // The values are tesseract's own codes, as its -l takes them
    SelectionSetting {
        settingKey: "ocrLangs"
        visible: page.shown("ocrLangs")
        label: page.label("ocrLangs")
        description: page.help("ocrLangs")
        defaultValue: Keys.DEFAULTS.ocrLangs
        options: [
            {
                "label": I18n.trFor("shelf", "French + English"),
                "value": "fra+eng"
            },
            {
                "label": I18n.trFor("shelf", "English"),
                "value": "eng"
            },
            {
                "label": I18n.trFor("shelf", "French"),
                "value": "fra"
            },
            {
                "label": I18n.trFor("shelf", "German + English"),
                "value": "deu+eng"
            },
            {
                "label": I18n.trFor("shelf", "Spanish + English"),
                "value": "spa+eng"
            },
            {
                "label": I18n.trFor("shelf", "Italian + English"),
                "value": "ita+eng"
            },
            {
                "label": I18n.trFor("shelf", "Portuguese + English"),
                "value": "por+eng"
            },
            {
                "label": I18n.trFor("shelf", "Dutch + English"),
                "value": "nld+eng"
            }
        ]
    }

    ToggleSetting {
        settingKey: "liveText"
        visible: page.shown("liveText")
        label: page.label("liveText")
        description: page.help("liveText")
        defaultValue: Keys.DEFAULTS.liveText
    }

    // The engines are names, the same in every language (core/Ocr.js engines)
    SelectionSetting {
        settingKey: "webSearch"
        visible: page.shown("webSearch")
        label: page.label("webSearch")
        description: page.help("webSearch")
        defaultValue: Keys.DEFAULTS.webSearch
        options: [["DuckDuckGo", "duckduckgo"], ["Google", "google"], ["Bing", "bing"], ["Brave", "brave"], ["Ecosia", "ecosia"], ["Qwant", "qwant"], ["Startpage", "startpage"]].map(o => ({
                    "label": o[0],
                    "value": o[1]
                }))
    }

    ToggleSetting {
        settingKey: "onlineLyrics"
        visible: page.shown("onlineLyrics")
        label: page.label("onlineLyrics")
        description: page.help("onlineLyrics")
        defaultValue: Keys.DEFAULTS.onlineLyrics
    }

    // DMS's selection saves a string: Keys.value reads the number back
    SelectionSetting {
        settingKey: "musicVolume"
        visible: page.shown("musicVolume")
        label: page.label("musicVolume")
        description: page.help("musicVolume")
        defaultValue: String(Keys.DEFAULTS.musicVolume)
        options: Keys.SETTINGS.musicVolume.choices.map(v => ({
                    "label": v + " %",
                    "value": String(v)
                }))
    }
}
