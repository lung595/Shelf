import QtQuick

// Stand-in: the Media family's Space preview (core/Peek.js loaded), filled by its own lane.
// The contract is ui/FilePreview.qml's (its kin Loader)
Item {
    property var host: null
    property bool covers: false
    property real natural: 0
    property string fault: ""
}
