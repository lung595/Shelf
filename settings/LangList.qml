import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "Keys.js" as Keys
import "../core/Translate.js" as Translate

// The languages never to translate (Translation, Never translate), saved as their codes: a card
// with its label and help, then the chosen languages only, as DMS's filter chips a click lets
// go, and an "Add a language" button. That one opens a search field over the other languages Argos has, a
// few rows of them at a time: a click on one adds it. The user's own language is left out: it
// is never translated anyway. Like AppList, it loads and saves itself as DMS's setting widgets do.
Rectangle {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property var value: []
    // The language texts are translated into, not offered here
    property string my: ""
    property bool loading: false
    // Every language by its translated name, in the alphabet's order
    readonly property var all: Translate.langs.filter(code => code !== my).map(code => ({
                "code": code,
                "name": I18n.trFor("shelf", Translate.names[code])
            })).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var chosen: all.filter(l => value.includes(l.code))
    // The search is open, and the languages it finds among those not chosen: by their name
    // here, their English name or their code
    property bool adding: false
    readonly property var found: {
        const q = field.text.trim().toLowerCase();
        return all.filter(l => !value.includes(l.code) && (q === "" || l.name.toLowerCase().includes(q) || Translate.names[l.code].toLowerCase().includes(q) || l.code === q));
    }
    readonly property bool full: value.length >= Keys.SETTINGS[settingKey].max

    // Each save makes DMS reload the page: only a different list is taken, so no save follows
    function loadValue() {
        const settings = Keys.settingsOf(list);
        if (!settings || !settings.pluginService)
            return;
        const saved = Keys.value(settingKey, settings.loadValue(settingKey, defaultValue));
        if (JSON.stringify(saved) === JSON.stringify(value))
            return;
        loading = true;
        value = saved;
        loading = false;
    }
    // Keys.value() drops what is not a language's code, and a second copy
    function toggle(code) {
        value = value.includes(code) ? value.filter(c => c !== code) : Keys.value(settingKey, value.concat([code]));
    }
    // A language found is added and the search closes; Enter takes the first one found
    function add(code) {
        if (code === undefined || value.includes(code))
            return;
        toggle(code);
        adding = false;
    }
    onAddingChanged: {
        field.text = "";
        if (adding)
            field.forceActiveFocus();
    }

    Component.onCompleted: Qt.callLater(loadValue)
    onValueChanged: {
        const settings = loading ? null : Keys.settingsOf(list);
        if (settings)
            settings.saveValue(settingKey, value);
    }

    width: parent ? parent.width : 0
    height: visible ? column.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    Column {
        id: column
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        spacing: Theme.spacingS

        Column {
            width: parent.width
            spacing: Theme.spacingXXS
            StyledText {
                width: parent.width
                text: list.label
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: Theme.surfaceText
            }
            StyledText {
                width: parent.width
                text: list.description
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }

        // The chosen languages, ticked: a click lets one go
        DFilterChips {
            objectName: "langChosen"
            width: parent.width
            visible: list.chosen.length > 0
            multiSelect: true
            model: list.chosen.map(l => ({
                        "label": l.name,
                        "value": l.code
                    }))
            selectedValues: list.value
            onSelectionToggled: (index, selected) => list.toggle(list.chosen[index].code)
        }

        DButton {
            objectName: "langAdd"
            visible: !list.full
            variant: "tonal"
            buttonHeight: Theme.buttonHeightXS
            text: I18n.trFor("shelf", "Add a language")
            iconName: list.adding ? "expand_less" : "add"
            onClicked: list.adding = !list.adding
        }

        DTextField {
            id: field
            objectName: "langSearch"
            width: parent.width
            visible: list.adding
            placeholderText: I18n.trFor("shelf", "Search a language")
            onAccepted: list.add(list.found[0]?.code)
        }

        // Four rows of them at most: the others are a scroll or a few letters away
        DFlickable {
            width: parent.width
            height: Math.min(finds.height, Theme.buttonHeightXS * 4 + finds.spacing * 3)
            visible: list.adding && list.found.length > 0
            contentWidth: width
            contentHeight: finds.height
            clip: true

            // The others, not ticked: a click adds one
            DFilterChips {
                id: finds
                objectName: "langPicks"
                width: parent.width - Theme.spacingM
                multiSelect: true
                model: list.adding ? list.found.map(l => ({
                            "label": l.name,
                            "value": l.code
                        })) : []
                onSelectionToggled: (index, selected) => list.add(list.found[index].code)
            }
        }

        StyledText {
            objectName: "langNone"
            width: parent.width
            visible: list.adding && list.found.length === 0
            text: I18n.trFor("shelf", "No language by that name")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
