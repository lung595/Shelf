import QtQuick
import qs.Common
import qs.Services

// Shelf's jobs as live activities on DMS's Island: one per kind of work, never one per file,
// with a generic title (no file name: the Island keeps entries in memory and lists them over
// IPC), the mean progress, a count, and Cancel. A kind's source is set by the daemon:
// { "summary": () => null when idle, or { "title", "count", "progress" (0..1, -1 unknown),
// "subtitle"? }, "cancel": () => void, "failedSince": ms => how many failed since then,
// "click"?: () => a method of `dms ipc call shelf` with no argument a click runs, "" for the
// Island's own (the activity's live view) }. The
// daemon pokes it when work starts; then one 500 ms Timer publishes, and runs only while an
// activity shows. Nothing is published in private mode.
QtObject {
    id: root

    // kind -> its source, as above
    property var sources: ({})
    // Private mode: publish nothing, and take back what shows
    property bool hidden: false
    // kind -> the last summary published, while it shows; when each kind began
    property var shown: ({})
    property var since: ({})
    readonly property var icons: ({
            "transfer": "cloud_sync",
            "convert": "autorenew",
            "device": "usb",
            "engine": "translate",
            "install": "download"
        })

    function publish() {
        if (hidden)
            return clear();
        const next = {};
        for (const kind in sources) {
            const s = sources[kind].summary();
            if (!s || s.count <= 0)
                continue;
            next[kind] = Object.assign({}, s, {
                "subtitle": s.subtitle ?? (s.count > 1 ? I18n.trFor("shelf", "%1 running").arg(s.count) : ""),
                "value": s.progress >= 0 ? Math.round(s.progress * 100) + " %" : ""
            });
            const click = sources[kind].click?.() ?? "";
            if (!shown[kind])
                since = Object.assign({}, since, { [kind]: Date.now() });
            IslandActivityService.publish("shelf", kind, {
                "title": s.title,
                "subtitle": next[kind].subtitle,
                "value": next[kind].value,
                "icon": icons[kind],
                "iconAnimation": "spin",
                "progress": s.progress,
                "persistent": true,
                "announce": !shown[kind],
                "clickTarget": click ? "shelf" : "",
                "clickMethod": click,
                "actions": sources[kind].cancel ? [{ "id": "cancel", "label": I18n.trFor("shelf", "Cancel"), "role": "destructive" }] : []
            });
        }
        // A kind that ended: its activity goes, and a short word says how it ended
        for (const kind in shown) {
            if (next[kind])
                continue;
            IslandActivityService.remove("shelf", kind);
            const failed = (sources[kind]?.failedSince?.(since[kind]) ?? 0) > 0;
            IslandActivityService.publish("shelf", kind + "-end", {
                "title": shown[kind].title,
                "subtitle": failed ? I18n.trFor("shelf", "Failed") : I18n.trFor("shelf", "Done"),
                "icon": failed ? "error" : "check_circle",
                "severity": failed ? "error" : "",
                "duration": 5000
            });
        }
        share(next);
    }
    function clear() {
        for (const kind in shown)
            IslandActivityService.remove("shelf", kind);
        share({});
    }
    // The launcher's cards (ShelfLauncher.qml) read the same, through DMS's shared variables,
    // set only when they changed (every plugin's reader is told); the launcher is asked to
    // rebuild only when a kind comes or goes
    property string sharedJobs: "[]"
    function share(next) {
        const changed = Object.keys(next).join() !== Object.keys(shown).join();
        shown = next;
        const jobs = Object.keys(next).map(kind => ({
                    "kind": kind,
                    "title": next[kind].title,
                    "subtitle": next[kind].subtitle,
                    "value": next[kind].value,
                    "progress": next[kind].progress,
                    "icon": icons[kind],
                    "cancel": sources[kind].cancel !== undefined
                }));
        const said = JSON.stringify(jobs);
        if (said !== sharedJobs) {
            sharedJobs = said;
            PluginService.setGlobalVar("shelf", "jobs", jobs);
        }
        if (changed)
            PluginService.requestLauncherUpdate("shelf");
    }

    // Work started somewhere: shown at once, then the Timer follows it
    function poke() {
        publish();
    }

    onHiddenChanged: publish()

    readonly property Timer tick: Timer {
        interval: 500
        repeat: true
        running: Object.keys(root.shown).length > 0 && !root.hidden
        onTriggered: root.publish()
    }

    readonly property Connections actions: Connections {
        target: IslandActivityService

        function onActionInvoked(source, id, action) {
            if (source === "shelf" && action === "cancel")
                root.sources[id]?.cancel?.();
        }
    }
}
