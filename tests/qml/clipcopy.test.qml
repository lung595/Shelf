import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// Every way a file leaves for the clipboard ends in one job for scripts/clip.py, which owns the
// selection (a fake runner plays it): the Island card's Copy, Ctrl+C on a shelf row, and a text
// row still leaves as text. "Copied" is said only once the helper has the selection; a file gone
// is said so; without the helper (no python3, no data-control protocol) DMS's copyFile takes
// the file. Ctrl+C on ticked rows is keys.test.qml's, the helper's own wiring files.test.qml's.
// Made-up names only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // Every argv the fake files runner got, the helper's job, and the answer still owed
    property var ran: []
    property var job: null
    property var answer: null
    // The helper's exit code; null leaves it running
    property var code: 0

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params ?? {}));
            callback({
                "result": {}
            });
        }
        function sent(method) {
            return log.filter(s => s.startsWith(method + " "));
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        tab: "shelf"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function add(name, kind) {
        const store = daemon.store;
        store.items.insert(0, Object.assign(store.row(store.newId(), kind ?? Actions.kindOf(name), name, "/d/" + name, 1000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function ctrlC() {
        face.key({
            "key": Qt.Key_C,
            "modifiers": Qt.ControlModifier,
            "accepted": false
        });
    }
    function toasts(words) {
        return ToastService.said.filter(s => s.trim() === words).length;
    }

    readonly property var steps: [() => {
            daemon.store.runner = (argv, input, done) => done && done(0, argv[0] === "stat" ? "1000 regular file" : argv[0] === "cat" ? "made up words" : "");
            daemon.files.runner = (argv, done, input) => {
                h.ran.push(argv);
                if (argv[0] !== "python3")
                    return done(0, "");
                h.job = JSON.parse(input);
                h.code === null ? h.answer = done : done(h.code, "");
            };

            // --- the Island card of a new file: Copy ---
            h.code = null;
            daemon.newAct("copy", "/d/Desktop - 2026-12-04 13-06-16.mp4");
            tally.check("the card's Copy: one job for the helper, the recording's real path, no picture, DMS not asked", [h.ran.map(a => a.slice(0, 2)), h.ran[0][2].endsWith("/scripts/clip.py"), h.job.paths, h.job.image, h.job.offers[1].text, dms.sent("clipboard.copyFile")], [[["python3", "-I"]], true, ["/d/Desktop - 2026-12-04 13-06-16.mp4"], "", "file:///d/Desktop%20-%202026-12-04%2013-06-16.mp4\r\n", []]);
            tally.check("nothing is said before the selection is taken", toasts("Copied"), 0);
            h.answer(0, "");
            tally.check("then it is", toasts("Copied"), 1);
            h.code = 0;
            daemon.newAct("copy", "/d/Screenshot 1.png");
            tally.check("a screenshot may be offered as its picture", h.job.image, "/d/Screenshot 1.png");

            // --- Ctrl+C on a shelf row ---
            add("été #1.jpg");
            add("note.txt", "text");
        }, () => {
            face.select(1);
            h.ran = [];
            ctrlC();
            tally.check("Ctrl+C on a file: the helper, with its URI encoded and its path as it is", [h.ran.length, h.job.offers.map(o => o.text)], [1, ["copy\nfile:///d/%C3%A9t%C3%A9%20%231.jpg", "file:///d/%C3%A9t%C3%A9%20%231.jpg\r\n", "/d/été #1.jpg"]]);
            face.select(0);
            h.ran = [];
            ctrlC();
            tally.check("Ctrl+C on a text row: its words as text, never its cache file", [h.ran.length, dms.sent("clipboard.copy").slice(-1)], [0, ['clipboard.copy {"text":"made up words"}']]);

            // --- the helper cannot ---
            face.select(1);
            h.code = 5;
            const said = toasts("Copied");
            ctrlC();
            tally.check("the file is gone: said, not copied", [toasts("The file is gone"), toasts("Copied") - said, dms.sent("clipboard.copyFile")], [1, 0, []]);
            h.code = 3;
            ctrlC();
            tally.check("no data-control protocol: DMS's own copy of the file", dms.sent("clipboard.copyFile"), ['clipboard.copyFile {"filePath":"/d/été #1.jpg"}']);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
