import QtQuick
import qs.Common

// Stands in for DMS's DTextField offscreen: a rounded box with one line of text,
// with the calls the shelf's rename field makes (select, forceActiveFocus, inputFocused)
FocusScope {
    id: field
    property alias text: input.text
    property alias font: input.font
    property real fieldHeight: 48
    readonly property bool inputFocused: input.activeFocus
    property string placeholderText: ""
    signal accepted

    function select(start, end) {
        input.select(start, end);
    }
    function forceActiveFocus() {
        input.forceActiveFocus();
    }

    height: fieldHeight

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadiusS
        color: Theme.surfaceContainerHighest
        border.width: 1
        border.color: Theme.primary
    }
    TextInput {
        id: input
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        focus: true
        clip: true
        color: Theme.surfaceText
        selectionColor: Theme.primary
        selectedTextColor: Theme.surface
        font.pixelSize: Theme.fontSizeMedium
        onAccepted: field.accepted()
    }
}
