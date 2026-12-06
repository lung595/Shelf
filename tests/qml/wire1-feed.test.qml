import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// The clipboard tab on the real feed, with a fake DMSService and a fake ClipboardService
// handed to the daemon (never DMS's own paste): the rows come from clipboard.search, the
// pane gets the whole text, Enter pastes through the fake's pasteEntry, Shift copies only,
// Delete and Ctrl+S reach the backend, a transform puts a new text on the clipboard and leaves
// the entry alone, the panel open: the new entry is the current row with its check, and Enter
// pastes it; search and scrolling ask the backend, image rows ask for their thumbnail, and the
// shell's status counts the entries. Made-up entries only. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function entry(id, preview, more) {
        return Object.assign({
            "id": id,
            "preview": preview,
            "isImage": false,
            "mimeType": "text/plain",
            "size": preview.length,
            "timestamp": Math.floor(Date.now() / 1000) - 300,
            "pinned": false
        }, more ?? {});
    }
    // Entries the history gained during the test, newest first, on top of entries
    property var added: []
    readonly property var entries: [entry(1, "made up words for a test"), entry(2, "https://example.org/a?utm_source=x"), entry(3, "[[ image/png 2 KiB 40x30 ]]", {
            "isImage": true,
            "mimeType": "image/png"
        }), entry(4, "ls -la"), entry(5, "{\"a\": 1}")].concat(Array.from({
            "length": 95
        }, (_, i) => entry(10 + i, "filler " + i)))

    // A made-up 1×1 picture
    readonly property string png: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
    // The text of entry 1 as getEntry gives it: base64 of "made up words for a test, longer"
    readonly property string fullOne: "made up words for a test, longer"

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var pending: []
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            pending.push({
                "method": method,
                "params": params,
                "callback": callback
            });
        }
        function sent() {
            const out = log;
            log = [];
            return out;
        }
        function answer(method) {
            const i = pending.findIndex(p => p.method === method);
            if (i < 0)
                return false;
            const p = pending.splice(i, 1)[0];
            p.callback(reply(p));
            return true;
        }
        function reply(p) {
            if (p.method === "clipboard.search")
                return {
                    "result": {
                        "entries": h.added.concat(h.entries).filter(e => e.preview.includes(p.params.query)).slice(p.params.offset, p.params.offset + p.params.limit),
                        "total": 250,
                        "hasMore": true
                    }
                };
            if (p.method === "clipboard.getEntry")
                return {
                    "result": p.params.id === 3 ? {
                        "id": 3,
                        "isImage": true,
                        "mimeType": "image/png",
                        "data": h.png
                    } : {
                        "id": p.params.id,
                        "isImage": false,
                        "data": Actions.toBase64(p.params.id === 1 ? h.fullOne : "x")
                    }
                };
            return {
                "result": "ok"
            };
        }
    }

    QtObject {
        id: clipboard
        property var log: []
        function pasteEntry(entry, close) {
            log.push("pasteEntry " + JSON.stringify(entry));
            close();
        }
        function pasteClipboard(close) {
            log.push("pasteClipboard");
            close();
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        clipboard: clipboard
        tab: "clipboard"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        });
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
    function methods() {
        return dms.sent().map(s => s.split(" ")[0]);
    }

    readonly property var steps: [() => {
            const first = dms.sent();
            tally.check("the open face asks the backend for the first page", first.filter(s => s.startsWith("clipboard.search")), ['clipboard.search {"query":"","limit":100,"offset":0}']);
            // Left unanswered: no new entry is read for secrets in this test
            tally.check("the daemon reads the history's revision once, to catch new secrets", first.filter(s => !s.startsWith("clipboard.search")), ["clipboard.getState {}"]);
            dms.answer("clipboard.search");
            tally.check("the clipboard tab shows the real rows", [face.items === daemon.feed.rows, face.remote, face.items.count], [true, true, 100]);
            const ipc = find(daemon, o => o.target === "shelf" && typeof o.status === "function");
            tally.check("the shell's status counts the entries", JSON.parse(ipc.status()).entries, 250);
        }, () => {
            // The current row asked for its whole text; the image row for its thumbnail
            const asked = dms.sent();
            tally.check("the current row asks for its whole text", asked.includes('clipboard.getEntry {"id":1}'), true);
            tally.check("the image row asks for its thumbnail", asked.includes('clipboard.getEntry {"id":3}'), true);
            while (dms.answer("clipboard.getEntry")) {}
            tally.check("the pane shows the whole text", face.full, h.fullOne);
            tally.check("the image row has its picture", daemon.feed.rows.get(2).src, "data:image/png;base64," + h.png);
            tally.check("the pane's figures come from the whole text", Actions.facts(face.it, face.full).stats, [["7", "words"], ["32", "characters"]]);
            tally.check("the row says its kind and age", find(face, o => o.status && o.thumb !== undefined && o.at === 0).status(), "Text · 5 min ago");
            key(Qt.Key_Return);
            tally.check("Enter pastes through DMS's paste path", clipboard.log, ['pasteEntry {"id":1,"isImage":false}']);
            key(Qt.Key_Return, Qt.ShiftModifier);
            tally.check("Shift+Enter only copies", dms.sent(), ['clipboard.copyEntry {"id":1,"textOnly":false}']);
            dms.answer("clipboard.copyEntry");
            tally.check("copying pastes nothing", clipboard.log.length, 1);
            key(Qt.Key_S, Qt.ControlModifier);
            key(Qt.Key_Delete);
            tally.check("Ctrl+S reaches the backend; Delete waits for its undo time", dms.sent(), ['clipboard.pinEntry {"id":1}']);
            tally.check("the deleted row leaves the tab at once", daemon.feed.rows.get(0).id, 2);
            key(Qt.Key_Z, Qt.ControlModifier);
            tally.check("Ctrl+Z brings it back, current again, nothing deleted", [daemon.feed.rows.get(0).id, face.it.id, dms.sent().filter(s => !s.startsWith("clipboard.getEntry"))], [1, 1, []]);
            // Back in the list, the row asked for its whole text again
            while (dms.answer("clipboard.getEntry")) {}
            dms.pending = [];
        }, () => {
            const upper = Actions.actions("text", true).find(a => a.key === "case");
            daemon.run(daemon.feed.rows, 0, upper, "ABC");
            tally.check("a transform puts a new text on the clipboard, the entry untouched", dms.sent(), ['clipboard.copy {"text":"MADE UP WORDS FOR A TEST, LONGER"}']);
            dms.answer("clipboard.copy");
            tally.check("nothing is pasted", clipboard.log.length, 1);
            // The history gains it: DMS says so, the feed reads its first page again
            h.added = [h.entry(300, "MADE UP WORDS FOR A TEST, LONGER", {
                    "timestamp": Math.floor(Date.now() / 1000)
                })];
            dms.clipboardStateUpdate({
                "revision": 2
            });
            while (dms.answer("clipboard.search")) {}
        }, () => {
            const at = daemon.feed.indexOf(300);
            tally.check("the new entry is on top, the current row, with its check; the entry it came from stays", [at, face.it?.id, daemon.feed.rows.get(at).done, daemon.feed.rows.get(at).ok, daemon.feed.indexOf(1) >= 0], [0, 300, "Copied", true, true]);
            dms.sent();
            key(Qt.Key_Return);
            tally.check("Enter then pastes it", clipboard.log[1], 'pasteEntry {"id":300,"isImage":false}');
            const plain = Actions.actions("text", true).find(a => a.key === "plain");
            daemon.run(daemon.feed.rows, daemon.feed.indexOf(1), plain, "");
            tally.check("plain text copies the entry's text only", dms.sent().filter(s => !s.startsWith("clipboard.getEntry")), ['clipboard.copyEntry {"id":1,"textOnly":true}']);
            dms.answer("clipboard.copyEntry");
            tally.check("then pastes it, a real paste", clipboard.log[2], "pasteClipboard");
            dms.pending = [];
            const json = daemon.feed.indexOf(5);
            face.show(json);
        }, () => {
            dms.sent();
            while (dms.answer("clipboard.getEntry")) {}
            const minify = Actions.actions("json", true).find(a => a.key === "minify");
            daemon.run(daemon.feed.rows, daemon.feed.indexOf(5), minify, "");
            tally.check("a text that cannot take the transform sends nothing", methods(), []);
            face.search.text = "fill";
        }, () => {
            tally.check("the check goes again", daemon.feed.rows.get(daemon.feed.indexOf(300)).done, "");
            tally.check("search goes to the backend after its pause", dms.sent().filter(s => s.startsWith("clipboard.search")), ['clipboard.search {"query":"fill","limit":100,"offset":0}']);
            dms.answer("clipboard.search");
            tally.check("rows are the backend's answer, not filtered again", face.items.count, 95);
            const list = find(face, o => o.model === daemon.feed.rows && o.contentY !== undefined);
            list.contentY = list.contentHeight - list.height;
        }, () => {
            tally.check("scrolling near the end loads the next page", dms.sent().filter(s => s.startsWith("clipboard.search")), ['clipboard.search {"query":"fill","limit":100,"offset":95}']);
            daemon.mock = true;
            tally.check("mock on: the made-up rows, the feed asleep", [face.items.count, face.remote, daemon.feed.active], [9, false, false]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
