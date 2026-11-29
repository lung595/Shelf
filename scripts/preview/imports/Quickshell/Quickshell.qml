pragma Singleton
import QtQuick

// Preview stand-in for Quickshell's singleton: the screens Qt knows (one when offscreen)
QtObject {
    readonly property var screens: Qt.application.screens
}
