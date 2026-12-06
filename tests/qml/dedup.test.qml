import QtQuick
import "store"

// store/ShelfStore.qml addFile: the same path added twice gives the same row, also while the
// first add is still being checked (its stat not answered yet) or copied. A failed check frees the path.
// Made-up paths only, a fake runner that holds each stat until the test answers it.
// Run with tests/qml/run.sh.
Item {
    id: h

    // The stat calls not answered yet: [path, done]
    property var held: []

    ShelfStore {
        id: store
        home: "/fake/home"
        cacheRoot: "/fake/home/.cache/dms-shelf"
        runtimeDir: "/run/fake"
        runner: (argv, input, done) => {
            if (argv[0] === "stat")
                h.held = h.held.concat([[argv[argv.length - 1], done]]);
            else
                done(0, "");
        }
    }
    Tally {
        id: tally
    }

    function answer(size) {
        const [path, done] = h.held.shift();
        h.held = h.held.slice();
        size < 0 ? done(1, "") : done(0, size + " regular file\n");
    }

    Component.onCompleted: {
        const a = store.addFile("/fake/home/a.png");
        const b = store.addFile("file:///fake/home/a.png");
        tally.check("added again while its check runs: the same id, one stat", [a !== "", b === a, h.held.length], [true, true, 1]);
        answer(300);
        tally.check("one row once it lands", [store.items.count, store.items.get(0).id], [1, a]);
        tally.check("added again once on the shelf: its id, no new row, no stat", [store.addFile("/fake/home/a.png"), store.items.count, h.held.length], [a, 1, 0]);
        const other = store.addFile("/fake/home/b.png");
        tally.check("another path is another row", [other !== "" && other !== a, h.held.length], [true, 1]);
        answer(-1);
        const again = store.addFile("/fake/home/b.png");
        tally.check("a failed check frees its path: a new id, a new check", [again !== "" && again !== other, h.held.length], [true, 1]);
        answer(5);
        tally.check("which lands", store.items.count, 2);
        // A file under /tmp is copied in: its source stays taken until the copy is checked too
        const tmp = store.addFile("/tmp/drag/c.pdf");
        answer(7);
        tally.check("added again while it is copied: the same id, no second copy", [store.addFile("/tmp/drag/c.pdf"), h.held.map(([path]) => path.startsWith(store.cacheRoot + "/")), store.items.count], [tmp, [true], 2]);
        answer(7);
        tally.check("one row, the copy's, which matches its source", [store.items.count, store.items.get(0).id, store.items.get(0).origin, store.idOfPath("/tmp/drag/c.pdf"), Object.keys(store._probing)], [3, tmp, "/tmp/drag/c.pdf", tmp, []]);
        tally.finish();
    }
}
