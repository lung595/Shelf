import QtQuick
import qs.Common
import qs.Services
import "core/Actions.js" as Actions

// What a row dragged out of the face carries, with a fake DMSService and file system: a
// clipboard text leaves whole, not as its ~100-character preview; a copied picture leaves as a
// picture, never as an empty text; a link or text dropped on the shelf leaves as itself, never as
// its private cache file. The row's own handler (ui/Row.qml) hands grab() the same map as here.
// Made-up samples only. Run with tests/qml/run.sh.
Item {
    id: h

    // 500 characters whose preview keeps the first 100, as DMS's clipboard.search does
    readonly property string long: "lorem ipsum ".repeat(42).slice(0, 500)
    readonly property string link: "https://example.org/a"
    // A link as long as the preview, then words: the preview reads as a link, the text is not one
    readonly property string linkThenWords: "https://example.org/" + "a".repeat(100) + " and more words"
    // A PNG's first 4 bytes are enough: only their count is read
    readonly property string png: "iVBORw=="
    property string dropped: ""

    function entry(id, text, image) {
        return {
            "id": id,
            "preview": image ? "[[ image/png 1x1 4 B ]]" : text.slice(0, 100),
            "isImage": image === true,
            "mimeType": image ? "image/png" : "text/plain",
            "size": 4,
            "timestamp": Math.floor(Date.now() / 1000),
            "pinned": false
        };
    }
    function carrier() {
        return daemon.data.find(c => c.Drag && c.Drag.dragType === Drag.Automatic);
    }
    // The row's press, then its drag: grab() gets what ui/Row.qml hands it
    function drag(model, id) {
        const at = daemon.indexOf(model, id);
        const row = model.get(at);
        daemon.grab(model, at, row.url !== "" ? {
            "text/uri-list": row.url
        } : {
            "text/plain": row.title
        }, "");
        const mime = daemon.grabbed ? Object.assign({}, carrier().Drag.mimeData) : null;
        // Ends before lift fires, so no real drag starts offscreen
        daemon.release(Qt.IgnoreAction);
        return mime;
    }

    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var history: [h.entry(8, h.linkThenWords), h.entry(7, h.long), h.entry(6, "", true)]

        function sendRequest(method, params, callback) {
            Qt.callLater(() => callback(reply(method, params)));
        }
        function reply(method, p) {
            if (method === "clipboard.getState")
                return {
                    "result": {
                        "revision": 1
                    }
                };
            if (method === "clipboard.search")
                return {
                    "result": {
                        "entries": history,
                        "total": history.length,
                        "hasMore": false
                    }
                };
            if (method === "clipboard.getEntry")
                return {
                    "result": p.id === 6 ? {
                        "id": 6,
                        "isImage": true,
                        "mimeType": "image/png",
                        "data": h.png
                    } : {
                        "id": p.id,
                        "isImage": false,
                        "data": Actions.toBase64(p.id === 8 ? h.linkThenWords : h.long)
                    }
                };
            return {
                "result": "ok"
            };
        }
    }
    QtObject {
        id: clipboard

        function pasteEntry(entry, close) {
            close();
        }
    }
    // Made-up file system: every write works, a cache file reads back as the link
    readonly property var disk: (argv, input, done) => done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "21 regular file\n" : argv[0] === "cat" ? h.link : "")

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
        clipboard: clipboard
    }
    Item {
        id: faceStub
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.face = faceStub;
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the history is loaded", daemon.feed.rows.count, 3);
            daemon.prepare(daemon.feed.rows, daemon.indexOf(daemon.feed.rows, 8));
        }, () => {
            tally.check("a long link's preview reads as a link", daemon.feed.rows.get(daemon.indexOf(daemon.feed.rows, 8)).kind, "link");
            const mime = h.drag(daemon.feed.rows, 8);
            tally.check("a text that only starts like a link leaves as text, not as a link", mime, {
                "text/plain": h.linkThenWords
            });
            daemon.prepare(daemon.feed.rows, daemon.indexOf(daemon.feed.rows, 7));
            // The face closes: the whole text read for the drag goes with it, as the pane's does
            daemon.face = null;
            tally.check("a closed face keeps no clipboard text for a drag", daemon.outgoing, null);
            daemon.face = faceStub;
            daemon.prepare(daemon.feed.rows, daemon.indexOf(daemon.feed.rows, 7));
        }, () => {
            const mime = h.drag(daemon.feed.rows, 7);
            tally.check("a clipboard text leaves whole", (mime?.["text/plain"] ?? "").length, 500);
            // Its thumbnail is read once the row shows, as ui/Row.qml asks for it
            tally.check("a copied picture without its thumbnail yet does not leave", h.drag(daemon.feed.rows, 6), null);
            daemon.feed.request(6);
            h.dropped = daemon.store.addText(h.link);
        }, () => {
            const shot = h.drag(daemon.feed.rows, 6);
            tally.check("a copied picture leaves as its bytes, never as an empty text", [Object.keys(shot ?? {}), shot?.["image/png"]?.byteLength], [["image/png"], 4]);
            const at = daemon.store.indexOf(h.dropped);
            tally.check("the dropped link is a shelf row", daemon.store.items.get(at)?.kind, "link");
            // Pressed before its text is read: it leaves as nothing rather than as its cache file
            tally.check("a dropped link not read yet does not leave", h.drag(daemon.store.items, h.dropped), null);
            daemon.prepare(daemon.store.items, at);
            tally.check("its private file never goes to the document portal", daemon.portal, null);
        }, () => {
            const mime = h.drag(daemon.store.items, h.dropped);
            tally.check("a dropped link leaves as its text and as a link", mime, {
                "text/plain": h.link,
                "text/uri-list": h.link + "\r\n"
            });
            // The Bar's "Drag all" hand is held at its centre; a row dragged next, at its icon again
            daemon.grabStack("", Qt.point(52, 34));
            // Read at once: a point read from a property follows it
            const spot = [carrier().Drag.hotSpot.x, carrier().Drag.hotSpot.y];
            daemon.release(Qt.IgnoreAction);
            h.drag(daemon.feed.rows, 8);
            tally.check("the hand's centre is under the pointer, a row's icon after it", [spot, [carrier().Drag.hotSpot.x, carrier().Drag.hotSpot.y]], [[52, 34], [28, 28]]);
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
