import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Code.js" as Code

// The code view of the clipboard tab (ui/Source.qml) on the real feed, with a fake DMSService
// and a fake runner in place of bat and python3: bat gets the shown entry's text on stdin, its
// fixed argv never holds it, one run per entry (kept after), a run is killed when the
// selection moves on; nothing runs for prose, a held secret or at rest; without bat the text
// shows uncoloured; JSON breaks are named, YAML is checked and formatted through python3, and
// Format's result goes to the clipboard like any transform. Made-up entries only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property var texts: ({
            "1": "def add(a, b):\n    return a + b\n\nprint(add(1, 2))",
            "2": "{\n  \"a\": 1,\n  \"b\": 2\n  \"c\": 3\n}",
            "3": "name: demo\nitems:\n  - one\n  - two",
            "4": "made up words for a test, nothing more",
            "5": "for f in *.txt; do\n\techo \"$f\"\n\twc -l \"$f\"\ndone",
            "6": "{\"a\": [1, 2]}"
        })
    function entry(id) {
        return {
            "id": id,
            "preview": h.texts[id],
            "isImage": false,
            "mimeType": "text/plain",
            "size": h.texts[id].length,
            "timestamp": Math.floor(Date.now() / 1000) - 300,
            "pinned": false
        };
    }

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var pending: []
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            pending.push({
                "method": method,
                "params": params,
                "callback": callback
            });
        }
        function sent() {
            const out = log;
            log = [];
            return out;
        }
        function answer(method) {
            const i = pending.findIndex(p => p.method === method);
            if (i < 0)
                return false;
            const p = pending.splice(i, 1)[0];
            p.callback(p.method === "clipboard.search" ? {
                "result": {
                    "entries": [1, 2, 3, 4, 5, 6].map(id => h.entry(id)),
                    "total": 6,
                    "hasMore": false
                }
            } : p.method === "clipboard.getEntry" ? {
                "result": {
                    "id": p.params.id,
                    "isImage": false,
                    "data": Actions.toBase64(h.texts[p.params.id] ?? "x")
                }
            } : {
                "result": "ok"
            });
            return true;
        }
    }

    QtObject {
        id: clipboard
        function pasteEntry(entry, close) {
            close();
        }
        function pasteClipboard(close) {
            close();
        }
    }

    // bat and python3 as the code view and the daemon start them: nothing runs, each run waits
    // for the test to answer it
    property var runs: []
    property var killed: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            const run = {
                "argv": argv,
                "on": on
            };
            h.runs.push(run);
            return {
                "kill": () => h.killed.push(argv[0])
            };
        }
    }
    function programs() {
        return h.runs.filter(r => r.argv[0] === "bat" || r.argv[0] === "python3");
    }
    function take() {
        const out = programs();
        h.runs = [];
        return out;
    }
    function finish(run, out, code) {
        run.on.stdout(out);
        run.on.exit(code ?? 0);
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        clipboard: clipboard
        tab: "clipboard"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = kid !== node && find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }
    // children and data overlap: each item is visited once
    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            walk(kid, test, out, seen);
        return out;
    }
    // Found once the face is up: a binding on children would ask for them again on each change
    property var view: null
    property var hero: null
    // The header's words, as shown
    function words() {
        return walk(view, o => o.word !== undefined && o.bare !== undefined && o.visible && o.word !== "", []).map(o => o.word);
    }
    function format() {
        return find(view, o => o.iconName !== undefined && o.tooltipText === "Format");
    }
    // The pane's own: its pill on top, its Format in the action row, its figures under the card
    function mark() {
        return find(face, o => o.said !== undefined && o.tone !== undefined);
    }
    function paneFormat() {
        return walk(face, o => o.iconName === "data_object" && o.tooltipText === "Format" && o.visible, []).filter(o => !walk(view, k => k === o, []).length);
    }
    function figures() {
        return walk(face, o => o.caption !== undefined && o.value !== undefined && o.ink !== undefined && o.visible, []).map(o => o.value + " " + o.caption);
    }
    function show(id) {
        face.show(daemon.feed.indexOf(id));
    }
    function fetched() {
        while (dms.answer("clipboard.getEntry")) {}
    }

    readonly property var steps: [() => {
            h.view = find(face, o => o.painted !== undefined && o.checked !== undefined);
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined);
            dms.answer("clipboard.search");
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "bat": true,
                "python3": true
            };
            h.take();
            show(1);
        }, () => {
            fetched();
        }, () => {
            const runs = h.take();
            tally.check("shown code runs bat once, its fixed argv", runs.map(r => r.argv), [["bat", "--no-config", "--color=always", "--paging=never", "--style=plain", "--wrap=never", "--theme=ansi", "--language", "py"]]);
            tally.check("the text goes on stdin, never in argv", [runs[0]?.on.input, runs[0]?.argv.some(a => a.includes("add"))], [h.texts[1], false]);
            tally.check("the code view takes the preview's place", [view.visible, hero.visible], [true, false]);
            tally.check("before bat answers, the text shows uncoloured", view.lines, Code.plain(h.texts[1]));
            tally.check("the header: language, figures, indentation", words(), ["Python", "4 lines · 49 characters", "4 spaces"]);
            h.finish(runs[0], "\x1b[34mdef\x1b[0m add(a, b):\n    \x1b[35mreturn\x1b[0m a + b\n\nprint(add(1, 2))\n");
            tally.check("bat's colours land as escaped rich text", view.lines.slice(0, 2), ["<span style=\"color:#aac7ff;\">def</span> add(a, b):", "    <span style=\"color:#d3bbff;\">return</span> a + b"]);
            tally.check("copied code: the pill says Code, no words under the card", [mark().said, figures()], [["%1", "", "Code"], []]);
            show(2);
        }, () => {
            fetched();
        }, () => {
            const runs = h.take();
            tally.check("a broken JSON is coloured as JSON", runs.map(r => r.argv[8]), ["json"]);
            tally.check("where it breaks, and no Format", [words().slice(-1)[0], format().visible], ["Line 4: Expected a comma", false]);
            h.killed = [];
            show(3);
        }, () => {
            tally.check("moving on kills the run still going", h.killed, ["bat"]);
            fetched();
        }, () => {
            const runs = h.take();
            tally.check("YAML: bat, and python3 checks it, the text on stdin", runs.map(r => [r.argv[0], r.argv.slice(-1)[0], r.on.input]), [["bat", "yaml", h.texts[3]], ["python3", "check", h.texts[3]]]);
            tally.check("python3 runs isolated, its script fixed", runs[1].argv.slice(0, 3), ["python3", "-I", "-c"]);
            tally.check("no Format before the check answers", format().visible, false);
            h.finish(runs[1], "OK\n");
            tally.check("valid YAML is said, and Format offered", [words().includes("Valid YAML"), format().visible], [true, true]);
            format().clicked();
            const again = h.take();
            tally.check("Format runs PyYAML on the text, through stdin", again.map(r => [r.argv.slice(-1)[0], r.on.input]), [["format", h.texts[3]]]);
            dms.sent();
            h.finish(again[0], "OK\nname: demo\nitems:\n- one\n- two\n");
            tally.check("the tidy copy goes to the clipboard as a new text", dms.sent(), ['clipboard.copy {"text":"name: demo\\nitems:\\n- one\\n- two"}']);
            dms.answer("clipboard.copy");
            show(1);
        }, () => {
            fetched();
        }, () => {
            tally.check("an entry shown again needs no new run", [h.take().length, view.lines[0]], [0, "<span style=\"color:#aac7ff;\">def</span> add(a, b):"]);
            tally.check("short lines: no fade at the card's right edge", find(view, o => o.gradient !== undefined && o.gradient !== null && o.width === Theme.spacingXL)?.visible, false);
            Theme.isLightMode = true;
        }, () => {
            const runs = h.take();
            tally.check("a theme switch runs bat again", runs.map(r => r.argv[0]), ["bat"]);
            h.finish(runs[0], "\x1b[34mdef\x1b[0m add(a, b):\n");
            tally.check("the light card gets the accent slots' glyphs", view.lines[0], "<span style=\"color:#1d4785;\">def</span> add(a, b):");
            Theme.isLightMode = false;
        }, () => {
            tally.check("back to dark: the kept colours, no new run", [h.take().length, view.lines[0]], [0, "<span style=\"color:#aac7ff;\">def</span> add(a, b):"]);
            show(4);
        }, () => {
            fetched();
        }, () => {
            // Copied prose opens in the pane's editor (ui/Editor.qml) in the preview's place
            tally.check("prose runs nothing and goes to the editor", [h.take().length, view.shows, hero.visible, find(face, o => o.undos !== undefined).shows], [0, false, false, true]);
            tally.check("prose keeps its Text pill and its figures", [mark().said, figures().length > 0], [["Text", ""], true]);
            daemon.secrets.hold("def leak():\n    return 'made-up-pass'\n\nprint(leak())");
        }, () => {
            const at = Array.from({
                "length": daemon.feed.rows.count
            }, (_, i) => daemon.feed.rows.get(i)).findIndex(r => r.id < 0);
            face.show(at);
        }, () => {
            fetched();
        }, () => {
            tally.check("a held secret reaches no program, its pane as before", [face.it?.id < 0, h.take().length, view.shows, hero.visible], [true, 0, false, true]);
            daemon.tools.present = {
                "python3": true
            };
            show(5);
        }, () => {
            fetched();
        }, () => {
            tally.check("without bat: no run, the same card uncoloured", [h.take().length, view.shows, view.lines], [0, true, Code.plain(h.texts[5])]);
            tally.check("tabs are named", words().slice(1), ["4 lines · 46 characters", "Tabs"]);
            show(6);
        }, () => {
            fetched();
        }, () => {
            tally.check("a JSON row says Valid JSON once: the pane's pill, not the header", [words().includes("Valid JSON"), mark().said], [false, ["Valid JSON", "success"]]);
            tally.check("and Format once: the pane's action row, not the header", [format().visible, paneFormat().length], [false, 1]);
            tally.check("its count of keys stays under the card", figures(), ["1 keys"]);
            dms.sent();
            paneFormat()[0].clicked();
            tally.check("JSON's Format indents by two, in JS", dms.sent(), ['clipboard.copy {"text":"{\\n  \\"a\\": [\\n    1,\\n    2\\n  ]\\n}"}']);
            dms.answer("clipboard.copy");
            h.take();
        }, () => {
            tally.check("at rest nothing runs", h.take().length, 0);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
