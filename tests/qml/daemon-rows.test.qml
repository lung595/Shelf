import QtQuick
import qs.Common
import qs.Services
import "ui"

// The lot 0 review fixes of the daemon: a reloaded shelf knows its own face, an Island
// without DMS's clipboard services is left alone, Mod+V arms the watchdog, a drag starts
// after the row's handler returns and follows its row by id, the tick runs without a face
// and stops when idle, the portal job starts once per row and goes on request, and the
// face still reaches its controller when it is unparented before it goes.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var d: null
    property var face: null
    property var fake: null

    Component {
        id: bare

        ShelfDaemon {
            mock: false
        }
    }
    Component {
        id: served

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
    Component {
        id: made

        ShelfDaemon {
            mock: true
        }
    }
    Component {
        id: faceC

        ShelfFace {}
    }
    Component {
        id: stock

        Item {}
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
        property bool keyboardYielded: true
        property bool ready: true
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
        function markVisualsReady(id) {
            ready = true;
        }
        function setVisualsReady(id, on) {
            ready = on;
        }
    }

    readonly property var island: ({
            "surface": surface,
            "islandController": ctl
        })
    readonly property var slow: ({
            "icon": "bolt",
            "label": "Convert",
            "run": "Converting",
            "done": "Converted",
            "ok": true
        })

    function timer(o, prop) {
        return o.data.find(c => c[prop] !== undefined && c.triggeredOnStart !== undefined);
    }
    function carrier(o) {
        return o.data.find(c => c.Drag && c.Drag.dragType === Drag.Automatic);
    }

    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            h.d = bare.createObject(h);
            tally.check("a reloaded shelf's face url is still its own", [h.d.ours({
                    "url": "file:///p/shelf/ShelfDaemon.qml?revision=3"
                }), h.d.ours({
                    "url": "file:///p/x/Other.qml?revision=3"
                })], [true, false]);
            IslandHostRegistry.hosts = {
                "a": h.island
            };
            tally.check("no clipboard services: the Island keeps DMS's face", [h.d.taken.length, h.d.incompatible, content.clipboardExpandedComponent === stock], [0, 1, true]);
            h.d.destroy();
        }, () => {
            h.d = served.createObject(h);
            tally.check("with the services the Island is taken", h.d.taken.length, 1);
            // Mod+V: DMS asks the Island itself, the shelf only sees the revision move
            ctl.destinationState.clipboard.pending = true;
            ctl.destinationRevision++;
            tally.check("a pending sheet from DMS's own path arms the watchdog", timer(h.d, "misses").running, true);
            ctl.destinationState.clipboard.pending = false;
            h.d.destroy();
        }, () => {
            tally.check("the last daemon gave the face back", content.clipboardExpandedComponent === stock, true);
            IslandHostRegistry.hosts = {};
            h.d = made.createObject(h);
            const rows = h.d.shelfItems;
            const id = rows.get(2).id;
            tally.check("rows have distinct ids", new Set([0, 1, 2, 3, 4, 5].map(i => rows.get(i).id)).size, 6);
            h.d.grab(rows, 2, {
                "text/plain": "x"
            }, "");
            tally.check("the drag waits for the row's handler to return", [carrier(h.d).Drag.active, h.d.grabbed.id], [false, id]);
            rows.insert(0, h.d.item({
                "title": "pushed in"
            }));
            // Ends before lift fires: lift then starts nothing
            h.d.release(Qt.CopyAction);
            tally.check("release marks the grabbed row, not the one at its old index", [rows.get(3).id, rows.get(3).done, rows.get(2).done], [id, "Dropped", ""]);
            // A press without a drag: the portal job is kept once per row, then goes
            h.fake = Qt.createQmlObject("import QtQml\nQtObject { property bool running: true }", h);
            h.d.portal = h.fake;
            h.d.portalFor = "file:///tmp/a";
            rows.setProperty(1, "url", "file:///tmp/a");
            h.d.prepare(rows, 1);
            tally.check("the same row again keeps its portal job", h.d.portal === h.fake, true);
            // Its key died with it: a fresh job replaces it
            h.fake.running = false;
            h.d.prepare(rows, 1);
            tally.check("a job that ended on its own is not reused", [h.d.portal !== null, h.d.portal !== h.fake, h.d.portalFor], [true, true, "file:///tmp/a"]);
            h.d.unprepare();
            tally.check("unprepare ends the job", [h.d.portal, h.d.portalFor, h.d.portalKey], [null, "", ""]);
        }, () => {
            tally.check("lift started no drag after the release", carrier(h.d).Drag.active, false);
            h.d.destroy();
            // The tick without any face: an action still ends
            h.d = bare.createObject(h);
            h.d.accept({
                "text": "hello",
                "hasText": true
            });
            tally.check("no work, no tick", h.d.working, false);
            h.d.run(h.d.dropped, 0, h.slow, "");
            tally.check("an action starts the tick", h.d.working, true);
        }, () => {}, () => {}, () => {}, () => {}, () => {
            tally.check("the action ended with no face open", [h.d.dropped.get(0).op, h.d.dropped.get(0).done], ["", "Converted"]);
            tally.check("the tick stopped with nothing left", h.d.working, false);
            h.d.destroy();
            // A face unparented before it goes, as the Loader does, still tells its controller
            h.d = made.createObject(h);
            ctl.keyboardYielded = true;
            h.face = faceC.createObject(content, {
                "daemon": h.d,
                "width": 650,
                "height": 550
            });
            tally.check("the face knows its controller", h.face.held === ctl, true);
            h.face.parent = null;
            h.face.destroy();
        }, () => {
            tally.check("the face gave the keyboard back and its visuals", [ctl.keyboardYielded, ctl.ready, h.d.face], [false, false, null]);
            h.d.destroy();
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
