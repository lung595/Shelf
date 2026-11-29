import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A small flat button for one-shot actions on the settings page
// Copied from orbitBluetooth/components/settings/ActionButton.qml (same author); only the widgets import differs,
// and a disabled one greys its text as DMS greys a disabled control (its click goes nowhere then).
Rectangle {
    id: action
    property string text: ""
    signal clicked

    width: actionText.implicitWidth + Theme.spacingL * 2
    height: 34
    radius: Theme.cornerRadius
    color: actionArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh

    StyledText {
        id: actionText
        anchors.centerIn: parent
        text: action.text
        color: action.enabled ? Theme.surfaceText : Theme.onSurface_38
        font.pixelSize: Theme.fontSizeSmall
    }
    MouseArea {
        id: actionArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: action.clicked()
    }
}
