import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek
import "core/peek/Text.js" as Texts

// The Text family's preview (ui/peek/TextPeek.qml) on real store rows, with a fake runner in
// place of stat, head, jq, tail, wc and bat: a JSON file is read by head and tidied by jq on
// stdin, its raw text kept when jq cannot or the file is past 1 MiB; a log's end is read by tail,
// numbered from wc's count, opened at its end, unnumbered past 64 MiB; Source's card shows them;
// a run still going when the selection moves is killed. Rows are larger than the editor takes,
// so the preview stays. Every file is made up and nothing is read. Run with tests/qml/run.sh.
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
    // Source's own bat runs are its business: only this view's programs are taken
    function take() {
        const out = h.runs.filter(r => r.argv[0] !== "bat");
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    function kills() {
        const out = h.killed.filter(k => k !== "bat");
        h.killed = [];
        return out;
    }

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 2000000, Date.now(), false, ""), {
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
        return find(face, o => o.tail !== undefined && o.covers !== undefined && o.file !== undefined);
    }
    function source() {
        return find(view(), o => o.painted !== undefined && o.file !== undefined);
    }

    readonly property string pretty: "{\n  \"a\": 1,\n  \"b\": [\n    1,\n    2\n  ]\n}\n"
    readonly property string many: Array.from({ "length": 300 }, (_, i) => "line " + i).join("\n") + "\n"

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "bat": true
            };
            ["data.json", "bad.json", "huge.json", "slow.json", "app.log", "giant.log"].forEach(n => h.add(n));
            pick("data.json");
        }, () => {
            const stat = take();
            tally.check("a JSON file: stat first, its path after --", stat.map(r => r.argv), [Peek.statArgv(path("data.json"))]);
            answer(stat[0], "1700000000 17");
            const head = take();
            tally.check("then head reads its first MiB", head.map(r => r.argv), [Texts.headArgv(path("data.json"))]);
            answer(head[0], "{\"a\":1,\"b\":[1,2]}");
            const jq = take();
            tally.check("jq tidies what head read, on stdin", [jq.map(r => r.argv), jq[0]?.on.input], [[Texts.jqArgv()], "{\"a\":1,\"b\":[1,2]}"]);
            answer(jq[0], h.pretty);
        }, () => {
            tally.check("jq's text in Source's card, numbered from 1, no path for bat", [view().covers, source()?.visible, source()?.text, view().file.first, view().file.path, view().file.cut], [true, true, h.pretty, 1, "", false]);
            tally.check("it wants its whole height wide", view().natural > 0, true);
            pick("bad.json");
        }, () => {
            answer(take()[0], "1700000001 4");
            answer(take()[0], "{bad");
            answer(take()[0], "", 5);
        }, () => {
            tally.check("jq cannot parse it: the raw text shows", [view().covers, view().file.text], [true, "{bad"]);
            pick("huge.json");
        }, () => {
            answer(take()[0], "1700000002 2000000");
            answer(take()[0], "{\"cut\":");
            tally.check("past 1 MiB: no jq, the raw start said cut", [take().length, view().file.text, view().file.cut], [0, "{\"cut\":", true]);
            pick("slow.json");
        }, () => {
            answer(take()[0], "1700000003 30");
            tally.check("head still reading", take().map(r => r.argv[0]), ["head"]);
            pick("app.log");
        }, () => {
            tally.check("moving on kills head still going, the card empties", [kills(), view().covers], [["head"], false]);
            const stat = take();
            answer(stat[0], "1700000004 200000");
            const tail = take();
            tally.check("a log: tail reads its last 64 KiB, the path after --", tail.map(r => r.argv), [Texts.tailArgv(path("app.log"))]);
            answer(tail[0], "partial\n" + h.many);
            const wc = take();
            tally.check("then wc counts its lines", wc.map(r => r.argv), [Texts.wcArgv(path("app.log"))]);
            answer(wc[0], "5000 " + path("app.log") + "\n");
        }, () => {
            tally.check("its whole last lines, the first numbered as in the file", [view().file.text, view().file.first, view().file.cut], [h.many, 4701, false]);
        }, () => {
            const card = view().card;
            tally.check("the card opens at its end", [card !== null, card.contentHeight > card.height, Math.abs(card.contentY - (card.contentHeight - card.height)) < 1], [true, true, true]);
            pick("giant.log");
        }, () => {
            answer(take()[0], "1700000005 100000000");
            answer(take()[0], "partial\nx\ny\n");
            tally.check("past 64 MiB: no wc, the lines unnumbered", [take().length, view().file.text, view().file.first], [0, "x\ny\n", 0]);
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
