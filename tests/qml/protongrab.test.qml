import QtQuick
import QtTest
import "ui"
import "scripts/preview"

// A file of the drive grabbed with a real mouse (ui/Row.qml): its drag starts the download,
// which locks its row from inside Qt's own mouse handler. The shell used to crash there (the
// drag's target went null under Qt); the row now comes down and wears its ring, the press goes on.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function rowOf(name) {
        return walk(face, c => c.entry !== undefined && c.at !== undefined && c.entry?.title === name && c.visible, [])[0] ?? null;
    }
    function state(name) {
        const rows = daemon.places.rows;
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).title === name)
                return [rows.get(i).cloud, rows.get(i).op !== ""];
        return null;
    }

    FakePlaces {
        id: fake
        moveMs: 400
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }
    TestEvent {
        id: ev
    }
    Component.onCompleted: fake.wire(daemon)

    property var row: null
    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.places.glance(true);
        }, () => {
            face.openPlace(daemon.places.tiles.findIndex(t => t.id === "proton"));
        }, () => {
            h.row = h.rowOf("Passeport.pdf");
            tally.check("the drive's file is on the drive only, its row drawn", [h.state("Passeport.pdf"), h.row !== null], [["online", false], true]);
            ev.mousePress(h.row, 40, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            for (let i = 1; i <= 8; i++)
                ev.mouseMove(h.row, 40 + i * 8, h.row.height / 2, 0, Qt.LeftButton, Qt.NoModifier);
            tally.check("the drag starts the download: the row is locked and wears its ring", h.state("Passeport.pdf"), ["online", true]);
            for (let i = 1; i <= 4; i++)
                ev.mouseMove(h.row, 104 + i * 8, h.row.height / 2 + i, 0, Qt.LeftButton, Qt.NoModifier);
        }, () => {
            ev.mouseRelease(h.row, 140, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("the press went on and let go: the file came down, ready for the next drag", h.state("Passeport.pdf"), ["local", false]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
