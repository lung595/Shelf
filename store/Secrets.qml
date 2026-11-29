import QtQuick
import "../core/Detect.js" as Detect
import "../core/Vault.js" as Vault

// Secrets held in memory only, each with an absolute deadline. The rows carry the masked text; the
// plain text sits in a private object that no role, binding, log or file ever sees, and is handed out
// only by plainOf() for a paste or a drag. One single-shot Timer aims at the nearest deadline, so
// nothing ticks while no secret is held.
Item {
    id: root

    property var service: null          // DMSService, injected
    property real otpSeconds: 60
    property real otherSeconds: 300
    property bool neverOnDisk: true
    property var loadRevision: null     // clipboard revision when the daemon loaded; null deletes nothing
    // Rows: id, type, label, masked, deadline (ms since the epoch), revealed, source
    readonly property ListModel items: ListModel {}
    readonly property alias armed: reaper.running

    property int nextId: 0

    // Private: an id is not reachable from outside this file
    QtObject {
        id: vault
        property var plain: ({})
    }

    Timer {
        id: reaper
        onTriggered: root.sweep()
    }

    // type is Detect.secret()'s type, or anything else (a password manager's copy) for the long lifetime
    function add(text, type, sourceId) {
        const source = sourceId === undefined || sourceId === null ? "" : String(sourceId);
        for (let i = 0; source !== "" && i < items.count; i++)
            if (items.get(i).source === source)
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
            revealed: false,
            source
        });
        aim();
        return id;
    }

    function plainOf(id) {
        return vault.plain[id] ?? "";
    }

    function reveal(id, on) {
        const i = indexOf(id);
        if (i >= 0)
            items.setProperty(i, "revealed", on);
    }

    // A new clipboard entry: entry is a clipboard.search row, text its full text, revision the
    // clipboardStateUpdate revision it arrived with. Moves a detected secret out of DMS's history.
    function catchEntry(entry, text, revision) {
        const hit = Detect.secret(text);
        if (!service || !hit || !Vault.shouldDelete(entry, loadRevision, revision, neverOnDisk))
            return false;
        // Kept only once DMS dropped it, so a failed delete leaves no second copy here
        service.sendRequest("clipboard.deleteEntry", { id: entry.id }, response => {
            if (!response?.error)
                root.add(text, hit.type, entry.id);
        });
        return true;
    }

    // "Not sensitive": back into DMS's history (store takes the raw text, see handleStore in the
    // backend), forgotten here only once stored so a failure loses nothing
    function notSensitive(id) {
        const text = plainOf(id);
        if (!service || text === "")
            return false;
        service.sendRequest("clipboard.store", { data: text, mimeType: "text/plain;charset=utf-8" }, response => {
            if (!response?.error)
                root.forget(id);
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
