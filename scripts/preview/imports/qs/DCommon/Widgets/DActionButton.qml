import QtQuick
import qs.Common

// Stands in for DMS's DActionButton offscreen: a round hit area with its icon, greyed when disabled
Item {
    id: button
    property string iconName: ""
    property int iconSize: 24
    property color iconColor: "white"
    property int buttonSize: 32
    property var tooltipText: null
    readonly property alias pressed: area.pressed
    signal clicked

    width: buttonSize
    height: buttonSize
    // As DMS's StyledButton: a press takes the keys, unless the policy says otherwise
    focusPolicy: Qt.StrongFocus
    // As DMS's: Enter, Return or Space clicks it once it has the keys
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space)
            return;
        event.accepted = true;
        button.clicked();
    }

    DIcon {
        anchors.centerIn: parent
        name: button.iconName
        size: button.iconSize
        color: button.enabled ? button.iconColor : Theme.onSurface_38
    }
    MouseArea {
        id: area
        anchors.fill: parent
        onPressed: (button.focusPolicy & Qt.ClickFocus) && button.forceActiveFocus(Qt.MouseFocusReason)
        onClicked: button.clicked()
    }
}
