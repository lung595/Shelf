import QtQuick
import QtTest
import qs.Common
import "ui"
import "scripts/preview"

// A place's arrows, as in a file manager (ui/ShelfFace.qml placeKey): → opens a folder or widens
// a file's preview (a file on the drive only comes down for it, as Space does), ← and ⌫ go up
// onto the folder just left and out of the place from its root; with the preview wide ← narrows
// it, a held ⌫ or one in the open search goes nowhere, Del alone only says how. A folder
// seen wide has its columns (ui/Columns.qml): the drive lists them, nothing comes down for a look
// (only a drag brings an entry down, tests/qml/protongrab.test.qml),
// and ← from the first column narrows the preview. F2 there renames the chosen entry on the
// drive, never the folder previewed.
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
    TestCase {
        id: qt

        name: "placekeys"
        when: false
    }
    // The rename field shown in the columns, null when none
    function namer() {
        let found = null;
        const walk = node => {
            if (!node || found)
                return;
            if (node.objectName === "columnNamer" && node.visible)
                return found = node;
            Array.from(node.children ?? []).forEach(walk);
        };
        walk(face.columns);
        return found;
    }
    function renames() {
        return fake.calls.filter(argv => argv.includes("moveto"));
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
            h.press(Qt.Key_Space);
        }, () => {
            const cols = face.columns;
            h.press(Qt.Key_Right);
            tally.check("F2 on an entry of the drive's columns: a field on it, the folder previewed keeps its name and the preview stays", [cols.entry?.name, h.press(Qt.Key_F2), face.renaming, face.previewing, face.it.title, h.namer()?.text], ["facture-0101.pdf", true, "column", true, "2025", "facture-0101.pdf"]);
            h.namer().text = "z-facture.pdf";
            qt.keyClick(Qt.Key_Return);
            tally.check("Enter moves it on the drive, never over another file; the new name shows at once, the cursor on it", [renames().map(argv => argv.slice(argv.indexOf("rclone"), argv.indexOf("--ignore-existing") + 1)), cols.entry?.name, cols.nav.cursor], [[["rclone", "moveto", "Proton:Documents/Factures/2025/facture-0101.pdf", "Proton:Documents/Factures/2025/z-facture.pdf", "--ignore-existing"]], "z-facture.pdf", 2]);
        }, () => {
            const cols = face.columns;
            const lists = fake.calls.filter(argv => argv.includes("lsjson") && argv.includes("Proton:Documents/Factures/2025")).length;
            tally.check("the drive lists the folder again: the entry under its new name, still chosen", [lists, cols.rows.map(e => e.name), cols.entry?.name, face.renaming, face.previewing], [2, ["facture-0207.pdf", "récapitulatif-annuel.pdf", "z-facture.pdf"], "z-facture.pdf", null, true]);
            const told = [];
            const hear = w => told.push(w);
            places.failed.connect(hear);
            h.press(Qt.Key_F2);
            h.namer().text = "facture-0207.pdf";
            qt.keyClick(Qt.Key_Return);
            tally.check("a name already there moves nothing and says so", [renames().length, told], [1, ["“facture-0207.pdf” is already here"]]);
            places.failed.disconnect(hear);
            h.press(Qt.Key_F2);
            h.namer().text = "autre.pdf";
            qt.keyClick(Qt.Key_Escape);
            tally.check("Esc renames nothing, the preview stays open", [renames().length, face.renaming, face.previewing, cols.entry?.name], [1, null, true, "z-facture.pdf"]);
        }, () => {
            // The drive went away: the move fails, and the read after it too
            const told = [];
            const hear = w => told.push(w);
            places.failed.connect(hear);
            fake.net = "down";
            h.press(Qt.Key_F2);
            h.namer().text = "y-facture.pdf";
            qt.keyClick(Qt.Key_Return);
            places.failed.disconnect(hear);
            fake.net = "ok";
            tally.check("a move that failed puts the old name back, even with no read of the drive after it", [told, face.columns?.rows.map(e => e.name)], [["Could not rename z-facture.pdf"], ["facture-0207.pdf", "récapitulatif-annuel.pdf", "z-facture.pdf"]]);
        }, () => {
            // The drive back
            places.load(true);
        }, () => {
            h.press(Qt.Key_Right);
            tally.check("F2 again opens the field", [h.press(Qt.Key_F2), face.renaming, h.namer() !== null], [true, "column", true]);
            // The place is read again while the field is open, and the drive does not answer
            fake.net = "down";
            places.load(true);
        }, () => {
            tally.check("the columns built again without the field: the rename ends and the keys are the face's again", [face.renaming, h.namer()], [null, null]);
            fake.net = "ok";
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
