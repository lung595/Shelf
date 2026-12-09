import QtQuick

// Stands in for DMS's DListView offscreen: a plain ListView (no wheel physics, no scrollbar)
ListView {
    property bool fadeEdges: true
    property bool showScrollBar: true
    property bool wheelEnabled: true

    function resetScroll() {
        contentY = originY;
    }

    boundsBehavior: Flickable.StopAtBounds
}
