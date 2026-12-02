import QtQuick
import qs.Common
import "core/Drive.js" as Drive

// A USB drive plugged, on a made-up Island: the daemon lends the power menu's sheet to its card
// (ui/UsbCard.qml), which offers Mount read-only, Trust and mount, Ignore; a click mounts and
// the same card turns to Open and Eject; a file system Shelf does not mount gets no Mount; a
// drive on USB always has Format… last (tests/qml/format.test.qml follows it);
// Ignore, a click outside and Eject close it and DMS gets its power menu back. An Island open
// on something else is left alone: the notification says the drive. Run with tests/qml/run.sh.
Item {
    id: h

    // What the made-up lsblk says of the stick
    property string fstype: "exfat"
    property string mount: ""
    property var calls: []
    readonly property var card: sheet.item

    // Every program the places start: lsblk lists the one stick, udisksctl mounts or unmounts it
    readonly property var programs: ({
            "spawn": (argv, on) => {
                h.calls.push(argv);
                if (argv[0] === "udisksctl")
                    h.mount = argv[1] === "mount" ? "/run/media/u/KEY" : "";
                if (argv[0] === "lsblk")
                    on.stdout(h.lsblk());
                // dms notify waits for a click that never comes
                if (!(argv[0] === "dms" && argv[1] === "notify"))
                    on.exit(argv[0] === "lsblk" || argv[0] === "udisksctl" ? 0 : 1);
            }
        })

    function lsblk() {
        return JSON.stringify({
            "blockdevices": [{
                    "name": "sdz",
                    "path": "/dev/sdz",
                    "size": 8000000000,
                    "model": "Ultra & Co",
                    "vendor": "SanDisk",
                    "serial": "S1",
                    "tran": "usb",
                    "rm": true,
                    "hotplug": true,
                    "type": "disk",
                    "mountpoints": [null],
                    "children": [{
                            "name": "sdz1",
                            "path": "/dev/sdz1",
                            "size": 8000000000,
                            "label": "<b>KEY</b>",
                            "uuid": "U1",
                            "type": "part",
                            "fstype": h.fstype,
                            "mountpoints": [h.mount === "" ? null : h.mount]
                        }]
                }]
        });
    }

    // The stick is plugged: read as the places read it, then noticed
    function plug(fstype) {
        h.fstype = fstype;
        h.mount = "";
        daemon.places.noticed(null);
        daemon.places.usb = Drive.usb(h.lsblk());
        daemon.places.noticed(daemon.places.usb);
    }

    function buttons() {
        const found = [];
        const walk = item => {
            if (String(item.objectName).startsWith("usb-"))
                found.push(item);
            Array.from(item.children).forEach(walk);
        };
        if (h.card)
            walk(h.card);
        return found;
    }
    function names() {
        return buttons().map(b => b.objectName.slice(4));
    }
    function click(id) {
        buttons().find(b => b.objectName === "usb-" + id).clicked();
    }
    function text(name) {
        const walk = item => item.objectName === name ? item : Array.from(item.children).map(walk).find(i => i) ?? null;
        return walk(h.card);
    }
    function ran(program) {
        return h.calls.filter(a => a[0] === program);
    }
    function notes() {
        return h.calls.filter(a => a[0] === "dms" && a[1] === "notify");
    }

    Component {
        id: stock

        Item {}
    }
    Component {
        id: stockPower

        Item {}
    }

    ShelfDaemon {
        id: daemon
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
            id: content

            property Component clipboardExpandedComponent: stock
            property Component powerMenuExpandedComponent: stockPower
            property var controller: ctl
        }
    }
    // The Island's sheet: it builds the power menu's face when asked, as IslandContentHost does
    Loader {
        id: sheet

        active: false
        sourceComponent: content.powerMenuExpandedComponent
    }
    QtObject {
        id: ctl

        property bool expanded: false
        property string activeActivity: "home"
        property int destinationRevision: 0
        property var destinationState: ({
                "clipboard": {
                    "pending": false
                },
                "powermenu": {
                    "pending": false
                }
            })
        property var asked: []
        property int folded: 0
        property real sheetWidth: 0
        property real sheetHeight: 0
        property bool ready: false
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            asked.push([id, expand, focus]);
            sheet.active = true;
            expanded = true;
            activeActivity = id;
            sessionStarted(id);
            return true;
        }
        function requestCollapse() {
            folded++;
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {
            ready = true;
        }
        function setVisualsReady(id, ready) {}
        function setPowerMenuContentWidth(width) {
            sheetWidth = width;
        }
        function setDestinationContentHeight(id, height) {
            sheetHeight = height;
        }
    }

    Tally {
        id: tally
    }

    Component.onCompleted: daemon.places.runner = Qt.binding(() => h.programs)

    readonly property var steps: [() => {
            IslandHostRegistry.hosts = {
                "a": {
                    "surface": surface,
                    "islandController": ctl
                }
            };
            daemon.places.usbSeen = "";
            h.plug("exfat");
            tally.check("an unknown drive opens the Island on its card, with the keyboard, and no notification", [ctl.asked, content.powerMenuExpandedComponent !== stockPower, daemon.usbShown, h.notes().length], [[["powermenu", true, true]], true, true, 0]);
            tally.check("the card asks the Island for a small sheet and says it is ready", [ctl.ready, ctl.sheetWidth >= 340 && ctl.sheetWidth < 700, ctl.sheetHeight > 0 && ctl.sheetHeight < 200], [true, true, true]);
            tally.check("its three choices and Format…, nothing mounted", [h.names(), h.ran("udisksctl").length], [["mount", "trust", "ignore", "format"], 0]);
            tally.check("the label and the make as plain text, the state under them", [h.text("usbName").text, h.text("usbName").textFormat === Text.PlainText, h.text("usbMake").text.split(" · ")[0], h.text("usbMake").textFormat === Text.PlainText, h.text("usbState").text], ["<b>KEY</b>", true, "SanDisk Ultra & Co", true, "Unknown drive"]);
            tally.check("no button has the focus: a key on its way mounts nothing", h.buttons().some(b => b.activeFocus), false);
            h.click("mount");
            tally.check("Mount read-only: read-only, no program runs from it, no symlink followed out", h.ran("udisksctl"), [["udisksctl", "mount", "-b", "/dev/sdz1", "-o", "ro,noexec,nosymfollow", "--no-user-interaction"]]);
            tally.check("the same card says it is mounted, the Island still open on it", [h.text("usbState").text, daemon.usbCard.mount, ctl.expanded, ctl.folded, h.notes().length], ["Mounted read-only", "/run/media/u/KEY", true, 0, 0]);
        }, () => {
            tally.check("and turned to Open and Eject, Format… kept", h.names(), ["open", "eject", "format"]);
            h.click("eject");
            tally.check("Eject unmounts and folds the Island", [h.ran("udisksctl").slice(1).map(a => a[1]), ctl.folded, daemon.usbCard, daemon.usbShown], [["unmount", "power-off"], 1, null, false]);
            tally.check("the card stays drawn while the sheet folds", [content.powerMenuExpandedComponent !== stockPower, h.text("usbName").text], [true, "<b>KEY</b>"]);
        }, () => {
            tally.check("then the power menu has its own face back", content.powerMenuExpandedComponent === stockPower, true);
            h.calls = [];
            h.plug("btrfs");
            tally.check("a file system Shelf does not mount: said so, no Mount", [h.names(), h.text("usbState").text, ctl.expanded], [["ignore", "format"], "Not mounted: btrfs not supported", true]);
            h.click("ignore");
            tally.check("Ignore folds the Island, nothing ran", [ctl.folded, daemon.usbCard, h.calls.length], [2, null, 0]);
        }, () => {
            h.plug("exfat");
            // A click outside, Escape, another sheet: the Island folds by itself
            ctl.requestCollapse();
            tally.check("the Island folded by itself: the card is gone", [daemon.usbCard, daemon.usbShown], [null, false]);
        }, () => {
            tally.check("and the slot given back", content.powerMenuExpandedComponent === stockPower, true);
            h.plug("exfat");
            h.click("trust");
            tally.check("Trust and mount: kept as trusted, mounted read-write, still noexec", [daemon.settings.usbTrusted, h.ran("udisksctl").map(a => a[5]), h.text("usbState").text], [["S1|U1|<b>KEY</b>"], ["noexec,nosymfollow"], "Mounted"]);
            daemon.hideUsb();
        }, () => {
            // The Island is open on something else: it keeps it
            ctl.expanded = true;
            ctl.activeActivity = "launcher";
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbTrusted": []
            });
            h.calls = [];
            h.plug("exfat");
            const note = h.notes()[0] ?? [];
            tally.check("an Island in use is left alone: the notification, with the same choices", [content.powerMenuExpandedComponent === stockPower, daemon.usbCard, note.filter((a, i) => note[i - 1] === "-A")], [true, null, ["mount=Mount read-only", "trust=Trust and mount", "ignore=Ignore"]]);
            // Its second notification must not repeat the first: DMS drops a repeat
            daemon.usbRo = "/dev/sdz1";
            daemon.notifyUsb(Object.assign({}, daemon.places.usb, {
                "mount": "/run/media/u/KEY"
            }));
            const second = h.notes()[1];
            tally.check("once mounted its body says so, and offers Open and Eject", [second.slice(-1)[0] !== note.slice(-1)[0], second.slice(-1)[0].split("\n")[1], second.filter((a, i) => second[i - 1] === "-A")], [true, "Mounted read-only", ["open=Open", "eject=Eject"]]);
            ctl.expanded = false;
            ctl.activeActivity = "home";
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbNotify": false
            });
            h.calls = [];
            h.plug("exfat");
            tally.check("with the setting off, nothing shows", [ctl.expanded, h.calls.length], [false, 0]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbNotify": true
            });
            h.plug("exfat");
            daemon.giveBack();
            tally.check("a daemon that unloads gives the slot back at once", [content.powerMenuExpandedComponent === stockPower, daemon.usbCard], [true, null]);
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
