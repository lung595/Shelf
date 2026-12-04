import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import "Keys.js" as Keys
import "../core/Translate.js" as Translate
import "../ui" as Ui

// Translation: whether a text in another language is offered in the user's own, which language
// that is, the languages left as they are, and the engine (Argos Translate, in a folder of
// Shelf's own). With the daemon's translator (run/Translate.qml) the engine's row installs it
// with one click, shows how far the download is, then lists the models and offers to remove it
// all. Without the daemon (Shelf off), the row is a plain note.
CategoryPage {
    id: page
    category: "translation"

    // The daemon's run/Translate.qml, null without the daemon
    property var translator: null
    // What "Automatic" follows: the system's language, as the daemon reads it
    readonly property string system: Translate.fromLocale(Qt.locale().name)
    readonly property var working: translator?.working ?? null
    readonly property var said: working ? Translate.stepWords(working) : null

    ToggleSetting {
        settingKey: "translate"
        visible: page.shown("translate")
        label: page.label("translate")
        description: page.help("translate")
        defaultValue: Keys.DEFAULTS.translate
    }

    // The values are the Argos index's own codes; the names are translated, in the alphabet's
    // order. DMS's dropdown is too narrow for "Automatic (French)": the help line says which
    // language Automatic is now
    SelectionSetting {
        id: mine
        settingKey: "myLanguage"
        visible: page.shown("myLanguage")
        label: page.label("myLanguage")
        description: page.help("myLanguage") + (value === "auto" ? " (" + I18n.trFor("shelf", "now %1").arg(Translate.inline(Translate.names[page.system], I18n.trFor("shelf", Translate.names[page.system]))) + ")" : "")
        defaultValue: Keys.DEFAULTS.myLanguage
        options: Keys.SETTINGS.myLanguage.choices.map(code => ({
                    "label": code === "auto" ? I18n.trFor("shelf", "Automatic") : I18n.trFor("shelf", Translate.names[code]),
                    "value": code
                }))
    }

    LangList {
        settingKey: "neverTranslate"
        visible: page.shown("neverTranslate")
        label: page.label("neverTranslate")
        description: page.help("neverTranslate")
        defaultValue: Keys.DEFAULTS.neverTranslate
        my: mine.value === "auto" || mine.value === undefined ? page.system : mine.value
    }

    NoteRow {
        settingKey: "translateEngine"
        visible: page.shown("translateEngine")
        icon: "translate"
        label: page.label("translateEngine")
        description: page.help("translateEngine")

        // One install at a time; the probe after it turns the button into Remove
        ActionButton {
            objectName: "engineButton"
            visible: page.translator !== null && page.translator.probed
            enabled: page.working === null
            text: page.working !== null ? I18n.trFor("shelf", "Installing…") : page.translator?.engine ? I18n.trFor("shelf", "Remove") : page.translator?.installError ? I18n.trFor("shelf", "Try again") : I18n.trFor("shelf", "Install translation")
            onClicked: page.translator.engine ? page.translator.remove() : page.translator.install("")
        }
    }

    // What the engine is doing or holds: the download's bar and step, the reason of a failure,
    // or the models on the disk and whether the translator's network is blocked
    Rectangle {
        visible: page.shown("translateEngine") && page.translator !== null && page.translator.probed
        width: parent.width
        height: visible ? state.implicitHeight + Theme.spacingM * 2 : 0
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer

        Column {
            id: state
            x: Theme.spacingM
            y: Theme.spacingM
            width: parent.width - Theme.spacingM * 2
            spacing: Theme.spacingS

            Ui.WaveBar {
                width: parent.width
                visible: page.working !== null
                progress: page.working?.share ?? -1
                ground: Theme.surfaceContainer
            }

            Flow {
                width: parent.width
                spacing: Theme.spacingXS
                visible: page.working === null && (page.translator?.pairs.length ?? 0) > 0

                Repeater {
                    model: page.working === null ? page.translator?.pairs ?? [] : []

                    Ui.Chip {
                        required property var modelData
                        word: modelData[0].toUpperCase() + " → " + modelData[1].toUpperCase()
                        tone: Theme.primary
                    }
                }
            }

            StyledText {
                objectName: "engineState"
                width: parent.width
                wrapMode: Text.WordWrap
                text: page.said ? page.said[1].reduce((s, a) => s.arg(a), I18n.trFor("shelf", page.said[0])) : page.translator?.installError ? page.translator.installError : !page.translator?.engine ? I18n.trFor("shelf", "Not installed. About %1 GB, downloaded once. Nothing you copy is ever sent.").arg(Translate.engineGb) : page.translator.jail ? I18n.trFor("shelf", "Installed. The translator runs with its network blocked.") : I18n.trFor("shelf", "Installed. The translator works offline.")
                font.pixelSize: Theme.fontSizeSmall
                color: !page.said && page.translator?.installError ? Theme.error : Theme.surfaceVariantText
            }
        }
    }
}
