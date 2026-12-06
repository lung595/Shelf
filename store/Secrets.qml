import QtQuick
import Quickshell.Wayland
import "../core/Detect.js" as Detect
import "../core/Feed.js" as Feed
import "../core/Vault.js" as Vault

// Secrets held in memory only, each with an absolute deadline. The rows carry the masked text; the
// plain text sits in a private object that no role, binding, log or file ever sees, and is handed out
// only by plainOf() for a paste or a drag. One single-shot Timer aims at the nearest deadline, so
// nothing ticks while no secret is held. Once follow() ran it reads each new history entry once.
Item {
    id: root

    property var service: null          // DMSService, injected
    property real otpSeconds: 60
    property real otherSeconds: 300
    property bool neverOnDisk: true
    // Whether a Detect.secret() type is still caught (the Secrets settings); all of them by default
    property var detects: type => true
    // App ids whose copies leave DMS's history unheld (the Secrets settings); none by default
    property var ignoreApps: []
    property var loadRevision: null     // clipboard revision when the daemon loaded; null deletes nothing
    // Rows: id, type, label, masked, deadline and added (ms since the epoch), revealed, source,
    // from (the name of the app it was copied in, "" when not known)
    readonly property ListModel items: ListModel {}
    readonly property alias armed: reaper.running

    property int nextId: 0
    // A secret is short: a bigger entry is never read
    readonly property int maxBytes: 65536
    // A pasted secret lives at least this long, so the history entry its paste makes is still known
    readonly property int pasteGraceMs: 5000

    // Set by follow(): the newest history entry seen; nothing at or below it is ever deleted
    property var _floor: null
    property bool _following: false
    // New history entries check() is reading or deleting, by id: true, or "app" for an ignored app's copy
    property var _pending: ({})

    // An entry claims() hid stays in the history after all: the feed shows it again
    signal released()

    // Private: an id is not reachable from outside this file
    QtObject {
        id: vault
        property var plain: ({})
        // Texts the user called not sensitive: stored back into the history, never caught again
        property var trusted: ({})
    }

    Timer {
        id: reaper
        onTriggered: root.sweep()
    }

    Connections {
        target: root._following ? root.service : null
        function onClipboardStateUpdate(data) {
            root.check(data?.revision);
        }
    }

    // DMS's socket can come up after the plugin, or come back after a backend restart: follow
    // again then. A test's fake service has no isConnected.
    Connections {
        target: root.service
        ignoreUnknownSignals: true
        function onIsConnectedChanged() {
            if (root.service.isConnected)
                root.follow();
        }
    }

    // type is Detect.secret()'s type, or anything else (a password manager's copy) for the long lifetime.
    // app: the id of the app it was copied in (focused()), none when that is not known
    function add(text, type, sourceId, app) {
        const source = sourceId === undefined || sourceId === null ? "" : String(sourceId);
        // Held once: by its history entry, or by its text (a held secret pasted back comes back as a new entry)
        for (let i = 0; i < items.count; i++)
            if ((source !== "" && items.get(i).source === source) || vault.plain[items.get(i).id] === text)
                return items.get(i).id;
        const id = "s" + nextId++;
        const hit = Detect.secret(text);
        vault.plain[id] = text;
        items.append({
            id,
            type,
            label: hit ? hit.label : "Password",
            masked: Detect.mask(text, type),
            deadline: Date.now() + (type === "otp" ? otpSeconds : otherSeconds) * 1000,
            added: Date.now(),
            revealed: false,
            source,
            from: Vault.appName(app)
        });
        aim();
        return id;
    }

    // A text with no history entry behind it: a password manager's copy (app: where it was
    // copied), a secret dropped on the shelf
    function hold(text, app) {
        const hit = Detect.secret(text);
        return add(text, hit ? hit.type : "password", undefined, app);
    }

    // Detect.secret()'s hit on text, or null when its detector is switched off
    function detected(text) {
        const hit = Detect.secret(text);
        return hit && detects(hit.type) ? hit : null;
    }

    function plainOf(id) {
        return vault.plain[id] ?? "";
    }

    // Whether a held secret's text holds a search's words, case aside; only the answer leaves here
    function matches(id, query) {
        const words = query.trim().toLowerCase();
        return words === "" || plainOf(id).toLowerCase().includes(words);
    }

    // The plain text for a paste, which comes back as a new history entry. A password has no
    // pattern: only heldAs() knows it, so the secret must outlive the round trip to DMS.
    function pasteOf(id) {
        const i = indexOf(id);
        if (i >= 0 && items.get(i).deadline < Date.now() + pasteGraceMs) {
            items.setProperty(i, "deadline", Date.now() + pasteGraceMs);
            aim();
        }
        return plainOf(id);
    }

    function reveal(id, on) {
        const i = indexOf(id);
        if (i >= 0)
            items.setProperty(i, "revealed", on);
    }

    // A new clipboard entry: entry is a clipboard.search row, text its full text, revision the
    // clipboardStateUpdate revision it arrived with. Moves a detected secret out of DMS's history.
    // A held secret's echo (its own paste or copy) leaves even with Never on disk off: a password
    // manager's copy was never in the history, and must not end up there through Shelf.
    function catchEntry(entry, text, revision, app) {
        const held = vault.trusted[text] ? null : heldAs(text);
        const hit = vault.trusted[text] ? null : detected(text) ?? held;
        if (!service || !hit || !Vault.shouldDelete(entry, loadRevision, revision, neverOnDisk || held !== null))
            return false;
        // Kept only once DMS dropped it, so a failed delete leaves no second copy here
        service.sendRequest("clipboard.deleteEntry", { id: entry.id }, response => {
            if (!response?.error)
                root.add(text, hit.type, entry.id, app);
            root.settle(entry, !response?.error);
        });
        return true;
    }

    // Whether this history entry is on its way out, judged on its preview: one check() has not read
    // yet, or is still reading or deleting. The feed leaves it out, so a new secret is never painted
    // in the clear before it is held and masked
    function claims(entry) {
        if (!_following || !entry || !(_pending[entry.id] || entry.id > _floor))
            return false;
        if (entry.pinned === false && (_pending[entry.id] === "app" || entry.id > _floor && ignoring() && !vault.trusted[entry.preview ?? ""]))
            return true;
        const text = entry.preview ?? "";
        return !entry.isImage && entry.pinned === false && !(entry.size > maxBytes) && !vault.trusted[text]
            && (heldAs(text) !== null || neverOnDisk && detected(text) !== null);
    }

    // check() is done with an entry; one claims() hid and that stays in the history is shown again
    function settle(entry, gone) {
        const hidden = claims(entry);
        delete _pending[entry.id];
        if (hidden && !gone)
            released();
    }

    // A held secret pasted back is a new entry that no pattern may know (a password): it leaves too
    function heldAs(text) {
        for (let i = 0; i < items.count; i++)
            if (vault.plain[items.get(i).id] === text)
                return { "type": items.get(i).type };
        return null;
    }

    // The focused window's app id, "" for none. shortcut: the focused window stands in for the
    // copying app, so a copy made in the background is judged by whatever has the focus
    function focused() {
        return String(ToplevelManager.activeToplevel?.appId ?? "");
    }

    // Whether that app is in Ignore copies from
    function ignoring() {
        const app = focused().toLowerCase();
        return app !== "" && ignoreApps.some(a => String(a).toLowerCase() === app);
    }

    // From now on, new history entries are caught. The revision and the newest entry at this moment
    // mark what was there at load
    function follow() {
        if (!service)
            return;
        service.sendRequest("clipboard.getState", {}, response => {
            const revision = response?.result?.revision;
            if (typeof revision !== "number")
                return;
            service.sendRequest("clipboard.search", { "query": "", "limit": 1, "offset": 0 }, found => {
                if (found?.error)
                    return;
                root._floor = found?.result?.entries?.[0]?.id ?? 0;
                root.loadRevision = revision;
                root._following = true;
            });
        });
    }

    // A history change: each entry newer than any seen is read once, oldest first, and caught when secret.
    // shortcut: more than 5 copies between two updates leave the older ones unread, fine for a person copying
    function check(revision) {
        if (!_following || typeof revision !== "number")
            return;
        // The backend restarted and counts from 0 again: what its history holds now is the new floor
        if (revision < loadRevision)
            return follow();
        if (revision === loadRevision)
            return;
        // Judged when DMS announced the copy, before focus can move on
        const ignored = ignoring();
        const app = focused();
        service.sendRequest("clipboard.search", { "query": "", "limit": 5, "offset": 0 }, found => {
            const fresh = (found?.result?.entries ?? []).filter(e => e.id > root._floor).reverse();
            for (const e of fresh) {
                root._floor = Math.max(root._floor, e.id);
                // An ignored app's copy leaves, read or not, and nothing is held; not a text put back by Not sensitive
                if (ignored && !vault.trusted[e.preview ?? ""] && Vault.shouldDelete(e, root.loadRevision, revision, true)) {
                    root._pending[e.id] = "app";
                    root.service.sendRequest("clipboard.deleteEntry", { id: e.id }, response => root.settle(e, !response?.error));
                    continue;
                }
                if (e.isImage || e.pinned !== false || e.size > root.maxBytes)
                    continue;
                root._pending[e.id] = true;
                root.service.sendRequest("clipboard.getEntry", { "id": e.id }, full => {
                    if (typeof full?.result?.data !== "string" || !root.catchEntry(e, Feed.decodeText(full.result.data), revision, app))
                        root.settle(e, false);
                });
            }
        });
    }

    // "Not sensitive": back into DMS's history (store takes the raw text, see handleStore in the
    // backend), forgotten here only once stored so a failure loses nothing. Trusted before the request,
    // since the new entry's update can come before the answer
    function notSensitive(id) {
        const text = plainOf(id);
        if (!service || text === "")
            return false;
        vault.trusted[text] = true;
        service.sendRequest("clipboard.store", { data: text, mimeType: "text/plain;charset=utf-8" }, response => {
            if (response?.error)
                delete vault.trusted[text];
            else
                root.forget(id);
        });
        return true;
    }

    // The row menu's "Mark sensitive" on a history entry: held like a caught one, once DMS dropped
    // it, and no longer trusted if it was marked not sensitive before. then(ok) after DMS answered
    function markSensitive(entryId, text, then) {
        if (!service || text === "")
            return false;
        delete vault.trusted[text];
        service.sendRequest("clipboard.deleteEntry", { id: entryId }, response => {
            const hit = Detect.secret(text);
            if (!response?.error)
                root.add(text, hit ? hit.type : "password", entryId);
            then?.(!response?.error);
        });
        return true;
    }

    function forget(id) {
        const i = indexOf(id);
        if (i >= 0)
            items.remove(i);
        delete vault.plain[id];
        aim();
    }

    // Session end. Also safe to call at any time
    function clear() {
        items.clear();
        vault.plain = {};
        vault.trusted = {};
        aim();
    }

    // Drops what is past its deadline; the face calls it on open too, since a Timer runs late after suspend
    function sweep() {
        const now = Date.now();
        for (let i = items.count - 1; i >= 0; i--)
            if (items.get(i).deadline <= now)
                forget(items.get(i).id);
        aim();
    }

    function aim() {
        let next = Infinity;
        for (let i = 0; i < items.count; i++)
            next = Math.min(next, items.get(i).deadline);
        reaper.stop();
        if (next < Infinity) {
            reaper.interval = Math.max(1, next - Date.now());
            reaper.start();
        }
    }

    function indexOf(id) {
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return i;
        return -1;
    }
}
