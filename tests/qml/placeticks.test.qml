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
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
