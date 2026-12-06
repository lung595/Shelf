import QtQuick
import QtTest
import qs.Common
import "ui"
import "core/Ocr.js" as Ocr

// The zooming stage (ui/Zoomable.qml) with Live Text (ui/LiveText.qml) under real touch events:
// zoomed in, one finger dragged from a word selects, the picture stays; dragged beside the
// words it moves the picture as two fingers do. A stand-in reader holds one line of words.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 400
    height: 300

    // A grey picture as wide as the stage, half as tall
    readonly property string svg: "data:image/svg+xml;charset=utf-8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='400' height='200'><rect width='400' height='200' fill='#cccccc'/></svg>")
    readonly property string tsv: [[1, 1, 0, 0, 0, 0, 0, 0, 400, 200, -1, ""], [5, 1, 1, 1, 1, 1, 20, 20, 120, 30, 96, "Hello"], [5, 1, 1, 1, 1, 2, 160, 20, 120, 30, 91, "world"]].map(r => r.join("\t")).join("\n") + "\n"

    // run/Ocr.qml's stand-in: what LiveText reads of it
    QtObject {
        id: reader

        property var target: null
        property var done: ({
                "key": "k",
                "scan": Ocr.shape(Ocr.parse(h.tsv))
            })
        property bool failed: false
        property int anchor: -1
        property int head: -1
        property int lead: 0
        property int trail: 0
        property var entities: []
        property var hits: []
        // What the picture's button and bubble read (run/Ocr.qml)
        property var entity: null
        property var codes: []
        property string chosen: ""
        property string query: ""
        property bool reading: false
        property bool shown: false
        property bool whole: false
        property bool guarded: false
        readonly property bool picked: anchor >= 0
        function stretch(fixed, moved) {
            anchor = Math.min(fixed.word, moved.word);
            head = Math.max(fixed.word, moved.word);
            return true;
        }
        function take(from, to) {
            anchor = from;
            head = to;
        }
        function selectAll() {
            anchor = 0;
            head = 1;
        }
        function clear() {
            anchor = head = -1;
        }
    }

    Zoomable {
        id: stage

        anchors.fill: parent
        moving: true
        source: h.svg
        live: reader
        liveKey: "k"
    }
    TestCase {
        id: qt

        name: "events"
        when: false
    }
    Tally {
        id: tally
    }

    function find(o, test) {
        if (test(o))
            return o;
        for (const child of o.data ?? []) {
            const hit = find(child, test);
            if (hit)
                return hit;
        }
        return null;
    }
    // One finger from (x, y), `dx` px to the right in 10 moves
    function slide(x, y, dx) {
        const s = qt.touchEvent(stage);
        s.press(0, stage, x, y).commit();
        for (let i = 1; i <= 10; i++) {
            s.move(0, stage, x + dx * i / 10, y).commit();
            qt.wait(8);
        }
        s.release(0, stage, x + dx, y).commit();
    }

    readonly property var steps: [() => {
            const t = find(stage, o => o.objectName === "liveText");
            tally.check("the picture and its words are there", [stage.photo.status === Image.Ready, t.has], [true, true]);
            stage.zoomTo(2, 0, 0, false);
            // "Hello", page (20..140, 20..50), at twice the fit
            const p = t.mapToItem(stage, 40 * t.width / 400, 35 * t.height / 200);
            const ox = stage.ox;
            h.slide(p.x, p.y, 80);
            tally.check("zoomed, a finger dragged from a word selects; the picture stays", [reader.anchor >= 0, stage.ox, stage.from, t.held], [true, ox, null, false]);
            stage.zoomTo(2, 0, 0, false);
        }, () => {
            const t = find(stage, o => o.objectName === "liveText");
            // Under the words, page (100, 80): nothing there
            const p = t.mapToItem(stage, 100 * t.width / 400, 80 * t.height / 200);
            h.slide(p.x, p.y, -80);
            tally.check("dragged beside the words, it moves the picture", stage.ox < -40, true);
        }, () => {
            const f = find(stage, o => o.objectName === "stageBack").parent;
            tally.check("…and settles inside its bounds", [stage.from, stage.ox <= f.width / 2, stage.ox >= f.width / 2 - f.width * stage.zoom], [null, true, true]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
