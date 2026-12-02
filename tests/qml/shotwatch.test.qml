import QtQuick
import "store"
import "core/Shots.js" as Shots

// store/ShotWatch.qml against the inert Process stand-in: the test plays gio monitor itself.
// Off: nothing runs. On: the watcher watches the folder; a picture written since lands once, a
// second after the last one, with the others of its burst; a file there before is never handed
// out; off again stops the watcher and drops what waited. A dying watcher retries.
// Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string dir: "/fake/Pictures/Screenshots"
    property var got: []

    ShotWatch {
        id: w
        dir: h.dir
        onLanded: paths => h.got = h.got.concat([paths])
    }
    Tally {
        id: tally
    }

    function say(name, event) {
        w._watcher.stdout.read(dir + ": " + dir + "/" + name + ": " + event);
    }
    function settle() {
        w._settle.stop();
        w._settle.triggered();
    }

    Component.onCompleted: {
        tally.check("off by default: no watcher", w._watcher.running, false);
        w.enabled = true;
        tally.check("on: gio monitor on the folder", [w._watcher.running, w._watcher.command], [true, Shots.argv(dir)]);
        w._watcher.started();
        say("old.png", "changes done");
        tally.check("a file from before: nothing waits", [w._ready, w._settle.running], [[], false]);
        say("a.png", "created");
        say("a.png", "changes done");
        say(".b.tmp", "created");
        say(".b.tmp", "renamed to " + dir + "/b.png");
        tally.check("two pictures wait a second", [w._ready, w._settle.running, h.got], [[dir + "/a.png", dir + "/b.png"], true, []]);
        settle();
        tally.check("then land as one drop", h.got, [[dir + "/a.png", dir + "/b.png"]]);
        settle();
        tally.check("once", h.got.length, 1);
        say("c.png", "created");
        say("c.png", "changes done");
        w.enabled = false;
        tally.check("off: the watcher stops, nothing waits", [w._watcher.running, w._ready], [false, []]);
        settle();
        tally.check("and nothing lands", h.got.length, 1);
        w._watcher.exited(0, 0);
        tally.check("a death while off schedules no retry", w._retry.running, false);
        w.enabled = true;
        w._watcher.started();
        w._startedAt = Date.now() - 10;
        w._watcher.running = false;
        w._watcher.exited(1, 0);
        tally.check("a quick death retries after 2 s", [w._retry.running, w._retry.interval], [true, 2000]);
        w._retry.stop();
        w._retry.triggered();
        tally.check("the retry starts it again", w._watcher.running, true);
        tally.finish();
    }
}
