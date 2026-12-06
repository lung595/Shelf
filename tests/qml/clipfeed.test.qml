import QtQuick
import "store"
import "core/Feed.js" as Feed

// store/ClipFeed.qml against a fake DMSService that records every request and answers with
// made-up entries: paging, refetch on a new revision, pinned first, the debounced search, the
// thumbnail throttle, the lazy full text and the write paths, each sending only its own request.
// Run with tests/qml/run.sh.
Item {
    id: h

    // 250 made-up entries, newest first; 7 and 180 are pinned, every tenth is an image
    function entry(id) {
        const image = id % 10 === 0;
        return {
            "id": id,
            "hash": 0,
            "isImage": image,
            "mimeType": image ? "image/png" : "text/plain",
            "pinned": id === 7 || id === 180,
            "preview": image ? "[[ image 1 KiB png 4x3 ]]" : "note " + id,
            "size": 6,
            "timestamp": 1000 - id
        };
    }
    property var entries: Array.from({
        "length": 250
    }, (_, i) => entry(i + 1))

    QtObject {
        id: fake
        signal clipboardStateUpdate(var data)
        property var log: []
        property var pending: []
        function sendRequest(method, params, callback) {
            log.push({
                "method": method,
                "params": params
            });
            pending.push({
                "method": method,
                "params": params,
                "callback": callback
            });
        }
        // The methods and params sent since the last call, then forgotten
        function sent() {
            const out = log.map(r => r.method + " " + JSON.stringify(r.params));
            log = [];
            return out;
        }
        // Answers the oldest pending request of a method
        function answer(method, response) {
            const i = pending.findIndex(p => p.method === method);
            const p = pending.splice(i, 1)[0];
            p.callback(response ?? reply(p));
        }
        function reply(p) {
            if (p.method === "clipboard.search") {
                const hits = h.entries.filter(e => e.preview.includes(p.params.query));
                return {
                    "result": {
                        "entries": hits.slice(p.params.offset, p.params.offset + p.params.limit),
                        "total": hits.length,
                        "hasMore": p.params.offset + p.params.limit < hits.length
                    }
                };
            }
            if (p.method === "clipboard.getEntry") {
                const e = h.entries.find(x => x.id === p.params.id);
                // "héllo" as UTF-8 for texts, two made-up bytes for images
                return {
                    "result": e ? Object.assign({
                        "data": e.isImage ? "aGk=" : "aMOpbGxv"
                    }, e) : null
                };
            }
            return {
                "result": "ok"
            };
        }
    }

    ClipFeed {
        id: feed
        service: fake
        onFailed: reason => h.failures.push(reason)
    }
    property var failures: []
    property var texts: []

    function ids(from, n) {
        const out = [];
        for (let i = from; i < Math.min(from + n, feed.rows.count); i++)
            out.push(feed.rows.get(i).id);
        return out;
    }
    function search(query, limit, offset) {
        return "clipboard.search " + JSON.stringify({
            "query": query,
            "limit": limit,
            "offset": offset
        });
    }
    function getEntry(id) {
        return "clipboard.getEntry " + JSON.stringify({
            "id": id
        });
    }

    Tally {
        id: tally
    }

    // Each step runs, then waits past the 150 ms debounce
    readonly property var steps: [() => {
            tally.check("inactive: nothing sent", fake.sent(), []);
            fake.clipboardStateUpdate({
                "revision": 1
            });
            tally.check("inactive: a new revision sends nothing", fake.sent(), []);
            feed.active = true;
            tally.check("opening asks for the first page", fake.sent(), [search("", 100, 0)]);
            fake.answer("clipboard.search");
            tally.check("first page: 100 rows of 250, more to load", [feed.rows.count, feed.total, feed.hasMore], [100, 250, true]);
            tally.check("pinned first, then the backend's order", ids(0, 4), [7, 1, 2, 3]);
            const r = feed.rows.get(0);
            tally.check("a text row in the shelf's shape", [r.kind, r.title, r.plain, r.pinned, r.src, r.size], ["text", "note 7", "note 7", true, "", "6 B"]);
            const img = feed.rows.get(feed.indexOf(10));
            tally.check("an image row", [img.id, img.kind, img.title, img.pixels, img.size], [10, "image", "", "4×3", "1 KiB"]);
            feed.loadMore();
            feed.loadMore();
            tally.check("more: one request for the next page, none while it loads", fake.sent(), [search("", 100, 100)]);
            fake.answer("clipboard.search");
            tally.check("200 rows, the pinned one of page two moved up", [feed.rows.count, ids(0, 3)], [200, [7, 180, 1]]);
        }, () => {
            // A thumbnail kept across the refetch, to check rows are kept, not rebuilt
            feed.rows.setProperty(feed.indexOf(1), "src", "kept");
            // A row the daemon keeps above the history (a held secret), out of the feed's reach
            feed.rows.insert(0, Feed.row({ "id": -1, "preview": "held" }));
            feed.top = 1;
            h.entries = [entry(251)].concat(h.entries.filter(e => e.id !== 2));
            fake.clipboardStateUpdate({
                "revision": 2
            });
            fake.clipboardStateUpdate({
                "revision": 2
            });
            tally.check("a new revision refetches the loaded pages once", fake.sent(), [search("", 200, 0)]);
            fake.answer("clipboard.search");
            tally.check("the new entry comes in under the top row, the removed one goes", [ids(0, 5), feed.indexOf(2), feed.rows.count], [[-1, 7, 180, 251, 1], -1, 201]);
            tally.check("a row that stays keeps its lazy fields", feed.rows.get(feed.indexOf(1)).src, "kept");
            feed.rows.remove(0);
            feed.top = 0;
            feed.query = "note 1";
            feed.query = "note 12";
            tally.check("typing sends nothing at once", fake.sent(), []);
            tally.check("Clear N matching: nothing while the search is not back, the loaded rows answer no query", feed.matching(), []);
        }, () => {
            tally.check("150 ms later: one search for the last query", fake.sent(), [search("note 12", 200, 0)]);
            fake.answer("clipboard.search");
            tally.check("the rows follow the search", ids(0, 20), [12, 121, 122, 123, 124, 125, 126, 127, 128, 129]);
            feed.hides = e => e.id === 121;
            tally.check("Clear N matching takes the loaded entries found, not one held", feed.matching(), [12, 122, 123, 124, 125, 126, 127, 128, 129]);
            feed.hides = e => false;
            feed.query = "";
            tally.check("no search typed: nothing matches", feed.matching(), []);
            feed.query = "";
        }, () => {
            fake.sent();
            fake.answer("clipboard.search");
            const before = feed.smalls;
            feed.keepSmall(10, {
                "url": "grab://10"
            });
            feed.keepSmall(10, {
                "url": "grab://again"
            });
            tally.check("a row's small picture is kept once, for the next opening; none for a row never drawn", [feed.thumb(10), feed.thumb(11), feed.smalls - before], ["grab://10", "", 1]);
            for (let n = 1000; n < 1125; n++)
                feed.keepSmall(n, {
                    "url": "grab://" + n
                });
            tally.check("the 120 last only", [feed.thumb(10), feed.thumb(1004), feed.thumb(1005), feed.thumb(1124)], ["", "", "grab://1005", "grab://1124"]);
            [10, 20, 30, 40, 50].forEach(id => feed.request(id));
            tally.check("five thumbnails asked: two sent", fake.sent(), [getEntry(10), getEntry(20)]);
            feed.cancel(30);
            feed.cancel(20);
            fake.answer("clipboard.getEntry");
            tally.check("an answer frees a slot for the next uncancelled one", fake.sent(), [getEntry(40)]);
            tally.check("the answered row shows its picture", feed.rows.get(feed.indexOf(10)).src, "data:image/png;base64,aGk=");
            fake.answer("clipboard.getEntry");
            tally.check("a cancelled answer is dropped", [feed.rows.get(feed.indexOf(20)).src, fake.sent()], ["", [getEntry(50)]]);
            feed.cancel(10);
            tally.check("cancelling a shown row frees its picture", feed.rows.get(feed.indexOf(10)).src, "");
            fake.answer("clipboard.getEntry");
            fake.answer("clipboard.getEntry");
            tally.check("nothing left to send", [fake.sent(), fake.pending.length], [[], 0]);
        }, () => {
            feed.fullText(1, t => h.texts.push("1:" + t));
            feed.fullText(3, t => h.texts.push("3:" + t));
            tally.check("full text: one getEntry per row asked", fake.sent(), [getEntry(1), getEntry(3)]);
            fake.answer("clipboard.getEntry");
            fake.answer("clipboard.getEntry");
            tally.check("only the last asked row is answered, decoded", h.texts, ["3:héllo"]);
            feed.fullText(3, t => h.texts.push("again:" + t));
            tally.check("the current row's text is cached", [fake.sent(), h.texts[1]], [[], "again:héllo"]);
            feed.fullText(999, t => h.texts.push("gone:" + t));
            fake.answer("clipboard.getEntry");
            tally.check("an unknown id gives an empty text", [fake.sent(), h.texts[2]], [[getEntry(999)], "gone:"]);
            feed.fullText(-1, t => h.texts.push("top:" + t));
            tally.check("a top row has no entry: empty at once, no request", [fake.sent(), h.texts[3]], [[], "top:"]);
            // An action's text has its own request: the pane asking for another row never drops it
            feed.textOf(1, t => h.texts.push("own:" + t));
            feed.fullText(3, t => h.texts.push("pane:" + t));
            feed.fullText(5, t => h.texts.push("pane:" + t));
            fake.answer("clipboard.getEntry");
            tally.check("an action's text arrives while the pane moves on", h.texts.slice(4), ["own:héllo"]);
            fake.answer("clipboard.getEntry");
            fake.answer("clipboard.getEntry");
            fake.sent();
            feed.textOf(5, t => h.texts.push("cached:" + t));
            tally.check("the text the pane read already comes at once, no request", [fake.sent(), h.texts[h.texts.length - 1].startsWith("cached:")], [[], true]);
            // A preview is one line, too little to tell a note by: its whole text makes the row one, a refresh keeps it
            const shown = ids(0, feed.rows.count).filter(id => id % 10 !== 0 && id !== 5).slice(0, 2);
            const kinds = () => shown.map(id => feed.rows.get(feed.indexOf(id))?.kind);
            const was = kinds();
            feed.fullText(shown[0], t => h.texts.push("note:" + feed.rows.get(feed.indexOf(shown[0])).kind));
            fake.answer("clipboard.getEntry", {
                "result": Object.assign({}, h.entry(shown[0]), {
                    "data": "# Notes\n\nWe moved the **release** to Friday.\n- review the guide"
                })
            });
            feed.refilter();
            tally.check("a row whose whole text is Markdown turns a note before the pane hears of it, and stays one", [was, h.texts[h.texts.length - 1], kinds()], [["text", "text"], "note:markdown", ["markdown", "text"]]);
            fake.sent();
        }, () => {
            let pasted = 0;
            feed.paste(4, () => pasted++);
            feed.copy(5);
            feed.remove(6);
            feed.pin(8);
            feed.unpin(7);
            tally.check("each write path sends its own request only", fake.sent().map(s => s.split(" ")[0]), ["clipboard.copyEntry", "clipboard.copyEntry", "clipboard.deleteEntry", "clipboard.pinEntry", "clipboard.unpinEntry"]);
            fake.answer("clipboard.copyEntry");
            fake.answer("clipboard.copyEntry");
            tally.check("paste hands back once the entry is copied", pasted, 1);
            fake.answer("clipboard.deleteEntry", {
                "error": "boom"
            });
            fake.answer("clipboard.pinEntry", {
                "error": "maximum pinned entries reached (25)"
            });
            fake.answer("clipboard.unpinEntry");
            tally.check("errors come out in the user's words", h.failures, ["Could not delete the entry", "Maximum pinned entries reached (25)"]);
            tally.check("a write path refetches nothing by itself", fake.sent(), []);
            feed.active = false;
            fake.clipboardStateUpdate({
                "revision": 3
            });
            feed.query = "x";
        }, () => {
            tally.check("closed: no request at all", fake.sent(), []);
            feed.query = "";
            feed.active = true;
        }, () => {
            // The first page again, whatever the reopening and the emptied search asked
            while (fake.pending.some(p => p.method === "clipboard.search"))
                fake.answer("clipboard.search");
            fake.sent();
            // Ctrl+A: the rest of the history in one request, then done
            let all = false;
            feed.loadAll(() => all = true);
            tally.check("loadAll: the rest at once, from where the pages stopped", [fake.sent(), all], [[search("", 150, 100)], false]);
            fake.answer("clipboard.search");
            tally.check("every row in, then done", [feed.rows.count, feed.hasMore, all], [250, false, true]);
            feed.loadAll(() => all = "again");
            tally.check("nothing more to load: done at once, nothing sent", [fake.sent(), all], [[], "again"]);
            feed.active = false;
            feed.active = true;
        }, () => {
            // Opened again on its first page only
            while (fake.pending.some(p => p.method === "clipboard.search"))
                fake.answer("clipboard.search", {
                    "result": {
                        "entries": h.entries.slice(0, 100),
                        "total": 250,
                        "hasMore": true
                    }
                });
            fake.sent();
            let all = false;
            feed.loadAll(() => all = true);
            // The face closed before the rest came: its Ctrl+A ticks nothing
            feed.active = false;
            fake.answer("clipboard.search");
            tally.check("closed before the rest came: done never runs", all, false);
        }]

    Timer {
        property int step: 0
        interval: 200
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
