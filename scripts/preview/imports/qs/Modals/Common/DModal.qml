import QtQuick
import qs.Common

// Preview stand-in for DMS's DModal: no layer window, no motion, no shadow. It fills its
// parent, which stands for the screen, draws the modal's surface where DModalHost would
// put it, and loads the content while open (or always with keepContentLoaded), as
// DModalHost does. Only the properties shelf sets or reads.
Item {
    id: root

    property string layerNamespace: "dms:modal"
    property Component content: null
    property real modalWidth: 400
    property real modalHeight: 300
    property var targetScreen: null
    readonly property var effectiveScreen: targetScreen
    readonly property real screenWidth: width
    readonly property real screenHeight: height
    property bool showBackground: true
    property string positioning: "center"
    property point customPosition: Qt.point(0, 0)
    property bool closeOnEscapeKey: true
    property bool closeOnBackgroundClick: true
    property color backgroundColor: Theme.surface
    property real cornerRadius: Theme.cornerRadiusL
    property bool enableShadow: true
    property bool shouldBeVisible: false
    property bool shouldHaveFocus: shouldBeVisible
    property bool keepContentLoaded: false
    property bool keepPopoutsOpen: false
    property bool useOverlayLayer: false
    readonly property alias contentLoader: loader

    signal opened
    signal dialogClosed
    signal backgroundClicked

    function open() {
        shouldBeVisible = true;
        opened();
    }

    function close() {
        if (!shouldBeVisible)
            return;
        shouldBeVisible = false;
        dialogClosed();
    }

    function toggle() {
        shouldBeVisible ? close() : open();
    }

    anchors.fill: parent

    // The scrim, when asked for
    Rectangle {
        anchors.fill: parent
        visible: root.showBackground && root.shouldBeVisible
        color: Theme.withAlpha(Theme.scrimColor, 0.4)
    }

    Rectangle {
        x: root.positioning === "custom" ? root.customPosition.x : (root.screenWidth - width) / 2
        y: root.positioning === "custom" ? root.customPosition.y : (root.screenHeight - height) / 2
        width: root.modalWidth
        height: root.modalHeight
        radius: root.cornerRadius
        color: root.backgroundColor
        visible: root.shouldBeVisible

        Loader {
            id: loader

            anchors.fill: parent
            active: root.keepContentLoaded || root.shouldBeVisible
            sourceComponent: root.content
            focus: true
        }
    }
}
