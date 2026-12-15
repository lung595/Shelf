import QtQuick
import "store"

// store/ShelfStore.qml against a fake file system (the runner) and a fake PluginService: the hybrid
// copy rule, a new session keeping only pinned items, the orphan sweep, a vanished source marked
// missing, a secret refused with no file and no state entry, metadata-only state, expiry on one
// timer that stops when only pinned items are left, and empty-after-drop. Made-up data only.
// Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string cache: "/fake/home/.cache/dms-shelf"
    readonly property string token: "ghp_" + "Zx9".repeat(12)
    readonly property string note: "a made-up note for the shelf"
    readonly property string picture: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAAB"
    property var secrets: []
    property int failures: 0
    property string failedId: ""
    property var ids: ({})

    // A tiny file system: path -> { size, dir, link }; "marker" says whether this session already ran
    QtObject {
        id: fs
        property var files: ({})
        property bool marker: false
        property var calls: []
        function put(path, entry) {
            const f = Object.assign({}, files);
            f[path] = entry;
            files = f;
        }
        function drop(path) {
            const f = Object.assign({}, files);
            delete f[path];
            files = f;
        }
        function real(path) {
            const out = [];
            for (const part of path.split("/"))
                part === ".." ? out.pop() : part && part !== "." && out.push(part);
            const p = "/" + out.join("/");
            return files[p]?.link ?? p;
        }
        function run(argv, input, done) {
            calls = calls.concat([{ argv, input }]);
            const last = argv[argv.length - 1];
            switch (argv[0]) {
            case "mkdir":
                done(marker ? 1 : 0, "");
                marker = true;
                return;
            case "install":
                if (argv[1] === "-d")
                    return done(0, "");
                if (!files[argv[5]])
                    return done(1, "");
                put(last, { size: files[argv[5]].size });
                return done(0, "");
            case "sh":
                // refresh's batch: one size per path, "-" for a gone one
                if (argv[1] === "-c")
                    return done(0, argv.slice(4).map(p => files[real(p)] ? (files[real(p)].dir ? 4096 : files[real(p)].size) : "-").join("\n") + "\n");
                put(argv[2] + "/" + argv[3], { size: input.length });
                return done(0, "");
            case "stat": {
                const f = files[real(last)];
                return f ? done(0, (f.dir ? 4096 : f.size) + (f.dir ? " directory\n" : " regular file\n")) : done(1, "");
            }
            case "realpath": {
                const r = argv.slice(3).map(real);
                return r.every(p => files[p] || p === h.cache) ? done(0, r.join("\n") + "\n") : done(1, "");
            }
            case "rm":
                // -r: a folder with what it holds
                for (const p of Object.keys(files))
                    if (p === last || p.startsWith(last + "/"))
                        drop(p);
                return done(0, "");
            case "find":
                // -maxdepth 2 -printf %P: the paths under the cache, two levels down
                return done(0, Object.keys(files).filter(p => p.startsWith(h.cache + "/")).map(p => p.slice(h.cache.length + 1)).filter(p => p.split("/").length <= 2).join("\n") + "\n");
            }
            done(127, "");
        }
    }

    component FakeService: QtObject {
        property var state: ({})
        function loadPluginState(id, key, def) {
            return state[key] !== undefined ? JSON.parse(JSON.stringify(state[key])) : def;
        }
        function savePluginState(id, key, value) {
            const s = Object.assign({}, state);
            s[key] = JSON.parse(JSON.stringify(value));
            state = s;
        }
    }
    FakeService {
        id: plugins
    }
    FakeService {
        id: plugins2
    }

    ShelfStore {
        id: store
        runner: fs.run
        home: "/fake/home"
        cacheRoot: h.cache
        runtimeDir: "/run/fake"
        onSecret: text => h.secrets = h.secrets.concat([text])
        onFailed: id => {
            h.failures++;
            h.failedId = id;
        }
    }
    // A plugin reload in the same session: gets the service later, as the daemon would hand it
    ShelfStore {
        id: again
        runner: fs.run
        home: "/fake/home"
        cacheRoot: h.cache
        runtimeDir: "/run/fake"
    }
    Tally {
        id: tally
    }

    function row(id) {
        const i = store.indexOf(id);
        return i < 0 ? null : store.items.get(i);
    }
    function rowIds(s) {
        const out = [];
        for (let i = 0; i < s.items.count; i++)
            out.push(s.items.get(i).id);
        return out;
    }
    function ran(cmd) {
        return fs.calls.filter(c => c.argv[0] === cmd);
    }

    Component.onCompleted: {
        const now = Date.now();
        fs.put(cache + "/ip-keep.png", { size: 10 });
        fs.put(cache + "/i9-old.png", { size: 20 });
        fs.put(cache + "/iu-gone.txt", { size: 5 });
        // A job's folder left by a quit mid-job, and the jobs folder itself
        fs.put(cache + "/jobs", { dir: true });
        fs.put(cache + "/jobs/j1", { dir: true });
        fs.put(cache + "/jobs/j1/part.mp4", { size: 3 });
        fs.put("/fake/home/Pictures/a b.png", { size: 300 });
        fs.put("/fake/home/Docs", { dir: true });
        fs.put("/tmp/drag/x.pdf", { size: 4000 });
        fs.put("/fake/outside.txt", { size: 7 });
        fs.put(cache + "/link", { link: "/fake/outside.txt" });
        plugins.state = {
            items: [
                { id: "ip", kind: "image", name: "keep.png", path: cache + "/ip-keep.png", size: 10, added: now - 9 * 86400000, pinned: true, hue: "", origin: "/tmp/drag/keep.png" },
                { id: "im", kind: "pdf", name: "lost.pdf", path: "/fake/home/lost.pdf", size: 1, added: now, pinned: true, hue: "#FF8A7A" },
                { id: "iu", kind: "doc", name: "gone.txt", path: cache + "/iu-gone.txt", size: 5, added: now, pinned: false, hue: "" }
            ]
        };
        tally.check("idle before load: no rows, no timer", [store.items.count, store.armed, store.loaded], [0, false, false]);
        store.pluginService = plugins;
    }

    readonly property var steps: [() => {
            tally.check("a new session keeps only the pinned items", rowIds(store), ["ip", "im"]);
            tally.check("the sweep deleted the orphans in the cache, not the pinned copy or the outside file",
                [!!fs.files[cache + "/i9-old.png"], !!fs.files[cache + "/iu-gone.txt"], !!fs.files[cache + "/ip-keep.png"], !!fs.files["/fake/outside.txt"]], [false, false, true, true]);
            tally.check("the sweep deleted a job's folder left behind, whole, and kept the jobs folder",
                [!!fs.files[cache + "/jobs/j1"], !!fs.files[cache + "/jobs/j1/part.mp4"], !!fs.files[cache + "/jobs"]], [false, false, true]);
            tally.check("a pinned item whose source vanished is marked missing", [row("ip").missing, row("im").missing], [false, true]);
            tally.check("a loaded copy keeps the file it was taken from, and matches it; an older row has none", [row("ip").origin, store.idOfPath("/tmp/drag/keep.png"), row("im").origin], ["/tmp/drag/keep.png", "ip", ""]);
            tally.check("only pinned items: no timer", store.armed, false);
            fs.calls = [];

            h.ids.ref = store.addFile("file:///fake/home/Pictures/a%20b.png");
            const r = row(h.ids.ref);
            tally.check("a file in the home is referenced", [r.path, r.name, r.kind, r.size, r.pinned, r.missing], ["/fake/home/Pictures/a b.png", "a b.png", "image", 300, false, false]);
            tally.check("and nothing was copied", fs.calls.filter(c => c.argv[0] === "install" || c.argv[0] === "sh").length, 0);
            tally.check("its row has the face's shape: title, encoded url, picture, format and size line, no action",
                [r.title, r.url, r.src, r.sub, r.plain, r.tint, r.ttl, r.left, r.op, r.progress, r.done, r.ok, r.revealed, r.next, r.nextOk],
                ["a b.png", "file:///fake/home/Pictures/a%20b.png", "file:///fake/home/Pictures/a%20b.png", "PNG · 300 B", "", "", 0, 0, "", 0, "", true, false, "", true]);
            h.ids.tmp = store.addFile("/tmp/drag/x.pdf");
            tally.check("a file under /tmp is copied into the cache, 0600", [row(h.ids.tmp).path.startsWith(cache + "/"), row(h.ids.tmp).kind, row(h.ids.tmp).hue, row(h.ids.tmp).size, ran("install").some(c => c.argv.join(" ").startsWith("install -m 600 -T -- /tmp/drag/x.pdf"))], [true, "pdf", "", 4000, true]);
            tally.check("the cache folder is made 0700 first", ran("install")[0].argv, ["install", "-d", "-m", "700", "--", cache]);
            tally.check("the copy's row keeps its source, the state too", [row(h.ids.tmp).origin, plugins.state.items.find(i => i.id === h.ids.tmp).origin], ["/tmp/drag/x.pdf", "/tmp/drag/x.pdf"]);
            const installs = ran("install").length, count = store.items.count;
            tally.check("the source added again: the copy's id, no second copy", [store.addFile("file:///tmp/drag/x.pdf"), ran("install").length, store.items.count], [h.ids.tmp, installs, count]);
            tally.check("a referenced file's row has no source of its own", row(h.ids.ref).origin, "");
            h.ids.dir = store.addFile("/fake/home/Docs");
            tally.check("a folder is referenced, kind folder, no picture", [row(h.ids.dir).kind, row(h.ids.dir).path, row(h.ids.dir).url, row(h.ids.dir).src, row(h.ids.dir).sub], ["folder", "/fake/home/Docs", "file:///fake/home/Docs", "", ""]);
            const before = store.items.count;
            const lost = store.addFile("/fake/home/none.png");
            tally.check("a vanished drop adds nothing and says so, naming the id it gave", [store.items.count, h.failures, h.failedId !== "" && h.failedId === lost], [before, 1, true]);
            tally.check("a web link is no file", store.addFile("https://example.org/a.png"), "");

            fs.calls = [];
            tally.check("a secret is refused", store.addText(h.token), "");
            tally.check("and handed out by the signal, with no file, no row, no command", [h.secrets, fs.calls.length, store.items.count], [[h.token], 0, before]);
            h.ids.text = store.addText(h.note);
            tally.check("a text becomes a cache file named by the time", [row(h.ids.text).kind, /^text-\d{8}-\d{6}\.txt$/.test(row(h.ids.text).name), row(h.ids.text).path.startsWith(cache + "/" + h.ids.text + "-")], ["text", true, true]);
            tally.check("its content goes only to the writer's stdin", ran("sh").map(c => [c.argv.slice(2), c.input === h.note]), [[[cache, h.ids.text + "-" + row(h.ids.text).name], true]]);
            h.ids.pic = store.addData(h.picture, "image/png");
            tally.check("picture data becomes a png in the cache", [row(h.ids.pic).kind, row(h.ids.pic).name.endsWith(".png"), ran("sh")[1].argv[4]], ["image", true, "base64"]);
            tally.check("blank text adds nothing", [store.addText("  "), store.addData("", "image/png")], ["", ""]);
            const note = store.addText("- [ ] buy milk\n- [x] call the bank");
            tally.check("a Markdown note keeps .md, so the editor and other apps read it as one", [row(note).kind, /^text-\d{8}-\d{6}\.md$/.test(row(note).name)], ["markdown", true]);
            store.remove(note);

            const saved = JSON.stringify(plugins.state);
            tally.check("the state file holds metadata only", [saved.includes(h.token), saved.includes(h.note), saved.includes(h.picture)], [false, false, false]);
            tally.check("its rows have the item keys", Object.keys(plugins.state.items[0]).sort(), ["added", "cloud", "hue", "id", "kind", "name", "origin", "path", "pinned", "size"]);
            tally.check("no command line carries content", JSON.stringify(fs.calls.map(c => c.argv)).includes("made-up"), false);
            tally.check("unpinned items arm the timer", store.armed, true);

            fs.drop("/fake/home/Pictures/a b.png");
            store.refresh();
            tally.check("refresh marks a vanished original missing", row(h.ids.ref).missing, true);
            fs.put("/fake/home/Pictures/a b.png", { size: 301 });
            store.refresh();
            tally.check("and clears it when it is back", [row(h.ids.ref).missing, row(h.ids.ref).size], [false, 301]);
            fs.calls = [];
            store.refresh();
            tally.check("refresh is one stat batch for every row, the paths as arguments, nothing on stdin",
                [fs.calls.length, fs.calls[0].argv.slice(0, 2).concat(fs.calls[0].argv[3]), fs.calls[0].argv.slice(4), fs.calls[0].input],
                [1, ["sh", "-c", "sh"], Array.from({ length: store.items.count }, (_, i) => store.items.get(i).path), null]);

            fs.calls = [];
            tally.check("moved() of an unknown item or a bad path does nothing", [store.moved("nope", "/fake/home/x.png"), store.moved(h.ids.ref, "relative.png"), row(h.ids.ref).path], [false, false, "/fake/home/Pictures/a b.png"]);
            tally.check("moved() follows a rename", store.moved(h.ids.ref, "/fake/home/Pictures/c d.pdf"), true);
            const m = row(h.ids.ref);
            tally.check("path, name, title, kind, hue, url and picture follow", [m.path, m.name, m.title, m.kind, m.hue, m.url, m.src, m.size],
                ["/fake/home/Pictures/c d.pdf", "c d.pdf", "c d.pdf", "pdf", "", "file:///fake/home/Pictures/c%20d.pdf", "", 301]);
            tally.check("the state has the new path, and moved() ran no command", [plugins.state.items.find(i => i.id === h.ids.ref).path, fs.calls.length], ["/fake/home/Pictures/c d.pdf", 0]);
            store.moved(h.ids.ref, "/fake/home/Pictures/a b.png");
            tally.check("a folder stays a folder whatever its new name", [store.moved(h.ids.dir, "/fake/home/Docs.zip"), row(h.ids.dir).kind, store.moved(h.ids.dir, "/fake/home/Docs"), row(h.ids.dir).name], [true, "folder", true, "Docs"]);
            fs.calls = [];
            store.remove(h.ids.ref);
            tally.check("removing a referenced item deletes no file", [row(h.ids.ref), ran("rm").length, !!fs.files["/fake/home/Pictures/a b.png"]], [null, 0, true]);
            const copy = row(h.ids.tmp).path;
            store.remove(h.ids.tmp);
            tally.check("removing a copied item deletes its cache file only", [ran("rm").map(c => c.argv), !!fs.files[copy], !!fs.files["/tmp/drag/x.pdf"]], [[["rm", "-rf", "--", copy]], false, true]);
            const download = cache + "/drive/t1/report.odt";
            fs.put(download, { size: 9 });
            const dl = store.addFile(download);
            fs.calls = [];
            store.remove(dl);
            tally.check("removing a row of a drive download deletes no file: it may hold edits not sent back", [row(dl), ran("rm").length, !!fs.files[download]], [null, 0, true]);
            fs.calls = [];
            store.erase(cache + "/link");
            store.erase(cache + "/../outside.txt");
            store.erase("/fake/home/Pictures/a b.png");
            tally.check("erase refuses a symlink out, a '..' path and an original", [ran("rm").length, !!fs.files["/fake/outside.txt"]], [0, true]);

            store.droppedOut(h.ids.dir);
            tally.check("dropped out with the setting off: stays", row(h.ids.dir) !== null, true);
            store.emptyAfterDrop = true;
            store.pin(h.ids.dir, true);
            store.droppedOut(h.ids.dir);
            tally.check("a pinned item stays even then", row(h.ids.dir).pinned, true);
            store.pin(h.ids.dir, false);
            store.droppedOut(h.ids.dir);
            tally.check("an unpinned one goes", row(h.ids.dir), null);
            store.emptyAfterDrop = false;
            store.pin(h.ids.pic, true);

            plugins2.state = plugins.state;
            again.pluginService = plugins2;
            tally.check("a reload in the same session keeps the unpinned items", rowIds(again), rowIds(store));
            const kept = again.items.get(again.indexOf("ip"));
            tally.check("a loaded row has the face's shape too", [kept.title, kept.url, kept.op, kept.revealed], ["keep.png", "file://" + cache + "/ip-keep.png", "", false]);
            // About one second from now
            store.lifetime = 0.0002;
        }, () => {}, () => {
            tally.check("expired items left on the timer, pinned ones stayed, newest first", rowIds(store), [h.ids.pic, "ip", "im"]);
            tally.check("the expired text's cache file is gone, the pinned picture's is not", [Object.keys(fs.files).some(p => p.includes(h.ids.text)), !!fs.files[row(h.ids.pic).path]], [false, true]);
            tally.check("only pinned items left: the timer is off", store.armed, false);
            tally.check("the state follows", plugins.state.items.map(i => i.id), [h.ids.pic, "ip", "im"]);
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
