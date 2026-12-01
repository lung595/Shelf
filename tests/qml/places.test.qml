import QtQuick
import qs.Common
import "ui"

// The places of the Shelf tab on the made-up source (store/PlacesMock.qml), no wait and no
// motion of its own: the row of tiles and its keys, a place opened in the face (its rows in the
// list, the breadcrumb, the keys that go down, up and out), the filter, hidden files, Keep, a
// cloud file that comes down before it opens, "Send back" and its second yes, a name already
// taken and "Keep both", a session to reconnect, what a drop aims at, a drive ejected, and no
// tile at all without the made-up rows.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    function press(k, modifiers) {
        const event = ev(k, modifiers);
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

    readonly property var places: daemon.places
    readonly property var crumbs: named("placeBack").parent.parent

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

    Component.onCompleted: {
        places.frozen = true;
        places.coldMs = places.refreshMs = 0;
    }

    readonly property var steps: [() => {
            const strip = named("place-proton").parent;
            tally.check("four tiles under the header on the shelf tab", [strip.shown, strip.height, places.tiles.map(t => t.id)], [true, Theme.buttonHeightM, ["recents", "downloads", "screenshots", "proton"]]);
            tally.check("every name fits at 650", strip.plan.shown, [true, true, true, true]);
            tally.check("the shelf is still the list", [face.browsing, face.items === daemon.shelfItems], [false, true]);
            daemon.tab = "clipboard";
            tally.check("no tile on the clipboard tab", strip.shown, false);
            daemon.tab = "shelf";
            face.key(h.ev(Qt.Key_Down));
            tally.check("↑ from another row only moves up the list", [h.press(Qt.Key_Up), face.tileFocus], [true, -1]);
            h.press(Qt.Key_Up);
            tally.check("↑ from the first row gives the tiles the keys", face.tileFocus, 0);
            h.press(Qt.Key_Left);
            tally.check("← wraps to the last tile", face.tileFocus, 3);
            h.press(Qt.Key_Down);
            tally.check("↓ gives the keys back to the list", [face.tileFocus, face.browsing], [-1, false]);
            h.press(Qt.Key_Up);
            [0, 1, 2].forEach(() => h.press(Qt.Key_Right));
            h.press(Qt.Key_Return);
            tally.check("Enter on the Proton tile opens it in the face", [face.browsing, places.at, face.tileFocus, face.items === places.rows], [true, "proton", -1, true]);
            tally.check("folders first, then files by name", h.titles(), ["Documents", "Photos", "Projets", "Sauvegardes", "budget-2026.xlsx", "notes-voyage.md", "Passeport.pdf"]);
            tally.check("the tiles give way", strip.shown, false);
            tally.check("the shelf pane steps back for the place's", [face.it.title, face.it.folder], ["Documents", true]);
        }, () => {
            tally.check("and the breadcrumb has the tabs' place", [h.crumbs.visible, h.crumbs.list.map(c => c.label)], [true, ["Proton"]]);
            h.press(Qt.Key_Return);
            tally.check("Enter on a folder enters it", [places.path, h.titles()[1]], [["Documents"], "Factures"]);
            face.select(h.at("Factures"));
            h.press(Qt.Key_Return);
            tally.check("and again, deeper", [places.path, h.crumbs.list.map(c => c.label)], [["Documents", "Factures"], ["Proton", "Documents", "Factures"]]);
            tally.check("a drop here goes into the folder shown", face.target(), {
                "place": "proton"
            });
            h.press(Qt.Key_Backspace);
            tally.check("Backspace goes up, onto the folder just left", [places.path, face.it.title], [["Documents"], "Factures"]);
            h.press(Qt.Key_Return);
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("Alt+← too", places.path, ["Documents"]);
            face.search.text = "cv";
            tally.check("typing filters the folder shown", [face.found, face.it.title], [1, "CV-2026.pdf"]);
            tally.check("Backspace is the field's while it holds words", [h.press(Qt.Key_Backspace), places.path], [false, ["Documents"]]);
            h.press(Qt.Key_Escape);
            tally.check("Esc clears the filter first", [face.search.text, face.browsing], ["", true]);
            tally.check("the shelf's own keys do nothing here", [h.press(Qt.Key_Delete), h.press(Qt.Key_F2), h.press(Qt.Key_Space, Qt.ControlModifier), places.rows.count, daemon.ticks, face.renaming], [true, true, true, 7, [], null]);
            // A cloud file comes down before it opens
            const cv = h.at("attestation-domicile.pdf");
            face.select(cv);
            h.press(Qt.Key_Return);
            tally.check("Enter on a file that is on the drive only downloads it", [places.rows.get(cv).op, places.rows.get(cv).lock, places.busyRows], ["Downloading", true, 1]);
            for (let i = 0; i < 60; i++)
                places.step();
            tally.check("then it is a file like any other", [places.rows.get(cv).op, places.rows.get(cv).cloud, places.rows.get(cv).lock, places.busyRows], ["", "local", false, 0]);
            const shelf = daemon.shelfItems.count;
            h.press(Qt.Key_S, Qt.ControlModifier);
            tally.check("Ctrl+S keeps it on the shelf", [daemon.shelfItems.count - shelf, daemon.shelfItems.get(0).title, places.rows.get(cv).done], [1, "attestation-domicile.pdf", "Kept on the shelf"]);
            face.select(h.at("Contrats"));
            h.press(Qt.Key_S, Qt.ControlModifier);
            tally.check("a folder is not kept", daemon.shelfItems.count - shelf, 1);
            places.jump(0);
            tally.check("a click on the place's pill goes back to its root", [places.path, face.it.title], [[], "Documents"]);
        }, () => {
            // Changed here: sent back only after a second yes
            const budget = h.at("budget-2026.xlsx");
            face.select(budget);
            tally.check("a file changed here says so", [places.rows.get(budget).cloud, places.rows.get(budget).sub], ["changed", "Changed here"]);
            named("placeYes").clicked();
            tally.check("Send back asks first", [places.ask?.id === places.rows.get(budget).id, places.rows.get(budget).op], [true, ""]);
            h.press(Qt.Key_Escape);
            tally.check("Esc takes the question back, and nothing else", [places.ask, face.browsing, places.rows.get(budget).op], [null, true, ""]);
            named("placeYes").clicked();
            h.press(Qt.Key_Down);
            tally.check("no other key moves while it asks", face.it.title, "budget-2026.xlsx");
            h.press(Qt.Key_Return);
            tally.check("Enter is the yes: it is sent", [places.ask, places.rows.get(budget).op], [null, "Sending"]);
            // A name already taken is never replaced
            places.receive("proton", ["Passeport.pdf", "nouveau.txt"]);
            tally.check("a dropped file of a new name is sent", [places.rows.get(0).title, places.rows.get(0).op, places.rows.get(0).conflict], ["nouveau.txt", "Sending", false]);
            tally.check("one whose name is taken waits", [places.rows.get(1).title, places.rows.get(1).conflict, places.rows.get(1).op, places.rows.get(1).sub], ["Passeport.pdf", true, "", "Name already taken"]);
            face.select(1);
            named("placeYes").clicked();
            tally.check("Keep both sends it under a new name", [places.rows.get(1).title, places.rows.get(1).conflict, places.rows.get(1).op, h.titles().filter(t => t === "Passeport.pdf").length], ["Passeport (2).pdf", false, "Sending", 1]);
            h.press(Qt.Key_Escape);
            tally.check("Esc gives the shelf back", [face.browsing, places.at, face.items === daemon.shelfItems], [false, "", true]);
        }, () => {
            // Downloads: the newest first, hidden files on Ctrl+H, a download on its way stays put
            face.openPlace(1);
            tally.check("Downloads lists the newest first", [h.titles()[0], h.titles()[1], h.titles().includes(".cache-installateur")], ["Fedora-Workstation-45.iso.part", "facture-0412.pdf", false]);
            tally.check("a download on its way is not dragged", [places.rows.get(0).partial, places.rows.get(0).lock, places.rows.get(0).kind], [true, true, "iso"]);
            h.press(Qt.Key_Return);
            tally.check("nor opened", [places.rows.get(0).op, places.path], ["Downloading", []]);
            h.press(Qt.Key_H, Qt.ControlModifier);
            tally.check("Ctrl+H shows hidden files", h.titles().includes(".cache-installateur"), true);
            h.press(Qt.Key_H, Qt.ControlModifier);
            face.select(h.at("partage-root"));
            h.press(Qt.Key_Return);
            tally.check("a folder that may not be read is not entered", [places.path, face.it.dim], [[], true]);
            face.select(h.at("Nouveau dossier"));
            h.press(Qt.Key_Return);
            tally.check("an empty folder says so", [places.path, face.found], [["Nouveau dossier"], 0]);
            h.press(Qt.Key_Backspace);
            h.press(Qt.Key_Backspace);
            tally.check("Backspace from a place's root gives the shelf back", [face.browsing, places.at], [false, ""]);
            // A session that ended: the tile reconnects, it does not open
            places.proton = "expired";
            face.openPlace(3);
            tally.check("Proton's tile reconnects first", [face.browsing, places.proton], [false, "ok"]);
            // A drive and a phone
            places.usb = {
                "name": "SanDisk",
                "size": 30.8e9
            };
            places.phone = {
                "name": "Pixel 8"
            };
            tally.check("a drive and a phone join the row", places.tiles.map(t => t.id).slice(4), ["usb", "phone"]);
            face.openPlace(5);
            tally.check("a phone has nothing to browse", face.browsing, false);
            daemon.dragKind = "image";
            daemon.dragging = true;
            // The row's height follows on the spatial curve: two steps for it to rest
        }, () => {}, () => {
            const strip = named("place-proton").parent;
            tally.check("while something is dragged the places are slim chips under the action tiles", [strip.rail, Math.round(strip.height), strip.plan.shown], [true, Theme.buttonHeightS, [false, true, false, true, true, true]]);
            const top = strip.mapToItem(face, 0, 0);
            face.dragAt(top.x + strip.lefts[3] + 10, top.y + 10);
            tally.check("a chip under the pointer is where the drop goes", [face.target(), strip.aim], [{
                    "place": "proton"
                }, "Upload to Proton"]);
            daemon.dragDrop({
                "accept": () => {}
            });
            tally.check("the drop is on its way there, the shelf unchanged", [daemon.dragging, places.sending, daemon.shelfItems.count], [false, {
                    "proton": 0
                }, 7]);
            for (let i = 0; i < 60; i++)
                places.step();
            tally.check("and arrives", places.sending, {});
            face.openPlace(4);
            named("eject").clicked();
            tally.check("ejecting the drive being browsed gives the shelf back", [face.browsing, places.usb, places.tiles.some(t => t.id === "usb")], [false, null, false]);
            daemon.mock = false;
        }, () => {}, () => {
            tally.check("without the made-up rows there is no tile: the real source is not written yet", [named("place-proton").parent.shown, named("place-proton").parent.height < Theme.spacingS], [false, true]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
