import QtQuick
import qs.Common
import qs.Services
import "ui"

// A copied colour on the clipboard tab: its accent (the pane's pill and first figure, the row's
// ink) is the theme's accent slot nearest its hue, readable in each theme, while the row's swatch and the pane's
// keep the colour itself. Made-up entries only, nothing runs.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function walk(node, test, out) {
        for (const kid of Array.from(node?.children ?? [])) {
            if (test(kid))
                out.push(kid);
            walk(kid, test, out);
        }
        return out;
    }

    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []
        readonly property var history: [["made up note", 12], ["#FDB975", 11]].map(([text, id]) => ({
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

    readonly property var steps: [() => {
            daemon.tab = "clipboard";
        }, () => {
            const at = [...Array(daemon.feed.rows.count).keys()].find(i => daemon.feed.rows.get(i).kind === "color");
            const row = daemon.feed.rows.get(at);
            tally.check("a copied colour's row carries the colour itself", row?.tint, "#FDB975");
            Theme.isLightMode = true;
            const light = face.accentOf(row), lightSlot = Theme.accents.orange.onContainer;
            Theme.isLightMode = false;
            const dark = face.accentOf(row), darkSlot = Theme.accents.orange.container;
            tally.check("its accent is not the raw colour: the theme's slot nearest its hue (orange), glyph on light, fill on dark", [Qt.colorEqual(light, row.tint), Qt.colorEqual(light, lightSlot), Qt.colorEqual(dark, darkSlot)], [false, true, true]);
            face.select(at);
        }, () => {
            const chips = h.walk(face, x => x instanceof Rectangle && x.visible && Qt.colorEqual(x.color, "#FDB975"), []);
            tally.check("the row's swatch and the pane's still show the copied colour (and the middle of the pane's shades)", chips.length, 3);
        }]
    Timer {
        property int step: 0

        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
