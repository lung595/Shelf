import QtQuick
import QtQuick.Window

// Preview stand-in for Quickshell's PanelWindow: a plain window that is never shown. The
// layer-shell settings shelf sets are kept as properties and do nothing here.
Window {
    readonly property PanelAnchors anchors: PanelAnchors {}
    property int exclusiveZone: 0
    property bool focusable: true
    property real implicitWidth: 0
    property real implicitHeight: 0

    width: implicitWidth
    height: implicitHeight
}
