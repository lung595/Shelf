import QtQuick
import qs.Common
import "ui"

// Real shelf rows, as the user saw them go wrong. Files dropped one after another (the store
// inserts each at the top as its check answers) all end fully drawn: a row's fade-in cut short
// by the next row pushing it down once stayed see-through, an empty band the pointer could still
// make current. The pane shows a real row's own size and its extension, never the mockup's
// figures, and going to the clipboard tab from a shelf picture throws nothing (it once read the
// shelf row's missing mime). A row whose copy is on a cloud account wears the cloud, names the
// account under its title and in the pane's chip, in words only while every button still fits; a
// file dropped again says "Already on the shelf" on its row; a row only passing through wears its
// look until it is up, then is marked to leave upward. Run with tests/qml/run.sh.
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
    function row(at) {
        return rows().find(r => r.at === at);
    }
    // The first item under `item` of that objectName
    function part(item, name) {
        return walk(item, c => c.objectName === name, [])[0];
    }
    function rows() {
        return walk(face, c => c.entry !== undefined && c.at !== undefined && c.ticked !== undefined, []);
    }
    function pane() {
        return walk(face, c => c.facts !== undefined && c.deeds !== undefined, [])[0];
    }
    // A store row with no picture to load: the test has no file behind it
    function add(kind, name, size) {
        const store = daemon.store;
        store.items.insert(0, Object.assign(store.row(store.newId(), kind, name, "/nowhere/" + name, size, Date.now(), false, ""), {
            "src": ""
        }));
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    property int dropped: 0

    // Four files land 40 ms apart, each at the top, as a multi-file drop does
    Timer {
        id: drop
        interval: 40
        repeat: true
        onTriggered: {
            const names = [["image", "ghibli-train.jpg", 1782579], ["iso", "Fedora-netinst.iso", 1181116006], ["doc", "Mise au point.md", 3072], ["image", "wp-minecraft.png", 1887437]];
            h.add(...names[h.dropped]);
            if (++h.dropped === names.length)
                stop();
        }
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            drop.start();
        }, () => {
            tally.check("four rows drawn", rows().length, 4);
            tally.check("every row ends opaque and full size", rows().filter(r => r.opacity !== 1 || r.scale !== 1).map(r => [r.at, r.opacity, r.scale]), []);
            face.select(1);
        }, () => {
            tally.check("a real Markdown file: its own size and MD, not the mockup's DOCX and pages", [face.it.title, pane().facts], ["Mise au point.md", {
                    "stats": [["3 KiB", "size"]],
                    "badge": ["%1", "", "MD"]
                }]);
            face.select(2);
        }, () => {
            tally.check("a real ISO: its own size only, no made-up hash", pane().facts.stats, [["1.1 GiB", "size"]]);
            face.select(3);
        }, () => {
            tally.check("a real picture: its size and its extension, not 2560 × 1440", [face.it.kind, pane().facts], ["image", {
                    "stats": [["1.7 MiB", "size"]],
                    "badge": ["%1", "", "JPG"]
                }]);
            // From a shelf picture to the clipboard: the run fails on any TypeError printed
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the clipboard tab shows its own rows", face.remote, true);
            daemon.tab = "shelf";
        }, () => {
            // The ISO and the Markdown file each have a copy on a cloud account
            [1, 2].forEach(i => daemon.store.items.setProperty(i, "cloud", "Proton Drive"));
            face.select(2);
        }, () => {
            const iso = row(2);
            const chip = part(face, "aloft");
            tally.check("on a cloud account: the row wears the cloud and names the account; a row without stays as it was", [part(iso, "sky").on, part(iso, "status").text, part(row(3), "sky").on, part(row(3), "status").text], [true, "ISO · 1.1 GiB · Proton Drive", false, "JPG · 1.7 MiB"]);
            tally.check("the pane's chip: the cloud alone beside the ISO's five buttons, none of them pushed away", [chip.where, chip.terse, pane().deeds.length], ["Proton Drive", true, 5]);
            // A wider panel, the Markdown file: its four buttons and the words all fit
            h.width = 800;
            face.select(1);
        }, () => {
            const chip = part(face, "aloft");
            tally.check("in words where every button still fits", [chip.terse, part(chip, "aloftName").text, part(chip, "aloftName").visible, pane().deeds.length], [false, "On Proton Drive", true, 4]);
            h.width = 650;
            // The Markdown file is dropped again
            daemon.here = [daemon.store.items.get(1).id];
            tally.check("a file dropped again: its row says so, the others do not", [row(1).here, part(row(1), "status").text, row(2).here], [true, "Already on the shelf", false]);
            daemon.here = [];
            tally.check("then says what it said before", part(row(1), "status").text, "MD · 3 KiB · Proton Drive");
            // The picture is only passing through, on its way to the cloud
            const id = daemon.store.items.get(3).id;
            daemon.passing = [id];
            daemon.store.items.set(3, {
                "op": "Send to Proton Drive",
                "progress": 0.4
            });
            const sending = [row(3).transit, row(3).sent, row(3).lifted];
            daemon.store.items.set(3, {
                "op": "",
                "done": "The upload failed.",
                "ok": false
            });
            const failed = row(3).transit;
            daemon.store.items.set(3, {
                "done": "Sent to Proton Drive",
                "ok": true
            });
            tally.check("passing through: its look while it is sent, a row like any other once failed, marked to leave upward once up", [sending, failed, row(3).sent, row(3).lifted, row(1).lifted], [[true, false, false], false, true, true, false]);
            daemon.passing = [];
            daemon.working = false;
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
