import QtQuick
import "store"
import "core/Watch.js" as Rules

// store/Watch.qml against the inert Process stand-in (scripts/preview/imports/Quickshell/Io): the
// test plays wl-paste itself. The watcher restarts after 2 s, 4 s... on quick deaths, after 1 s
// following a healthy run, and gives up past maxFails; a hint line asks for one read, whose text
// goes out through sensitive() only while enabled, and never with secrets off; serial counts
// every line of a new selection and live follows the watcher. Made-up text only. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string madeUp: "made-up sensitive text"
    property var caught: []

    Watch {
        id: w
    }
    Watch {
        id: p
        primary: true
        onSensitive: text => h.caught = h.caught.concat([text])
    }
    Tally {
        id: tally
    }

    // The watcher ran for a moment and died
    function die(watch, uptimeMs) {
        watch._watcher.started();
        watch._startedAt = Date.now() - uptimeMs;
        watch._watcher.running = false;
        watch._watcher.exited(1, 0);
    }
    // The retry timer fires now instead of after its interval
    function retry(watch) {
        watch._retry.stop();
        watch._retry.triggered();
    }

    readonly property var steps: [() => {
            tally.check("the watcher starts on load", [w._watcher.running, w._watcher.command], [true, Rules.watchArgv(false)]);
            die(w, 10);
            tally.check("a quick death waits 2 s", [w._watcher.running, w._retry.running, w._retry.interval], [false, true, 2000]);
            retry(w);
            tally.check("the retry starts it again", w._watcher.running, true);
            die(w, 10);
            tally.check("a second quick death waits 4 s", w._retry.interval, 4000);
            retry(w);
            die(w, Rules.stableMs);
            tally.check("a healthy run resets the count: 1 s", [w._fails, w._retry.interval], [0, 1000]);
            for (let i = 0; i <= Rules.maxFails; i++) {
                retry(w);
                die(w, 10);
            }
            tally.check("past maxFails quick deaths it gives up", [w.available, w._retry.running], [false, false]);
            w._sync();
            tally.check("and no sync starts it again", w._watcher.running, false);
        }, () => {
            tally.check("the primary watcher watches the primary", p._watcher.command, Rules.watchArgv(true));
            tally.check("live while the watcher runs, nothing counted yet", [p.live, p.serial], [true, 0]);
            p._watcher.stdout.read("text/plain;charset=utf-8");
            tally.check("a text type asks for no read; the selection is counted", [p._reader.running, p.serial], [false, 1]);
            p.secrets = false;
            p._watcher.stdout.read("x-kde-passwordManagerHint");
            tally.check("secrets off: a hint is counted, never read", [p._reader.running, p.serial], [false, 2]);
            p.secrets = true;
            p._watcher.stdout.read("x-kde-passwordManagerHint");
            tally.check("each line of a new selection moves the count", p.serial, 3);
            tally.check("the hint asks for one read of the primary", [p._reader.running, p._reader.command], [true, Rules.readArgv(true)]);
            p._reader.running = false;
            p._reader.stdout.text = h.madeUp;
            p._reader.stdout.streamFinished();
            tally.check("its text goes out once", h.caught, [h.madeUp]);
            p._reader.stdout.text = "";
            p._reader.stdout.streamFinished();
            tally.check("an empty read sends nothing", h.caught.length, 1);
            p.enabled = false;
            tally.check("disabled: the watcher stops, and is not live", [p._watcher.running, p.live], [false, false]);
            p._reader.stdout.text = h.madeUp;
            p._reader.stdout.streamFinished();
            tally.check("a read finishing after that sends nothing", h.caught.length, 1);
            p._watcher.exited(0, 0);
            tally.check("a death while disabled schedules no retry", p._retry.running, false);
            p.enabled = true;
            tally.check("enabled again: the watcher starts, live again", [p._watcher.running, p.live], [true, true]);
        }]

    Timer {
        property int step: 0
        interval: 100
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
