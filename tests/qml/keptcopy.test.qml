import QtQuick

// A file the shelf copies when it is kept (one of the drive, one under /tmp): its source wears the
// check of what is on the shelf (daemon.shelfPaths) and is not kept twice, also while the copy runs
// and after a restart, the source being in the state. Made-up paths, a fake file system that holds
// the copy's check until the test answers it. Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string cache: "/fake/home/.cache/dms-shelf"
    // The stat of a copy not answered yet
    property var held: null

    ShelfDaemon {
        id: daemon

        mock: false
    }
    QtObject {
        id: plugins

        property var state: ({
                "items": [
                    {
                        "id": "iold",
                        "kind": "pdf",
                        "name": "report.pdf",
                        "path": h.cache + "/iold-report.pdf",
                        "size": 9,
                        "added": Date.now(),
                        "pinned": true,
                        "hue": "",
                        "cloud": "",
                        "origin": h.cache + "/drive/Proton/report.pdf"
                    }
                ]
            })
        function loadPluginState(id, key, def) {
            return state[key] ?? def;
        }
        function savePluginState(id, key, value) {
            state = Object.assign({}, state, {
                [key]: JSON.parse(JSON.stringify(value))
            });
        }
    }
    Tally {
        id: tally
    }

    function count() {
        return daemon.store.items.count;
    }

    Component.onCompleted: {
        const store = daemon.store;
        store.cacheRoot = h.cache;
        store.home = "/fake/home";
        store.runtimeDir = "/run/fake";
        store.runner = (argv, input, done) => {
            const last = argv[argv.length - 1];
            if (argv[0] === "stat" && last.startsWith(h.cache + "/i"))
                h.held = done;
            else
                done(argv[0] === "find" ? 1 : 0, argv[0] === "stat" ? "12 regular file\n" : "");
        };
        // A restart: the state comes back, its copy still knows the file it was taken from
        store.pluginService = plugins;
        tally.check("after a restart, the drive's file of a copy kept wears its check", [count(), daemon.shelfPaths[h.cache + "/drive/Proton/report.pdf"], daemon.shelfPaths[h.cache + "/iold-report.pdf"]], [1, true, true]);
        tally.check("kept again: refused, nothing added", [daemon.shelve(h.cache + "/drive/Proton/report.pdf", true, {}), count()], [false, 1]);

        tally.check("a file under /tmp kept: taken", daemon.shelve("/tmp/drag/x.pdf", false, {}), true);
        tally.check("kept again while it is copied: refused, no row yet", [daemon.shelve("/tmp/drag/x.pdf", false, {}), count(), h.held !== null], [false, 1, true]);
        h.held(0, "12 regular file\n");
        const row = daemon.store.items.get(0);
        tally.check("the copy lands: its row has the copy's path, the source and the copy wear the check", [count(), row.path.startsWith(h.cache + "/"), row.origin, daemon.shelfPaths["/tmp/drag/x.pdf"], daemon.shelfPaths[row.path]], [2, true, "/tmp/drag/x.pdf", true, true]);
        tally.check("kept again once there: refused", [daemon.shelve("/tmp/drag/x.pdf", false, {}), count()], [false, 2]);
        tally.check("the state keeps the source", plugins.state.items[0].origin, "/tmp/drag/x.pdf");
        // Its source to the Trash from a column (ui/Columns.qml standFor): the copy stays on the shelf, as trash() leaves it
        const entry = {
            "id": "column",
            "kind": "pdf",
            "title": "x.pdf",
            "path": "/tmp/drag/x.pdf",
            "missing": false
        };
        daemon.discard({
            "count": 1,
            "files": true,
            "get": i => i === 0 ? entry : undefined
        }, 0, false);
        tally.check("the source's Trash dialog does not say the copy leaves the shelf", daemon.confirm.confirmMessage, "In /tmp/drag\n\nYou can restore it from the Trash.");
        daemon.confirm._activate(0);
        daemon.store.remove(row.id);
        tally.check("its row gone, the source no longer wears the check", daemon.shelfPaths["/tmp/drag/x.pdf"], undefined);
        tally.finish();
    }
}
