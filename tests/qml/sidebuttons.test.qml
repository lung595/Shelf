import QtQuick
import qs.Common

// takesSideButtons, which the swipeBack plugin reads to swipe where no app has the keyboard:
// true while the face is open, in Shelf's own window or on an Island's clipboard sheet, false
// once closed or while the Island shows another activity; the IPC status' "open" says the same.
// Run with tests/qml/run.sh.
Item {
    id: h

    width: 1920
    height: 1080

    Component {
        id: stock

        Item {}
    }
    // DMS's clipboard services, as far as the daemon checks them (as island.test.qml)
    ShelfDaemon {
        id: daemon

        mock: false
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            function sendRequest(method, params, callback) {}
        }
        clipboard: QtObject {
            function pasteEntry(entry, done) {}
        }
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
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

    Tally {
        id: tally
    }

    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = kid !== node && find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }
    // [takesSideButtons, status' open, status' window]
    function seen() {
        const s = JSON.parse(find(daemon, o => o.target === "shelf" && typeof o.status === "function").status());
        return [daemon.takesSideButtons, s.open, s.window];
    }

    readonly property var steps: [() => {
            IslandHostRegistry.hosts = {
                "a": {
                    "surface": surface,
                    "islandController": ctl
                }
            };
            tally.check("the Island is taken", daemon.taken.length, 1);
            tally.check("closed: nothing takes the side buttons", h.seen(), [false, false, false]);
            // Before any window: the binding must have seen the Island join taken
            ctl.expanded = true;
            ctl.activeActivity = "clipboard";
            tally.check("first open on the Island, no window before: takes them", h.seen(), [true, true, false]);
            ctl.expanded = false;
            tally.check("first close: gives them back", h.seen(), [false, false, false]);
            daemon.shelfWindow.openOn(null);
        }, () => {
            tally.check("its own window open: takes them", h.seen(), [true, true, true]);
            daemon.shelfWindow.close();
        }, () => {
            tally.check("the window closed: gives them back", h.seen(), [false, false, false]);
            ctl.expanded = true;
            ctl.activeActivity = "clipboard";
            tally.check("the Island's clipboard sheet open: takes them", h.seen(), [true, true, false]);
            ctl.activeActivity = "powermenu";
            tally.check("the Island open on another activity: not Shelf's", h.seen(), [false, false, false]);
            ctl.activeActivity = "clipboard";
            ctl.expanded = false;
            tally.check("the Island collapsed: gives them back", h.seen(), [false, false, false]);
        }]

    Timer {
        property int step: 0

        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
