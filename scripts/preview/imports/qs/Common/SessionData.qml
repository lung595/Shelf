pragma Singleton
import QtQuick

// Preview stand-in for DMS's SessionData: the terminal the user picked, none here, and Do Not
// Disturb, off
QtObject {
    property bool doNotDisturb: false

    function resolveTerminal() {
        return "";
    }
}
