import QtQuick
import "run"
import "core/Stack.js" as Stack
import "core/Queue.js" as Queue

// core/Stack.js and core/Queue.js in the real QML engine (their .import of Catalogue's tables
// and Detect), and a stack's ZIP and PDF merge run by run/Jobs.qml as they are, against a fake
// runner: nothing runs for real. Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string base: "/made/up/.cache/dms-shelf"
    property var ended: []

    QtObject {
        id: fake
        property var calls: []
        function spawn(argv, on) {
            calls.push({ argv, on });
            return { "kill": () => {} };
        }
        function play(lines, code) {
            const call = calls[calls.length - 1];
            for (let i = 0; call.on.stdout && i < lines.length; i++)
                call.on.stdout(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }
    Tools {
        id: tools
        runner: fake
    }
    Jobs {
        id: jobs
        tools: tools
        cache: h.base
        onFinished: (id, ok, out, error) => h.ended.push([ok, out, error])
    }
    Tally {
        id: tally
    }

    function argv() {
        return fake.calls[fake.calls.length - 1].argv;
    }
    function row(id) {
        return jobs.items.get(jobs.indexOf(id));
    }

    Timer {
        running: true
        onTriggered: {
            try {
                h.steps();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
            tally.finish();
        }
    }

    function steps() {
        fake.play(["7z"], 0);
        const shelf = [{ "id": "a", "kind": "pdf", "path": "/made/up/a.pdf", "missing": false }, { "id": "b", "kind": "pdf", "path": "/made/up/b.pdf", "missing": false },
                       { "id": "d", "kind": "folder", "path": "/made/up/dir", "missing": false }];
        const ticks = Stack.toggle(Stack.toggle(Stack.toggle([], "b"), "a"), "d");
        tally.check("actions of PDFs and a folder", Stack.actions(Stack.picked(ticks, shelf)).map(a => a.id), ["drag", "zip", "rename"]);
        tally.check("actions of two PDFs", Stack.actions(Stack.picked(["b", "a"], shelf)).map(a => a.id), ["drag", "zip", "merge", "rename"]);

        // --- ZIP through Jobs, as the daemon will start it
        const z = Stack.job("zip", Stack.picked(ticks, shelf));
        const id = jobs.start(z.choice, z.input, Object.assign({ "kind": "stack" }, z.opts));
        const dir = h.base + "/jobs/" + id;
        tally.check("a fresh folder first", argv()[0], "mkdir");
        fake.play([], 0);
        tally.check("then 7z, tick order", argv(), ["7z", "a", "-bsp1", "-bso0", "-tzip", "-spd", "--", dir + "/Shelf.zip", "/made/up/b.pdf", "/made/up/a.pdf", "/made/up/dir"]);
        tally.check("7z reads chunks", fake.calls[fake.calls.length - 1].on.chunks, true);
        fake.play(["  40%"]);
        tally.check("7z progress", row(id).progress, 0.4);
        fake.play([], 0);
        tally.check("the archive is the result", [row(id).ok, row(id).out, h.ended[0]], [true, dir + "/Shelf.zip", [true, dir + "/Shelf.zip", ""]]);

        // --- merge: qpdf is missing here, so the job ends at once with its sentence
        const m = Stack.job("merge", Stack.picked(["b", "a"], shelf));
        const mid = jobs.start(m.choice, m.input, Object.assign({ "kind": "stack" }, m.opts));
        tally.check("merge argv", m.choice.argv(m.input, "/o", m.opts), ["qpdf", "--empty", "--pages", "/made/up/b.pdf", "/made/up/a.pdf", "--", "/o/b-merged.pdf"]);
        tally.check("a missing qpdf ends the merge", [row(mid).done, row(mid).ok, row(mid).error], [true, false, "qpdf is not installed."]);

        tally.check("join and drag data", [Stack.join(["one\n", "two"]), Stack.mime([shelf[0]], ["t"], "")["text/plain"]], ["one\ntwo", "t"]);

        // --- Queue in the engine
        let q = Queue.start([{ "id": 3, "kind": "text", "title": "x", "plain": "x" }, { "id": "s0", "type": "otp", "masked": "******" }]);
        q = Queue.add(q, { "id": 4, "kind": "otp", "title": "482916", "plain": "482916" });
        tally.check("queue counter", Queue.counter(q), ["%1 of %2", 1, 3]);
        const r = Queue.next(q);
        tally.check("a paste gives the first", [r.item.id, Queue.counter(r.queue)], [3, ["%1 of %2", 2, 3]]);
        tally.check("secrets masked", r.queue.items.map(it => it.text), ["x", "******", "******"]);
        tally.check("cancel", Queue.cancel(r.queue).on, false);
    }
}
