import QtQuick
import qs.Common
import qs.Services
import "ui"

// Lot rename11 wired in the daemon and the face, with a fake DMSService, plugin state and disk.
// Batch rename: F2 with several shelf rows ticked opens one field at the foot; the names follow
// the row order and skip a row without a file; a name the disk already has is said and nothing
// moves; Enter moves each file with mv -n -T and its row follows; a file that fails keeps its
// name and its tick while the others move; Esc and a blank name move nothing.
// Named entries: F2 names a pinned clipboard entry, only its id and name reach the state, the
// search finds it by name, and unpinning or deleting it drops the name. Every name is made up.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // The made-up disk: path -> inode; what the fake runner saw
    property var disk: ({})
    property var ran: []

    function fake(argv, done) {
        ran.push(argv);
        const p = argv[0];
        if (p === "mv") {
            const [src, dst] = argv.slice(-2);
            if (disk[src] && !disk[dst]) {
                disk[dst] = disk[src];
                delete disk[src];
            }
            return done(0, "");
        }
        if (p === "stat")
            return disk[argv[4]] ? done(0, "2049:" + disk[argv[4]] + "\n") : done(1, "");
        // find PATHS -maxdepth 0 -printf %p\0: the paths that exist
        if (p === "find")
            return done(0, argv.slice(1, -4).filter(path => disk[path]).map(path => path + "\0").join(""));
        done(0, "");
    }
    function key(code, modifiers) {
        const event = {
            "key": code,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? [])) {
            const hit = find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }
    function put(id, path, kind) {
        disk[path] = id;
        daemon.store.items.append(daemon.store.row(id, kind, path.slice(path.lastIndexOf("/") + 1), path, 2048, Date.now(), true, ""));
    }
    function paths() {
        return Array.from({
            "length": daemon.store.items.count
        }, (_, i) => daemon.store.items.get(i).path);
    }
    function moves() {
        return ran.filter(a => a[0] === "mv").map(a => a.slice(1).join(" "));
    }
    function clipRows() {
        return Array.from({
            "length": daemon.feed.rows.count
        }, (_, i) => daemon.feed.rows.get(i).id + ":" + daemon.feed.rows.get(i).label);
    }
    function entry(id, text, pinned) {
        return {
            "id": id,
            "preview": text,
            "isImage": false,
            "mimeType": "text/plain",
            "size": text.length,
            "timestamp": 1000 + id,
            "pinned": pinned
        };
    }

    readonly property var field: find(face, n => n.fieldHeight !== undefined && n.parent === batch)
    readonly property var batch: find(face, n => n.clash !== undefined && n.plan !== undefined)
    readonly property var line: find(batch, n => n.elide !== undefined)

    // Answers on the next turn, as the socket does; the history is newest first
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property int revision: 1
        property var history: [h.entry(9, "12 rue des Lilas, 75011 Paris", true), h.entry(8, "note eight", false), h.entry(7, "Bien cordialement", true)]
        property var log: []

        function change(id, pinned) {
            history = pinned === null ? history.filter(e => e.id !== id) : history.map(e => e.id === id ? Object.assign({}, e, {
                    "pinned": pinned
                }) : e);
            Qt.callLater(() => clipboardStateUpdate({
                    "revision": ++revision
                }));
        }
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            Qt.callLater(() => callback(reply(method, params)));
        }
        function reply(method, p) {
            if (method === "clipboard.search") {
                const hits = history.filter(e => e.preview.includes(p.query) && (p.pinned === undefined || e.pinned === p.pinned));
                return {
                    "result": {
                        "entries": hits.slice(p.offset, p.offset + p.limit),
                        "total": hits.length,
                        "hasMore": false
                    }
                };
            }
            if (method === "clipboard.unpinEntry")
                change(p.id, false);
            if (method === "clipboard.deleteEntry")
                change(p.id, null);
            return {
                "result": "ok"
            };
        }
    }
    QtObject {
        id: plugins

        property var state: ({
                "names": {
                    "7": "signature",
                    "8": "left over",
                    "x": "not an id"
                }
            })

        function loadPluginState(id, key, fallback) {
            return state[key] ?? fallback;
        }
        function savePluginState(id, key, value) {
            state[key] = JSON.parse(JSON.stringify(value));
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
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
            daemon.files.runner = h.fake;
            // Every path is there for the store's own stat
            daemon.store.runner = (argv, input, done) => done(0, "");
            daemon.pluginService = plugins;
            put("a", "/d/b.jpg", "image");
            put("b", "/e/notes", "folder");
            put("c", "/d/gone.pdf", "pdf");
            put("d", "/d/a.PNG", "image");
            put("e", "/d/src.tar.gz", "archive");
            daemon.store.items.setProperty(2, "missing", true);
        }, () => {
            // --- one tick: the usual rename of the current row ---
            face.select(1);
            daemon.tick("d");
            tally.check("one tick: F2 renames the current row, no batch", [key(Qt.Key_F2), face.batching, face.renaming], [true, false, "b"]);
            face.finishRename(null);
            // --- several ticks, in another order than the rows ---
            ["e", "c", "a"].forEach(id => daemon.tick(id));
            tally.check("the bar offers Rename…", daemon.stackActions.map(a => a.id).includes("rename"), true);
            tally.check("F2 opens the field at the foot", [key(Qt.Key_F2), face.batching, face.renaming], [true, true, null]);
            tally.check("row order, the missing file left out and counted", [batch.files.map(f => f.id), batch.skipped], [["a", "d", "e"], 1]);
            tally.check("a blank field: the rule in a line, and what is skipped", [batch.plan, line.text], [null, "x gives x1, x2…  ·  trip 05 starts at 05  ·  # places the number  ·  Skipped, no file: 1"]);
            field.text = "a/b";
            tally.check("a name that cannot be: said in the line, Enter moves nothing", [line.text, (batch.accept(), moves()), face.batching], ["A name cannot contain a slash", [], true]);
            disk["/d/trip 09.PNG"] = "other";
            field.text = "trip 08";
            tally.check("the names before Enter, each with its extension", line.text, "trip 08.jpg, trip 09.PNG, trip 10.tar.gz  ·  Skipped, no file: 1");
        }, () => {
            tally.check("typing rested: the disk was asked once, the name in the way is said", [ran.filter(a => a[0] === "find" && a.includes("0")), batch.clash, line.text],
                        [[["find", "/d/trip 08.jpg", "/d/trip 09.PNG", "/d/trip 10.tar.gz", "-maxdepth", "0", "-printf", "%p\\0"]], "trip 09.PNG", "trip 09.PNG already exists: nothing is renamed"]);
            batch.accept();
        }, () => {
            tally.check("Enter on a name in the way: nothing moved, the field stays", [moves(), paths(), face.batching], [[], ["/d/b.jpg", "/e/notes", "/d/gone.pdf", "/d/a.PNG", "/d/src.tar.gz"], true]);
            tally.check("Esc closes the field and is kept", [key(Qt.Key_Escape), face.batching, daemon.ticks.length], [true, false, 4]);
            // --- a file that fails in the middle ---
            delete disk["/d/a.PNG"];
            daemon.tick("b");
            key(Qt.Key_F2);
            field.text = "x";
            ran = [];
            batch.accept();
        }, () => {
            tally.check("each file moved by mv -n -T, in row order, a folder among them", moves(), ["-n -T -- /d/b.jpg /d/x1.jpg", "-n -T -- /e/notes /e/x2", "-n -T -- /d/src.tar.gz /d/x4.tar.gz"]);
            tally.check("the rows follow their files; the one that failed keeps its name", paths(), ["/d/x1.jpg", "/e/x2", "/d/gone.pdf", "/d/a.PNG", "/d/x4.tar.gz"]);
            tally.check("it stays ticked, the others are let go, and it is said", [daemon.ticks, ToastService.said[ToastService.said.length - 1], face.batching], [["d"], "3 of 4 renamed. The others stay ticked. ", false]);
            tally.check("the state file follows", plugins.state.items.map(it => it.name), ["x1.jpg", "x2", "gone.pdf", "a.PNG", "x4.tar.gz"]);
            // --- a file that takes the old name of another ticked one ---
            put("f", "/d/x2.jpg", "image");
            daemon.ticks = ["f", "a"];
            key(Qt.Key_F2);
            field.text = "x2";
            ran = [];
            batch.accept();
        }, () => {
            tally.check("a name another ticked file leaves: that file moves first", [moves(), paths()],
                        [["-n -T -- /d/x2.jpg /d/x3.jpg", "-n -T -- /d/x1.jpg /d/x2.jpg"], ["/d/x2.jpg", "/e/x2", "/d/gone.pdf", "/d/a.PNG", "/d/x4.tar.gz", "/d/x3.jpg"]]);
            // --- a blank name, and no file at all ---
            daemon.ticks = ["a", "b"];
            key(Qt.Key_F2);
            ran = [];
            batch.accept();
            tally.check("Enter on a blank field: closed, nothing ran", [face.batching, ran.length], [false, 0]);
            daemon.store.items.setProperty(3, "missing", true);
            daemon.ticks = ["c", "d"];
            const toasts = ToastService.shown;
            tally.check("only missing files ticked: no field, a word why", [key(Qt.Key_F2), face.batching, ToastService.shown], [true, false, toasts + 1]);
            daemon.ticks = [];

            // --- named clipboard entries ---
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the saved names come back for pinned entries; the others are dropped at the first read", [clipRows(), plugins.state.names], [["9:", "7:signature", "8:"], {
                        "7": "signature"
                    }]);
            face.show(0);
        }, () => {
            tally.check("F2 on a pinned entry: its title is a field", [key(Qt.Key_F2), face.renaming], [true, 9]);
            face.finishRename("  adresse ");
            tally.check("named: the row's label, and only id and name in the state", [clipRows()[0], plugins.state.names, JSON.stringify(plugins.state).includes("Lilas")], ["9:adresse", {
                        "7": "signature",
                        "9": "adresse"
                    }, false]);
            const title = find(face, n => n.text === "adresse" && n.elide !== undefined);
            tally.check("the name is the row's title, the content under it", [title !== null, find(face, n => n.text === "12 rue des Lilas, 75011 Paris" && n.parent === title?.parent) !== null], [true, true]);
            face.show(2);
        }, () => {
            const toasts = ToastService.shown;
            tally.check("F2 on an entry that is not pinned: no field, how to", [(key(Qt.Key_F2), face.renaming), ToastService.said[ToastService.said.length - 1], ToastService.shown], [null, "Pin it first (Ctrl+S), then name it  ", toasts + 1]);
            tally.check("a held or masked secret is never named, and is told nothing", [daemon.naming(daemon.feed.rows, {
                    "id": -1,
                    "kind": "secret",
                    "pinned": false
                }), daemon.naming(daemon.feed.rows, {
                    "id": 5,
                    "kind": "otp",
                    "pinned": true
                }), ToastService.shown], [false, false, toasts + 1]);
            daemon.feed.name(8, "nope");
            tally.check("the feed refuses a name for an entry that is not pinned", plugins.state.names["8"], undefined);
            dms.log = [];
            face.search.text = "ADR";
        }, () => {
            tally.check("while entries are named, a read asks for the pinned entries, then for the words", dms.log.filter(l => l.startsWith("clipboard.search")), ['clipboard.search {"query":"","pinned":true,"limit":5000,"offset":0}', 'clipboard.search {"query":"ADR","limit":100,"offset":0}']);
            tally.check("the entry is found by its name, which its content does not hold", clipRows(), ["9:adresse"]);
            face.search.text = "";
        }, () => {
            face.show(0);
        }, () => {
            key(Qt.Key_F2);
            face.finishRename("");
            tally.check("an empty name takes the name away", [clipRows()[0], plugins.state.names], ["9:", {
                        "7": "signature"
                    }]);
            daemon.togglePin(daemon.feed.rows, 1);
        }, () => {
            tally.check("unpinned: the name goes", [clipRows(), plugins.state.names], [["9:", "8:", "7:"], {}]);
            dms.change(7, true);
        }, () => {
            daemon.feed.name(7, "signature");
            daemon.feed.name(9, "adresse");
            daemon.remove(daemon.feed.rows, daemon.feed.indexOf(9));
            // Held 5 s for Ctrl+Z, the name with it; the time over sends the delete
            tally.check("held for undo: the name stays meanwhile", plugins.state.names, {
                "7": "signature",
                "9": "adresse"
            });
            daemon.commit();
        }, () => {
            tally.check("deleted: the name goes with the entry", plugins.state.names, {
                "7": "signature"
            });
            // Unpinned from DMS's own history
            dms.change(7, false);
        }, () => {
            tally.check("unpinned elsewhere: the name goes at the next read", [clipRows(), plugins.state.names], [["8:", "7:"], {}]);
        }]

    // 700 ms after the step before has ended: a repeating Timer catches up after a slow step
    // (the first ticks and renames take most of a second offscreen) and fires the next at once,
    // before the field's 200 ms check has asked the disk
    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
