import QtQuick
import QtQuick.Window
import qs.Common
import "../.."
import "../../ui" as Ui

// Offscreen pictures of Format… (ui/FormatSheet.qml, ui/FormatPill.qml) on the real daemon and
// the stand-ins of imports/: no drive, no lsblk, the runner's answers set by hand.
// Usage: qml -I imports format.qml -- <state> <out.png> [light] [still] [fr] [icons=DIR]
// States: sheet (the sheet on a made-up stick), running (the same while it is erased, 40 %),
// pill (the closed Island's pill at that step), pill-side (the pill on a side edge).
// The made-up machine runs Fedora: with "icons=DIR" (a folder of SVGs, as an icon theme's
// scalable/apps; format.sh passes SHELF_ICONS) its logo shows, else the drive's glyph does.
// "light" and "still" are read by the stub Theme; "fr" shows translations/fr.json (read with
// QML_XHR_ALLOW_FILE_READ=1, which format.sh sets).
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[0] ?? ""
    readonly property string out: args[1] ?? ""
    readonly property bool pill: scene.startsWith("pill")

    width: pill ? 360 : 560
    height: pill ? 120 : 640
    visible: true
    color: Theme.surfaceContainerHighest

    // The wallpaper's stand-in: the grab is of the content, which has no background of its own
    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceContainerHighest
    }

    ShelfDaemon {
        id: shelf

        anchors.fill: parent
    }

    // The closed Island, as wide as the pill says it is (as tall, on a side edge)
    Rectangle {
        id: island

        property real length: 0
        readonly property bool isVertical: win.scene === "pill-side"

        function setDestinationContentLength(id, l) {
            length = l;
        }

        anchors.centerIn: parent
        visible: win.pill
        width: isVertical ? Theme.buttonHeightS : length + Theme.spacingL * 2
        height: isVertical ? length + Theme.spacingL * 2 : Theme.buttonHeightS
        radius: Math.min(width, height) / 2
        color: Theme.surface

        Loader {
            id: slot

            anchors.fill: parent
            active: false
            sourceComponent: Ui.FormatPill {
                daemon: shelf
                controller: island
            }
        }
    }

    Component.onCompleted: {
        if (args.indexOf("fr") >= 0) {
            const xhr = new XMLHttpRequest();
            xhr.open("GET", Qt.resolvedUrl("../../translations/fr.json"), false);
            xhr.send();
            I18n.table = JSON.parse(xhr.responseText);
        }
        // Once the daemon has read its settings
        Qt.callLater(stage);
    }

    function stage() {
        const run = shelf.formatter;
        shelf.os.host = {
            "id": "fedora",
            "like": [],
            "logo": "fedora-logo-icon"
        };
        run.found = {
            "drive": {
                "path": "/dev/sdz",
                "name": "SanDisk Ultra Fit",
                "size": 30752636928,
                "label": "FWUPDATE",
                "part": "/dev/sdz1",
                "partitions": 1,
                "parts": []
            },
            "why": ""
        };
        if (scene !== "sheet") {
            run.step = "erase";
            run.progress = 0.4;
            run.working = true;
        }
        pill ? slot.active = true : shelf.formatSheet.open();
        settle.start();
    }

    Timer {
        id: settle

        interval: 1500
        onTriggered: win.contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        })
    }
}
