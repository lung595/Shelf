pragma Singleton
import QtQuick

// Stands in for DMS 2.2's IslandActivityService offscreen: what a plugin calls (publish, remove,
// clearSource), the action signal, and what the tests read back. Every publish is kept in
// `log`; `entries` holds the latest of each (source, id), as DMS's does.
QtObject {
    id: service

    property var entries: []
    property var log: []
    property bool islandAvailable: true
    property bool activitiesAvailable: true

    signal actionInvoked(string source, string id, string action)

    function publish(source, id, payload) {
        if (!payload || !payload.title)
            return false;
        const entry = Object.assign({ "source": source, "id": id, "persistent": payload.persistent === true || payload.duration === 0 }, payload);
        log = log.concat([entry]);
        entries = entries.filter(e => e.source !== source || e.id !== id).concat([entry]);
        return true;
    }
    function remove(source, id) {
        const before = entries.length;
        entries = entries.filter(e => e.source !== source || e.id !== id);
        return entries.length !== before;
    }
    function clearSource(source) {
        entries = entries.filter(e => e.source !== source);
    }
    // For the tests: a click on an activity's action
    function invoke(source, id, action) {
        actionInvoked(source, id, action);
    }
    function reset() {
        entries = [];
        log = [];
    }
}
