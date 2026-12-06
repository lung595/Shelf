import QtQuick

// Preview stand-in for DMS's MorphShape: a rounded square in the colour, no morph. Its outlines
// (DMS reads them from the shapes' names) are empty unless a test tells them
Rectangle {
    property string fromShape: "circle"
    property string toShape: "circle"
    property real progress: 0
    property var fromProfile: []
    property var toProfile: []
    radius: width / 3
}
