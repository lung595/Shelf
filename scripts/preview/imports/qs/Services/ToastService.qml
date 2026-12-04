pragma Singleton
import QtQuick

// Preview stand-in: nothing is drawn; tests count the toasts in `shown`, read their words in `said` and the failures' in `errors`
QtObject {
    property int shown: 0
    property var said: []
    property var errors: []
    function showInfo(message, details, command) {
        shown++;
        said = said.concat([[message, details ?? "", command ?? ""].join(" ")]);
    }
    function showError(message, details) {
        shown++;
        said = said.concat([[message, details ?? ""].join(" ")]);
        errors = errors.concat([message]);
    }
}
