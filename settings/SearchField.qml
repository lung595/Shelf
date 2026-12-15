import QtQuick
import qs.Common
import qs.DCommon.Widgets

// The search field on top of the settings page. It only edits `view.query`:
// the page filters itself from there. Esc clears, a second Esc leaves the
// field, Enter opens the best match.
// Copied from orbitBluetooth/components/settings/SearchField.qml (same author): its words go through I18n.
DSearchField {
    id: field

    required property var view

    // The second Esc: the field lets go and the page takes the keys back
    signal released

    function focusField() {
        forceActiveFocus();
        selectAll();
    }

    readonly property bool typed: view.query !== ""

    // 44 px tall: the touch target of the spec
    fieldHeight: 44
    // Long queries are cut: a search of some 25 settings never needs more
    maximumLength: 80
    // DMS's clear button would duplicate the Esc hint
    showClearButton: false
    placeholderText: I18n.trFor("shelf", "Search settings")
    Accessible.name: I18n.trFor("shelf", "Search settings")
    onTextEdited: view.query = text
    onAccepted: view.openFirst()
    Keys.onEscapePressed: {
        if (text !== "")
            text = "";
        else
            field.released();
    }

    // The view clears the query too (Enter, a click on the rail): typing breaks a
    // `text:` binding, so the field follows by hand
    Connections {
        target: field.view
        function onQueryChanged() {
            if (field.text !== field.view.query)
                field.text = field.view.query;
        }
    }

    // The key hint says what will happen: idle it says how to come here,
    // typing it says how to get out
    trailingContent: Component {
        Rectangle {
            width: hintText.implicitWidth + Theme.spacingL
            height: Theme.spacingXL
            radius: Theme.cornerRadiusFull
            // A step below the field's own container, as a keycap sits in it
            color: Theme.surfaceContainer
            StyledText {
                id: hintText
                anchors.centerIn: parent
                text: field.typed ? I18n.trFor("shelf", "Esc clears") : field.view.compact ? "/" : I18n.trFor("shelf", "Ctrl+F or /")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
