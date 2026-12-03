import QtQuick
import QtQuick.Window
import qs.Common
import "../.."
import "../../window"

// Offscreen picture of the shelf's own window on a made-up 1920x1080 screen with a top bar,
// no shell involved: the real ShelfDaemon with its made-up rows and the real ShelfWindow, on
// the stand-ins of imports/ (the DModal one draws the sheet where DMS would put it).
// Usage: qml -I imports window.qml -- <out.png> [size=<clipboardSize>] [light] [still] [wide]
// "size=", "light" and "still" are read by the stub SettingsData and Theme. "wide": the first
// shelf row seen wide (Space), the window grown to it.
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)

    width: 1920
    height: 1080
    visible: true

    ShelfDaemon {
        id: daemon
    }

    // The daemon's 50 ms tick runs while it holds a face and would move progress and
    // countdowns between two runs: unhooked, the picture is the same every time
    Connections {
        target: daemon

        function onFaceChanged() {
            if (daemon.face)
                daemon.face = null;
        }
    }

    Rectangle {
        id: screen

        anchors.fill: parent
        color: Theme.surfaceContainerHighest

        // The stub's top bar: as thick as DMS draws it at the default padding
        Rectangle {
            width: parent.width
            height: Theme.barThickness(SettingsData.barInnerPaddingDefault, 1)
            color: Theme.surface
        }

        ShelfWindow {
            id: shelf

            daemon: daemon
        }
    }

    Timer {
        property bool widened: !win.args.includes("wide")

        interval: Theme.currentAnimationBaseDuration > 0 ? 1200 : 600
        running: true
        repeat: true
        onTriggered: {
            const face = shelf.contentLoader?.item;
            if (!widened && face) {
                widened = true;
                daemon.tab = "shelf";
                face.select(0);
                face.previewing = true;
                return;
            }
            stop();
            screen.grabToImage(result => Qt.exit(result.saveToFile(win.args[0]) ? 0 : 1));
        }
    }

    Component.onCompleted: shelf.openOn(null)
}
