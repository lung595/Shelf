import QtQuick
import qs.Common
import "ui"

// Real shelf rows, as the user saw them go wrong. Files dropped one after another (the store
// inserts each at the top as its check answers) all end fully drawn: a row's fade-in cut short
// by the next row pushing it down once stayed see-through, an empty band the pointer could still
// make current. The pane shows a real row's own size and its extension, never the mockup's
// figures, and going to the clipboard tab from a shelf picture throws nothing (it once read the
// shelf row's missing mime). Run with tests/qml/run.sh.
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
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
