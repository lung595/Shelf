import QtQuick
import Quickshell.Io
import "../core/Shots.js" as Shots
import "../core/Watch.js" as Retry

// "Put new screenshots on the shelf": watches the Screenshots folder with gio monitor while
// enabled, and hands out the pictures written there since (core/Shots.js), a second after the
// last one so a burst lands as one drop. Lives in the daemon, which adds them (accept()).
// A dying watcher (no folder yet, no gio) restarts like store/Watch.qml, then gives up.
QtObject {
    id: shots

    property bool enabled: false
    property string dir: ""

    signal landed(var paths)

    property var _seen: ({})
    property var _ready: []
    property int _fails: 0
    property double _startedAt: 0
    property bool _dead: false

    function _sync() {
        _retry.stop();
        _watcher.running = false;
        _seen = {};
        if (enabled && dir && !_dead && _fails <= Retry.maxFails)
            _watcher.running = true;
        else
            _ready = [];
    }

    onEnabledChanged: {
        _fails = 0;
        _sync();
    }
    onDirChanged: _sync()
    Component.onCompleted: _sync()
    Component.onDestruction: {
        _dead = true;
        _sync();
    }

    property Process _watcher: Process {
        command: Shots.argv(shots.dir)
        stdout: SplitParser {
            onRead: line => {
                const path = Shots.step(shots._seen, line, shots.dir);
                if (!path || shots._ready.includes(path))
                    return;
                shots._ready = shots._ready.concat([path]);
                shots._settle.restart();
            }
        }
        onStarted: shots._startedAt = Date.now()
        onExited: {
            if (!shots.enabled || shots._dead)
                return;
            shots._fails = Retry.failsAfter(shots._fails, Date.now() - shots._startedAt);
            if (shots._fails > Retry.maxFails)
                return;
            shots._retry.interval = Retry.backoff(shots._fails);
            shots._retry.start();
        }
    }

    property Timer _retry: Timer {
        onTriggered: shots._sync()
    }

    // A second with no new picture: the last write of a burst is done
    property Timer _settle: Timer {
        interval: 1000
        onTriggered: {
            const paths = shots._ready;
            shots._ready = [];
            if (shots.enabled && paths.length > 0)
                shots.landed(paths);
        }
    }
}
