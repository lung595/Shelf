import QtQuick
import qs.Common
import qs.Services

// The daemon on two made-up Islands: it takes only the one that has every internal it
// needs, hands DMS's own face over on a plugin reload (the new daemon takes before the
// old one gives back), forgets an Island that left, gives up after a face that never
// opens, and keeps real drops apart from the made-up rows. Run with tests/qml/run.sh.
Item {
    id: h

    property var first: null
    property var second: null
    property int opened: 0
    property int toasts: 0
    // The made-up file system: every path is a 7-byte file
    readonly property var disk: (argv, input, done) => done(0, argv[0] === "stat" ? "7 regular file\n" : "")

    Component {
        id: stock

        Item {}
    }
    Component {
        id: daemonC

        // DMS's clipboard services, as far as the daemon checks them
        ShelfDaemon {
            mock: false
            dms: QtObject {
                signal clipboardStateUpdate(var data)
                function sendRequest(method, params, callback) {}
            }
            clipboard: QtObject {
                function pasteEntry(entry, done) {}
            }
        }
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
            id: content

            property Component clipboardExpandedComponent: stock
            property var controller: ctl
        }
    }
    QtObject {
        id: ctl

        property bool expanded: false
        property string activeActivity: "home"
        property int destinationRevision: 0
        property var destinationState: ({
                "clipboard": {
                    "pending": false
                }
            })
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            return true;
        }
        function requestCollapse() {}
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
    }
    // An Island from a DMS that renamed an internal: left alone
    Item {
        id: oldSurface

        property Item inputMaskItem: Item {}

        Item {
            property Component clipboardExpandedComponent: stock
            property var controller: ({})
        }
    }

    readonly property var island: ({
            "surface": surface,
            "islandController": ctl
        })

    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            h.first = daemonC.createObject(h);
            IslandHostRegistry.hosts = {
                "a": h.island,
                "b": {
                    "surface": oldSurface,
                    "islandController": {}
                }
            };
            tally.check("the fitting Island is taken, the other counted", [h.first.taken.length, h.first.incompatible], [1, 1]);
            tally.check("the shelf face replaces DMS's", content.clipboardExpandedComponent !== stock, true);
            // A plugin reload: the new daemon takes before the old one gives back
            h.second = daemonC.createObject(h);
            tally.check("the new daemon gets DMS's face from the old one", h.second.taken[0]?.original === stock, true);
            h.first.destroy();
        }, () => {
            tally.check("the old daemon leaves the new face in place", content.clipboardExpandedComponent !== stock, true);
            h.second.destroy();
        }, () => {
            tally.check("the last daemon gives DMS's face back", content.clipboardExpandedComponent === stock, true);
            h.first = daemonC.createObject(h);
            IslandHostRegistry.hosts = {};
            tally.check("an Island that left is forgotten", h.first.taken.length, 0);
            IslandHostRegistry.hosts = {
                "a": h.island
            };
            tally.check("an Island that comes back is taken again", h.first.taken.length, 1);
            // A face that never builds: the sheet stays pending
            ctl.destinationState.clipboard.pending = true;
            h.opened = PopoutService.opened;
            h.toasts = ToastService.shown;
            tally.check("no Island route: the shelf's window, still SHELF_OK", [h.first.open("shelf", false), PopoutService.opened - h.opened, h.first.face !== null], ["SHELF_OK", 0, true]);
            // Closed again at once: the Island's face is still the one that never builds
            h.first.close();
        }, () => {}, () => {}, () => {
            tally.check("the watchdog waits once more for a slow first build", h.first.gaveUp, false);
        }, () => {}, () => {}, () => {
            tally.check("the watchdog gave up and gave the face back", [h.first.gaveUp, h.first.taken.length, content.clipboardExpandedComponent === stock], [true, 0, true]);
            tally.check("one toast, one more request", [ToastService.shown - h.toasts, PopoutService.opened - h.opened], [1, 1]);
            IslandHostRegistry.hosts = {
                "a": h.island
            };
            tally.check("once given up, no Island is taken again", h.first.taken.length, 0);
            ctl.destinationState.clipboard.pending = false;
            // Real data by default: only what was dropped
            const shelf = h.first.shelfItems;
            tally.check("no made-up row with mock off", [shelf.count, h.first.clipItems.count], [0, 0]);
            // A function is handed through a binding: a plain assignment of one is refused
            h.first.store.runner = Qt.binding(() => h.disk);
            h.first.accept({
                "urls": ["/data/notes 1#.txt"]
            });
            tally.check("a dropped path becomes an encoded file URL", [shelf.get(0).title, shelf.get(0).url], ["notes 1#.txt", "file:///data/notes%201%23.txt"]);
            h.first.mock = true;
            tally.check("mock on shows only made-up rows, the real drop kept aside", [h.first.shelfItems === shelf, h.first.shelfItems.count, h.first.clipItems.count, shelf.count], [false, 6, 7, 1]);
            h.first.mock = false;
            tally.check("mock off shows the real drop again", [h.first.shelfItems === shelf, shelf.count, h.first.clipItems.count, shelf.get(0).title], [true, 1, 0, "notes 1#.txt"]);
            h.first.destroy();
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
