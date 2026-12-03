import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// A removal waits 5 s for Ctrl+Z, on the real store and feed with a fake DMSService: a shelf
// row leaves the list at once, its cache file stays until the time is over, Ctrl+Z or a click on
// the hint puts it back in its place; a history entry is hidden, nothing reaches DMS before the
// end, its pin comes back with it; Clear all holds every unpinned entry, then sends clearHistory;
// a held secret goes and comes back masked, its text never painted. The foot: the undo hint
// comes over the stack's bar, the batch field's line hides every hint, a pinned entry offers F2.
// Made-up samples only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string token: "ghp_" + "Uv4".repeat(12)
    property string textId: ""
    property string fileId: ""
    property var written: ({})
    // Every command the store ran, as text
    property var ran: []

    function entry(id, text, more) {
        return Object.assign({
            "id": id,
            "preview": text,
            "isImage": false,
            "mimeType": "text/plain",
            "size": text.length,
            "timestamp": Math.floor(Date.now() / 1000) - 300,
            "pinned": false
        }, more ?? {});
    }
    function writes() {
        return dms.log.filter(s => !s.startsWith("clipboard.search") && !s.startsWith("clipboard.getEntry") && !s.startsWith("clipboard.getState"));
    }
    // The rows' own erases: not the places' previews the store's sweep clears at load
    function erased() {
        return h.ran.filter(s => s.startsWith("rm ") && !s.endsWith("/preview/place"));
    }
    function ids(model) {
        return Array.from({
            "length": model.count
        }, (_, i) => model.get(i).id);
    }
    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        });
    }
    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function shown() {
        return walk(face, c => c.text !== undefined && c.visible && typeof c.text === "string", []).map(c => c.text);
    }

    // Answers on the next turn, as the socket does; the history is newest first
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property int revision: 5
        property var history: [h.entry(4, "made up pinned words", {
                "pinned": true
            }), h.entry(3, "made up older words")]
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            Qt.callLater(() => callback(reply(method, params)));
        }
        function reply(method, p) {
            if (method === "clipboard.getState")
                return {
                    "result": {
                        "revision": revision
                    }
                };
            if (method === "clipboard.search")
                return {
                    "result": {
                        "entries": history.slice(p.offset, p.offset + p.limit),
                        "total": history.length,
                        "hasMore": false
                    }
                };
            if (method === "clipboard.getEntry")
                return {
                    "result": {
                        "id": p.id,
                        "isImage": false,
                        "data": Actions.toBase64(history.find(e => e.id === p.id)?.preview ?? "")
                    }
                };
            // DMS announces the change, as after any write
            if (method === "clipboard.deleteEntry") {
                history = history.filter(e => e.id !== p.id);
                Qt.callLater(() => clipboardStateUpdate({
                        "revision": ++revision
                    }));
            }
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
        function pasteClipboard(close) {
            close();
        }
    }
    QtObject {
        id: plugins

        property var state: ({})

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            state[key] = value;
        }
    }
    // Made-up file system: every path is a 2 KiB file inside the cache, every command works and
    // is logged; a text written into the cache reads back
    readonly property var disk: (argv, input, done) => {
        h.ran.push(argv.join(" "));
        if (argv[0] === "sh" && input !== null)
            h.written[argv[2] + "/" + argv[3]] = input;
        const out = argv[0] === "realpath" ? argv.slice(3).join("\n") : argv[0] === "stat" ? "2048 regular file\n" : argv[0] === "cat" ? h.written[argv[2]] ?? "" : "";
        done(0, out);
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
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.pluginService = plugins;
            h.fileId = daemon.accept({
                "urls": ["file:///data/disk.iso"]
            })[0];
            h.textId = daemon.accept({
                "text": "made up words to keep",
                "hasText": true
            })[0];
        }, () => {
            tally.check("two shelf rows, the dropped text in the cache", [h.ids(daemon.shelfItems), daemon.shelfItems.get(0).path.startsWith(daemon.store.cacheRoot + "/")], [[h.textId, h.fileId], true]);
            face.show(0);
            h.key(Qt.Key_Delete);
            tally.check("Delete: the row leaves the shelf at once", h.ids(daemon.shelfItems), [h.fileId]);
            tally.check("its cache file stays for now", h.erased(), []);
            tally.check("the hint line offers the undo", [face.undoing, h.shown().includes("Removed ·"), h.shown().includes("undo")], [true, true, true]);
            h.key(Qt.Key_Z, Qt.ControlModifier);
            tally.check("Ctrl+Z puts it back in its place, current again", [h.ids(daemon.shelfItems), face.it?.id, daemon.undo], [[h.textId, h.fileId], h.textId, null]);
            h.key(Qt.Key_Delete);
            h.walk(face, c => c.objectName === "undo", [])[0].clicked(null);
            tally.check("a click on the hint does too", h.ids(daemon.shelfItems), [h.textId, h.fileId]);
            daemon.tick(h.textId);
            daemon.tick(h.fileId);
        }, () => {
            tally.check("two ticks: the stack's bar has the foot, no hint", [h.shown().includes("help"), h.shown().includes("Removed ·")], [false, false]);
            face.show(0);
            h.key(Qt.Key_Delete);
        }, () => {
            tally.check("a removal while ticked: its undo comes over the bar", [face.undoing, h.shown().includes("Removed ·")], [true, true]);
            // F2 on two other files while the removal still waits (Delete took every ticked row)
            daemon.ticks = daemon.accept({
                "urls": ["file:///data/disk2.iso", "file:///data/disk3.iso"]
            });
            h.key(Qt.Key_F2);
        }, () => {
            tally.check("the batch field's own line: none of the face's hints, the undo's either", [face.undoing, face.batching, h.shown().includes("help"), h.shown().includes("Removed ·")], [true, true, false, false]);
            h.key(Qt.Key_Escape);
            daemon.ticks = [];
            h.key(Qt.Key_Z, Qt.ControlModifier);
            // The third file goes again: the steps after count two rows
            daemon.remove(daemon.shelfItems, h.ids(daemon.shelfItems).findIndex(id => id !== h.textId && id !== h.fileId));
            daemon.commit();
            face.show(0);
            h.key(Qt.Key_Delete);
            daemon.commit();
        }, () => {
            tally.check("time over: the cache file goes, through the store's delete, only inside the cache", [h.erased().length > 0, h.erased().every(s => s.startsWith("rm -rf -- " + daemon.store.cacheRoot + "/"))], [true, true]);
            tally.check("nothing left to undo", [daemon.undo, face.undoing], [null, false]);
            // The clipboard tab: the history arrives
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the history's two entries", h.ids(daemon.feed.rows), [4, 3]);
            face.show(0);
            tally.check("on a pinned entry the hints offer F2 to name it", [h.shown().includes("name"), h.shown().includes("expand")], [true, false]);
            dms.log = [];
            h.key(Qt.Key_Delete);
            tally.check("Delete on the history: the entry hides, DMS hears nothing yet", [h.ids(daemon.feed.rows), h.writes()], [[3], []]);
            h.key(Qt.Key_Z, Qt.ControlModifier);
            tally.check("Ctrl+Z: the entry is back, still pinned, nothing sent", [h.ids(daemon.feed.rows), daemon.feed.rows.get(0).pinned, h.writes()], [[4, 3], true, []]);
            face.show(1);
            h.key(Qt.Key_Delete);
            face.show(0);
            h.key(Qt.Key_Delete);
            tally.check("a second Delete ends the first removal's wait", h.writes(), ['clipboard.deleteEntry {"id":3}']);
            daemon.commit();
            tally.check("time over: deleteEntry", h.writes(), ['clipboard.deleteEntry {"id":3}', 'clipboard.deleteEntry {"id":4}']);
            dms.history = [h.entry(6, "made up newer words"), h.entry(5, "made up pinned words", {
                    "pinned": true
                })];
            daemon.feed.refetch();
        }, () => {
            tally.check("the history after the backend's answer, pinned first", h.ids(daemon.feed.rows), [5, 6]);
            dms.log = [];
            daemon.clearTab();
        }, () => {
            tally.check("Clear all asks for the newest entry first", dms.log[0], 'clipboard.search {"query":"","limit":1,"offset":0}');
            tally.check("and hides the unpinned entries, nothing cleared yet", [h.ids(daemon.feed.rows), h.writes(), face.undoing], [[5], [], true]);
            h.key(Qt.Key_Z, Qt.ControlModifier);
            tally.check("Ctrl+Z after Clear all: every entry back", h.ids(daemon.feed.rows), [5, 6]);
            daemon.clearTab();
        }, () => {
            daemon.commit();
        }, () => {
            tally.check("time over: one clearHistory, as nothing was copied since", h.writes(), ["clipboard.clearHistory null"]);
            // A secret copied: held on top of the tab, masked
            dms.history.unshift(h.entry(9, h.token));
            dms.clipboardStateUpdate({
                "revision": ++dms.revision
            });
        }, () => {
            tally.check("the secret is held on top", [daemon.feed.top, daemon.feed.rows.get(0).id], [1, -1]);
            face.show(0);
            h.key(Qt.Key_Delete);
            tally.check("removed, it leaves the tab, still held for undo", [daemon.feed.top, daemon.secrets.items.count], [0, 1]);
            h.key(Qt.Key_Z, Qt.ControlModifier);
            tally.check("back on top, masked", [daemon.feed.top, daemon.feed.rows.get(0).id, daemon.feed.rows.get(0).plain === h.token], [1, -1, false]);
            h.key(Qt.Key_Delete);
            tally.check("the undo hint never shows the secret", h.shown().some(t => t.includes(h.token) || t.includes("Uv4Uv4")), false);
            daemon.commit();
            tally.check("time over: the secret is forgotten", [daemon.feed.top, daemon.secrets.items.count], [0, 0]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
