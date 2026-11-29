import QtQuick

// Preview stand-in for DMS's MorphShape: a rounded square in the colour, no morph
Rectangle {
    property string fromShape: "circle"
    property string toShape: "circle"
    property real progress: 0
    radius: width / 3
}
