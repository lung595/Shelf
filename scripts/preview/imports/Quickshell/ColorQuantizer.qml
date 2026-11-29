import QtQuick

// Preview stand-in: finds no colour, so a dropped picture keeps its kind's hue
QtObject {
    property var source
    property int depth: 0
    property real rescaleSize: 0
    property var colors: []
}
