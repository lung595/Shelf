import QtQuick
import qs.Common
import "ui"

// The shelf's clock, on the real store with a fake file system: a row says nothing about time
// until its last 2 h, then its status line says "expires in 2 h", then "1 h"; a click on those
// words pins it, and a pinned row says nothing again. Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property real hour: 3600000

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function shown(text) {
        return walk(face, c => c.visible && c.text === text, []).length > 0;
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
    // Every path is a 2 KiB file; nothing is run for real
    readonly property var disk: (argv, input, done) => done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "2048 regular file\n" : "")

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
            daemon.accept({
                "urls": ["file:///data/disk.iso"]
            });
        }, () => {
            tally.check("a fresh row (24 h left) says nothing of its end", [daemon.store.lifetime, h.walk(face, c => c.visible && String(c.text).startsWith("expires"), []).length], [24, 0]);
            daemon.store.items.setProperty(0, "added", Date.now() - 22.5 * h.hour);
        }, () => {
            tally.check("1 h 30 left: expires in 2 h", h.shown("expires in 2 h"), true);
            daemon.store.items.setProperty(0, "added", Date.now() - 23.75 * h.hour);
        }, () => {
            tally.check("15 min left: expires in 1 h", h.shown("expires in 1 h"), true);
            h.walk(face, c => c.objectName === "keep" && c.visible, [])[0].clicked(null);
            tally.check("a click on it pins the row", daemon.store.items.get(0).pinned, true);
        }, () => {
            tally.check("pinned, it says nothing of an end", h.shown("expires in 1 h"), false);
            // Unlimited (0): an unpinned row a week old stays, and says nothing of an end
            daemon.store.lifetime = 0;
            daemon.store.items.setProperty(0, "pinned", false);
            daemon.store.items.setProperty(0, "added", Date.now() - 168 * h.hour);
            daemon.store.expire();
        }, () => {
            tally.check("Unlimited: a week-old unpinned row stays, with no end said", [daemon.store.items.count, h.walk(face, c => c.visible && String(c.text).startsWith("expires"), []).length], [1, 0]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
