import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// Ticks belong to the shelf's rows: a place's rows never take one (ui/Row.qml hides it), so
// Ctrl+A and Shift+↑↓ tick nothing in an opened place, and opening or closing a place lets the
// ticks go. Before, invisible ticks stayed and the first Esc back on the shelf only cleared
// them. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function press(k, modifiers) {
        const event = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    property bool closed: false

    FakePlaces {
        id: fake
        moveMs: 50
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
        host: QtObject {
            function close() {
                h.closed = true;
            }
        }
    }
    Tally {
        id: tally
    }
    Component.onCompleted: fake.wire(daemon)

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.ticks = [daemon.shelfItems.get(0).id];
            face.openPlace(1);
            tally.check("opening a place lets the shelf's ticks go", daemon.ticks.length, 0);
        }, () => {
            fake.step();
            tally.check("a place is open with rows", [face.browsing, daemon.places.rows.count > 1], [true, true]);
            h.press(Qt.Key_A, Qt.ControlModifier);
            tally.check("Ctrl+A in a place ticks nothing", daemon.ticks.length, 0);
            h.press(Qt.Key_Down, Qt.ShiftModifier);
            tally.check("Shift+Down in a place ticks nothing", daemon.ticks.length, 0);
            daemon.ticks = ["stray"];
            h.press(Qt.Key_Escape);
            tally.check("Esc closes the place and lets any tick go", [face.browsing, daemon.ticks.length], [false, 0]);
            h.press(Qt.Key_Escape);
            tally.check("the next Esc closes the Island", h.closed, true);
        }, () => {
            // A drag held on Share opens the drive by openDrive, not openPlace
            daemon.ticks = [daemon.shelfItems.get(0).id];
            face.openDrive();
            tally.check("the drive opened from Share lets the shelf's ticks go", [face.browsing, daemon.ticks.length], [true, 0]);
            face.closePlace();
        }, () => {
            // A drive plugged: the first read only learns what is there; a new one is announced once
            const places = daemon.places, heard = [];
            const hear = d => heard.push(d.name);
            places.plugged.connect(hear);
            const key = { "name": "KEY", "size": 1, "mount": "/run/media/u/KEY", "dev": "/dev/sdz1", "disk": "/dev/sdz" };
            places.usbSeen = undefined;
            places.noticed(null);
            places.noticed(key);
            places.noticed(key);
            places.noticed(null);
            places.noticed(key);
            places.plugged.disconnect(hear);
            tally.check("a drive is announced when plugged, once, again after it went", heard, ["KEY", "KEY"]);
        }, () => {
            // Nothing mounts without a click: an unknown drive only is announced, even with
            // "Mount trusted drives" on; while the screen is locked, not even that until unlocked
            const places = daemon.places, heard = [];
            const hear = d => heard.push(d.name);
            places.plugged.connect(hear);
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbMount": true,
                "usbTrusted": []
            });
            const idle = {
                "name": "<b>NEW</b>",
                "make": "SanDisk & Co",
                "size": 1,
                "mount": "",
                "dev": "/dev/sdy1",
                "disk": "/dev/sdy",
                "fstype": "vfat",
                "serial": "S1",
                "uuid": "U1"
            };
            const from = fake.calls.length;
            places.usbSeen = "";
            places.noticed(idle);
            tally.check("an unknown drive is announced, never mounted", [heard, fake.calls.slice(from).filter(a => a[0] === "udisksctl").length], [["<b>NEW</b>"], 0]);
            const note = fake.calls.slice(from).find(a => a[0] === "notify-send") ?? [];
            tally.check("with no Island, its notification: Mount read-only, Trust and mount, Ignore; label and make escaped", [note.filter((a, i) => note[i - 1] === "-A"), note.slice(-2)[0], note.slice(-1)[0].split(" · ")[0]], [["mount=Mount read-only", "trust=Trust and mount", "ignore=Ignore"], "&lt;b&gt;NEW&lt;/b&gt;", "SanDisk &amp; Co"]);
            places.noticed(null);
            daemon.session = {
                "locked": true
            };
            places.noticed(idle);
            tally.check("locked: a drive plugged is held back", [heard.length, places.heldBack, places.usbSeen], [1, true, ""]);
            daemon.session = null;
            tally.check("unlocked: read again", places.heldBack, false);
            places.noticed(idle);
            tally.check("then announced", heard.length, 2);
            // Trusted and "Mount trusted drives" on: mounted at once, read-write, still noexec
            places.noticed(null);
            daemon.settings = Object.assign({}, daemon.settings, {
                "usbTrusted": ["S1|U1|NEW"]
            });
            places.usb = idle;
            const at = fake.calls.length;
            places.noticed(idle);
            tally.check("a trusted drive mounts read-write, noexec, nosymfollow", fake.calls.slice(at).filter(a => a[0] === "udisksctl"), [["udisksctl", "mount", "-b", "/dev/sdy1", "-o", "noexec,nosymfollow", "--no-user-interaction"]]);
            places.plugged.disconnect(hear);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
