import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// A file kept from a place (Ctrl+S, the menu's Keep, the pane's button): its row's icon flies to the
// Shelf pill, back in the header for the moment (ui/Shelved.qml); the pill counts what lands, adds
// up what comes while it is there, then goes; the row wears the check of what is on the shelf
// (daemon.shelfPaths), and one kept again adds nothing. With motion off nothing flies. And the
// pane keeps still when a row comes above the one it shows.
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
    function find(item, test) {
        if (test(item))
            return item;
        for (const child of item.children ?? []) {
            const hit = find(child, test);
            if (hit)
                return hit;
        }
        return null;
    }
    function named(name) {
        return find(face, o => o.objectName === name);
    }
    function at(name) {
        const rows = daemon.places.rows;
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).title === name)
                return i;
        return -1;
    }
    // The check on the corner of that row's icon
    function check(name) {
        const row = find(face, o => o.objectName === "sky" && o.parent?.entry?.title === name && o.parent.placed);
        return row ? row.kept : null;
    }
    // The current row's preview, whose content fades in (fresh, 0 to 1) when it comes
    function pane() {
        return find(face, o => o.freshen !== undefined && o.fresh !== undefined);
    }
    // Motion still running (slower on a busy machine, where 900 ms are not enough): true while
    // the step should wait for the next tick, 20 at most, then its checks say what was left
    function later(ready) {
        return !ready && ++ticker.waited < 20;
    }
    function keep(name) {
        face.select(at(name));
        return press(Qt.Key_S, Qt.ControlModifier);
    }
    property int shelf: 0
    readonly property var fx: named("shelvedPill").parent

    FakePlaces {
        id: fake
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
            face.select(1);
        }, () => {
            if (h.later(h.pane().fresh === 1))
                return false;
            // A row that comes above the current one (as a file kept from its own folder's columns does)
            const pane = h.pane(), title = face.it.title;
            daemon.shelfItems.insert(0, daemon.item({
                "kind": "pdf",
                "title": "new.pdf"
            }));
            tally.check("a row come above the current one only moves it: the pane does not blink", [face.it.title === title, pane.fresh], [true, 1]);
            face.select(3);
            tally.check("another row chosen still comes in (control)", pane.fresh, 0);
            face.openPlace(1);
        }, () => {
            fake.step();
            h.shelf = daemon.shelfItems.count;
            tally.check("nothing of the folder is on the shelf: no row wears the check, no pill", [check("facture-0412.pdf"), check("fond-écran.jpg"), fx.visible], [false, false, false]);
            keep("facture-0412.pdf");
            const pill = named("shelvedPill"), lens = named("lens");
            const lead = find(face, o => o.objectName === "sky" && o.parent?.entry?.title === "facture-0412.pdf").parent.leadRect();
            tally.check("Ctrl+S keeps the file: its row wears the check at once, and says nothing else", [daemon.shelfItems.count - h.shelf, check("facture-0412.pdf"), face.it.done], [1, true, ""]);
            tally.check("its icon is on its way to the Shelf pill, which counts nothing yet", [fx.visible, named("shelvedFlyer").visible, fx.look, fx.coming, fx.count], [true, true, "picture_as_pdf", 1, 0]);
            tally.check("it left the row's icon, for the pill before the search icon in the header", [Math.round(fx.from.y) === Math.round(lead.y + lead.height / 2), pill.x + pill.width <= lens.mapToItem(face, 0, 0).x, Math.abs(fx.to.y - pill.y - pill.height / 2) < 1], [true, true, true]);
        }, () => {}, () => {
            if (h.later(!named("shelvedFlyer").visible))
                return false;
            tally.check("landed: the pill says +1", [fx.count, fx.coming, named("shelvedCount").children[0].text, named("shelvedFlyer").visible], [1, 0, "+1", false]);
            keep("fond-écran.jpg");
            tally.check("a picture kept while the pill is there flies as itself", [fx.look.startsWith("file:///d/Downloads/fond-"), fx.coming, fx.count], [true, 1, 1]);
        }, () => {}, () => {
            if (h.later(!named("shelvedFlyer").visible))
                return false;
            tally.check("and adds up on the pill", [fx.count, named("shelvedCount").children[0].text], [2, "+2"]);
        }, () => {}, () => {}, () => {}, () => {
            if (h.later(!fx.visible))
                return false;
            tally.check("left alone, the pill goes; the checks stay", [fx.visible, check("facture-0412.pdf"), check("fond-écran.jpg"), check("billets-train.pdf")], [false, true, true, false]);
            keep("facture-0412.pdf");
            tally.check("kept again: nothing is added, nothing flies, no pill", [daemon.shelfItems.count - h.shelf, fx.visible, fx.coming], [2, false, 0]);
            // Two ticked rows, one of them on the shelf already: one icon flies for the one that goes
            face.select(at("fond-écran.jpg"));
            press(Qt.Key_Space, Qt.ControlModifier);
            face.select(at("sources.zip"));
            press(Qt.Key_Space, Qt.ControlModifier);
            press(Qt.Key_S, Qt.ControlModifier);
            tally.check("ticked rows go together, counted as those that were not there", [daemon.shelfItems.count - h.shelf, fx.coming, fx.look], [3, 1, "folder_zip"]);
            press(Qt.Key_Escape);
        }, () => {}, () => {}, () => {}, () => {
            // A busy machine can still show the zip's pill here: let it go, so the count starts again
            if (h.later(!fx.visible))
                return false;
            Theme.currentAnimationBaseDuration = 0;
            keep("demo.mp4");
            tally.check("with motion off nothing flies: the pill is there with its count", [named("shelvedFlyer").visible, named("shelvedPill").opacity, fx.coming + fx.count, check("demo.mp4")], [false, 1, 1, true]);
            Theme.currentAnimationBaseDuration = 500;
            face.wantSearch = true;
            tally.check("once the search field has the header's room, the pill is back where its tab is", face.shelfSpot(100).x < 100 + Theme.spacingL, true);
            face.wantSearch = false;
            face.closePlace();
        }, () => {
            face.openPlace(1);
        }, () => {
            fake.step();
            tally.check("the folder read again: what is on the shelf wears its check", [check("facture-0412.pdf"), check("demo.mp4"), check("billets-train.pdf")], [true, true, false]);
            const rows = daemon.places.rows;
            tally.check("the menu greys Keep for a row that cannot go: a download still running, a folder closed to us", [face.placeRow(rows.get(at("Fedora-Workstation-45.iso.part"))).keep, face.placeRow(rows.get(at("partage-root"))).keep, face.placeRow(rows.get(at("billets-train.pdf"))).keep], [false, false, true]);
            face.select(at("billets-train.pdf"));
            press(Qt.Key_Space);
        }, () => {
            press(Qt.Key_S, Qt.ControlModifier);
            tally.check("kept from the wide preview, which hides the list: nothing flies from it", [face.previewing, named("shelvedFlyer").visible], [true, false]);
        }, () => {
            tally.check("the pill counts it all the same", [fx.visible, fx.count, check("billets-train.pdf")], [true, 1, true]);
            press(Qt.Key_Escape);
        }]

    // A step that returns false is run again at the next tick (h.later)
    Timer {
        id: ticker

        property int step: 0
        property int waited: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length)
                return stop(), tally.finish();
            if (h.steps[step]() === false)
                return;
            waited = 0;
            step++;
        }
    }
}
