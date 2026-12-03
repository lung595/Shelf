import QtQuick
import QtQuick.Window
import qs.Common
import "../../ui"

// Offscreen picture of the pane's action card (ui/ActionCard.qml) in every state at once, each
// on a made-up face and record as tests/qml/actioncard.test.qml makes them: no daemon, no tool.
// Usage: qml -I imports card.qml -- <card width> <out.png> [light] [still] [fr]
// States: running (a known share), blind (none: the ring), flashing (dd at 40 %, its drive and
// speed, Cancel) and flashing-tight (a short pane), written (Verify offered), flash-failed and
// flash-cancelled (Flash again), verifying (its share) and verifying-blind (the ring), verified
// and mismatch (a Verify's verdict), verify-failed, verified-tight and tight-details (a short
// pane: one line for the drive, the rest under Details), match and computed (a checksum against
// a copied hash, and alone on an ISO), converted (before and after), error, details (its fold
// open), details-long (a long log in a pane with little room: it scrolls in place),
// mismatch-tight and flash-failed-tight (a short pane: the drive waits under Details).
// "light" and "still" are read by the stub Theme; "fr" shows translations/fr.json (read with
// QML_XHR_ALLOW_FILE_READ=1, which card.sh sets).
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property real wide: Number(args[0] ?? 0) || 320
    readonly property string out: args[1] ?? ""
    readonly property var stick: ({
            "path": "/dev/sda",
            "name": "Kingston DataTraveler 3.0",
            "drive": "Kingston DataTraveler 3.0 · 14 GiB · /dev/sda",
            "speed": "76 MiB/s",
            "left": 95
        })
    readonly property var usb: ({
            "label": "Flash to USB",
            "action": "",
            "choiceId": "flash",
            "choice": "Flash to USB",
            "kind": "iso",
            "tool": "dd",
            "commands": [["pkexec", "dd", "if=/made/up/proxmox-ve_9.3-1.iso", "of=/dev/sda", "bs=4M", "conv=fsync", "status=progress"]],
            "flash": stick
        })
    readonly property var verify: Object.assign({}, usb, {
        "label": "Verify",
        "choiceId": "verify",
        "choice": "Verify",
        "ended": 4200,
        "ok": true,
        "hash": "cc4fc97b".repeat(4) + "9a50bd36".repeat(4)
    })
    readonly property var sum: ({
            "label": "Checksum",
            "action": "checksum",
            "choiceId": "sha256",
            "choice": "SHA-256",
            "kind": "iso",
            "tool": "python3",
            "ended": 4200,
            "ok": true,
            "hash": "0f".repeat(32),
            "algo": "sha256"
        })
    readonly property var mount: ({
            "label": "Mount",
            "action": "mount",
            "choice": "Mount",
            "kind": "iso",
            "tool": "udisksctl",
            "commands": [["udisksctl", "loop-setup", "-f", "/made/up/a.iso"], ["udisksctl", "mount", "-b", "/dev/loop4"]],
            "ended": 1400,
            "error": I18n.trFor("shelf", "The file is not a valid ISO image."),
            "log": ["Object loop4 is not a mountable filesystem."]
        })
    readonly property var running: Object.assign({}, verify, {
        "ended": 0,
        "ok": false,
        "hash": ""
    })
    // The pane's figure of the ISO, which every card of it shows
    readonly property var size: [["2 GiB", "size"]]
    // [name, record, progress, tight, open, room]
    readonly property var scenes: [["running", {}, 0.5], ["blind", {}, -1], ["flashing", usb, 0.4], ["flashing-tight", usb, 0.4, true], ["written", Object.assign({}, usb, {
                "ended": 4200,
                "ok": true
            })], ["flash-failed", Object.assign({}, usb, {
                "ended": 4200,
                "error": I18n.trFor("shelf", "The drive is not the one you chose any more: it was unplugged, swapped or changed.") + " " + I18n.trFor("shelf", "Nothing was written.")
            })], ["flash-cancelled", Object.assign({}, usb, {
                "ended": 4200,
                "cancelled": true,
                "error": I18n.trFor("shelf", "Cancelled.") + " " + I18n.trFor("shelf", "The stick is unusable until it is flashed again.")
            })], ["verifying", running, 0.7], ["verifying-blind", running, -1], ["verify-failed", Object.assign({}, running, {
                "ended": 4200,
                "error": "dd: error reading '/dev/sda': Input/output error"
            })], ["tight-details", Object.assign({}, verify, {
                "verdict": "identical"
            }), 0, true, true], ["verified", Object.assign({}, verify, {
                "verdict": "identical"
            })], ["mismatch", Object.assign({}, verify, {
                "verdict": "different"
            })], ["verified-tight", Object.assign({}, verify, {
                "verdict": "identical"
            }), 0, true], ["match", Object.assign({}, sum, {
                "verdict": "identical"
            })], ["computed", Object.assign({}, sum, {
                "iso": {
                    "label": "PVE",
                    "bootable": true,
                    "date": "2026-10-31 12:05"
                }
            })], ["converted", {
                "ended": 4200,
                "ok": true,
                "before": {
                    "name": "a b.png",
                    "size": 2097152
                },
                "after": {
                    "name": "a b.webp",
                    "size": 524288
                }
            }], ["error", mount], ["details", mount, 0, false, true], ["details-long", Object.assign({}, mount, {
                "log": Array.from({
                    "length": 12
                }, (_, i) => "Line " + (i + 1) + " of what the tool said on its way out.")
            }), 0, false, true, 330], ["mismatch-tight", Object.assign({}, verify, {
                "verdict": "different"
            }), 0, true], ["flash-failed-tight", Object.assign({}, usb, {
                "ended": 4200,
                "error": I18n.trFor("shelf", "The drive is not the one you chose any more: it was unplugged, swapped or changed.") + " " + I18n.trFor("shelf", "Nothing was written.")
            }), 0, true]]

    function record(fields) {
        return Object.assign({
            "id": "j1",
            "label": "Convert",
            "action": "convert",
            "choiceId": "webp",
            "choice": "WebP",
            "kind": "image",
            "tool": "ffmpeg",
            "commands": [["ffmpeg", "-i", "/made/up/a b.png", "/made/up/a b.webp"]],
            "started": 0,
            "ended": 0,
            "log": [],
            "ok": false,
            "error": "",
            "hash": "",
            "algo": "",
            "verdict": "",
            "count": -1,
            "before": {},
            "after": {},
            "iso": null
        }, fields);
    }

    width: (wide + Theme.spacingM * 3) * 4 + Theme.spacingM
    height: sheet.height + Theme.spacingM * 2
    visible: true
    color: Theme.surface

    Rectangle {
        anchors.fill: parent
        color: Theme.surface
    }

    Flow {
        id: sheet

        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        spacing: Theme.spacingM

        Repeater {
            model: win.scenes

            // The pane's own surface under each card, and the state's name over it
            Column {
                id: cell

                required property var modelData
                readonly property QtObject daemon: QtObject {
                    property bool mock: false
                    property var details: ({
                            "s1": win.record(cell.modelData[1])
                        })

                    function copyHash(id) {
                    }
                    function flashCancel(id) {
                    }
                    function flashVerify(id) {
                    }
                    function flashPick(index) {
                    }
                }
                readonly property QtObject face: QtObject {
                    property bool onShelf: true
                    property var it: ({
                            "id": "s1",
                            "progress": cell.modelData[2] ?? 0
                        })
                    property var daemon: cell.daemon
                    property color accent: Theme.primary
                }

                spacing: Theme.spacingXS

                Text {
                    text: cell.modelData[0]
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    width: win.wide + Theme.spacingM * 2
                    height: card.height + Theme.spacingM * 2
                    radius: Theme.cornerRadiusL
                    color: Theme.surfaceContainerHigh

                    ActionCard {
                        id: card

                        x: Theme.spacingM
                        y: Theme.spacingM
                        width: win.wide
                        face: cell.face
                        // The made-up records started at 0: ten seconds in
                        now: 10000
                        tight: cell.modelData[3] ?? false
                        stats: cell.modelData[1].kind === "iso" ? win.size : cell.modelData[1].before ? [["512 KiB", "size"]] : [["2 MiB", "size"]]
                        // After the card folded itself for its new record
                        Component.onCompleted: open = cell.modelData[4] ?? false
                        room: cell.modelData[5] ?? Infinity
                    }
                }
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
    }

    Timer {
        interval: 800
        running: true
        onTriggered: win.contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        })
    }
}
