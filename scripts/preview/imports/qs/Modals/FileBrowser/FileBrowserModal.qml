import QtQuick

// Preview stand-in for DMS's file picker: never opens, a test raises `accepted` itself
Item {
    property string browserTitle: ""
    property string bucket: ""
    property bool multiple: false
    property int opens: 0
    signal accepted(var paths)
    function open() {
        opens++;
    }
}
