import QtQuick

// Preview stand-in: finds no colour, so a dropped picture keeps its kind's hue. Only the
// made-up album's cover (scripts/preview/music.sh, a file named …-cover.png) gives the three
// colours it is drawn in, so the music card's glow shows in pictures
QtObject {
    property var source
    property int depth: 0
    property real rescaleSize: 0
    // The fixture cover's own pixels (test data, not UI colours)
    property var colors: String(source ?? "").endsWith("-cover.png") ? [Qt.color("#10243f"), Qt.color("#ff8a3d"), Qt.color("#f6e2c4")] : []
}
