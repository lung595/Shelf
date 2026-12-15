import QtQuick
import qs.Common
import "../core/Feed.js" as Feed

// The clipboard history as rows for the face, read from DMS's clipboard backend. It calls
// DMSService.sendRequest itself: ClipboardService's search, filter and selection are shared with
// DMS's own modal and launcher, and its write calls show toasts. Lives in the daemon, since the
// face is rebuilt on every open. A pinned entry can be given a name (F2), found by the search
// too. Write paths only send their request: the backend's next
// clipboardStateUpdate brings the change back through a refetch.
QtObject {
    id: feed

    // DMSService, injected so tests can hand a fake one
    property var service: null
    // True while the face is open: no request is sent otherwise
    property bool active: false
    property string query: ""
    // A leading is:<type> narrows the search (Feed.filter); off, the query is searched whole
    property bool typeFilters: true
    readonly property var filter: Feed.filter(query, typeFilters)
    // Rows the daemon keeps above the history (held secrets, negative ids): sync() leaves them alone
    property int top: 0
    // Entries left out of the rows (a new secret on its way out of the history); paging still counts them
    property var hides: entry => false
    // The names given to pinned entries (F2), { id: name }: the daemon loads and saves them. The
    // state file gets these and nothing of an entry's content.
    property var names: ({})

    readonly property ListModel rows: ListModel {}
    property int total: 0
    property bool hasMore: false
    property bool loading: false

    // Every error of a write path, already in the user's words
    signal failed(string reason)
    // names changed: for the daemon to save
    signal renamed

    readonly property int pageSize: 100
    property var _entries: []
    // The pinned entries a search found by their name: the backend looks through contents only
    property var _named: []
    // The query the loaded entries answer: until a new search comes back, they answer an older one
    property string _found: ""
    property int _seq: 0
    // Rows a filter on a kind keeps paging for (the backend cannot filter Shelf's kinds)
    property int _want: pageSize
    property var _revision: undefined
    property var _thumbs: Feed.queue()
    property var _text: ({
            "id": -1,
            "value": ""
        })
    // The rows their whole text showed to be notes (Feed.whole): a refresh, which reads the kind
    // from the preview again, keeps them
    property var _notes: ({})

    // clipboard.search's params, with the backend's type while a filter asks for one
    function search(params) {
        if (filter.type !== "")
            params.type = filter.type;
        return params;
    }

    function send(method, params, callback) {
        if (service)
            service.sendRequest(method, params, callback);
    }

    // The first pages again, as many as are loaded, so a refetch keeps the rows scrolled to
    function refetch() {
        if (!active || !service)
            return;
        const seq = ++_seq;
        loading = true;
        _want = pageSize;
        const q = query.trim();
        const go = () => send("clipboard.search", search({
            "query": filter.words,
            // A new search asks for the rows shown, not the entries read: a kind filter may have read the whole history
            "limit": Math.max(pageSize, Math.ceil((q === _found ? _entries.length : rows.count - top) / pageSize) * pageSize),
            "offset": 0
        }), r => {
            if (seq !== _seq)
                return;
            take(r, []);
            if (!r.error)
                _found = q;
        });
        _named = [];
        if (Object.keys(names).length === 0)
            return go();
        // While entries are named: the pinned entries, as DMS's own history asks for them. A name
        // whose entry is no longer among them goes (unpinned or deleted elsewhere), and those
        // named like the query join the rows. No pinned entry at all proves nothing: names stay.
        send("clipboard.search", {
            "query": "",
            "pinned": true,
            "limit": 5000,
            "offset": 0
        }, r => {
            if (seq !== _seq)
                return;
            const pinned = r.error ? [] : (r.result?.entries || []).filter(e => e.pinned === true);
            keep(Feed.pruned(names, pinned, pinned.length > 0));
            const ids = Feed.byName(names, filter.words);
            _named = pinned.filter(e => ids.includes(e.id) && (filter.type === "" || (filter.type === "image") === (e.isImage === true)));
            go();
        });
    }

    function keep(next) {
        if (next === names)
            return;
        names = next;
        renamed();
    }

    // The list's scroll asks for a page more of rows
    function loadMore() {
        _want = rows.count - top + pageSize;
        more();
    }

    // Ctrl+A: every entry the search finds, not only the pages scrolled to; done() once they are
    // all in rows (at once when they already are, never when the backend fails)
    function loadAll(done) {
        if (!active || !service || !hasMore)
            return done();
        const seq = _seq;
        loading = true;
        send("clipboard.search", search({
            "query": filter.words,
            "limit": Math.max(pageSize, total - _entries.length),
            "offset": _entries.length
        }), r => {
            if (seq !== _seq)
                return;
            take(r, _entries);
            if (!r.error)
                hasMore ? loadAll(done) : done();
        });
    }

    function more() {
        if (!active || !service || loading || !hasMore)
            return;
        const seq = _seq;
        loading = true;
        send("clipboard.search", search({
            "query": filter.words,
            "limit": pageSize,
            "offset": _entries.length
        }), r => {
            if (seq === _seq)
                take(r, _entries);
        });
    }

    function take(response, before) {
        loading = false;
        if (response.error)
            return;
        const result = response.result || {};
        _entries = before.concat(result.entries || []);
        total = result.total || 0;
        hasMore = result.hasMore === true;
        // An entry seen unpinned loses its name
        keep(Feed.pruned(names, _entries, false));
        refilter();
        // A kind filter: pages on until a page's worth of rows shows or the history ends
        if (filter.kind !== "" && hasMore && rows.count - top < _want)
            more();
    }

    // The loaded entries again, once hides() changed its mind (a removal held for undo)
    function refilter() {
        sync(Feed.order(_named.concat(_entries)).filter(e => !hides(e) && Feed.passes(e, filter, _notes[e.id])));
    }

    function labelOf(entry) {
        return entry.pinned === true ? names[entry.id] ?? "" : "";
    }

    // Keyed on id: a row that stays keeps its delegate and its lazy fields, others move or go
    function sync(entries) {
        entries.forEach((e, k) => {
            const i = k + top;
            let j = i;
            while (j < rows.count && rows.get(j).id !== e.id)
                j++;
            const own = {
                "label": labelOf(e)
            };
            if (_notes[e.id] === true)
                own.kind = "markdown";
            if (j === rows.count) {
                rows.insert(i, Object.assign(Feed.row(e), own));
                return;
            }
            if (j !== i)
                rows.move(j, i, 1);
            rows.set(i, Object.assign(Feed.fields(e), own));
        });
        if (rows.count > top + entries.length)
            rows.remove(top + entries.length, rows.count - top - entries.length);
    }

    function indexOf(id) {
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).id === id)
                return i;
        return -1;
    }

    // The whole text of one row (a preview holds about 100 characters). Only the last asked row
    // is kept and answered, so moving through the list drops the text left behind; every caller
    // asking for that row gets it (the pane and an action can wait at once).
    function fullText(id, callback) {
        if (id < 0)
            return callback("");
        if (_text.id === id && _text.value !== undefined)
            return callback(_text.value);
        if (_text.id === id)
            return _text.callbacks.push(callback);
        _text = {
            "id": id,
            "value": undefined,
            "callbacks": [callback]
        };
        send("clipboard.getEntry", {
            "id": id
        }, r => {
            if (_text.id !== id)
                return;
            const entry = r.result;
            _text.value = Feed.entryText(entry);
            const i = indexOf(id);
            if (i >= 0 && Feed.whole(rows.get(i).kind, _text.value) !== rows.get(i).kind) {
                _notes[id] = true;
                rows.setProperty(i, "kind", "markdown");
            }
            _text.callbacks.splice(0).forEach(f => f(_text.value));
        });
    }

    // The whole text of one row for an action (join, drag all, a text action): the one the pane
    // read already, else a request of its own, which the pane moving on or the face closing never
    // drops as it drops fullText's
    function textOf(id, callback) {
        if (id < 0)
            return callback("");
        if (_text.id === id && _text.value !== undefined)
            return callback(_text.value);
        send("clipboard.getEntry", {
            "id": id
        }, r => {
            callback(Feed.entryText(r?.result));
        });
    }

    // The small pictures of the image rows seen before, by entry id: a row shows its own at once
    // when the panel opens again, without asking DMS for the whole picture (megabytes of base64
    // read on the interface's thread, which made the opening stutter). In memory only, the 120
    // last; `smalls` moves when one is kept, for the rows' bindings.
    property var _small: ({
            "keys": [],
            "grabs": {}
        })
    property int smalls: 0

    function thumb(id) {
        return _small.grabs[id]?.url ?? "";
    }

    // grab: the row's drawn thumbnail (an ItemGrabResult, whose url lives as long as it does)
    function keepSmall(id, grab) {
        if (!grab || id in _small.grabs)
            return;
        _small.grabs[id] = grab;
        _small.keys.push(id);
        while (_small.keys.length > 120)
            delete _small.grabs[_small.keys.shift()];
        smalls++;
    }

    // A thumbnail for an image row, its src set when it comes; cancel() when the row scrolls away
    // drops it, queued or not, so pictures only stay in memory for the rows on screen
    function request(id) {
        Feed.request(_thumbs, id);
        pump();
    }

    function cancel(id) {
        Feed.cancel(_thumbs, id);
        const i = indexOf(id);
        if (i >= 0 && rows.get(i).src !== "")
            rows.setProperty(i, "src", "");
    }

    function pump() {
        Feed.take(_thumbs, 2).forEach(id => send("clipboard.getEntry", {
                "id": id
            }, r => {
                const wanted = Feed.land(_thumbs, id);
                const entry = r.result;
                const i = indexOf(id);
                if (wanted && entry && entry.isImage && i >= 0)
                    rows.setProperty(i, "src", "data:" + entry.mimeType + ";base64," + entry.data);
                pump();
            }));
    }

    // Puts the entry on the clipboard (only its text with textOnly); `then` runs once it is there
    function copy(id, then, textOnly) {
        send("clipboard.copyEntry", {
            "id": id,
            "textOnly": textOnly === true
        }, r => r.error ? failed(I18n.trFor("shelf", "Could not copy the entry")) : then && then());
    }

    // Puts a new text on the clipboard: what an action made, never written over the entry
    function put(text, then) {
        send("clipboard.copy", {
            "text": text
        }, r => r.error ? failed(I18n.trFor("shelf", "Could not copy the entry")) : then && then());
    }

    // A copied text changed in the pane's editor: the entry keeps its id, the full text read
    // for the pane is the new one at once. then: once DMS has answered, saved or not
    function edit(id, text, then) {
        if (_text.id === id)
            _text.value = text;
        send("clipboard.editEntry", {
            "id": id,
            "text": text
        }, r => {
            r.error && failed(I18n.trFor("shelf", "Could not save the entry"));
            then && then();
        });
    }

    function paste(id, then) {
        copy(id, then);
    }

    // A name for a pinned entry, the row's title from then on; a blank one takes it away. Never
    // for a secret or an entry that is not pinned (Feed.nameable)
    function name(id, text) {
        const i = indexOf(id);
        const next = Feed.named(names, id, i >= 0 && Feed.nameable(rows.get(i)) ? text : "");
        if (i >= 0)
            rows.setProperty(i, "label", next[id] ?? "");
        keep(next);
    }

    // A deleted or unpinned entry loses its name
    function remove(id) {
        send("clipboard.deleteEntry", {
            "id": id
        }, r => r.error ? failed(I18n.trFor("shelf", "Could not delete the entry")) : name(id, ""));
    }

    // The newest history entry's id, 0 for none: done(id), or failed(error) when the backend errs
    function newest(done, error) {
        send("clipboard.search", {
            "query": "",
            "limit": 1,
            "offset": 0
        }, r => r.error ? failed(error ?? I18n.trFor("shelf", "Could not clear the history")) : done(r.result?.entries?.[0]?.id ?? 0));
    }

    // The newest history entry that skip(entry) lets through, whole, as getEntry gives it: done(entry),
    // never when there is none. skip: a removal held for undo is gone to the user already.
    // shortcut: looks at the newest page only; page further if a Clear all over a long history needs it
    function latest(done, skip) {
        const error = I18n.trFor("shelf", "Could not add to the shelf");
        send("clipboard.search", {
            "query": "",
            "limit": pageSize,
            "offset": 0
        }, r => {
            if (r.error)
                return failed(error);
            const id = (r.result?.entries ?? []).find(e => !skip?.(e))?.id ?? 0;
            if (id > 0)
                send("clipboard.getEntry", {
                    "id": id
                }, g => g?.result ? done(g.result) : failed(error));
        });
    }

    // Every unpinned entry up to `floor` (an id, the newest when Clear all was pressed). Nothing newer
    // came since: DMS's clearHistory, one request, which keeps pinned entries. Else by id, in one
    // deleteEntries, so a copy made meanwhile stays: every entry asked for at once, not only the
    // loaded pages (DMS keeps 100000 at most, unless its history is set to Unlimited)
    function clear(floor) {
        const error = I18n.trFor("shelf", "Could not clear the history");
        newest(top => {
            if (top <= floor)
                return send("clipboard.clearHistory", null, r => r.error ? failed(error) : refetch());
            send("clipboard.search", {
                "query": "",
                "limit": 100000,
                "offset": 0
            }, r => r.error ? failed(error) : send("clipboard.deleteEntries", {
                "ids": (r.result?.entries ?? []).filter(e => !e.pinned && e.id <= floor).map(e => e.id)
            }, d => d.error && failed(error)));
        });
    }

    // What the palette's "Clear N matching" takes while a search is typed: the ids of the loaded
    // unpinned entries it found, none already held. The daemon holds them for undo and deletes
    // them entry by entry at commit; DMS's deleteMatching would take the unloaded ones too, but
    // cannot wait for that undo. Nothing while the search typed is not back yet: the loaded
    // entries then answer an older query (or none, the whole history).
    // shortcut: loaded pages only (100 a page); page the rest in if long searches need it
    function matching() {
        return query.trim() === "" || query.trim() !== _found ? [] : _entries.filter(e => e.pinned !== true && !hides(e) && Feed.passes(e, filter, _notes[e.id])).map(e => e.id);
    }

    function pin(id) {
        send("clipboard.pinEntry", {
            "id": id
        }, r => {
            if (!r.error)
                return;
            // error text from the backend: "maximum pinned entries reached (N)"
            const limit = /^maximum pinned entries reached \((\d+)\)/.exec(r.error);
            failed(limit ? I18n.trFor("shelf", "Maximum pinned entries reached (%1)").arg(limit[1]) : I18n.trFor("shelf", "Could not pin the entry"));
        });
    }

    function unpin(id) {
        send("clipboard.unpinEntry", {
            "id": id
        }, r => r.error ? failed(I18n.trFor("shelf", "Could not unpin the entry")) : name(id, ""));
    }

    onActiveChanged: {
        if (active)
            return refetch();
        // An answer still on its way is for a face gone: dropped (a Ctrl+A's ticks)
        ++_seq;
        loading = false;
        _thumbs.queue.concat(_thumbs.flying).forEach(id => cancel(id));
        _text = {
            "id": -1,
            "value": ""
        };
    }
    onServiceChanged: refetch()
    onQueryChanged: debounce.restart()
    // The loaded entries answer the other filter until the search comes back
    onTypeFiltersChanged: {
        _found = "";
        debounce.restart();
    }

    readonly property Timer debounce: Timer {
        interval: 150
        onTriggered: feed.refetch()
    }

    readonly property Connections updates: Connections {
        target: feed.service
        function onClipboardStateUpdate(data) {
            if (data && data.revision !== feed._revision) {
                feed._revision = data.revision;
                feed.refetch();
            }
        }
    }
}
