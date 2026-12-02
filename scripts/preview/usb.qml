import QtQuick
import QtQuick.Window
import qs.Common
import "../.."
import "../../ui"

// Offscreen pictures of the USB card the Island opens on (ui/UsbCard.qml), on the real daemon
// and the stand-ins of imports/: no Island here, so a made-up sheet of the card's asked size
// stands under a made-up pill.
// Usage: qml -I imports usb.qml -- <state> <out.png> [light] [still] [fr]
// States: ask (an unknown drive: Mount read-only, Trust and mount, Ignore), trusted (Mount,
// Ignore), unsupported (no Mount), mounted (after a click on Mount read-only: Open, Eject),
// mounted-rw (a trusted one), long (a 40-character label),
// entering (the parts on their way in, 140 ms after the sheet opened), turning (140 ms after
// the mount: the old buttons going, the mark between its two shapes).
// "light" and "still" are read by the stub Theme; "fr" shows translations/fr.json (read with
// QML_XHR_ALLOW_FILE_READ=1, which usb.sh sets).
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[0] ?? ""
    readonly property string out: args[1] ?? ""
    readonly property var stick: ({
            "name": scene === "long" ? "A very long label, forty characters ok!" : "FWUPDATE",
            "make": "SanDisk Ultra Fit",
            "size": 30752636928,
            "mount": "",
            "dev": "/dev/sdz1",
            "disk": "/dev/sdz",
            "fstype": scene === "unsupported" ? "btrfs" : "exfat",
            "serial": "S1",
            "uuid": "U1",
            "tran": "usb"
        })
    readonly property var mountedStick: Object.assign({}, stick, {
        "mount": "/run/media/u/FWUPDATE"
    })

    function shoot() {
        contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        });
    }

    // As wide as the card's widest state: four buttons, in French
    width: 760
    height: 260
    visible: true
    color: Theme.surfaceContainerHighest

    // The wallpaper's stand-in: the grab is of the content, which has no background of its own
    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceContainerHighest
    }

    ShelfDaemon {
        id: shelf
    }

    // The Island: its pill's width at the top, the sheet under it at the size the card asks for
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: card.item?.wantWidth ?? 0
        height: card.item?.wantHeight ?? 0
        color: Theme.surface
        bottomLeftRadius: Theme.cornerRadiusL * 2
        bottomRightRadius: Theme.cornerRadiusL * 2

        Loader {
            id: card

            anchors.fill: parent
            active: false
            sourceComponent: UsbCard {
                daemon: shelf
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
        if (scene === "trusted" || scene === "mounted-rw")
            shelf.settings = Object.assign({}, shelf.settings, {
                "usbTrusted": ["S1|U1|FWUPDATE"]
            });
        if (scene === "mounted")
            shelf.usbRo = stick.dev;
        shelf.usbCard = scene.startsWith("mounted") ? mountedStick : stick;
        card.active = true;
        scene === "entering" ? early.start() : settle.start();
    }

    Timer {
        id: settle

        interval: 1500
        onTriggered: {
            if (win.scene !== "turning")
                return win.shoot();
            shelf.usbRo = win.stick.dev;
            shelf.usbCard = win.mountedStick;
            early.start();
        }
    }
    Timer {
        id: early

        interval: 140
        onTriggered: win.shoot()
    }
}
