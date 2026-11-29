import QtQuick
import QtQuick.Window
import qs.Common
import "../.."

// Offscreen renders of the real settings page (rail, search, pages) with the
// stand-ins of imports/ for DMS's setting widgets, at their defaults.
// Usage: QT_QPA_PLATFORM=offscreen qml-qt6 -I imports settings.qml -- <state> <out.png> [light]
// States: general, secrets, actions, tools, advanced (a category open), search ("secret"),
//         none (nothing matches), narrow (a small window: the rail keeps its icons)
// Adapted from orbitBluetooth/scripts/preview/settings.qml (same author).
Window {
    id: win
    readonly property var opts: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string state: opts[0]
    readonly property string out: opts[1]

    // 550 px is the width of the plugin page in DMS, 328 a small window's
    width: state === "narrow" ? 328 : 550 + Theme.spacingL * 2
    height: 760
    visible: true

    // The search field is the item that holds the view and can take the focus
    function findField(item) {
        if (item.focusField && item.view)
            return item;
        for (const child of item.children) {
            const found = findField(child);
            if (found)
                return found;
        }
        return null;
    }

    // The picture is taken from the content, which has no background of its own
    Rectangle {
        anchors.fill: parent
        color: Theme.surface
    }
    Item {
        x: Theme.spacingL
        y: Theme.spacingL
        width: parent.width - Theme.spacingL * 2
        ShelfSettings {
            id: page
            width: parent.width
        }
    }

    Timer {
        interval: 400
        running: true
        onTriggered: {
            const view = win.findField(page).view;
            if (win.state === "search")
                view.query = "secret";
            else if (win.state === "none")
                view.query = "xylophone synth";
            else if (win.state === "narrow")
                view.open("secrets", "");
            else if (win.state !== "general")
                view.open(win.state, "");
            snap.start();
        }
    }
    Timer {
        id: snap
        interval: 600
        onTriggered: win.contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        })
    }
}
