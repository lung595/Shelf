pragma Singleton
import QtQuick

// Preview stand-in for Quickshell's singleton: the screens Qt knows (one when offscreen);
// a detached command is only written down in `detached`, never started
QtObject {
    readonly property var screens: Qt.application.screens
    property var detached: []

    function execDetached(argv) {
        detached = detached.concat([argv]);
    }
}
