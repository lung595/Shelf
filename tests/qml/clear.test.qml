import QtQuick
import "store"
import "ui"

// Clearing a tab: the header's sweep needs two presses and folds back on a tab
// switch; the shelf keeps its pinned rows, and the clipboard feed sends DMS's
// clearHistory (which keeps pinned entries) when nothing was copied since the press,
// else deletes entry by entry up to the newest of then. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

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

    QtObject {
        id: fake
        signal clipboardStateUpdate(var data)
        property var log: []
        // The newest entry's id, answered to the one-entry search clear() starts with
        property int top: 4
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            if (method === "clipboard.search" && params.limit === 1)
                callback({
                    "result": {
                        "entries": [{
                                "id": top
                            }]
                    }
                });
        }
    }
    ClipFeed {
        id: feed
        service: fake
    }

    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const hit = find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }
    readonly property Item sweep: find(face, "sweep")

    readonly property var steps: [() => {
            const rows = daemon.shelfItems.count;
            daemon.shelfItems.setProperty(1, "pinned", true);
            tally.check("the sweep shows on the shelf tab", sweep.visible, true);
            sweep.children[0].clicked();
            tally.check("one press only arms it", [sweep.armed, daemon.shelfItems.count], [true, rows]);
            daemon.tab = "clipboard";
            tally.check("a tab switch disarms it", sweep.armed, false);
            daemon.tab = "shelf";
            sweep.children[0].clicked();
            sweep.children[1].clicked();
            tally.check("the second press keeps only the pinned shelf row", [sweep.armed, daemon.shelfItems.count, daemon.shelfItems.get(0).pinned], [false, 1, true]);
            daemon.tab = "clipboard";
        }, () => {
            const rows = daemon.clipItems.count;
            tally.check("made-up rows to clear", rows > 0, true);
            tally.check("the sweep shows on the clipboard tab", sweep.visible, true);
            sweep.children[0].clicked();
            tally.check("one press only arms it", [sweep.armed, daemon.clipItems.count], [true, rows]);
            sweep.children[1].clicked();
            tally.check("the second press clears and disarms", [sweep.armed, daemon.clipItems.count], [false, 0]);
            tally.check("nothing left, no sweep", sweep.visible, false);
            const newest = 'clipboard.search {"query":"","limit":1,"offset":0}';
            feed.clear(4);
            tally.check("nothing copied since: the feed sends clearHistory only", fake.log, [newest, "clipboard.clearHistory null"]);
            fake.log = [];
            fake.top = 6;
            feed._entries = [{
                    "id": 3
                }, {
                    "id": 4,
                    "pinned": true
                }, {
                    "id": 5
                }, {
                    "id": 6
                }];
            feed.clear(4);
            tally.check("a copy since: only the unpinned entries up to then go, one by one", fake.log, [newest, 'clipboard.deleteEntry {"id":3}']);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
