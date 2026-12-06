import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// The file manager's keys on the real store, the programs faked: Ctrl+A ticks every row shown (a
// search's words first get the field's own), Shift+Up and Down tick on from a row, Home, End and
// the page keys move, Delete and Backspace take the ticked rows as one removal Ctrl+Z brings back,
// Ctrl+C puts the ticked files on the clipboard together, Shift+Delete asks once for them all and
// Ctrl+Z takes them out of the Trash again, Ctrl+D copies a file beside itself, Ctrl+1, Ctrl+2,
// Ctrl+F, Ctrl+O and Ctrl+Enter. Made-up paths only, nothing runs.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // What the last program read on its stdin (the copy helper's job)
    property var fed: null
    // Every argv the fake files runner got
    property var ran: []
    // Paths the fake test -e finds
    property var taken: []
    // The home Trash's Path= lines the fake grep finds
    property string infos: ""
    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function at(name) {
        return daemon.store.indexOf(h.ids[name]);
    }
    function names() {
        return Array.from({
            "length": daemon.store.items.count
        }, (_, i) => daemon.store.items.get(i).name);
    }
    function ticked() {
        return daemon.ticks.map(id => Object.keys(h.ids).find(n => h.ids[n] === id)).sort();
    }
    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    function key(k, modifiers) {
        const e = h.ev(k, modifiers);
        face.key(e);
        return e.accepted;
    }
    function ctrl(k) {
        return h.key(k, Qt.ControlModifier);
    }
    function after(argv0) {
        return h.ran.filter(a => a[0] === argv0);
    }
    function walk(node, test, out) {
        for (const kid of Array.from(node?.children ?? [])) {
            if (test(kid))
                out.push(kid);
            walk(kid, test, out);
        }
        return out;
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            function sendRequest(method, params, callback) {
                callback({
                    "result": "ok"
                });
            }
        }
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tools.runner = {
                "spawn": () => ({
                        "kill": () => {}
                    })
            };
            daemon.store.runner = (argv, input, done) => done && done(0, argv[0] === "stat" ? "1000 regular file" : "");
            daemon.files.runner = (argv, done, input) => {
                h.ran.push(argv);
                h.fed = input;
                if (argv[0] === "test")
                    return done(h.taken.includes(argv[2]) ? 0 : 1, "");
                if (argv[0] === "grep")
                    return done(h.infos === "" ? 1 : 0, h.infos);
                if (argv.join(" ") === "gio trash --list")
                    return done(0, "trash:///old.md\t/made/up/old.md\ntrash:///c.png\t/made/up/c.png\ntrash:///b.pdf\t/made/up/b.pdf\n");
                done(0, "");
            };
            ["a.txt", "b.pdf", "c.png", "d.md"].forEach(h.add);
            daemon.tab = "shelf";
        }, () => {
            face.select(0);
            tally.check("four rows, the last added on top", h.names(), ["d.md", "c.png", "b.pdf", "a.txt"]);
            h.ctrl(Qt.Key_A);
            const all = h.ticked();
            h.ctrl(Qt.Key_A);
            tally.check("Ctrl+A ticks every row, again unticks them all", [all, h.ticked()], [["a.txt", "b.pdf", "c.png", "d.md"], []]);
            daemon.ticks = [h.ids["c.png"]];
            h.ctrl(Qt.Key_A);
            tally.check("one ticked already: Ctrl+A ticks the others", h.ticked(), ["a.txt", "b.pdf", "c.png", "d.md"]);
            daemon.ticks = [];
            face.search.text = "b.p";
            const first = h.ctrl(Qt.Key_A);
            const none = h.ticked();
            const second = h.ctrl(Qt.Key_A);
            tally.check("words in the search: the first Ctrl+A is the field's, the next ticks the rows it keeps", [first, none, second, h.ticked()], [false, [], true, ["b.pdf"]]);
            h.key(Qt.Key_Home);
            tally.check("…and Home is the field's then too", h.key(Qt.Key_End), false);
            face.search.text = "";
            daemon.ticks = [];
            face.select(1);
            h.key(Qt.Key_End);
            const end = face.it.name;
            h.key(Qt.Key_Home);
            const home = face.it.name;
            h.key(Qt.Key_PageDown);
            const down = face.it.name;
            h.key(Qt.Key_PageUp);
            tally.check("End, Home, then a page down and up (four rows fit one page)", [end, home, down, face.it.name], ["a.txt", "d.md", "a.txt", "d.md"]);
            h.key(Qt.Key_Down, Qt.ShiftModifier);
            h.key(Qt.Key_Down, Qt.ShiftModifier);
            const swept = h.ticked();
            h.key(Qt.Key_Up, Qt.ShiftModifier);
            tally.check("Shift+Down ticks on from the row, Shift+Up unticks what the run added", [swept, h.ticked(), face.it.name], [["b.pdf", "c.png", "d.md"], ["c.png", "d.md"], "c.png"]);
            h.key(Qt.Key_Down);
            h.key(Qt.Key_Down, Qt.ShiftModifier);
            tally.check("a plain key ends the run: the next starts on its row, the ticks kept", h.ticked(), ["a.txt", "b.pdf", "c.png", "d.md"]);
            daemon.ticks = [h.ids["c.png"], h.ids["b.pdf"]];
            h.key(Qt.Key_Delete);
            const left = h.names();
            const hint = face.undoing;
            h.ctrl(Qt.Key_Z);
            tally.check("Delete takes the ticked rows as one removal, one Ctrl+Z puts them all back in place", [left, hint, h.names(), h.after("gio")], [["d.md", "a.txt"], true, ["d.md", "c.png", "b.pdf", "a.txt"], []]);
            daemon.ticks = [];
            face.select(0);
            h.key(Qt.Key_Backspace);
            const once = h.names();
            h.ctrl(Qt.Key_Z);
            face.select(0);
            face.key(Object.assign(h.ev(Qt.Key_Backspace), {
                "isAutoRepeat": true
            }));
            face.search.text = "d";
            const typed = h.key(Qt.Key_Backspace);
            face.search.text = "";
            tally.check("Backspace with the search closed removes the row; held, or with words typed, it does not", [once, h.names().length, typed], [["c.png", "b.pdf", "a.txt"], 4, false]);
        }, () => {
            daemon.ticks = [h.ids["c.png"], h.ids["b.pdf"]];
            h.ran = [];
            h.ctrl(Qt.Key_C);
            tally.check("Ctrl+C on ticked rows: their files together, one job for the copy helper", [h.ran.map(a => a.slice(0, 2)), JSON.parse(h.fed).offers[1].text, JSON.parse(h.fed).offers[2].text, JSON.parse(h.fed).image], [[["python3", "-I"]], "file:///made/up/c.png\r\nfile:///made/up/b.pdf\r\n", "/made/up/c.png\n/made/up/b.pdf", ""]);
            // Shift+Delete on the ticked files: one confirmation that counts them, then the Trash
            const asks = daemon.confirm;
            h.ran = [];
            h.key(Qt.Key_Delete, Qt.ShiftModifier);
            tally.check("Shift+Delete on two ticked files asks once, counting them", [asks.shouldBeVisible, asks.confirmTitle, asks.confirmButtonText, asks.danger, h.ran], [true, "Move 2 files to the Trash?", "Move to the Trash", false, []]);
            asks._activate(1);
            tally.check("confirmed: gio trash on each, their rows gone and held, the foot says so", [h.ran, h.names(), daemon.undo?.trashed, face.undoing], [[["gio", "trash", "--", "/made/up/c.png"], ["gio", "trash", "--", "/made/up/b.pdf"]], ["d.md", "a.txt"], ["/made/up/c.png", "/made/up/b.pdf"], true]);
            h.ran = [];
            h.ctrl(Qt.Key_Z);
            tally.check("Ctrl+Z: not in the home Trash's own files, gio puts each back from where it lists it, the rows come back", [h.ran.slice(2), h.ran[1], h.ran[0][0], h.names()], [[["gio", "trash", "--restore", "trash:///c.png"], ["gio", "trash", "--restore", "trash:///b.pdf"]], ["gio", "trash", "--list"], "grep", ["d.md", "c.png", "b.pdf", "a.txt"]]);
            // One file, no tick: its own confirmation, and the same undo
            daemon.ticks = [];
            face.select(h.at("c.png"));
            h.key(Qt.Key_Delete, Qt.ShiftModifier);
            const title = asks.confirmTitle;
            asks._activate(1);
            const gone = h.names();
            h.ran = [];
            h.ctrl(Qt.Key_Z);
            tally.check("Shift+Delete on one row: its name in the title, then Ctrl+Z restores it too", [title, gone, h.ran.pop(), h.names()], ["Move “c.png” to the Trash?", ["d.md", "b.pdf", "a.txt"], ["gio", "trash", "--restore", "trash:///c.png"], ["d.md", "c.png", "b.pdf", "a.txt"]]);
            // gvfs stale: the home Trash's .trashinfo names it, it is moved back without gio
            face.select(h.at("b.pdf"));
            h.key(Qt.Key_Delete, Qt.ShiftModifier);
            asks._activate(1);
            h.infos = "/x/.local/share/Trash/info/b.pdf.trashinfo:Path=/made/up/b.pdf\n";
            h.ran = [];
            h.ctrl(Qt.Key_Z);
            h.infos = "";
            tally.check("Ctrl+Z from the home Trash's own files: checked free, mv -n back, its .trashinfo gone, no gio", [h.ran.slice(1).map(a => a.slice(0, 3)), h.names()], [[["test", "-e", "/made/up/b.pdf"], ["mv", "-n", "-T"], ["rm", "-f", "--"]], ["d.md", "c.png", "b.pdf", "a.txt"]]);
            // Ctrl+D: (copy) is taken, so (copy 2), right under the original
            h.taken = ["/made/up/b (copy).pdf"];
            h.ran = [];
            face.select(h.at("b.pdf"));
            h.ctrl(Qt.Key_D);
            tally.check("Ctrl+D: the next free name, cp -n beside it, its row right under the original", [h.ran, h.names()], [[["test", "-e", "/made/up/b (copy).pdf"], ["test", "-e", "/made/up/b (copy 2).pdf"], ["cp", "-n", "-T", "--", "/made/up/b.pdf", "/made/up/b (copy 2).pdf"]], ["d.md", "c.png", "b.pdf", "b (copy 2).pdf", "a.txt"]]);
        }, () => {
            h.ctrl(Qt.Key_2);
            const clip = daemon.tab;
            h.ctrl(Qt.Key_1);
            tally.check("Ctrl+2 and Ctrl+1 go to the Clipboard and the Shelf tab", [clip, daemon.tab], ["clipboard", "shelf"]);
            h.ctrl(Qt.Key_F);
            tally.check("Ctrl+F opens the search", face.wantSearch, true);
            face.wantSearch = false;
            const picker = h.walk(daemon, c => c.bucket === "shelf" && c.opens !== undefined, [])[0];
            h.ctrl(Qt.Key_O);
            tally.check("Ctrl+O opens the file picker", picker.opens, 1);
            face.select(h.at("a.txt"));
            h.ran = [];
            h.key(Qt.Key_Return, Qt.ControlModifier);
            // FileManager1 through gdbus, whose failure opens the folder (ShelfDaemon.reveal)
            tally.check("Ctrl+Enter shows the file in its folder", h.ran.filter(a => a[0] === "gdbus").map(a => a[a.length - 2]), ["['file:///made/up/a.txt']"]);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
