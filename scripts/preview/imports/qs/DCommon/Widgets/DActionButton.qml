import QtQuick
import qs.Common

// Stands in for DMS's DActionButton offscreen: its icon on DMS's button shape (round, or square
// when not circular, a smaller corner under a press), greyed when disabled
Item {
    id: button
    property string iconName: ""
    property int iconSize: Theme.iconSizeMedium
    property color iconColor: Theme.surfaceVariantText
    property int buttonSize: Theme.buttonHeightXS
    property var tooltipText: null
    property string tooltipSide: "bottom"
    property bool iconFilled: false
    property color backgroundColor: "transparent"
    property bool circular: true
    property real radius: Theme.buttonRadius(width, height, buttonSize, pressed, circular)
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

    Rectangle {
        anchors.fill: parent
        radius: button.radius
        color: button.backgroundColor
    }
    DIcon {
        anchors.centerIn: parent
        filled: button.iconFilled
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
