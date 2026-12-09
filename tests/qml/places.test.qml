import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// The places of the Shelf tab, the real source (store/PlaceStore.qml) on programs played by hand
// (scripts/preview/FakePlaces.qml: find, cat, lsblk, kdeconnect-cli, udisksctl and rclone on
// made-up files): what the tiles say and which commands told them, a place opened in the face
// (its rows, the breadcrumb, the keys that go down, up and out), the filter, hidden files, a
// cloud file that comes down before it opens, Keep, "Send back" and its second yes, Space on a
// large file, the shelf's own preview of a file, Recents, a session to reconnect, a drop copied into Downloads and one shared with
// the phone, a drive ejected, a first listing that takes its time, the drive offline, and no
// tile at all while the made-up rows are on with nothing to play the programs.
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
    function row(title) {
        return places.rows.get(at(title));
    }
    // The commands asked for so far that hold every one of these words, each as one line
    function ran() {
        const words = Array.from(arguments);
        return fake.calls.filter(argv => words.every(w => argv.includes(w))).map(argv => argv.join(" "));
    }
    function copies() {
        return fake.calls.filter(argv => argv[1] === "copyto");
    }
    // What was sent to the drive: every rclone copyto whose target is on it
    function sentUp() {
        return copies().filter(argv => argv[3].startsWith("Proton:")).map(argv => argv[3]);
    }

    readonly property var places: daemon.places
    property var before: null
    property int shelf: 0
    property int downs: 0
    property int mends: 0
    readonly property var crumbs: named("placeBack").parent.parent
    readonly property string devis: "/d/Documents/devis.pdf"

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
    Connections {
        target: h.places

        function onMend() {
            h.mends++;
        }
    }

    Component.onCompleted: fake.wire(daemon)

    readonly property var steps: [() => {
            const strip = named("place-proton").parent;
            const tile = id => places.tiles.find(t => t.id === id);
            tally.check("four tiles under the header on the shelf tab", [strip.shown, strip.height, places.tiles.map(t => t.id)], [true, Theme.buttonHeightM, ["recents", "downloads", "screenshots", "proton"]]);
            tally.check("Recents names the newest file, not a download on its way", tile("recents").detail, ["%1", "facture-0412.pdf"]);
            tally.check("Downloads counts what is on its way", [tile("downloads").detail, tile("downloads").busy], [["%1 in progress", 1], true]);
            tally.check("Screenshots shows the last capture", tile("screenshots").src, "file:///d/Pictures/Screenshots/Capture%20du%202026-12-01%2018-02-11.png");
            tally.check("Proton says its quota, from rclone about", [tile("proton").detail, h.ran("about")], [["%1 / %2 GB", "12", "200"], ["timeout 30 rclone about Proton: --json --contimeout 10s --timeout 30s --retries 1 --low-level-retries 2"]]);
            tally.check("the remote is found by its type", [places.remote, h.ran("listremotes")], ["Proton", ["rclone listremotes --long"]]);
            tally.check("the drive's root is read ahead as the tiles show, so that it opens at once", h.ran("lsjson"), ["timeout 60 rclone lsjson Proton: --no-mimetype --contimeout 10s --timeout 30s --retries 1 --low-level-retries 2"]);
            places.glance(true);
            tally.check("not again while it was read in the last minutes", h.ran("lsjson").length, 1);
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
            tally.check("its root, read seconds ago, shows at once and is not read again", [h.ran("lsjson").length, places.loading, places.refreshing], [1, false, false]);
            tally.check("folders first, then files by name", h.titles(), ["Documents", "Photos", "Projets", "Sauvegardes", "budget-2026.xlsx", "film-vacances.mp4", "notes-voyage.md", "Passeport.pdf"]);
            tally.check("a file is on the drive only, downloaded, or changed here", [h.row("Passeport.pdf").cloud, h.row("notes-voyage.md").cloud, h.row("budget-2026.xlsx").cloud, h.row("Documents").cloud], ["online", "local", "changed", ""]);
            tally.check("only a downloaded file has a file to drag", [h.row("Passeport.pdf").url, h.row("Documents").url, h.row("notes-voyage.md").url.startsWith("file:///"), h.row("notes-voyage.md").url.includes("/dms-shelf/drive/"), h.row("notes-voyage.md").lock], ["", "", true, true, false]);
            tally.check("the tiles give way", strip.shown, false);
            tally.check("the shelf pane steps back for the place's", [face.it.title, face.it.folder], ["Documents", true]);
        }, () => {
            tally.check("and the breadcrumb has the tabs' place", [h.crumbs.visible, h.crumbs.list.map(c => c.label)], [true, ["Proton"]]);
            h.press(Qt.Key_Return);
            tally.check("Enter on a folder enters it", [places.path, h.titles()[1]], [["Documents"], "Factures"]);
            face.select(h.at("Factures"));
            h.press(Qt.Key_Return);
            tally.check("and again, deeper", [places.path, h.crumbs.list.map(c => c.label), h.ran("lsjson").length], [["Documents", "Factures"], ["Proton", "Documents", "Factures"], 3]);
            tally.check("a drop here goes into the folder shown", face.target(), {
                "place": "proton"
            });
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("Backspace goes up, onto the folder just left", [places.path, face.it.title], [["Documents"], "Factures"]);
            h.press(Qt.Key_Return);
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("Alt+← too", places.path, ["Documents"]);
            face.search.text = "cv";
            tally.check("typing filters the folder shown", [face.found, face.it.title], [1, "CV-2026.pdf"]);
            tally.check("Backspace is the field's while it holds words", [h.press(Qt.Key_Backspace), places.path], [false, ["Documents"]]);
            h.press(Qt.Key_Escape);
            tally.check("Esc clears the filter first", [face.search.text, face.browsing], ["", true]);
            tally.check("the shelf's own keys do nothing here", [h.press(Qt.Key_Space, Qt.ControlModifier), places.rows.count, daemon.ticks, face.renaming], [true, 7, [], null]);
            // Ctrl+Space ticked the place's row: once more unticks it, or Ctrl+S below would keep it too
            h.press(Qt.Key_Space, Qt.ControlModifier);
            tally.check("Menu opens the place's own menu on the row", [h.press(Qt.Key_Menu), face.menu.renderActive, face.menu.row.place, face.menu.row.id === face.it.id], [true, true, true, true]);
            face.menu.hide();
            // A cloud file comes down before it opens
            face.select(h.at("attestation-domicile.pdf"));
            h.press(Qt.Key_Return);
            tally.check("Enter on a file that is on the drive only downloads it", [face.it.op, face.it.lock], ["Downloading", true]);
            const got = h.copies()[0];
            const cache = daemon.store.cacheRoot;
            tally.check("into a private folder of the cache named by a hash", [h.ran("install")[0].startsWith("install -d -m 700 -- " + cache + " " + cache + "/drive " + cache + "/drive/"), got[2], /\/dms-shelf\/drive\/[0-9a-f]{16}\/attestation-domicile\.pdf$/.test(got[3])], [true, "Proton:Documents/attestation-domicile.pdf", true]);
            // (the fake's clock is moved by hand: a Timer offscreen fires when it pleases)
            fake.step();
            const file = h.row("attestation-domicile.pdf");
            tally.check("then it is a file like any other", [file.op, file.cloud, file.lock, file.url.endsWith("/attestation-domicile.pdf")], ["", "local", false, true]);
            h.shelf = daemon.shelfItems.count;
            h.press(Qt.Key_S, Qt.ControlModifier);
            tally.check("Ctrl+S keeps it on the shelf", [daemon.shelfItems.count - h.shelf, daemon.shelfItems.get(0).title, face.it.done, daemon.shelfPaths[face.it.path]], [1, "attestation-domicile.pdf", "", true]);
            face.select(h.at("Contrats"));
            h.press(Qt.Key_S, Qt.ControlModifier);
            for (let i = 0; i < 10; i++)
                fake.step();
            tally.check("a folder of the drive comes down whole, then is kept too", [daemon.shelfItems.count - h.shelf, daemon.shelfItems.get(0).title, fake.calls.filter(a => a[1] === "sync").length], [2, "Contrats", 1]);
            places.jump(0);
            tally.check("a click on the place's pill goes back to its root", [places.path, face.it.title], [[], "Documents"]);
            // Changed here: sent back only after a second yes
            face.select(h.at("budget-2026.xlsx"));
            tally.check("a file changed here says so", [face.it.cloud, face.it.sub], ["changed", "Changed here"]);
            // The shelf's pane hides under the place's own, or both draw their pill and icons
            tally.check("only the place's pane shows while a place is browsed", [named("paneBack").parent.visible, named("placeCard").parent.parent.visible], [false, true]);
            named("placeYes").clicked();
            tally.check("Send back asks first", [places.ask?.id === face.it.id, face.it.op], [true, ""]);
            h.press(Qt.Key_Escape);
            tally.check("Esc takes the question back, and nothing else", [places.ask, face.browsing, face.it.op, h.sentUp()], [null, true, "", []]);
            named("placeYes").clicked();
            h.press(Qt.Key_Down);
            tally.check("no other key moves while it asks", face.it.title, "budget-2026.xlsx");
            h.press(Qt.Key_Return);
            tally.check("Enter is the yes: the copy replaces the drive's file", [places.ask, face.it.op, h.sentUp(), h.copies().pop()[2].endsWith("/budget-2026.xlsx")], [null, "Sending", ["Proton:budget-2026.xlsx"], true]);
            fake.step();
            tally.check("once sent it is a downloaded file again", [h.row("budget-2026.xlsx").op, h.row("budget-2026.xlsx").cloud, h.row("budget-2026.xlsx").done], ["", "local", "On Proton"]);
            // Space: a small file comes down for its preview, a large one does not
            face.select(h.at("film-vacances.mp4"));
            h.downs = h.copies().length;
            h.press(Qt.Key_Space);
            tally.check("Space on a large file of the drive brings nothing down", [face.previewing, face.it.op, h.copies().length - h.downs, named("placeCard").visible], [true, "", 0, true]);
            h.press(Qt.Key_Space);
            face.select(h.at("Passeport.pdf"));
            h.press(Qt.Key_Space);
            tally.check("on a small one, its file comes down for the preview", [face.previewing, face.it.op, h.copies().pop()[2]], [true, "Downloading", "Proton:Passeport.pdf"]);
            fake.step();
            tally.check("and it is then a downloaded file", [face.it.op, face.it.cloud], ["", "local"]);
            h.press(Qt.Key_Space);
            h.press(Qt.Key_Escape);
            tally.check("Esc gives the shelf back", [face.browsing, places.at, face.items === daemon.shelfItems], [false, "", true]);
        }, () => {
            // Downloads: the newest first, hidden files on Ctrl+H, a download on its way stays put
            face.openPlace(1);
            tally.check("Downloads lists the newest first", [h.titles()[0], h.titles()[1], h.titles().includes(".cache-installateur")], ["Fedora-Workstation-45.iso.part", "facture-0412.pdf", false]);
            tally.check("a download on its way is not dragged", [places.rows.get(0).partial, places.rows.get(0).lock, places.rows.get(0).kind, places.rows.get(0).sub.startsWith("Still downloading")], [true, true, "iso", true]);
            h.press(Qt.Key_Return);
            tally.check("nor opened", [places.rows.get(0).op, places.path, face.browsing], ["", [], true]);
            tally.check("a file of this computer has its own path, and a picture its thumbnail", [h.row("facture-0412.pdf").url, h.row("fond-écran.jpg").src], ["file:///d/Downloads/facture-0412.pdf", "file:///d/Downloads/fond-%C3%A9cran.jpg"]);
            h.press(Qt.Key_H, Qt.ControlModifier);
            tally.check("Ctrl+H shows hidden files", h.titles().includes(".cache-installateur"), true);
            h.press(Qt.Key_H, Qt.ControlModifier);
            face.select(h.at("partage-root"));
            h.press(Qt.Key_Return);
            tally.check("a folder that may not be read is not entered", [places.path, face.it.dim, face.it.sub], [[], true, "No permission"]);
            face.select(h.at("Nouveau dossier"));
            h.press(Qt.Key_Return);
            tally.check("an empty folder says so", [places.path, face.found, places.fault], [["Nouveau dossier"], 0, false]);
            h.press(Qt.Key_Left, Qt.AltModifier);
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("Backspace from a place's root gives the shelf back", [face.browsing, places.at], [false, ""]);
            // Recents: Downloads, Screenshots and the files used lately, the newest first
            face.openPlace(0);
            tally.check("Recents mixes the three, the newest first", h.titles().slice(0, 4), ["facture-0412.pdf", "Capture du 2026-12-01 18-02-11.png", "billets-train.pdf", "Capture du 2026-12-01 17-03-11.png"]);
            tally.check("a file used lately is there, one that went is not, nor a folder or a download on its way", [h.titles().includes("notes-réunion.md"), h.titles().includes("ancien-contrat.pdf"), h.titles().includes("Nouveau dossier"), h.titles().includes("Fedora-Workstation-45.iso.part"), h.ran("cat")[0]], [true, false, false, false, "cat -- /d/recently-used.xbel"]);
            tally.check("nothing is dropped into Recents", face.target(), null);
            face.closePlace();
            // A session that ended: the tile reconnects, it does not open
            fake.net = "expired";
            h.press(Qt.Key_F5);
            tally.check("F5 on the shelf asks the drive again: its session ended", [places.proton, places.tiles[3].does, places.tiles[3].detail], ["expired", "reconnect", ["Reconnect"]]);
            const asked = h.ran("about").length;
            face.openPlace(3);
            tally.check("Proton's tile asks the drive again, then opens a terminal on a session still refused; it does not open", [face.browsing, h.ran("about").length - asked, h.mends, places.asking], [false, 1, 1, false]);
            fake.net = "ok";
            face.openPlace(3);
            tally.check("Reconnect asks again: a session mended needs no terminal", [places.proton, places.tiles[3].does, h.mends, h.ran("about").length - asked], ["ok", "open", 1, 2]);
            h.press(Qt.Key_F5);
            tally.check("and answers again", [places.proton, places.tiles[3].does], ["ok", "open"]);
            // A drive and a phone
            fake.stick = fake.phone = true;
            h.press(Qt.Key_F5);
            tally.check("a drive and a phone join the row, under their own names", [places.tiles.map(t => t.id).slice(4), places.tiles[4].label, places.tiles[5].label, places.usb.mount, h.ran("lsblk").length > 1, h.ran("kdeconnect-cli", "-a")[0]], [["usb", "phone"], "SanDisk", "Pixel 8", "/run/media/demo/SANDISK", true, "timeout 5 kdeconnect-cli -a --id-name-only"]);
            face.openPlace(5);
            tally.check("a phone has nothing to browse", face.browsing, false);
            daemon.dragKind = "image";
            daemon.dragging = true;
            // The row's height follows on the spatial curve: three steps for it to rest
        }, () => {}, () => {}, () => {
            const strip = named("place-proton").parent;
            tally.check("while a file is dragged the places are slim chips over the drop pane, the drive's own being in Share", [strip.rail, Math.round(strip.height), strip.plan.shown], [true, Theme.buttonHeightS, [false, true, false, false, true, true]]);
            const top = strip.mapToItem(face, 0, 0);
            face.dragAt(top.x + strip.lefts[1] + 10, top.y + 10);
            tally.check("a chip under the pointer is where the drop goes", [face.target(), strip.aim], [{
                    "place": "downloads"
                }, "Copy to Downloads"]);
            h.shelf = daemon.shelfItems.count;
            daemon.dragDrop({
                "accept": () => {},
                "urls": ["file://" + h.devis]
            });
            tally.check("the file is copied there, never over one, the shelf unchanged", [daemon.dragging, h.ran("cp"), h.ran("test"), daemon.shelfItems.count - h.shelf, places.sending], [false, ["cp -n -T -- /d/Documents/devis.pdf /d/Downloads/devis.pdf"], ["test -e /d/Downloads/devis.pdf"], 0, {}]);
            daemon.dragging = true;
            face.dragAt(top.x + strip.lefts[5] + 10, top.y + 10);
            daemon.dragDrop({
                "accept": () => {},
                "urls": ["file://" + h.devis]
            });
            tally.check("a drop on the phone is shared with it", [h.ran("--share=" + h.devis), places.sending], [["kdeconnect-cli --device=a1b2c3d4_e5f6 --share=/d/Documents/devis.pdf"], {
                    "phone": -1
                }]);
            fake.step();
            tally.check("the tile's ring goes once the phone has it", places.sending, {});
            face.openPlace(1);
            tally.check("the copy is in Downloads", h.titles().includes("devis.pdf"), true);
            // A file of the place held over its panel: Send to its other places, not the shelf
            daemon.grabbed = {
                "model": places.rows,
                "id": places.rows.get(h.at("devis.pdf")).id
            };
            daemon.dragKind = "pdf";
            daemon.dragging = true;
            const send = face.dropMap.findIndex(f => f.id === "send");
            tally.check("a row of a place dragged: the drop pane sends it to the other places", [face.dropMap.length, face.dropMap[send]?.choices.map(c => c.tile)], [1, ["proton", "usb", "phone"]]);
            face.mapOpen = send;
            face.mapAim(send, 1);
            tally.check("on the USB drive's line, a drop goes there", [face.target(), face.mapPill().text], [{
                    "place": "usb"
                }, "Send to SanDisk"]);
            h.shelf = daemon.shelfItems.count;
            daemon.dragDrop({
                "accept": () => {}
            });
            daemon.grabbed = null;
            tally.check("let go: copied to the drive straight from Downloads, the shelf unchanged", [h.ran("cp").pop().includes("/run/media/demo/SANDISK"), daemon.shelfItems.count - h.shelf, daemon.dragging], [true, 0, false]);
            face.closePlace();
            face.openPlace(4);
            tally.check("the drive is browsed as a folder", [places.at, h.titles()], ["usb", ["Photos", "System Volume Information", "devis.pdf", "Fedora-Workstation-45.iso", "présentation.pptx"]]);
            places.eject();
            tally.check("ejecting the drive being browsed unmounts it, powers it off and gives the shelf back", [face.browsing, places.usb, places.tiles.some(t => t.id === "usb"), fake.calls.filter(argv => argv[0] === "udisksctl").map(argv => argv.join(" "))], [false, null, false, ["udisksctl unmount -b /dev/sda1 --no-user-interaction", "udisksctl power-off -b /dev/sda --no-user-interaction"]]);
            // A first listing takes its time: nothing to show, then the folder whole in a new model
            places.seen = {};
            fake.warm = {};
            fake.coldMs = fake.warmMs = 50;
            face.openPlace(3);
            h.before = places.rows;
            tally.check("a cloud folder never listed has nothing to show yet", [places.loading, places.rows.count, face.found], [true, 0, 0]);
            fake.step();
            tally.check("then its rows come, as a model of their own", [places.loading, places.rows.count, places.rows !== h.before, face.items === places.rows, face.it.title], [false, 8, true, true, "Documents"]);
            h.press(Qt.Key_Return);
            fake.step();
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("a folder read seconds ago shows at once and is not read again", [places.loading, places.refreshing, places.rows.count, face.it.title], [false, false, 8, "Documents"]);
            h.press(Qt.Key_Return);
            places.readAt[places.keyOf("proton", [])] = 0;
            h.press(Qt.Key_Left, Qt.AltModifier);
            tally.check("one read longer ago shows at once, read again behind", [places.loading, places.refreshing, places.rows.count, face.it.title], [false, true, 8, "Documents"]);
            fake.step();
            tally.check("and the reading ends, the list as it was", [places.refreshing, places.rows.count], [false, 8]);
            // The drive read again holds one more file: the list follows, the current row stays
            face.select(h.at("Passeport.pdf"));
            fake.drive = Object.assign({}, fake.drive, {
                "": fake.drive[""].concat([["arrivé.txt", 12, 0]])
            });
            h.press(Qt.Key_F5);
            fake.step();
            tally.check("F5 reads the folder again: what changed on the drive shows, the row stays the current one", [h.titles().includes("arrivé.txt"), face.it.title], [true, "Passeport.pdf"]);
            fake.net = "offline";
            h.press(Qt.Key_F5);
            fake.step();
            tally.check("the drive does not answer: offline, the last list stays", [places.proton, places.offline, places.rows.count, places.fault], ["offline", true, 9, false]);
            face.select(h.at("film-vacances.mp4"));
            h.downs = h.copies().length;
            h.press(Qt.Key_Return);
            tally.check("offline: a file on the drive only is greyed and stays there", [face.it.dim, face.it.op, h.row("notes-voyage.md").dim, h.copies().length - h.downs], [true, "", false, 0]);
            face.select(h.at("Sauvegardes"));
            h.press(Qt.Key_Return);
            fake.step();
            tally.check("a folder never read has nothing to show offline", [places.path, face.found, places.fault, places.loading], [["Sauvegardes"], 0, true, false]);
            fake.net = "ok";
            h.press(Qt.Key_F5);
            fake.step();
            tally.check("F5 tries the drive again", [places.proton, places.offline, h.titles()], ["ok", false, ["2026-11.tar.zst"]]);
            // As a file manager: back and forward, a new folder named at once, a rename, a cut
            // and paste, a delete
            places.goto(["Documents"]);
            fake.step();
            face.select(h.at("Factures"));
            h.press(Qt.Key_Return);
            fake.step();
            named("placeBack").clicked();
            fake.step();
            tally.check("the header's back arrow goes up a folder, not out of the place", [face.browsing, places.path, h.crumbs.list.map(c => c.label)], [true, ["Documents"], ["Proton", "Documents"]]);
            tally.check("forward can go back down", [places.canForward, named("placeForward").enabled], [true, true]);
            h.press(Qt.Key_Right, Qt.AltModifier);
            fake.step();
            tally.check("Alt+→ goes back down the folder left", [places.path, places.canForward], [["Documents", "Factures"], false]);
            h.press(Qt.Key_Left, Qt.AltModifier);
            fake.step();
            face.select(h.at("Contrats"));
            h.press(Qt.Key_Return);
            fake.step();
            tally.check("entering another folder forgets the way forward", [places.path, places.canForward], [["Documents", "Contrats"], false]);
            // The mouse's side buttons (and swipeBack's swipe, which sends them): back up, forward down
            face.sideButton(false);
            fake.step();
            tally.check("the back button goes up a folder", places.path, ["Documents"]);
            face.sideButton(true);
            fake.step();
            tally.check("the forward button goes down again", places.path, ["Documents", "Contrats"]);
            // A preview wide: back narrows it first, forward widens it again on its row only
            h.press(Qt.Key_Left, Qt.AltModifier);
            fake.step();
            face.select(h.at("Factures"));
            h.press(Qt.Key_Space);
            tally.check("Space widens a folder's preview in a place", [face.previewing, places.path], [true, ["Documents"]]);
            face.sideButton(false);
            tally.check("with a preview wide, the back button narrows it; the folder stays", [face.previewing, places.path], [false, ["Documents"]]);
            face.sideButton(true);
            tally.check("forward widens it again, on the same row", [face.previewing, places.path, face.it.title], [true, ["Documents"], "Factures"]);
            face.sideButton(false);
            face.sideButton(false);
            fake.step();
            tally.check("narrowed, the next back goes up a folder as before", [face.previewing, places.path], [false, []]);
            face.sideButton(true);
            fake.step();
            tally.check("another folder: forward goes down again and opens no preview", [face.previewing, places.path], [false, ["Documents"]]);
            face.select(h.at("Factures"));
            h.press(Qt.Key_Space);
            h.press(Qt.Key_Left);
            face.select(h.at("Contrats"));
            face.sideButton(true);
            fake.step();
            tally.check("← narrowed it, then another row: forward opens no preview, it goes down the way left as before", [face.previewing, places.path], [false, ["Documents", "Contrats"]]);
            h.press(Qt.Key_Left, Qt.AltModifier);
            fake.step();
            h.press(Qt.Key_N, Qt.ControlModifier | Qt.ShiftModifier);
            fake.step();
            fake.step();
            tally.check("Ctrl+Shift+N makes a folder on the drive, then its name is in F2's field", [h.ran("rclone", "mkdir", "Proton:Documents/New folder").length, face.renaming !== null && face.renaming === face.it.id, face.it.title], [1, true, "New folder"]);
            face.finishRename("Vieux");
            fake.step();
            tally.check("Enter in the field renames it on the drive", [h.ran("rclone", "moveto", "Proton:Documents/New folder", "Proton:Documents/Vieux").length, h.titles().includes("Vieux"), h.titles().includes("New folder")], [1, true, false]);
            face.select(h.at("CV-2026.pdf"));
            h.press(Qt.Key_F2);
            tally.check("F2 renames a file of the drive", face.renaming === face.it.id, true);
            face.finishRename("Contrats");
            tally.check("never onto a name already there", h.ran("moveto", "Proton:Documents/Contrats").length, 0);
            face.select(h.at("CV-2026.pdf"));
            h.press(Qt.Key_X, Qt.ControlModifier);
            face.select(h.at("Vieux"));
            h.press(Qt.Key_Return);
            fake.step();
            h.press(Qt.Key_V, Qt.ControlModifier);
            fake.step();
            tally.check("Ctrl+X, then Ctrl+V in another folder moves it there", [h.ran("rclone", "moveto", "Proton:Documents/CV-2026.pdf", "Proton:Documents/Vieux/CV-2026.pdf").length, h.titles(), places.cut], [1, ["CV-2026.pdf"], null]);
            h.press(Qt.Key_Left, Qt.AltModifier);
            fake.step();
            face.select(h.at("Vieux"));
            const asks = daemon.confirm;
            h.press(Qt.Key_Delete, Qt.ShiftModifier);
            tally.check("Shift+Del on a folder of the drive asks first, in the danger style", [asks.shouldBeVisible, asks.confirmTitle, asks.danger, h.ran("purge").length], [true, "Delete “Vieux” from Proton?", true, 0]);
            asks._activate(1);
            fake.step();
            fake.step();
            tally.check("confirmed: rclone purges it, and the folder is read again", [h.ran("rclone", "purge", "Proton:Documents/Vieux").length, h.titles().includes("Vieux")], [1, false]);
            face.closePlace();
            face.sideButton(true);
            tally.check("on the shelf, forward opens the place left again, its way down kept", [face.browsing, places.at, places.path, places.ahead, face.lastPlace], [true, "proton", [], ["Documents"], null]);
            face.closePlace();
            // Off the made-up rows, a file of a place has the shelf's own preview (ui/FilePreview.qml)
            daemon.mock = false;
            face.openPlace(1);
            face.select(h.at("billets-train.pdf"));
        }, () => {
            tally.check("a file of this computer is previewed as on the shelf: its date and size are asked first", fake.calls.filter(argv => argv[0] === "stat" && argv.includes("/d/Downloads/billets-train.pdf")).map(argv => argv.join(" ")), ["stat -L -c %Y %s -- /d/Downloads/billets-train.pdf"]);
            h.press(Qt.Key_Delete, Qt.ShiftModifier);
            tally.check("Shift+Del on a file of this computer asks to move it to the Trash", [daemon.confirm.confirmTitle, daemon.confirm.danger], ["Move “billets-train.pdf” to the Trash?", false]);
            daemon.confirm._activate(1);
            tally.check("confirmed: dms trash put", h.ran("dms", "trash", "put", "/d/Downloads/billets-train.pdf").length, 1);
            face.closePlace();
            daemon.mock = true;
            places.runner = null;
        }, () => {
            tally.check("made-up rows and no program played: nothing of this computer shows, no tile", [daemon.mock, places.runner === null, places.ready, named("place-proton").parent.shown], [true, true, false, false]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
