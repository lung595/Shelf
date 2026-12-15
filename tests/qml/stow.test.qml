import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// A file put in a folder of the drive (store/PlaceStore.qml, ui/Stow.qml), on programs played by
// hand (scripts/preview/FakePlaces.qml): the drive's root read as the drag starts; a drop on the
// drop pane's Share opens the drive, the file waiting in its bar, the recent folders first; Enter and →
// open, Ctrl+Enter and "Put here" send to the folder shown; the row of the file on its way, its
// check, the folder read again; typed words search the recent folders and those already read;
// Esc lets the file go; the drag held on Share, then on a folder, which opens under it and
// arms again only once the pointer moved; a drop on a folder's row; the same file already
// there; the drive's first listing still on its way; offline; a row with no file of its own.
// Run with tests/qml/run.sh.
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
    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function named(name) {
        return walk(face, c => c.objectName === name, [])[0];
    }
    function titles() {
        return Array.from({
            "length": places.rows.count
        }, (_, i) => places.rows.get(i).title);
    }
    function at(title) {
        return titles().indexOf(title);
    }
    // What was sent to the drive: every rclone copyto whose target is on it
    function sentUp() {
        return fake.calls.filter(argv => argv[0] === "rclone" && argv[1] === "copyto" && argv[3].startsWith("Proton:")).map(argv => argv[3]);
    }
    function listings() {
        return fake.calls.filter(argv => argv.includes("lsjson")).map(argv => argv[4]);
    }
    // The second shelf row (a PDF) is a file of the made-up home, taken by its row
    function lift() {
        daemon.shelfItems.setProperty(1, "url", "file:///d/Documents/devis-2026.pdf");
        daemon.grabbed = {
            "model": daemon.shelfItems,
            "id": daemon.shelfItems.get(1).id
        };
        daemon.dragKind = "pdf";
        daemon.dragging = true;
    }
    function drop(more) {
        daemon.dragDrop(Object.assign({
            "accept": () => {}
        }, more));
        daemon.grabbed = null;
    }
    // The pointer on the drive's choice in the drop pane's Send to, opened
    function aimDrive() {
        const f = face.dropMap.findIndex(f => f.id === "send");
        face.mapOpen = f;
        face.mapAim(f, face.dropMap[f].choices.findIndex(c => c.drive));
    }
    // The middle of the list row of that name, where the list is drawn: on its way to its place
    // while the places' row folds (the body itself is laid out at its new top at once)
    function overRow(name) {
        const top = walk(face, c => c.model === face.items && c.delegate !== undefined, [])[0].mapToItem(face, 0, 0);
        return Qt.point(top.x + 100, top.y + (h.at(name) + 0.5) * Theme.listItemHeight);
    }

    readonly property var places: daemon.places
    readonly property var stow: named("stow")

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
            places.recent = [["Documents", "Factures"], ["Photos"]];
            tally.check("the tiles show: the drive's root is read ahead, to be there when it is wanted", [h.listings(), Object.keys(places.seen).includes("proton:"), face.driveTile], [["Proton:"], true, true]);
            h.lift();
            tally.check("a drag starts: read minutes ago at most, it is not read again", h.listings(), ["Proton:"]);
            // The drop pane unfolds on the spatial curve: three steps for it to rest
        }, () => {}, () => {}, () => {
            const strip = named("place-proton").parent;
            tally.check("one entry for the drive: Send to wears its name and its quota, and no chip doubles it", [face.driveLine, strip.rail, strip.plan.shown[3], strip.plan.widths[3]], ["12 / 200 GB", true, false, 0]);
            h.aimDrive();
            tally.check("the drive is in Send to once, with its quota, not also as its Shelf folder", face.dropMap.find(f => f.id === "send").choices.filter(c => c.drive || c.place?.key === "cloud:" + places.remote).map(c => face.mapChoiceText(c)), ["Proton · 12 / 200 GB"]);
            tally.check("on the drive a drop opens it", [face.target().place, face.target().action.icon, face.target().choice], ["cloud", "cloud_upload", ""]);
            h.drop();
            tally.check("let go on the drive: it opens all the same, the file waits", [face.browsing, places.at, places.path, places.carry.held, places.carry.files, daemon.dragging, h.sentUp()], [true, "proton", [], false, [{
                        "path": "/d/Documents/devis-2026.pdf",
                        "name": "devis-2026.pdf"
                    }], false, []]);
            tally.check("the shelf's row is not sent through the shelf", [daemon.shelfItems.get(1).op, daemon.passing], ["", []]);
            tally.check("the recent folders come first, then the root's own rows", [h.titles().slice(0, 4), places.rows.get(0).recent, places.rows.get(0).sub, places.rows.get(1).sub, places.rows.get(2).recent], [["Factures", "Photos", "Documents", "Photos"], true, "Proton › Documents", "Proton", false]);
            tally.check("the root was there at once, and read seconds ago it is not read again", [places.loading, h.listings()], [false, ["Proton:"]]);
        }, () => {
            tally.check("the bar is docked under the body: the file, where it would go, Put here", [h.stow.docked, h.stow.visible, h.stow.files.length, named("stowPut").enabled, named("body").y + named("body").height < h.stow.y], [true, true, 1, true, true]);
            h.press(Qt.Key_Down);
            h.press(Qt.Key_Up);
            h.press(Qt.Key_Return);
            tally.check("Enter on a recent folder opens it", [places.path, places.carry !== null, h.titles()[0]], [["Documents", "Factures"], true, "2025"]);
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("Alt+← goes up, the file still waiting", [places.path, places.carry !== null, face.it.title], [["Documents"], true, "Factures"]);
            h.press(Qt.Key_Right);
            tally.check("→ opens a folder as Enter does", places.path, ["Documents", "Factures"]);
            h.press(Qt.Key_Return, Qt.ControlModifier);
            tally.check("Ctrl+Enter puts the file in the folder shown", [places.carry, h.sentUp(), fake.calls.filter(argv => argv[1] === "copyto").pop().slice(4, 6), places.path], [null, ["Proton:Documents/Factures/devis-2026.pdf"], ["--checksum", "--error-on-no-transfer"], ["Documents", "Factures"]]);
            tally.check("its row is there, on its way, a plain row bound to the send", [places.rows.get(0).title, places.rows.get(0).op, places.rows.get(0).passing, places.rows.get(0).up !== "", face.it.title, places.sending.proton], ["devis-2026.pdf", "Sending", true, true, "devis-2026.pdf", 0]);
            tally.check("that folder is now the first of the recent ones", places.recent, [["Documents", "Factures"], ["Photos"]]);
        }, () => {
            tally.check("the bar is gone", h.stow.docked, false);
            fake.step();
            tally.check("sent: the row has its check and the panel is still in the folder", [places.rows.get(0).op, places.rows.get(0).done, places.rows.get(0).ok, places.path, places.ups, places.sending, daemon.cloud.items.count], ["", "Sent to Proton", true, ["Documents", "Factures"], [], {}, 0]);
            // The folder is read again a moment later (1.5 s): the file is then a row like the others
        }, () => {}, () => {}, () => {
            fake.step();
            tally.check("read again, the file is a row of the folder", [h.titles().filter(t => t === "devis-2026.pdf").length, places.rows.get(h.at("devis-2026.pdf")).passing, places.rows.get(h.at("devis-2026.pdf")).cloud, face.it.title], [1, false, "online", "devis-2026.pdf"]);
            // The same file again: nothing is sent, the row says it was there
            places.receive("proton", [{
                    "path": "/d/Documents/devis-2026.pdf",
                    "name": "devis-2026.pdf"
                }]);
        }, () => {
            tally.check("the same file already there counts as sent", [places.rows.get(0).done, places.rows.get(0).ok], ["Already on Proton", true]);
            // The folder is read again 1.5 s later, while still shown: left before, it would be
            // forgotten, and the search below would no longer find its 2025
        }, () => {}, () => {}, () => {
            face.closePlace();
            // Typed words search the recent folders and those already read
            h.lift();
        }, () => {
            h.aimDrive();
            h.drop();
            face.search.text = "doc fact";
            tally.check("typed words find folders by their path, the recent ones first", [h.titles(), places.rows.get(0).dest, places.rows.get(1).dest, face.found], [["Factures", "2025"], "Documents/Factures", "Documents/Factures/2025", 2]);
            face.search.text = "zzz";
            tally.check("words that find nothing", face.found, 0);
            face.search.text = "contr";
            h.press(Qt.Key_Return);
            tally.check("Enter opens the folder found, the search over", [places.path, face.search.text, places.carry !== null], [["Documents", "Contrats"], "", true]);
            h.press(Qt.Key_Escape);
            tally.check("Esc lets the file go: the shelf is back, nothing was sent", [face.browsing, places.carry, h.sentUp().length], [false, null, 2]);
        }, () => {
            // The drag held on Share (the drop pane's 550 ms, called here by hand): the drive opens under it
            h.lift();
            face.spring();
            tally.check("held on Share, the drive opens with the drag still held", [face.browsing, places.carry.held, h.stow.docked, daemon.dragging], [true, true, false, true]);
            const row = h.overRow("Documents");
            face.dragAt(row.x, row.y);
            tally.check("resting on a folder aims at it and winds its ring", [face.springAt, places.aim, face.it.title], [h.at("Documents"), ["Documents"], "Documents"]);
            // 700 ms on it
        }, () => {}, () => {}, () => {
            tally.check("after 700 ms it opens under the drag", [places.path, face.springAt, places.aim], [["Documents"], -1, null]);
            const row = h.overRow("Contrats");
            face.dragAt(face.dragPos.x, face.dragPos.y);
            tally.check("a pointer that has not moved arms nothing: no fall through folder after folder", face.springAt, -1);
            face.dragAt(row.x + Theme.spacingM * 2, row.y);
            tally.check("once moved, the folder under it is aimed at", [face.springAt, places.aim], [h.at("Contrats"), ["Documents", "Contrats"]]);
            h.drop();
            tally.check("let go on a folder's row: the file goes into that folder, which is then shown", [h.sentUp().pop(), places.path, places.carry, places.rows.get(0).op], ["Proton:Documents/Contrats/devis-2026.pdf", ["Documents", "Contrats"], null, "Sending"]);
            fake.step();
            tally.check("and has its check", places.rows.get(0).done, "Sent to Proton");
            face.closePlace();
        }, () => {
            // The header's back arrow, held on by the drag: up a folder, then out of the place
            h.lift();
            face.spring();
            places.goto(["Documents"]);
            const b = named("placeBack");
            const p = b.mapToItem(face, b.width / 2, b.height / 2);
            face.dragAt(p.x, p.y);
            tally.check("resting on the back arrow aims at the parent folder", [face.springAt, places.aim], [-2, []]);
        }, () => {}, () => {}, () => {
            tally.check("after 700 ms it goes up, forward kept", [places.path, places.canForward, face.springAt, daemon.dragging], [[], true, -1, true]);
            const b = named("placeBack");
            const p = b.mapToItem(face, b.width / 2 + 2, b.height / 2);
            face.dragAt(face.dragPos.x, face.dragPos.y);
            tally.check("a pointer at rest does not go up again", face.springAt, -1);
            face.dragAt(p.x, p.y - Theme.spacingM);
            face.dragAt(p.x, p.y);
            tally.check("moved, at the root it aims out of the place", [face.springAt, places.aim], [-2, null]);
        }, () => {}, () => {}, () => {
            tally.check("after 700 ms the shelf is back, the drag still held", [face.browsing, daemon.dragging], [false, true]);
            daemon.dragging = false;
            daemon.grabbed = null;
        }, () => {
            // Rested on the back arrow, then the drag leaves before its 700 ms: the spring stops
            h.lift();
            face.spring();
            places.goto(["Documents"]);
            const b = named("placeBack");
            const p = b.mapToItem(face, b.width / 2, b.height / 2);
            face.dragAt(p.x, p.y - Theme.spacingM);
            face.dragAt(p.x, p.y);
            tally.check("resting on the back arrow winds it", face.springAt, -2);
            daemon.dragging = false;
            daemon.grabbed = null;
            tally.check("the drag left: nothing aimed at", [face.springAt, places.aim], [-1, null]);
        }, () => {}, () => {}, () => {
            tally.check("and 700 ms later the folder is still shown", [face.browsing, places.path], [true, ["Documents"]]);
            face.closePlace();
        }, () => {
            // A held drag that leaves the panel lets the file go
            h.lift();
            face.spring();
            daemon.dragging = false;
            daemon.grabbed = null;
            tally.check("the drag left the panel: nothing waits", places.carry, null);
            face.closePlace();
            // The drive's first listing still on its way: the file can be put all the same
            places.seen = {};
            fake.warm = {};
            fake.coldMs = 5000;
            places.receive("cloud", [{
                    "path": "/d/Documents/devis-2026.pdf",
                    "name": "devis-2026.pdf"
                }]);
            tally.check("the root never read: nothing to list yet, Put here usable", [places.loading, places.rows.count, h.stow.docked, named("stowPut").enabled], [true, 0, true, true]);
            const waiting = walk(face, c => c.hasOwnProperty("taken") && c.hasOwnProperty("breath"), [])[0];
            tally.check("the waiting shapes have the list to themselves", [waiting.visible, waiting.taken], [true, 0]);
            named("stowPut").clicked();
            tally.check("then they wait under the row of the file on its way", waiting.taken, 1);
            tally.check("Put here sends to the folder shown without waiting for its listing", [h.sentUp().pop(), places.carry, places.loading, places.rows.count, places.rows.get(0).op], ["Proton:devis-2026.pdf", null, true, 1, "Sending"]);
            face.closePlace();
            // Offline: the bar says so and waits
            fake.coldMs = 0;
            fake.net = "offline";
            places.refresh();
            places.receive("cloud", [{
                    "path": "/d/Documents/devis-2026.pdf",
                    "name": "devis-2026.pdf"
                }]);
            tally.check("offline: the drive still opens on what is known, Put here waits", [face.browsing, places.offline, h.stow.docked, named("stowPut").enabled], [true, true, true, false]);
            face.closePlace();
            fake.net = "ok";
            places.refresh();
            // A shelf row with no file of its own (a made-up one): Share's action runs as before
            daemon.grabbed = {
                "model": daemon.shelfItems,
                "id": daemon.shelfItems.get(2).id
            };
            daemon.dragKind = "iso";
            daemon.dragging = true;
        }, () => {}, () => {}, () => {
            h.aimDrive();
            h.drop();
            tally.check("nothing to put in a folder: no drive opens, the cloud action runs", [face.browsing, places.carry, daemon.shelfItems.get(2).op !== ""], [false, null, true]);
        }]

    // Each step 700 ms after the last one ended, not on a fixed beat: a repeating Timer fires
    // late ticks back to back after a slow step, and the waits counted in steps (the 1.5 s
    // read again) would then come short
    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : (stop(), tally.finish())
    }
}
