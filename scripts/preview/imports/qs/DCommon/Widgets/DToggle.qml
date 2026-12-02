import QtQuick

// Stands in for DMS's DToggle offscreen: a click asks for the other state (toggled), it does not
// flip itself. With a text it is a whole line, the text and its description beside the switch,
// as DMS's own.
Item {
    id: toggle
    property bool checked: false
    property string text: ""
    property string description: ""
    signal clicked
    signal toggled(bool checked)

    width: 52
    height: text !== "" ? Math.max(32, words.implicitHeight + 16) : 32

    Column {
        id: words

        visible: toggle.text !== ""
        width: parent.width - 64
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            text: toggle.text
        }
        StyledText {
            width: parent.width
            visible: text !== ""
            wrapMode: Text.Wrap
            opacity: 0.7
            text: toggle.description
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: {
            toggle.clicked();
            toggle.toggled(!toggle.checked);
        }
    }
}
