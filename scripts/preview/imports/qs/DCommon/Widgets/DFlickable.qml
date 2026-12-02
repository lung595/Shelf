import QtQuick

// Stands in for DMS's DFlickable offscreen: a plain Flickable (no wheel physics, no scrollbar)
Flickable {
    property bool fadeEdges: true

    boundsBehavior: Flickable.StopAtBounds
}
