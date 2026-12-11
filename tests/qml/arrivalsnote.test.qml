import QtQuick
import qs.Common
import "core/Arrivals.js" as Rules

// A new file, said in a notification (dms notify, its buttons as -A id=words): the Island is
// never touched, its power menu and its pill stay DMS's own. The test plays find and gio
// monitor for the daemon's own watch. A recording whole is named with its folder and size,
// with Open, Copy, Keep on shelf; one more file is said too; a file written again is not said
// again; Keep puts it on the shelf; a screenshot offers Copy first, a download Open and Show
// in folder; a burst or the setting off say nothing. A screenshot "Put new screenshots on the
// shelf" added is said to be on the shelf, with Remove from shelf, and a few in a row are one
// notification with +N. Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string dl: "/d/Downloads"
    readonly property string vid: "/d/Videos"
    readonly property string pic: "/d/Pictures"
    readonly property string shots: pic + "/Screenshots"
    // The files the store was checking before the screenshots
    property int before: 0
    readonly property var w: daemon.arrivals
    // find's calls not answered yet: [argv, done]
    property var asked: []
    // dms notify's calls, each with the handle its click answers through: [argv, on]
    property var notes: []
    readonly property var programs: ({
            "spawn": (argv, on) => {
                if (argv[0] === "dms" && argv[1] === "notify")
                    h.notes = h.notes.concat([[argv, on]]);
                else
                    on.exit(1);
            }
        })

    function made(dir, name) {
        for (const event of ["created", "changes done"])
            w._watcher.stdout.read(dir + ": " + dir + "/" + name + ": " + event);
    }
    // The quiet time is over, twice: every file that waits is whole, `size` bytes
    function settle(size) {
        for (let i = 0; i < 2; i++) {
            w._settle.stop();
            w._settle.triggered();
            const [argv, done] = h.asked[0];
            h.asked = h.asked.slice(1);
            done(0, argv.slice(1, argv.indexOf("-maxdepth")).map(p => "f\t" + size + "\t" + p + "\n").join(""));
        }
    }
    function land(dir, name) {
        made(dir, name);
        settle(2048);
    }
    // The last notification: its title, its body and its buttons' ids
    function last() {
        const argv = h.notes[h.notes.length - 1]?.[0] ?? [];
        const dash = argv.indexOf("--");
        return {
            "title": argv[dash + 1],
            "body": argv[dash + 2],
            "ids": argv.filter((a, i) => argv[i - 1] === "-A").map(a => a.split("=")[0])
        };
    }
    // A click on its button `id`: dms notify prints the id and ends
    function click(id) {
        const on = h.notes[h.notes.length - 1][1];
        on.stdout(id + "\n");
        on.exit(0);
    }

    Component {
        id: stock

        Item {}
    }
    Component {
        id: stockPower

        Item {}
    }
    Component {
        id: stockPill

        Item {}
    }

    ShelfDaemon {
        id: daemon
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
            id: content

            property Component clipboardExpandedComponent: stock
            property Component clipboardCompactComponent: stockPill
            property Component powerMenuExpandedComponent: stockPower
            property var controller: ctl
        }
    }
    QtObject {
        id: ctl

        property bool expanded: false
        property string activeActivity: "home"
        property bool transientActive: false
        property int destinationRevision: 0
        property var destinationState: ({
                "clipboard": {
                    "pending": false
                },
                "powermenu": {
                    "pending": false
                }
            })
        property var asked: []
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            asked.push([id, expand, focus]);
            expanded = true;
            activeActivity = id;
            sessionStarted(id);
            return true;
        }
        function requestCollapse() {
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
    }

    Tally {
        id: tally
    }

    Component.onCompleted: daemon.places.runner = Qt.binding(() => h.programs)

    readonly property var steps: [() => {
            IslandHostRegistry.hosts = {
                "a": {
                    "surface": surface,
                    "islandController": ctl
                }
            };
            // The daemon's own watch, its find answered here
            daemon.store.runner = (argv, input, done) => {
                if (argv[0] === "find")
                    h.asked = h.asked.concat([[argv, done]]);
            };
            w.downloadsDir = h.dl;
            w.picturesDir = h.pic;
            w.videosDir = h.vid;
            w.enabled = true;
            const [, listed] = h.asked.pop();
            h.asked = [];
            listed(0, [h.pic, h.vid, h.dl].map(d => "0\t9\t" + d + "\n").join("") + "1\t9\t" + h.pic + "/Screenshots\n");
            w._watcher.started();

            made(h.vid, "rec.mp4");
            tally.check("a recording still settling: nothing said", h.notes.length, 0);
            settle(1500000);
            tally.check("whole: a notification names it, its folder and size", [h.notes.length, h.last().title, h.last().body], [1, "rec.mp4", "/d/Videos · 1.4 MiB"]);
            tally.check("a recording: Open first, Copy, Keep on shelf; no bin, no menu", h.last().ids, ["open", "copy", "keep"]);
            tally.check("the Island is left alone: nothing asked, its slots DMS's own", [ctl.asked, content.powerMenuExpandedComponent === stockPower, content.clipboardCompactComponent === stockPill], [[], true, true]);
            land(h.vid, "two.mp4");
            tally.check("another file: said too", [h.notes.length, h.last().title], [2, "two.mp4"]);
            land(h.vid, "two.mp4");
            tally.check("written again: not said again", [h.notes.length, w.list.map(e => e.name)], [2, ["two.mp4", "rec.mp4"]]);
            h.click("keep");
            tally.check("Keep on shelf: the store checks the file, its offer goes", [Object.keys(daemon.store._probing), w.list.map(e => e.name)], [["/d/Videos/two.mp4"], ["rec.mp4"]]);
            land(h.pic, "shot.png");
            tally.check("a screenshot: Copy first, Keep on shelf, Open", [h.last().title, h.last().ids], ["shot.png", ["copy", "keep", "open"]]);
            land(h.dl, "facture.pdf");
            tally.check("a download: Open, Show in folder, Keep on shelf", [h.last().title, h.last().ids], ["facture.pdf", ["open", "reveal", "keep"]]);
            const said = h.notes.length;
            ["a.o", "b.o", "c.o", "d.o", "e.o"].forEach(n => made(h.dl, n));
            settle(10);
            tally.check("a burst: nothing said", h.notes.length, said);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": false
            });
            land(h.pic + "/Screenshots", "a.png");
            tally.check("with the setting off the file is offered above the shelf only", [h.notes.length, w.list[0].name], [said, "a.png"]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": true
            });

            // --- Screenshots, "Put new screenshots on the shelf" on: the row is the sign ---
            h.before = Object.keys(daemon.store._probing).length;
            daemon.shotWatch.dir = h.shots;
            daemon.shotWatch.enabled = true;
            for (const event of ["created", "changes done"])
                for (const watcher of [daemon.shotWatch._watcher, w._watcher])
                    watcher.stdout.read(h.shots + ": " + h.shots + "/auto.png: " + event);
            daemon.shotWatch._settle.stop();
            daemon.shotWatch._settle.triggered();
            tally.check("a screenshot added by itself: on the shelf, and said so, with Copy, Open, Remove from shelf", [Object.keys(daemon.store._probing).length - h.before, h.last().title, h.last().body, h.last().ids], [1, "auto.png", "On the shelf", ["copy", "open", "remove"]]);
            settle(900);
            tally.check("never a chip of the same picture too", w.list.some(e => e.name === "auto.png"), false);
            daemon.shotWatch.landed([h.shots + "/s1.png", h.shots + "/s2.png", h.shots + "/s3.png"]);
            tally.check("three shots in a row: one notification, the newest, +2", [h.last().title, h.last().body], ["s3.png", "On the shelf · +2"]);
            tally.check("and the Island still untouched", [ctl.asked, content.powerMenuExpandedComponent === stockPower, content.clipboardCompactComponent === stockPill], [[], true, true]);
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
