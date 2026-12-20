import QtQuick
import qs.Common

// Stands in for DMS's NumericText offscreen: a text as wide as its widest digits would make it
// (each digit of reserveText, or of its text, read as a 0), so a ticking number never moves
StyledText {
    id: root

    property string reserveText: ""
    readonly property real reservedWidth: Math.ceil(Math.max(implicitWidth, widest.width))

    width: reservedWidth
    wrapMode: Text.NoWrap
    horizontalAlignment: Text.AlignHCenter

    TextMetrics {
        id: widest

        font: root.font
        text: (root.reserveText || root.text).replace(/\d/g, "0")
    }
}
