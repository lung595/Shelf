import QtQuick
import qs.Common
import "store"
import "ui"
import "core/Arrivals.js" as Rules
import "settings/Keys.js" as Keys

// "New files". store/ArrivalWatch.qml against the inert Process stand-in and a fake runner: the
// test plays find and gio monitor itself. Off: nothing runs. On: the folders that exist are
// watched; a recording shows once its size holds, a .part never, a burst never, nor a file on
// the shelf already or one Shelf wrote; a recorder's new folder joins the watch; an offer goes
// with time; off again stops it all. Then the line of the face (ui/Arrivals.qml) on the made-up
// shelf: it shows the offers, the keys reach it, Del lets one go, Enter puts one on the shelf,
// it waits for a busy pointer, and a chip's drag carries the file.
// Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string dl: "/fake/Downloads"
    readonly property string vid: "/fake/Videos"
    // The runner's calls not answered yet: [argv, done]
    property var asked: []
    property var onShelf: []

    ArrivalWatch {
        id: w

        settings: Keys.DEFAULTS
        downloadsDir: h.dl
        picturesDir: "/fake/Pictures"
        videosDir: h.vid
        run: (argv, input, done) => h.asked = h.asked.concat([[argv, done]])
        known: path => h.onShelf.includes(path)
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function say(dir, name, event) {
        w._watcher.stdout.read(dir + ": " + dir + "/" + name + ": " + event);
    }
    function made(dir, name) {
        say(dir, name, "created");
        say(dir, name, "changes done");
    }
    // The next call answered: find's stdout
    function answer(out) {
        const [argv, done] = h.asked[0];
        h.asked = h.asked.slice(1);
        done(0, out);
        return argv;
    }
    // The quiet time is over: the files that wait are looked at, each `size` bytes
    function look(size) {
        w._settle.stop();
        w._settle.triggered();
        if (h.asked.length === 0)
            return [];
        const paths = h.asked[0][0].slice(1, h.asked[0][0].indexOf("-maxdepth"));
        answer(paths.map(p => (p === h.vid + "/Desktop" || p === h.vid + "/Clips" ? "d" : "f") + "\t" + size + "\t" + p + "\n").join(""));
        return paths;
    }
    function names() {
        return w.list.map(e => e.name);
    }
    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function named(name) {
        return walk(face, c => c.objectName === name, [])[0];
    }
    function press(k, modifiers) {
        const event = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }

    Component.onCompleted: {
        // --- The watch ---------------------------------------------------------------
        tally.check("off by default: nothing asked, no watcher", [h.asked.length, w._watcher.running, w.roots], [0, false, []]);
        w.enabled = true;
        tally.check("on: one find lists the folders", [h.asked.length, h.asked[0][0]], [1, Rules.listArgv(w.roots)]);
        tally.check("no watcher before it answers", w._watcher.running, false);
        answer("0\t9\t" + h.dl + "\n0\t9\t" + h.vid + "\n1\t9\t" + h.vid + "/Screencasts\n1\t9\t" + h.dl + "/clone\n");
        tally.check("then gio monitor on those that exist, and Videos' own folders", [w._watcher.running, w._watcher.command], [true, ["gio", "monitor", "--", h.dl, h.vid, h.vid + "/Screencasts"]]);
        w._watcher.started();

        say(h.vid, "old.mp4", "changes done");
        tally.check("a file from before: nothing waits", w._settle.running, false);
        made(h.vid + "/Screencasts", "rec.mp4");
        tally.check("a recording closed: the quiet time runs, nothing offered yet", [w._settle.running, w.list], [true, []]);
        tally.check("a first look at its size: not offered, it waits again", [look(500), w.list, w._settle.running], [[h.vid + "/Screencasts/rec.mp4"], [], true]);
        look(900);
        tally.check("it grew: still not offered", w.list, []);
        look(900);
        tally.check("the same size twice: offered", [names(), w._settle.running], [["rec.mp4"], false]);

        // As gio monitor says a move between two watched folders: the other end in brackets
        const take = h.vid + "/Screencasts/Intense — LibreWolf - 2026-12-04 00-33-26.mp4";
        const told = [];
        w.landed.connect(paths => told.push(paths));
        made(h.vid, "Video_1.mp4");
        w._watcher.stdout.read(h.vid + ": " + h.vid + "/Video_1.mp4: moved out (to " + take + ")");
        w._watcher.stdout.read(h.vid + "/Screencasts: " + take + ": moved in (from " + h.vid + "/Video_1.mp4)");
        tally.check("a recorder's take moved into its folder: it waits under its real name", [w._settle.running, look(1006639)], [true, [take]]);
        look(1006639);
        tally.check("and is offered once whole, with its size, and said once", [names(), w.list[0].size, told], [["Intense — LibreWolf - 2026-12-04 00-33-26.mp4", "rec.mp4"], 1006639, [[take]]]);
        say(h.vid + "/Screencasts", "Intense — LibreWolf - 2026-12-04 00-33-26.mp4", "changes done");
        look(1006700);
        look(1006700);
        tally.check("written again: offered again, never said again", [names()[0], w.list[0].size, told.length], ["Intense — LibreWolf - 2026-12-04 00-33-26.mp4", 1006700, 1]);
        say(h.vid + "/Screencasts", "Intense — LibreWolf - 2026-12-04 00-33-26.mp4", "deleted");
        tally.check("deleted while offered: no offer of nothing", names(), ["rec.mp4"]);

        made(h.dl, "film.mkv.part");
        tally.check("a .part: nothing waits", [w._settle.running, look(10)], [false, []]);
        say(h.dl, "film.mkv.part", "renamed to " + h.dl + "/film.mkv");
        look(7000);
        look(7000);
        tally.check("renamed to its real name and whole: offered on top", names(), ["film.mkv", "rec.mp4"]);

        ["a.o", "b.o", "c.o", "d.o", "e.o"].forEach(n => made(h.dl, n));
        look(10);
        look(10);
        tally.check("a burst in Downloads: none shows, and the download offered seconds before goes with it", names(), ["rec.mp4"]);

        h.onShelf = [h.vid + "/shelved.mp4"];
        w.mine(h.vid + "/saved-copy.mp4");
        made(h.vid, "shelved.mp4");
        made(h.vid, "saved-copy.mp4");
        look(10);
        look(10);
        tally.check("a file on the shelf already, and one Shelf wrote: not offered", names(), ["rec.mp4"]);

        made(h.vid, "Desktop");
        look(0);
        tally.check("a recorder's new folder joins the watch, and is no offer", [w._watcher.running, w._watcher.command.slice(-1), names()], [true, [h.vid + "/Desktop"], ["rec.mp4"]]);
        tally.check("the files already in it are asked for: none", answer(""), Rules.bornArgv([h.vid + "/Desktop"]));
        w._watcher.exited(15, 0);
        tally.check("the exit of the watcher stopped to start this one is no death", [w._watcher.running, w._retry.running, w._fails], [true, false, 0]);
        say(h.vid + "/Desktop", "first.mp4", "changes done");
        look(40);
        look(40);
        tally.check("its first file, begun before, is offered when it closes", names(), ["first.mp4", "rec.mp4"]);

        w.drop(h.vid + "/Desktop/first.mp4");

        // A tool that makes its folder and writes its first file at once (the first screenshot
        // ever, a recorder's first take for a new game): no line for the file
        made(h.vid, "Clips");
        look(0);
        answer(h.vid + "/Clips/take.mp4\n");
        tally.check("a folder born with a file in it: the file waits", [w._settle.running, Object.keys(w._state.pending)], [true, [h.vid + "/Clips/take.mp4"]]);
        look(70);
        look(70);
        tally.check("and is offered once whole", names(), ["take.mp4", "rec.mp4"]);
        w._watcher.exited(15, 0);
        w.drop(h.vid + "/Clips/take.mp4");
        tally.check("taken or dismissed: gone; the timer aims at the last offer's end", [names(), w._expire.running, w._expire.interval > 0 && w._expire.interval <= Rules.keepMs], [["rec.mp4"], true, true]);
        w.list = w.list.map(e => Object.assign({}, e, {
            "at": Date.now() - Rules.keepMs - 1
        }));
        w._expire.triggered();
        tally.check("ten minutes later it goes by itself, and no timer stays", [w.list, w._expire.running], [[], false]);

        w._startedAt = Date.now() - 10;
        // (the clock is moved by hand: the stop that added the folder is long past)
        w._stopped = 0;
        w._watcher.running = false;
        w._watcher.exited(1, 0);
        tally.check("a quick death retries after 2 s", [w._retry.running, w._retry.interval], [true, 2000]);
        w._retry.stop();
        made(h.vid, "late.mp4");
        w.list = Rules.add([], [h.vid + "/a.mp4", h.dl + "/b.pdf"], Date.now());
        h.asked = [];
        w.settings = Object.assign({}, Keys.DEFAULTS, {
            "newVideos": false
        });
        tally.check("Videos no longer watched: its offers go, those of Downloads stay, the folders asked again", [names(), h.asked.length], [["b.pdf"], 1]);
        w.enabled = false;
        tally.check("off: no watcher, no timer, nothing waits", [w._watcher.running, w._settle.running, w._retry.running, w._state.pending, w.list], [false, false, false, {}, []]);

        // --- The line in the face ------------------------------------------------------
        const news = named("arrivals");
        tally.check("no offer: no line, the body starts where it did", [daemon.arrivals.enabled, news.shown, news.height], [false, false, 0]);
        daemon.arrivals.list = Rules.add([], ["/d/Videos/rec.mp4", "/d/Downloads/facture.pdf", "/d/Pictures/shot.png", "/d/Downloads/more.zip"], Date.now());
        tally.check("four offers: three chips, newest first, and +1", [news.shown, news.chips.map(e => e.name), named("new-0") !== undefined, named("new-3") === undefined], [true, ["more.zip", "shot.png", "facture.pdf"], true, true]);
        daemon.tab = "clipboard";
        tally.check("not on the clipboard tab", news.shown, false);
        daemon.tab = "shelf";

        tally.check("↑ from the first row gives the line the keys", [press(Qt.Key_Up), news.at], [true, 0]);
        press(Qt.Key_Right);
        press(Qt.Key_Right);
        press(Qt.Key_Right);
        tally.check("→ goes round the chips", news.at, 0);
        press(Qt.Key_Right);
        tally.check("Del lets the one under the keys go; the next offer takes its place", [press(Qt.Key_Delete), daemon.arrivals.list.map(e => e.name), news.chips.map(e => e.name)], [true, ["more.zip", "facture.pdf", "rec.mp4"], ["more.zip", "facture.pdf", "rec.mp4"]]);
        tally.check("Enter puts it on the shelf: the store checks the file, the offer is gone", [press(Qt.Key_Return), Object.keys(daemon.store._probing), daemon.arrivals.list.map(e => e.name)], [true, ["/d/Downloads/facture.pdf"], ["more.zip", "rec.mp4"]]);
        tally.check("↓ gives the list the keys back", [press(Qt.Key_Down), news.at], [true, -1]);
        press(Qt.Key_Up);
        press(Qt.Key_A);
        tally.check("any other key is the list's or the search's again", news.at, -1);
        news.pointed = true;
        news.stirred();
        daemon.arrivals.list = Rules.add(daemon.arrivals.list, ["/d/Videos/new.mp4"], Date.now());
        tally.check("a pointer on its way in the face: the line waits, no row moves under it", [news.chips.map(e => e.name), calmOf(news).running], [["more.zip", "rec.mp4"], true]);
        news.stirredAt = 0;
        calmOf(news).stop();
        calmOf(news).triggered();
        tally.check("once it rests the new file shows", news.chips.map(e => e.name), ["new.mp4", "more.zip", "rec.mp4"]);
        news.stirred();
        news.dismiss("/d/Videos/new.mp4");
        tally.check("what the user does there shows at once", news.chips.map(e => e.name), ["more.zip", "rec.mp4"]);

        daemon.grabNew("/d/Videos/rec 1.mp4");
        const carrier = daemon.data.find(c => c.Drag && c.Drag.dragType === Drag.Automatic);
        tally.check("a chip dragged out carries its file, as a row does", [daemon.grabbed !== null, carrier.Drag.mimeData["text/uri-list"]], [true, "file:///d/Videos/rec%201.mp4\r\n"]);
        // Ends before lift fires, so no real drag starts offscreen
        daemon.release(Qt.IgnoreAction);
        tally.check("the drag over: nothing held, the shelf untouched", daemon.grabbed, null);

        news.pointed = false;
        daemon.arrivals.list = [];
        tally.check("the pointer away, the last offer gone: the line closes", news.shown, false);
        // Focus needs the window shown
        later.start();
    }

    Timer {
        id: later

        interval: 500
        onTriggered: {
            const news = h.named("arrivals");
            daemon.arrivals.list = Rules.add([], ["/d/Videos/rec.mp4"], Date.now());
            const area = h.named("editorArea");
            let ed = area;
            while (ed.undos === undefined)
                ed = ed.parent;
            ed.visible = true;
            area.forceActiveFocus();
            news.stirredAt = 0;
            h.calmOf(news).stop();
            h.calmOf(news).triggered();
            tally.check("an offer shown, the first row current", [news.shown, news.reachable], [true, true]);
            h.press(Qt.Key_Up);
            tally.check("an ↑ the pane's editor let pass stays the text's: the line does not take the keys", [face.focused === area, news.at], [true, -1]);
            face.focusFace();
            tally.check("from the search it still does", [h.press(Qt.Key_Up), news.at], [true, 0]);
            tally.finish();
        }
    }

    function calmOf(news) {
        return Array.from(news.data).find(c => c.interval === 1200);
    }
}
