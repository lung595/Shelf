import QtQuick
import qs.Common
import "core/Drive.js" as Drive

// A USB drive plugged, said in a notification (dms notify, its buttons as -A id=words): Mount
// read-only, Trust and mount, Ignore, and Format… for a drive on USB; a click mounts and a
// second notification says it is mounted, with Open and Eject; a file system Shelf does not
// mount gets no Mount; the setting off says nothing. The Island is never touched: its power
// menu and its pill stay DMS's own. Run with tests/qml/run.sh.
Item {
    id: h

    // What the made-up lsblk says of the stick
    property string fstype: "exfat"
    property string mount: ""
    property var calls: []
    // dms notify's calls not answered yet, newest last: [argv, on]
    property var notes: []

    // Every program the places start: lsblk lists the one stick, udisksctl mounts or unmounts it
    readonly property var programs: ({
            "spawn": (argv, on) => {
                h.calls.push(argv);
                if (argv[0] === "udisksctl")
                    h.mount = argv[1] === "mount" ? "/run/media/u/KEY" : "";
                if (argv[0] === "lsblk")
                    on.stdout(h.lsblk());
                // dms notify waits for a click: the test gives it
                if (argv[0] === "dms" && argv[1] === "notify")
                    h.notes = h.notes.concat([[argv, on]]);
                else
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
    function ran(program) {
        return h.calls.filter(a => a[0] === program);
    }
    // The last notification: its title, its body's lines and its buttons
    function last() {
        const argv = h.notes[h.notes.length - 1]?.[0] ?? [];
        const dash = argv.indexOf("--");
        return {
            "title": argv[dash + 1],
            "lines": (argv[dash + 2] ?? "").split("\n"),
            "buttons": argv.filter((a, i) => argv[i - 1] === "-A")
        };
    }
    // A click on its button `id`: dms notify prints the id and ends
    function click(id) {
        const on = h.notes[h.notes.length - 1][1];
        on.stdout(id + "\n");
        on.exit(0);
    }
    function untouched() {
        return [ctl.asked, content.powerMenuExpandedComponent === stockPower, content.clipboardCompactComponent === stockPill];
    }

    Component {
        id: stock

        Item {}
    }
    Component {
        id: stockPower

        Item {}
    }
    Component {
        id: stockPill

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
            property Component clipboardCompactComponent: stockPill
            property Component powerMenuExpandedComponent: stockPower
            property var controller: ctl
        }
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
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            asked.push([id, expand, focus]);
            expanded = true;
            activeActivity = id;
            sessionStarted(id);
            return true;
        }
        function requestCollapse() {
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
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
            tally.check("an unknown drive: a notification with its label, its make and size, nothing mounted", [h.notes.length, h.last().title, h.last().lines[0].split(" · ")[0], h.ran("udisksctl").length], [1, "&lt;b&gt;KEY&lt;/b&gt;", "SanDisk Ultra &amp; Co", 0]);
            tally.check("its three choices and Format…", h.last().buttons, ["mount=Mount read-only", "trust=Trust and mount", "ignore=Ignore", "format=Format…"]);
            tally.check("the Island is left alone: nothing asked, its slots DMS's own", h.untouched(), [[], true, true]);
            h.click("mount");
            tally.check("Mount read-only: read-only, no program runs from it, no symlink followed out", h.ran("udisksctl"), [["udisksctl", "mount", "-b", "/dev/sdz1", "-o", "ro,noexec,nosymfollow", "--no-user-interaction"]]);
        }, () => {
            tally.check("a second notification says it is mounted, with Open and Eject, Format… kept", [h.notes.length, h.last().lines[1], h.last().buttons], [2, "Mounted read-only", ["open=Open", "eject=Eject", "format=Format…"]]);
            h.click("eject");
            tally.check("Eject unmounts and powers it off", h.ran("udisksctl").slice(1).map(a => a[1]), ["unmount", "power-off"]);
        }, () => {
            h.calls = [];
            h.plug("btrfs");
            tally.check("a file system Shelf does not mount: said so, no Mount", [h.last().lines[1], h.last().buttons], ["Not mounted: btrfs not supported", ["ignore=Ignore", "format=Format…"]]);
            h.click("ignore");
            tally.check("Ignore: nothing ran", h.calls.filter(a => a[0] !== "dms").length, 0);
        }, () => {
            h.plug("exfat");
            h.click("trust");
            tally.check("Trust and mount: kept as trusted, mounted read-write, still noexec", [daemon.settings.usbTrusted, h.ran("udisksctl").map(a => a[5])], [["S1|U1|<b>KEY</b>"], ["noexec,nosymfollow"]]);
        }, () => {
            tally.check("once trusted and mounted: said Mounted", h.last().lines[1], "Mounted");
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbTrusted": [],
                "usbNotify": false
            });
            const said = h.notes.length;
            h.plug("exfat");
            tally.check("with the setting off, nothing shows", h.notes.length, said);
            tally.check("and across the whole test the Island stayed DMS's", h.untouched(), [[], true, true]);
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
