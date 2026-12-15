import QtQuick
import "store"

// The clipboard search's leading is:<type> (Feed.filter) through store/ClipFeed.qml, against a
// fake DMSService that honours the backend's "type": a type DMS knows goes in the request, a
// Shelf kind pages on until enough rows match, an unknown name and the switch off leave the
// query whole. Run with tests/qml/run.sh typefilter.
Item {
    id: h

    // 300 made-up entries, newest first: every third an image, every fiftieth a link
    property var entries: Array.from({
        "length": 300
    }, (_, i) => {
        const id = i + 1;
        const image = id % 3 === 0;
        return {
            "id": id,
            "isImage": image,
            "mimeType": image ? "image/png" : "text/plain",
            "pinned": false,
            "preview": image ? "[[ image 1 KiB png 4x3 ]]" : id % 50 === 0 ? "https://example.org/" + id : "note " + id,
            "size": 6,
            "timestamp": 1000 - id
        };
    })

    QtObject {
        id: fake
        signal clipboardStateUpdate(var data)
        property var log: []
        property var pending: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            pending.push({
                "params": params,
                "callback": callback
            });
        }
        function sent() {
            const out = log;
            log = [];
            return out;
        }
        // Answers the oldest pending search
        function reply() {
            const p = pending.shift();
            const q = p.params;
            const hits = h.entries.filter(e => e.preview.includes(q.query) && (!q.type || q.type === (e.isImage ? "image" : "text")));
            p.callback({
                "result": {
                    "entries": hits.slice(q.offset, q.offset + q.limit),
                    "total": hits.length,
                    "hasMore": q.offset + q.limit < hits.length
                }
            });
        }
    }

    ClipFeed {
        id: feed
        service: fake
    }

    function search(query, limit, offset, type) {
        const p = {
            "query": query,
            "limit": limit,
            "offset": offset
        };
        if (type)
            p.type = type;
        return "clipboard.search " + JSON.stringify(p);
    }
    function kinds() {
        const out = new Set();
        for (let i = 0; i < feed.rows.count; i++)
            out.add(feed.rows.get(i).kind);
        return Array.from(out);
    }

    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            feed.active = true;
            fake.reply();
            fake.sent();
            feed.query = "is:image";
            tally.check("the filter as Head's pill reads it", [feed.filter.type, feed.filter.words, feed.filter.label], ["image", "", "Image"]);
        }, () => {
            tally.check("is:image: the backend's type, the token left out of the words", fake.sent(), [search("", 100, 0, "image")]);
            fake.reply();
            tally.check("images only, paged by the backend", [feed.rows.count, kinds(), feed.hasMore], [100, ["image"], false]);
            tally.check("Clear N matching takes the images found", feed.matching().length, 100);
            feed.query = "is:link";
        }, () => {
            tally.check("is:link: no type DMS knows, the whole history asked", fake.sent(), [search("", 100, 0)]);
            fake.reply();
            tally.check("two links in the first page: the next one is asked at once", [feed.rows.count, fake.sent()], [2, [search("", 100, 100)]]);
            fake.reply();
            fake.reply();
            tally.check("pages on until the history ends, links only", [fake.sent(), feed.rows.count, kinds(), feed.hasMore], [[search("", 100, 200)], 4, ["link"], false]);
            feed.typeFilters = false;
        }, () => {
            tally.check("switch off: the query is searched whole", fake.sent(), [search("is:link", 100, 0)]);
            fake.reply();
            tally.check("nothing holds is:link", feed.rows.count, 0);
            feed.typeFilters = true;
        }, () => {
            while (fake.pending.length > 0)
                fake.reply();
            tally.check("switch on again: is:link pages back in", feed.rows.count, 4);
            fake.sent();
            feed.query = "is:nope note 1";
        }, () => {
            tally.check("an unknown name: the query whole, no pill", [fake.sent(), feed.filter.label], [[search("is:nope note 1", 100, 0)], ""]);
            fake.reply();
            feed.query = "note 1";
        }, () => {
            tally.check("a plain word: as before", fake.sent(), [search("note 1", 100, 0)]);
        }]

    Timer {
        property int step: 0
        // Well past the feed's 150 ms debounce: a step that pages three replies runs long enough
        // that a tighter tick lands before the search it waits for
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
