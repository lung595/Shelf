import QtQuick

// Preview and test stand-in for Quickshell's StdioCollector: a test sets text, then emits
// streamFinished(), as the real one does when the program closes its output
QtObject {
    property string text: ""

    signal streamFinished
}
