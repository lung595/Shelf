import QtQuick
import qs.Common
import qs.Services
import "core/Actions.js" as Actions

// A folder on the shelf runs the two actions its tiles offer: ZIP starts 7z on it and Open hands it
// to xdg-open, never "Not available yet". Made-up file system and tools: nothing runs.
// Run with tests/qml/run.sh.
Item {
    id: h

    property var spawned: []
    property int toasts: 0

    // Every path is a folder
    readonly property var disk: (argv, input, done) => done(0, argv[0] === "stat" ? "4096 directory\n" : "")

    QtObject {
        id: bench

        function spawn(argv, on) {
            h.spawned.push(argv);
            Qt.callLater(() => on.exit(0));
            return {
                "kill": () => {}
            };
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = bench;
            daemon.tools.present = {
                "7z": true,
                "xdg-open": true
            };
            daemon.accept({
                "urls": ["/data/proj"]
            });
        }, () => {
            tally.check("a dropped folder is a folder row", daemon.shelfItems.get(0).kind, "folder");
            h.toasts = ToastService.said.filter(s => s.includes("Not available yet")).length;
            daemon.run(daemon.shelfItems, 0, Actions.quick.folder[1], "");
        }, () => {
            tally.check("ZIP starts 7z on the folder", h.spawned.filter(a => a[0] === "7z").map(a => a.slice(-1)), [["/data/proj"]]);
            // The dropped folder is the oldest row: the ZIP's result went on top
            daemon.run(daemon.shelfItems, daemon.shelfItems.count - 1, Actions.quick.folder[0], "");
        }, () => {
            tally.check("Open hands the folder to xdg-open", h.spawned.filter(a => a[0] === "xdg-open"), [["xdg-open", "/data/proj"]]);
            tally.check("never \"Not available yet\"", ToastService.said.filter(s => s.includes("Not available yet")).length, h.toasts);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
