import QtQuick
import qs.Common

// Stands in for DMS's DSearchField offscreen: a pill with a search icon and one line of text.
// Keys go first to keyForwardTargets, as the real field forwards them.
FocusScope {
    id: field
    property alias text: input.text
    property string placeholderText: ""
    property real fieldHeight: 48
    property var keyForwardTargets: []
    property Component trailingContent: null
    property alias maximumLength: input.maximumLength
    property bool showClearButton: true

    signal textEdited
    signal accepted

    function selectAll() {
        input.selectAll();
    }

    height: fieldHeight

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surfaceContainerHighest
    }
    DIcon {
        id: glass
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        name: "search"
        size: Theme.iconSize
        color: Theme.surfaceVariantText
    }
    Loader {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: field.trailingContent
    }
    TextInput {
        id: input
        anchors.left: glass.right
        anchors.right: trailing.left
        anchors.margins: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        focus: true
        color: Theme.surfaceText
        font.pixelSize: Theme.fontSizeMedium
        Keys.forwardTo: field.keyForwardTargets
        onTextChanged: field.textEdited()
        onAccepted: field.accepted()
        StyledText {
            anchors.fill: parent
            visible: input.text === ""
            text: field.placeholderText
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeMedium
            wrapMode: Text.NoWrap
        }
    }
}
