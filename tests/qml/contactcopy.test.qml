import QtQuick
import qs.Common
import qs.Services
import "ui"

// A click on the contact card's address, with a fake DMSService and ClipboardService: the entry
// goes back on the clipboard whole, copy only, and the face stays; no toast while the face shows,
// the row says Copied and the card's tip too; Ctrl+C says it the same way. With no face to say
// it, or when the copy closes the panel, the toast does. Made-up addresses only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
    }
    // Every item under `item` that `test` keeps
    function walk(item, test, into) {
        for (const child of item.children) {
            if (test(child))
                into.push(child);
            walk(child, test, into);
        }
        return into;
    }
    function find(name) {
        return walk(face, o => o.objectName === name && o.visible, [])[0] ?? null;
    }
    function tip() {
        const layer = h.find("contactCopy").parent;
        return Array.from(layer.resources).concat(Array.from(layer.children)).find(o => o.objectName === "contactTip");
    }
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []
        readonly property var history: [["jimmy-gb.lam@example.org", 13], ["made up note", 12]].map(([text, id]) => ({
                    "id": id,
                    "preview": text,
                    "isImage": false,
                    "mimeType": "text/plain",
                    "size": text.length,
                    "timestamp": Math.floor(Date.now() / 1000) - 300,
                    "pinned": false
                }))

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            if (method === "clipboard.getState")
                return callback({
                    "result": {
                        "revision": 1
                    }
                });
            if (method === "clipboard.search")
                return callback({
                    "result": {
                        "entries": history,
                        "total": history.length,
                        "hasMore": false
                    }
                });
            callback({
                "result": "ok"
            });
        }
    }
    QtObject {
        id: clipboard

        function pasteEntry(entry, close) {
            close();
        }
        function pasteClipboard(close) {
            close();
        }
    }
    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
        clipboard: clipboard
    }
    ShelfFace {
        id: face

        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    property int toasts: 0
    property int closed: 0
    readonly property var steps: [() => daemon.tab = "clipboard", () => {
            face.select(0);
        }, () => {
            const area = h.find("contactCopy");
            tally.check("an address on the clipboard tab: its card, a hand over the address, a tip that says what a click does", [face.it.kind, area !== null, area?.cursorShape === Qt.PointingHandCursor, h.tip()?.text], ["email", true, true, "Click to copy"]);
            dms.log = [];
            h.toasts = ToastService.shown;
            h.closed = PopoutService.closed;
            area.clicked(null);
        }, () => {
            tally.check("a click copies that entry back, copy only, and the face stays", [h.sent("clipboard.copyEntry"), PopoutService.closed - h.closed], [['clipboard.copyEntry {"id":13,"textOnly":false}'], 0]);
            tally.check("no toast while the face shows: its row says it, and the card's tip", [ToastService.shown - h.toasts, daemon.copied.ids, daemon.copied.model === daemon.feed.rows, h.walk(face, o => o.copiedNow === true, []).length, h.tip().text], [0, [13], true, 1, "Copied"]);
            const n = daemon.copied.n;
            face.key({
                "key": Qt.Key_C,
                "modifiers": Qt.ControlModifier,
                "accepted": false
            });
            tally.check("Ctrl+C on the row says it the same way", [h.sent("clipboard.copyEntry").length, daemon.copied.n - n, ToastService.shown - h.toasts], [2, 1, 0]);
            // No face shows (the daemon's own count): nothing could say it but a toast
            const faces = daemon.faces;
            daemon.faces = [];
            daemon.paste(daemon.feed.rows, 0, true, true);
            daemon.faces = faces;
            tally.check("no face to say it: the toast does", [ToastService.shown - h.toasts, ToastService.said.slice(-1)[0].trim()], [1, "Copied"]);
            h.toasts = ToastService.shown;
            daemon.paste(daemon.feed.rows, 0, true, false);
            tally.check("a copy that closes the panel (Shift+Enter) keeps its toast", [ToastService.shown - h.toasts, PopoutService.closed - h.closed], [1, 1]);
        }]

    Timer {
        property int step: 0

        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
