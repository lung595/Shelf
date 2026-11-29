import QtQuick

// Stands in for DMS's DListView offscreen: a plain ListView (no wheel physics, no scrollbar)
ListView {
    boundsBehavior: Flickable.StopAtBounds
}
