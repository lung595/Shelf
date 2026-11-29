pragma Singleton
import QtQuick

// Preview stand-in for DMS's SessionData: the terminal the user picked, none here
QtObject {
    function resolveTerminal() {
        return "";
    }
}
