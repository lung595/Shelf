import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// A place's arrows, as in a file manager (ui/ShelfFace.qml placeKey): → opens a folder or widens
// a file's preview (a file on the drive only comes down for it, as Space does), ← and ⌫ go up
// onto the folder just left and out of the place from its root; with the preview wide ← narrows
// it, a held ⌫ or one in the open search goes nowhere, Del alone only says how. A folder
// seen wide has its columns (ui/Columns.qml): the drive lists them, nothing comes down for a look
// (only a drag brings an entry down, tests/qml/protongrab.test.qml),
// and ← from the first column narrows the preview.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function press(k, modifiers, more) {
        const event = Object.assign({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        }, more ?? {});
        face.key(event);
        return event.accepted;
    }
    function at(title) {
        for (let i = 0; i < places.rows.count; i++)
            if (places.rows.get(i).title === title)
                return i;
        return -1;
    }
    function downloads() {
        return fake.calls.filter(argv => argv[1] === "copyto").length;
    }

    readonly property var places: daemon.places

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
    }
    Tally {
        id: tally
    }
    Component.onCompleted: fake.wire(daemon)

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            face.openPlace(places.tiles.findIndex(t => t.id === "proton"));
        }, () => {
            face.select(h.at("Documents"));
            tally.check("→ on a folder opens it", [h.press(Qt.Key_Right), places.path], [true, ["Documents"]]);
            face.select(h.at("Factures"));
            h.press(Qt.Key_Right);
            tally.check("and again, deeper", places.path, ["Documents", "Factures"]);
            tally.check("← goes up, onto the folder just left", [h.press(Qt.Key_Left), places.path, face.it.title], [true, ["Documents"], "Factures"]);
            h.press(Qt.Key_Backspace);
            tally.check("⌫ too", [places.path, face.it.title], [[], "Documents"]);
            h.press(Qt.Key_Backspace, Qt.NoModifier, {
                "isAutoRepeat": true
            });
            tally.check("a held ⌫ goes nowhere", [face.browsing, places.path], [true, []]);
            face.wantSearch = true;
            h.press(Qt.Key_Backspace);
            tally.check("nor one in the open search, even empty", [face.browsing, places.path], [true, []]);
            face.wantSearch = false;
            h.press(Qt.Key_Left, Qt.ShiftModifier);
            tally.check("Shift+← is not ←", [face.browsing, places.path], [true, []]);
            let told = [];
            places.said.connect(w => told.push(w));
            h.press(Qt.Key_Delete);
            tally.check("Del alone takes nothing away and says how", [face.browsing, told.length, (told[0] ?? "").includes("Shift+Del")], [true, 1, true]);
            const before = h.downloads();
            face.select(h.at("Passeport.pdf"));
            h.press(Qt.Key_Right);
            tally.check("→ on a file widens its preview; a file on the drive only comes down for it", [face.previewing, places.path, h.downloads() - before], [true, [], 1]);
            tally.check("← narrows the wide preview, → widens it again; the place stays where it is", [h.press(Qt.Key_Left), face.previewing, h.press(Qt.Key_Right), face.previewing, places.path, face.browsing], [true, false, true, true, [], true]);
            h.press(Qt.Key_Escape);
            tally.check("Esc narrows it", face.previewing, false);
            face.search.text = "pass";
            tally.check("← is the field's while it holds words", [h.press(Qt.Key_Left), face.browsing], [false, true]);
            face.search.text = "";
            h.press(Qt.Key_Left, Qt.NoModifier, {
                "isAutoRepeat": true
            });
            tally.check("a held ← goes nowhere, as ⌫", face.browsing, true);
            // Ctrl+V with nothing cut: the clipboard goes on the shelf from the tabs only
            const words = [];
            const hear = w => words.push(w);
            places.said.connect(hear);
            const rows = daemon.store.items.count;
            tally.check("Ctrl+V with nothing cut is taken, lands nothing and says what the key does here", [h.press(Qt.Key_V, Qt.ControlModifier), daemon.pasting, daemon.store.items.count - rows, words], [true, false, 0, ["Nothing is cut: here Ctrl+V only moves a cut file"]]);
            places.said.disconnect(hear);
            h.press(Qt.Key_Left);
            tally.check("← at the place's root goes back to the shelf", face.browsing, false);
            // --- a folder's columns in a place (ui/Columns.qml) ---
            face.openPlace(places.tiles.findIndex(t => t.id === "proton"));
        }, () => {
            face.select(h.at("Documents"));
            h.press(Qt.Key_Space);
        }, () => {
            const cols = face.columns;
            tally.check("Space on a folder of the drive: its columns at rest, listed by the place", [cols !== null && cols.cloud, cols.entered, cols.rows.slice(0, 4).map(e => e.name)], [true, false, ["Contrats", "Factures", "Impôts", "attestation-domicile.pdf"]]);
            tally.check("→ goes into the columns, not into the place's folder", [h.press(Qt.Key_Right), cols.entry?.name, places.path], [true, "Contrats", []]);
            h.press(Qt.Key_Down);
            h.press(Qt.Key_Right);
        }, () => {
            const cols = face.columns;
            tally.check("→ on a folder: the drive lists it as the next column", [cols.nav.trail.map(t => t.name), cols.rows.map(e => e.name).slice(0, 2), places.path], [["Documents", "Factures"], ["2025", "edf-novembre.pdf"], []]);
            const before = h.downloads();
            h.press(Qt.Key_Down);
            h.press(Qt.Key_Space);
            tally.check("a file that is on the drive only: its plain card, nothing comes down", [cols.panelOn, cols.shown?.title, cols.shown?.path, h.downloads() - before], [true, "edf-novembre.pdf", "", 0]);
            tally.check("← closes it and stays in the columns", [h.press(Qt.Key_Left), cols.panelOn, face.previewing, places.path], [true, false, true, []]);
            h.press(Qt.Key_Return);
            tally.check("↵ on it: the place goes to its folder, where it comes down as usual", [face.previewing, places.path], [false, ["Documents", "Factures"]]);
            face.select(h.at("2025"));
            h.press(Qt.Key_Space);
        }, () => {
            h.press(Qt.Key_Right);
            h.press(Qt.Key_Left, Qt.NoModifier, {
                "isAutoRepeat": true
            });
            tally.check("a held ← in the first column leaves the preview open", [face.previewing, face.columns?.entered], [true, true]);
            tally.check("← in the first column narrows the preview; the place stays in its folder", [h.press(Qt.Key_Left), face.previewing, places.path], [true, false, ["Documents", "Factures"]]);
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
