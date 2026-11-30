import QtQuick

// Preview and test stand-in for Quickshell's Process: it never starts anything. Setting running
// only flips the flag; a test plays the program by emitting started() and exited() itself, after
// setting running back to false as Quickshell does.
QtObject {
    property var command: []
    property bool running: false
    property QtObject stdout: null
    property QtObject stderr: null

    property bool stdinEnabled: false

    signal started
    signal exited(int exitCode, int exitStatus)

    function write(data) {}
}
