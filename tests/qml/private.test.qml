import QtQuick
import qs.Common
import qs.Services

// Private mode wired in the daemon, with a fake DMSService and plugin state: a pause Shelf left
// on (a crash) is lifted on load, and again once DMS connects when it was not yet; private mode
// pauses DMS's history with its own "disabled" setting and notes that the pause is Shelf's before
// asking; its end, from the command line or at its deadline, lifts it; a pause the user set is
// never lifted; a refused pause says so and leaves nothing noted; status reports it.
// Run with tests/qml/run.sh.
Item {
    id: h

    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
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

    // DMS's clipboard config, as a crash left it: paused
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property bool isConnected: true
        property bool disabled: true
        property bool refuse: false
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            Qt.callLater(() => callback && callback(reply(method, params)));
        }
        function reply(method, p) {
            if (!isConnected)
                return {
                    "error": "not connected to DMS socket"
                };
            if (method === "clipboard.getConfig")
                return {
                    "result": {
                        "disabled": disabled,
                        "maxHistory": 100
                    }
                };
            if (method === "clipboard.setConfig") {
                if (refuse)
                    return {
                        "error": "read-only config"
                    };
                disabled = p.disabled;
            }
            if (method === "clipboard.search")
                return {
                    "result": {
                        "entries": [],
                        "total": 0,
                        "hasMore": false
                    }
                };
            return {
                "result": {
                    "revision": 1
                }
            };
        }
    }
    QtObject {
        id: plugins

        property var state: ({
                "privateOurs": true
            })

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            state[key] = value;
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
    }
    Tally {
        id: tally
    }

    // The daemon's IpcHandler, found once it is built
    property var ipc: null
    property int mark: 0

    readonly property var steps: [() => {
            h.ipc = h.find(daemon, o => o.target === "shelf" && typeof o.queue === "function");
            daemon.pluginService = plugins;
        }, () => {
            tally.check("on load, a pause Shelf left on is lifted", [dms.disabled, plugins.state.privateOurs, daemon.pausedByUs], [false, false, false]);
            tally.check("private mode off at load", [daemon.privateOn, JSON.parse(h.ipc.status())["private"]], [false, false]);
            dms.log = [];
            tally.check("on from the command line", h.ipc["private"]("on"), "SHELF_OK");
        }, () => {
            tally.check("DMS's config read, then its history paused", dms.log.filter(s => s.startsWith("clipboard.getConfig") || s.startsWith("clipboard.setConfig")), ["clipboard.getConfig null", 'clipboard.setConfig {"disabled":true}']);
            tally.check("on, the pause noted as Shelf's", [daemon.privateOn, dms.disabled, plugins.state.privateOurs], [true, true, true]);
            const status = JSON.parse(h.ipc.status());
            tally.check("status: on, 10 min left", [status["private"], status.privateMinutes, daemon.privateMinutes], [true, 10, 10]);
            tally.check("off from the command line", h.ipc["private"]("off"), "SHELF_OK");
        }, () => {
            tally.check("off: the history records again, the note goes", [daemon.privateOn, dms.disabled, plugins.state.privateOurs], [false, false, false]);
            tally.check("anything else says how", h.ipc["private"]("pause"), "SHELF_USAGE: private on|off");
            // The user paused the history in DMS's settings
            dms.disabled = true;
            h.mark = h.sent("clipboard.setConfig").length;
            daemon.privateStart();
        }, () => {
            tally.check("a pause of the user's: private mode on, nothing asked of DMS", [daemon.privateOn, daemon.pausedByUs, h.sent("clipboard.setConfig").length], [true, false, h.mark]);
            daemon.privateEnd();
        }, () => {
            tally.check("and its end leaves the user's pause on", [daemon.privateOn, dms.disabled, h.sent("clipboard.setConfig").length], [false, true, h.mark]);
            // Its deadline passed (the clock is due within a second)
            dms.disabled = false;
            daemon.privateStart();
        }, () => {
            tally.check("on again", [daemon.privateOn, dms.disabled], [true, true]);
            daemon.privateUntil = Date.now() - 1;
        }, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {}, () => {
            tally.check("at its deadline it ends and the history records again", [daemon.privateOn, dms.disabled, plugins.state.privateOurs], [false, false, false]);
            // DMS refuses the pause
            dms.refuse = true;
            daemon.privateStart();
        }, () => {
            tally.check("a refused pause: off, nothing noted, a toast says so", [daemon.privateOn, plugins.state.privateOurs, ToastService.said[ToastService.said.length - 1]], [false, false, "Could not pause the clipboard history read-only config"]);
            dms.refuse = false;
            // A pause left on while DMS is not connected yet: lifted once it is
            dms.disabled = true;
            dms.isConnected = false;
            plugins.state.privateOurs = true;
            daemon.recall();
        }, () => {
            tally.check("not connected: the note stays", [dms.disabled, plugins.state.privateOurs], [true, true]);
            dms.isConnected = true;
        }, () => {
            tally.check("once connected, the pause is lifted", [dms.disabled, plugins.state.privateOurs], [false, false]);
        }]

    Timer {
        property int step: 0
        interval: 150
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
