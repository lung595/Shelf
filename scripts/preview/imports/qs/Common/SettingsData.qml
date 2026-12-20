pragma Singleton
import QtQuick

// Preview stand-in for DMS's settings: only what shelf reads, at DMS's defaults, with one
// bar at the top. A "size=<clipboardSize>" argument (micro, compact, medium, large) picks
// the sheet size, as the user's own setting would. Never the user's settings.
QtObject {
    enum Position {
        Top,
        Bottom,
        Left,
        Right
    }

    property string clipboardSize: (Qt.application.arguments.find(a => a.startsWith("size=")) ?? "size=compact").slice(5)
    property bool clipboardUseOverlayLayer: false
    property bool reduceMotion: false
    // DMS 2.2's animation speed: an index into Theme.motionDurationScales (2 is 1x), -1 is off;
    // "still" among the arguments turns it off
    // The volume step of one wheel notch, in percent
    property int audioWheelScrollAmount: 5
    // DMS 2.2's switch for the fades at the edges of what scrolls
    property bool scrollShadowsEnabled: true
    property int motionDuration: Qt.application.arguments.indexOf("still") >= 0 ? -1 : 2
    readonly property real barInnerPaddingDefault: 4

    function getPrimaryBarConfig() {
        return {
            "position": 0,
            "innerPadding": 4,
            "spacing": 4,
            "bottomGap": 0
        };
    }

    // No Island in the previews
    function dankIslandEdgeOffset(screen, edge) {
        return 0;
    }
}
