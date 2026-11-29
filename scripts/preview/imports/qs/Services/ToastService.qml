pragma Singleton
import QtQuick

// Preview stand-in: nothing is drawn; tests count the toasts in `shown`
QtObject {
    property int shown: 0
    function showInfo(message, details, command) {
        shown++;
    }
    function showError(message, details) {
        shown++;
    }
}
