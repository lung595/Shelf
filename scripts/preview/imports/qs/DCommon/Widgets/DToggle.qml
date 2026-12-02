import QtQuick

// Stands in for DMS's DToggle offscreen: a click asks for the other state (toggled), it does not
// flip itself
Item {
    id: toggle
    property bool checked: false
    signal clicked
    signal toggled(bool checked)

    width: 52
    height: 32
    MouseArea {
        anchors.fill: parent
        onClicked: {
            toggle.clicked();
            toggle.toggled(!toggle.checked);
        }
    }
}
