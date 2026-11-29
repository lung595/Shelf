import QtQuick
import Quickshell.Io
import "../core/Watch.js" as Watch

// Catches password-manager copies. DMS's backend skips any offer carrying
// x-kde-passwordManagerHint, so these copies never reach the history: this watcher sees each new
// selection's MIME types (never its content) and, on the hint, reads the text once and hands it
// out through sensitive(). Lives in the daemon. The text is never logged or stored here.
QtObject {
    id: watch

    property bool enabled: true
    // The primary selection instead of the clipboard: for live checks with wl-copy --primary only
    property bool primary: false
    // False once the watcher kept dying (no data-control protocol, no wl-paste): retries stop
    readonly property bool available: _fails <= Watch.maxFails

    signal sensitive(string text)

    property int _fails: 0
    property double _startedAt: 0
    property bool _dead: false

    function _sync() {
        if (enabled && available && !_dead) {
            if (!_watcher.running && !_retry.running)
                _watcher.running = true;
            return;
        }
        _retry.stop();
        _watcher.running = false;
        _reader.running = false;
    }

    onEnabledChanged: _sync()
    Component.onCompleted: _sync()
    Component.onDestruction: {
        _dead = true;
        _sync();
    }

    property Process _watcher: Process {
        command: Watch.watchArgv(watch.primary)
        stdout: SplitParser {
            onRead: line => {
                // shortcut: a hint while a read runs is dropped, both name the same selection nearly always
                if (Watch.isHint(line) && !watch._reader.running)
                    watch._reader.running = true;
            }
        }
        onStarted: watch._startedAt = Date.now()
        onExited: {
            if (!watch.enabled || watch._dead)
                return;
            watch._fails = Watch.failsAfter(watch._fails, Date.now() - watch._startedAt);
            if (!watch.available)
                return;
            watch._retry.interval = Watch.backoff(watch._fails);
            watch._retry.start();
        }
    }

    // Single shot, so nothing ticks while the watcher runs
    property Timer _retry: Timer {
        onTriggered: watch._sync()
    }

    property Process _reader: Process {
        command: Watch.readArgv(watch.primary)
        // shortcut: the collector keeps the last secret's text in memory until the next read; a chunked parser could drop it
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length && watch.enabled && !watch._dead)
                    watch.sensitive(text);
            }
        }
    }
}
