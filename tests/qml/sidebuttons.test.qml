import QtQuick
import QtTest
import qs.Common
import "ui"

// takesSideButtons, which the swipeBack plugin reads to swipe where no app has the keyboard:
// true while the face is open, in Shelf's own window or on an Island's clipboard sheet, false
// once closed or while the Island shows another activity; the IPC status' "open" says the same.
// Then the face's own use of them: with a preview wide, back narrows it; forward widens again
// the one just narrowed (by back, Esc, Space, ←, its back arrow) only while its row is still the
// current one, and opens nothing else; the list that comes back under a still pointer does not
// choose the row there. Made-up shelf rows, nothing runs.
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
    TestEvent {
        id: mouse
    }

    Component {
        id: faceMaker

        ShelfFace {
            width: 650
            height: 550
        }
    }
    property var face: null
    function add(name) {
        const store = daemon.store;
        store.items.insert(0, Object.assign(store.row(store.newId(), "file", name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function key(k) {
        h.face.key({
            "key": k,
            "modifiers": Qt.NoModifier,
            "accepted": false
        });
    }
    // The pointer moved onto the row at `at`, dy px off its middle
    function point(at, dy) {
        const r = h.find(h.face, o => o.entry !== undefined && o.at === at && o.ticked !== undefined);
        const p = r.mapToItem(h, r.width * 0.6, r.height / 2 + dy);
        mouse.mouseMove(h, p.x, p.y, 0, Qt.NoButton, Qt.NoModifier);
    }
    // [wide, forward would widen it again]
    function wide() {
        return [h.face.previewing, h.face.reopens];
    }

    // Each node once: data holds the children again, so a walk without `seen` doubles at every
    // level and never ends on the window's deep tree
    function find(node, test, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return null;
        seen.add(node);
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = find(kid, test, seen);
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
            daemon.store.runner = (argv, input, done) => done && done(0, argv[0] === "stat" ? "1000 regular file" : "");
            ["a.txt", "b.txt", "c.txt"].forEach(h.add);
            daemon.tab = "shelf";
            h.face = faceMaker.createObject(h, {
                "daemon": daemon
            });
        }, () => {
            const face = h.face;
            face.select(0);
            face.sideButton(true);
            tally.check("no preview ever widened: forward opens none", h.wide(), [false, false]);
            h.key(Qt.Key_Space);
            tally.check("Space widens the preview", h.wide(), [true, false]);
            const area = h.find(face, o => o.acceptedButtons === (Qt.BackButton | Qt.ForwardButton));
            tally.check("the side buttons are taken while it is wide, on the shelf with no place left", area.enabled, true);
            face.sideButton(true);
            tally.check("forward while it is wide does nothing", h.wide(), [true, false]);
            face.sideButton(false);
            tally.check("back narrows it", h.wide(), [false, true]);
            face.sideButton(true);
            tally.check("forward widens it again on the same row", h.wide(), [true, false]);
            for (const [how, close] of [["Esc", () => h.key(Qt.Key_Escape)], ["Space", () => h.key(Qt.Key_Space)], ["←", () => h.key(Qt.Key_Left)], ["the back arrow", () => h.find(face, o => o.iconName === "arrow_back" && o.visible).clicked()]]) {
                close();
                tally.check("narrowed by " + how + ": forward would widen it again", h.wide(), [false, true]);
                face.sideButton(true);
                tally.check("…and does", h.wide(), [true, false]);
            }
            face.sideButton(false);
            face.select(1);
            tally.check("another row chosen: forgotten, and the side buttons go through again", [h.wide(), h.find(face, o => o.acceptedButtons === (Qt.BackButton | Qt.ForwardButton)).enabled], [[false, false], false]);
            face.sideButton(true);
            tally.check("forward opens no other row's preview", h.wide(), [false, false]);
            face.select(0);
            face.sideButton(true);
            tally.check("nor the first one's again once the selection left it", h.wide(), [false, false]);
            h.key(Qt.Key_Right);
            face.sideButton(false);
            daemon.tab = "clipboard";
            tally.check("another tab forgets it too", h.wide(), [false, false]);
            daemon.tab = "shelf";
            // A real pointer rests on the last row; the keys then choose the first and widen it
            h.point(2, -3);
            h.point(2, 0);
        }, () => {
            const face = h.face;
            tally.check("the pointer at rest on a row chooses it", face.it.title, "a.txt");
            h.key(Qt.Key_Up);
            h.key(Qt.Key_Up);
            h.key(Qt.Key_Space);
        }, () => {
            h.face.sideButton(false);
        }, () => {
            tally.check("narrowed, the list comes back under the still pointer: its row is no choice, forward still widens the first", [h.face.it.title, h.wide()], ["c.txt", [false, true]]);
            // The compositor sends the still pointer back a fraction off (fractional scaling)
            const at = h.face.stillAt;
            h.face.rest(2, Qt.point(at.x + 0.4, at.y - 0.3));
        }, () => {
            tally.check("a fraction of a pixel off is the same still pointer: still no choice", h.face.it.title, "c.txt");
            h.point(1, 0);
        }, () => {
            tally.check("the pointer moves onto another row: it is chosen, forward forgets, the still point too", [h.face.it.title, h.wide(), h.face.stillAt], ["b.txt", [false, false], null]);
            h.face.destroy();
        }]

    Timer {
        property int step: 0

        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
