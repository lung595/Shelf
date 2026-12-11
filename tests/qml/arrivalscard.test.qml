import QtQuick
import qs.Common
import "core/Arrivals.js" as Rules

// A new file, on a made-up Island: the daemon lends the power menu's sheet to its card
// (ui/NewCard.qml, the USB card with a file's words) without the keyboard. The test plays find
// and gio monitor for the daemon's own watch. A recording whole shows with Open, Copy, Keep on
// shelf (then the bin and the three dots, which tests/qml/newcard.test.qml follows); one more file is counted on the same card; a file written again is not said again;
// Keep puts it on the shelf; a screenshot offers Copy first, a download Open and Show in
// folder; the cross lets it go; a burst, the setting off or a drag show no card.
// Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string dl: "/d/Downloads"
    readonly property string vid: "/d/Videos"
    readonly property string pic: "/d/Pictures"
    readonly property string shots: pic + "/Screenshots"
    // The files the store was checking before the screenshots
    property int before: 0
    readonly property var card: sheet.item
    readonly property var w: daemon.arrivals
    // find's calls not answered yet: [argv, done]
    property var asked: []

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
    function buttons() {
        const found = [];
        const walk = item => {
            if (String(item.objectName).startsWith("usb-"))
                found.push(item);
            Array.from(item.children).forEach(walk);
        };
        if (h.card)
            walk(h.card);
        return found;
    }
    function names() {
        return buttons().map(b => b.objectName.slice(4));
    }
    function text(name) {
        const walk = item => item.objectName === name ? item : Array.from(item.children).map(walk).find(i => i) ?? null;
        return walk(h.card);
    }
    function click(name) {
        text(name).clicked();
    }

    Component {
        id: stock

        Item {}
    }
    Component {
        id: stockPower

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
            property Component powerMenuExpandedComponent: stockPower
            property var controller: ctl
        }
    }
    // The Island's sheet: it builds the power menu's face when asked, as IslandContentHost does
    Loader {
        id: sheet

        active: false
        sourceComponent: content.powerMenuExpandedComponent
    }
    QtObject {
        id: ctl

        property bool expanded: false
        property string activeActivity: "home"
        // A notification or an OSD shown, folded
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
        property int folded: 0
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            asked.push([id, expand, focus]);
            sheet.active = true;
            expanded = true;
            activeActivity = id;
            sessionStarted(id);
            return true;
        }
        function requestCollapse() {
            folded++;
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
        function setPowerMenuContentWidth(width) {}
        function setDestinationContentHeight(id, height) {}
    }

    Tally {
        id: tally
    }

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
            tally.check("a recording still settling: no card", [daemon.newCard, ctl.asked], [null, []]);
            settle(1500000);
            tally.check("whole: the Island opens on its card, without the keyboard", [ctl.asked, content.powerMenuExpandedComponent !== stockPower, daemon.usbShown, daemon.newCard.name, daemon.newCard.more], [[["powermenu", true, false]], true, true, "rec.mp4", 0]);
            tally.check("its name as plain text, its kind and size, the folder it landed in", [h.text("usbName").text, h.text("usbName").textFormat === Text.PlainText, h.text("usbMake").text, h.text("usbState").text], ["rec.mp4", true, "MP4 · 1.4 MiB", "/d/Videos"]);
            tally.check("a recording: Open first, Copy, Keep on shelf, and the cross", [h.names(), h.text("card-dismiss").visible], [["open", "copy", "keep", "trash", "more"], true]);
            tally.check("no button has the focus, nor the card: what is typed goes on", [h.buttons().some(b => b.activeFocus), h.card.activeFocus], [false, false]);
            tally.check("it rests six seconds, as long as the pointer is away", daemon.usbRest, 6000);
            land(h.vid, "two.mp4");
            tally.check("another file while it shows: the same card, the newest, +1", [ctl.asked.length, daemon.newCard.name, h.text("usbName").text, h.text("usbState").text], [1, "two.mp4", "two.mp4", "/d/Videos · +1"]);
            land(h.vid, "two.mp4");
            tally.check("written again: not said again", [daemon.newCard.more, w.list.map(e => e.name)], [1, ["two.mp4", "rec.mp4"]]);
            h.text("usb-keep").clicked();
            tally.check("Keep on shelf: the store checks the file, the offer and the card go, the Island folds", [Object.keys(daemon.store._probing), w.list.map(e => e.name), daemon.newCard, ctl.folded], [["/d/Videos/two.mp4"], ["rec.mp4"], null, 1]);
        }, () => {
            tally.check("then the power menu has its own face back", content.powerMenuExpandedComponent === stockPower, true);
            land(h.pic, "shot.png");
            tally.check("a screenshot: its picture in the badge", [daemon.newCard.name, String(h.text("usbPicture").source)], ["shot.png", "file:///d/Pictures/shot.png"]);
        }, () => {
            tally.check("Copy first, Keep on shelf, Open", h.names().slice(0, 3), ["copy", "keep", "open"]);
            h.text("usb-copy").clicked();
            tally.check("Copy folds the Island; the file stays offered above the shelf", [daemon.newCard, ctl.folded, w.list.map(e => e.name)], [null, 2, ["shot.png", "rec.mp4"]]);
            land(h.dl, "facture.pdf");
        }, () => {
            tally.check("a download: Open, Show in folder, Keep on shelf", [daemon.newCard.name, h.names().slice(0, 3)], ["facture.pdf", ["open", "reveal", "keep"]]);
            h.click("card-dismiss");
            tally.check("the cross lets it go: no card, no offer", [daemon.newCard, ctl.folded, w.list.map(e => e.name)], [null, 3, ["shot.png", "rec.mp4"]]);
            ["a.o", "b.o", "c.o", "d.o", "e.o"].forEach(n => made(h.dl, n));
            settle(10);
            tally.check("a burst: no card", [daemon.newCard, ctl.asked.length], [null, 3]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": false
            });
            land(h.pic + "/Screenshots", "a.png");
            tally.check("with the setting off the file is offered above the shelf only", [daemon.newCard, w.list[0].name], [null, "a.png"]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": true
            });
            daemon.dragging = true;
            land(h.pic + "/Screenshots", "b.png");
            tally.check("never while something is dragged", [daemon.newCard, w.list[0].name], [null, "b.png"]);
            daemon.dragging = false;
            land(h.pic + "/Screenshots", "c.mp4");
            tally.check("the drag over, the next file shows", daemon.newCard.name, "c.mp4");
            daemon.dragging = true;
            tally.check("a drag starts: the card gets out of its way", [daemon.newCard, ctl.expanded], [null, false]);
            daemon.dragging = false;
            ctl.expanded = true;
            ctl.activeActivity = "launcher";
            land(h.pic, "late.png");
            tally.check("an Island in use (the shelf open, DMS's own notification) is left alone", [daemon.newCard, ctl.activeActivity, w.list[0].name], [null, "launcher", "late.png"]);
            ctl.expanded = false;
            ctl.activeActivity = "home";
            const asks = ctl.asked.length;
            ctl.transientActive = true;
            w._state.recent = {};
            land(h.pic, "noted.png");
            tally.check("nor over a notification the Island shows folded: the card would replace it", [daemon.newCard, ctl.asked.length - asks, w.list[0].name], [null, 0, "noted.png"]);
            ctl.transientActive = false;
            const islands = daemon.taken;
            daemon.taken = islands.concat([{
                    "host": {
                        "screen": {
                            "name": "other"
                        }
                    },
                    "content": {},
                    "controller": {
                        "expanded": true,
                        "activeActivity": "clipboard"
                    }
                }]);
            land(h.pic, "seen.png");
            tally.check("nor on a free Island while the shelf is open on another screen", [daemon.newCard, ctl.asked.length - asks, w.list[0].name], [null, 0, "seen.png"]);
            daemon.taken = islands;

            // --- Screenshots, "Put new screenshots on the shelf" on: the row is the sign ---
            h.before = Object.keys(daemon.store._probing).length;
            daemon.shotWatch.dir = h.shots;
            daemon.shotWatch.enabled = true;
            for (const event of ["created", "changes done"])
                for (const watcher of [daemon.shotWatch._watcher, w._watcher])
                    watcher.stdout.read(h.shots + ": " + h.shots + "/auto.png: " + event);
            daemon.shotWatch._settle.stop();
            daemon.shotWatch._settle.triggered();
            tally.check("a screenshot added by itself: on the shelf, and the card says so", [Object.keys(daemon.store._probing).length - h.before, daemon.newCard.name, daemon.newCard.shelved, ctl.asked.slice(-1)[0]], [1, "auto.png", true, ["powermenu", true, false]]);
            settle(900);
            tally.check("never a chip of the same picture too", [w.list.some(e => e.name === "auto.png"), daemon.newCard.name], [false, "auto.png"]);
        }, () => {
            tally.check("Copy, Open, Remove from shelf; said to be on the shelf", [h.names(), h.text("usbState").text, h.text("usbMake").text], [["copy", "open", "remove", "trash", "more"], "On the shelf", "PNG"]);
            w.drop("/d/Pictures/late.png");
            tally.check("an offer going elsewhere leaves this card", daemon.newCard.name, "auto.png");
            h.text("usb-remove").clicked();
            tally.check("Remove from shelf folds the Island", [daemon.newCard, ctl.expanded], [null, false]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": false
            });
            daemon.shotWatch.landed([h.shots + "/quiet.png"]);
            tally.check("with the card's setting off: the row alone", [daemon.newCard, Object.keys(daemon.store._probing).length - h.before], [null, 2]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "newNotify": true
            });
            daemon.shotWatch.landed([h.shots + "/s1.png", h.shots + "/s2.png", h.shots + "/s3.png"]);
            tally.check("three shots in a row: one card, the newest, +2", [daemon.newCard.name, daemon.newCard.more, h.text("usbState").text], ["s3.png", 2, "On the shelf · +2"]);
            daemon.hideUsb();

            // --- The same switch off: a shot is a new file like any other ---
            daemon.shotWatch.enabled = false;
            w._state.recent = {};
            ["m1.png", "m2.png", "m3.png"].forEach(n => made(h.shots, n));
            settle(700);
            tally.check("three quick shots by hand are no burst: three chips, one card with +2", [w.list.slice(0, 3).map(e => e.name), daemon.newCard.name, daemon.newCard.more, daemon.newCard.shelved], [["m3.png", "m2.png", "m1.png"], "m3.png", 2, undefined]);
            w._watcher.stdout.read(h.shots + ": " + h.shots + "/m3.png: deleted");
            tally.check("the shot deleted at once: its chip and its card go", [w.list.some(e => e.name === "m3.png"), daemon.newCard], [false, null]);
            w._watcher.stdout.read("/d/Elsewhere: /d/Elsewhere/x.png: created");
            w._watcher.stdout.read("/d/Elsewhere: /d/Elsewhere/x.png: changes done");
            tally.check("a shot saved in a folder not watched: nothing", [w._settle.running, daemon.newCard], [false, null]);
            w._state.recent = {};
            made(h.pic, "root.png");
            settle(700);
            tally.check("the screenshot folder is Pictures itself: the same card", [daemon.newCard.name, h.names().length], ["root.png", 5]);
            daemon.hideUsb();
            // The Screenshots folder made by the first shot ever
            made(h.vid, "Screencasts");
            w._settle.stop();
            w._settle.triggered();
            const [argv, done] = h.asked[0];
            h.asked = [];
            done(0, "d\t0\t" + h.vid + "/Screencasts\n");
            // The files already in it: none
            h.asked.pop()[1](0, "");
            w._watcher.stdout.read(h.vid + "/Screencasts: " + h.vid + "/Screencasts/first.mp4: changes done");
            settle(700);
            tally.check("a folder missing at start joins the watch when made: its first file shows", [w._watcher.command.slice(-1)[0], daemon.newCard.name], [h.vid + "/Screencasts", "first.mp4"]);
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
