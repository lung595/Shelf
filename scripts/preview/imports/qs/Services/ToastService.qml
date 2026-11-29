pragma Singleton
import QtQuick

// Preview stand-in: nothing is drawn; tests count the toasts in `shown` and read their words in `said`
QtObject {
    property int shown: 0
    property var said: []
    function showInfo(message, details, command) {
        shown++;
        said = said.concat([[message, details ?? "", command ?? ""].join(" ")]);
    }
    function showError(message, details) {
        shown++;
        said = said.concat([[message, details ?? ""].join(" ")]);
    }
}
