pragma Singleton
import QtQuick

// Stands in for Quickshell's ToplevelManager offscreen: a test sets the focused window, { appId }
QtObject {
    property var activeToplevel: null
}
