import QtQuick
import qs.Common
import qs.Services
import "ui"

// A shelf row whose file went missing, on the real store with a fake file system: the pane shows
// its last known path, "Find…" and "Remove", no figures and no preview; "Find…" opens DMS's
// picker for one file, the picked file takes the row's path in the same place, and one stat
// ungreys it; "Remove" removes it (undo first). Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property string isoId: ""
    property string docId: ""
    // Paths the fake stat says are gone
    property var lost: []
    property var ran: []

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function button(label) {
        return walk(face, c => c.variant !== undefined && c.text === label && c.visible, [])[0] ?? null;
    }
    function ids() {
        return Array.from({
            "length": daemon.shelfItems.count
        }, (_, i) => daemon.shelfItems.get(i).id);
    }

    QtObject {
        id: plugins

        property var state: ({})

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            state[key] = value;
        }
    }
    // Every path is a 2 KiB file, unless it is in h.lost; refresh's batch answers one line a path
    readonly property var disk: (argv, input, done) => {
        h.ran.push(argv[0]);
        if (argv[0] === "sh" && argv[1] === "-c")
            return done(0, argv.slice(4).map(p => h.lost.includes(p) ? "-" : "2048").join("\n") + "\n");
        done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "2048 regular file\n" : "");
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

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.pluginService = plugins;
            h.isoId = daemon.accept({
                "urls": ["file:///data/disk.iso"]
            })[0];
            h.docId = daemon.accept({
                "urls": ["file:///data/notes.pdf"]
            })[0];
        }, () => {
            h.lost = ["/data/disk.iso"];
            daemon.store.refresh();
            face.show(1);
        }, () => {
            tally.check("the second row's file is gone", [h.ids(), face.it.id, face.it.missing], [[h.docId, h.isoId], h.isoId, true]);
            tally.check("the pane says where it was last", h.walk(face, c => c.visible && c.text === "/data/disk.iso", []).length, 1);
            tally.check("Find… and Remove, side by side", [h.button("Find…") !== null, h.button("Remove") !== null], [true, true]);
            tally.check("no figures, no preview", h.walk(face, c => c.visible && (c.caption === "size" || c.it !== undefined && c.listing !== undefined), []).length, 0);
            tally.check("the hint line says Delete removes it", h.walk(face, c => c.visible && c.text === "remove", []).length, 1);
            const picker = h.walk(daemon, c => c.browserTitle === "Find the missing file", [])[0];
            h.button("Find…").clicked();
            tally.check("Find… opens DMS's picker for one file", [picker.opens, picker.multiple, picker.folderMode], [1, false, false]);
            h.lost = [];
            picker.accepted(["file:///backup/disk%20copy.iso"]);
        }, () => {
            const row = daemon.shelfItems.get(1);
            tally.check("the picked file takes the row's place, ungreyed", [h.ids(), row.path, row.name, row.missing], [[h.docId, h.isoId], "/backup/disk copy.iso", "disk copy.iso", false]);
            tally.check("nothing is waiting for a pick", daemon.finding, "");
            h.lost = ["/data/notes.pdf"];
            daemon.store.refresh();
            face.show(0);
        }, () => {
            h.button("Remove").clicked();
            tally.check("Remove takes it off the shelf, Ctrl+Z can bring it back", [h.ids(), face.undoing], [[h.isoId], true]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
