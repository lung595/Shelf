import QtQuick

// Preview and test stand-in for Quickshell's SplitParser: a test emits read() for each line
QtObject {
    property string splitMarker: "\n"

    signal read(string data)
}
