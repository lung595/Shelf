import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Parse.js" as Parse
import "core/peek/Misc.js" as Misc

// The Misc family's preview (ui/peek/MiscPeek.qml) on real store rows, with a fake runner in
// place of du, file, od and fc-scan: a folder covers the plain preview at once with its counts
// (the daemon's listing) and du's size, du given up after its time and killed; any other file
// says what file found and its first bytes as od shows them; a font fc-scan cannot name is said,
// the plain preview kept, and Qt never loads it; a run still going when the selection moves is
// killed. Every file is made up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var runs: []
    property var killed: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => h.killed.push(argv[0])
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    function kills() {
        const out = h.killed;
        h.killed = [];
        return out;
    }

    property var ids: ({})
    function add(name, kind) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, kind ?? Actions.kindOf(name), name, path(name), 3000, Date.now(), false, ""), {
            "src": "",
            "missing": false
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    function path(name) {
        return "/made/up/" + name;
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            walk(kid, test, out, seen);
        return out;
    }
    function find(node, test) {
        return walk(node, test, [])[0] ?? null;
    }
    function view() {
        return find(face, o => o.hex !== undefined && o.bytes !== undefined && o.host !== null);
    }
    function said(node) {
        return walk(node, o => o.text !== undefined && o.font !== undefined && o.visible && o.text !== "", []).map(o => o.text);
    }
    function hero() {
        return find(face, o => o.openable !== undefined && o.listing !== undefined);
    }

    readonly property string od: "000000 7f 45 4c 46 02 01 01 00 00 00 00 00 00 00 00 00  >.ELF............<\n000010\n"

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => {};
            // The daemon's own listing of a folder: one folder and two files
            daemon.files.runner = (argv, done) => done(0, argv[0] === "stat" ? "1700000000\n" : "d\t4096\tsub\0f\t10\ta.txt\0f\t20\tb.txt\0");
            daemon.tools.present = {
                "dnf": true,
                "file": true,
                "fc-scan": true
            };
            h.add("made.ttf");
            h.add("blob.bin");
            h.add("Other", "folder");
            h.add("Fonts", "folder");
            pick("Fonts");
        }, () => {
            const du = take();
            tally.check("a folder: du weighs it, the path after --", du.map(r => r.argv), [Misc.duArgv(path("Fonts"))]);
            tally.check("it covers the plain preview at once, its entries counted", [view().covers, hero().visible, said(view()).includes("1 folders, 2 files · Measuring…")], [true, false, true]);
            tally.check("its entries listed", ["sub", "a.txt", "b.txt"].every(n => said(view()).includes(n)), true);
            answer(du[0], "123456\t" + path("Fonts"));
            tally.check("du's size beside", said(view()).includes("1 folders, 2 files · " + Parse.size(123456)), true);
            pick("Other");
        }, () => {
            tally.check("another folder weighed", take().map(r => r.argv), [Misc.duArgv(path("Other"))]);
            find(view(), o => o.interval === Misc.most.weigh).triggered();
            tally.check("du too long: killed, said", [kills(), said(view()).some(t => t.endsWith("Too large to measure in 5 s"))], [["du"], true]);
            pick("blob.bin");
        }, () => {
            const runs = take();
            tally.check("any other file: file twice and od, each path after --", runs.map(r => r.argv), [Misc.mimeArgv(path("blob.bin")), Misc.aboutArgv(path("blob.bin")), Misc.hexArgv(path("blob.bin"))]);
            tally.check("nothing covers before they answered", view().covers, false);
            answer(runs[0], "application/x-executable");
            answer(runs[1], "ELF 64-bit LSB executable");
            answer(runs[2], h.od);
            tally.check("what it is, its type and size, its first bytes", [view().covers, said(view()).includes("ELF 64-bit LSB executable"), said(view()).includes("application/x-executable · " + Parse.size(3000)),
                                                                          said(view()).includes(Misc.hex(h.od))], [true, true, true, true]);
            pick("made.ttf");
        }, () => {
            const fc = take();
            tally.check("a font: fc-scan names it, the path after --", fc.map(r => r.argv), [Misc.fontArgv(path("made.ttf"))]);
            pick("blob.bin");
        }, () => {
            tally.check("moving on kills fc-scan still going", kills(), ["fc-scan"]);
            take().forEach(r => answer(r, "", 1));
            tally.check("file and od fail: said, the plain preview kept", [view().fault, view().covers, hero().visible], ["This file cannot be read", false, true]);
            pick("made.ttf");
        }, () => {
            answer(take()[0], "", 1);
            tally.check("a font fc-scan cannot name: said, never loaded, the plain preview kept", [view().fault, view().covers, find(view(), o => o.sourceComponent !== undefined && o.styleName !== undefined)?.active, hero().visible],
                        ["This font cannot be shown", false, false, true]);
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
        }]

    Timer {
        property int step: 0
        // Room for a busy machine: at 700 ms a step could look before the preview had asked du
        interval: 1200
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
