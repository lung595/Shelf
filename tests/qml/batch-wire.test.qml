import QtQuick
import Quickshell
import qs.Common
import qs.Services
import "core/Actions.js" as Actions
import "core/Batch.js" as Batch
import "core/Catalogue.js" as Catalogue

// Lot actions11 wired in the daemon, with a fake DMSService, file system and tools: a drop on a
// tile waits for its rows, and a drop that never lands stops the wait (store.failed names it);
// several files on a tile, or "Apply to all…", run one batch (core/Batch.js): two jobs at a time,
// one card that counts, failures by name, Cancel, and a checksum batch's copied hash read once;
// Ready to share sends its cleaned copy; a copied picture's Convert or Shrink goes through a
// private copy; only a tile raises the result banner.
// Every process is written down by a fake runner and ended by hand. Made-up paths only.
// Run with tests/qml/run.sh.
Item {
    id: h

    property var ids: []
    property int ran: 0
    property int count: 0
    readonly property string hash: "ab".repeat(32)

    function idOf(name) {
        for (let i = 0; i < daemon.store.items.count; i++)
            if (daemon.store.items.get(i).name === name)
                return daemon.store.items.get(i).id;
        return "";
    }
    function job(argv0) {
        return fake.calls.filter(c => c.argv[0] === argv0);
    }
    // The tool calls of the jobs, past their folder's mkdir
    function work() {
        return fake.calls.filter(c => c.argv[0] !== "mkdir");
    }
    // Every job's folder is made
    function go() {
        fake.calls.filter(c => c.argv[0] === "mkdir" && !c.played).forEach(c => fake.play(c, [], 0));
    }
    // The calls not answered yet
    function waitingOf(calls) {
        return calls.filter(c => !c.played);
    }
    function sum() {
        return Actions.tiles("iso")[0];
    }
    function rowOf(id) {
        return daemon.store.items.get(daemon.store.indexOf(id));
    }
    function convert() {
        return Actions.tiles("image")[0];
    }
    // A drop as the DropArea hands it, on the tile the fake face says
    function drop(urls) {
        daemon.dragDrop({
            "urls": urls,
            "accept": () => {}
        });
    }

    // Answers on the next turn, as the socket does
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method);
            Qt.callLater(() => callback(method === "clipboard.getState" ? {
                    "result": {
                        "revision": 1
                    }
                } : method === "clipboard.search" ? {
                    "result": {
                        "entries": [],
                        "total": 0,
                        "hasMore": false
                    }
                } : {
                    "result": "ok"
                }));
        }
    }
    // Made-up file system: a path with "gone" in it does not exist, every other is a 2 KiB file;
    // stat answers on the next turn, as a process does, so a drop is not on the shelf at once
    readonly property var disk: (argv, input, done) => {
        const gone = argv.some(a => String(a).includes("gone"));
        // "test -e" says no: a result moved beside its original is not left behind
        Qt.callLater(() => done(argv[0] === "realpath" || argv[0] === "test" ? 1 : argv[0] === "stat" && gone ? 1 : 0, argv[0] === "stat" && !gone ? "2048 regular file\n" : ""));
    }
    // Records every process asked for; a step ends one by hand
    QtObject {
        id: fake

        property var calls: []

        function spawn(argv, on) {
            const call = {
                argv,
                on,
                "killed": false
            };
            calls.push(call);
            return {
                "kill": () => call.killed = true
            };
        }
        function play(call, lines, code) {
            call.played = true;
            for (let i = 0; call.on.stdout && i < lines.length; i++)
                call.on.stdout(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }
    // The tile under the pointer, as ShelfFace.target() gives it
    QtObject {
        id: face

        property var aimed: null

        function target() {
            return aimed;
        }
        function land() {
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.files.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "ffmpeg": true,
                "python3": true
            };
            daemon.face = face;
            face.aimed = {
                "action": h.convert(),
                "choice": "PNG"
            };
            // One file that never lands: the wait ends with it, nothing starts, nothing is left
            h.drop(["file:///data/gone.png"]);
            tally.check("a drop on a tile waits for its row", daemon.waiting.length, 1);
        }, () => {
            tally.check("a drop that never lands stops the wait", [daemon.waiting, h.job("ffmpeg").length], [[], 0]);
            // Three pictures on Convert: one batch once all three landed
            h.drop(["file:///data/a.png", "file:///data/b.png", "file:///data/c.png"]);
            tally.check("several files on a tile wait together", daemon.waiting.map(w => w.ids.length), [3]);
        }, () => {
            tally.check("they make one batch of the tile's action", [daemon.waiting.length, daemon.batch?.files.map(f => f.name), daemon.batch?.label], [0, ["a.png", "b.png", "c.png"], "Convert · PNG"]);
            tally.check("the tile they were dropped on follows the batch", daemon.acted?.id, "batch");
            h.go();
            tally.check("two jobs at a time", [h.job("ffmpeg").length, daemon.batch.files.map(f => f.state)], [2, ["running", "running", "waiting"]]);
            tally.check("the card counts the first", Batch.counter(daemon.batch), ["%1 of %2", 1, 3]);
            const live = IslandActivityService.entries.find(e => e.source === "shelf" && e.id === "convert");
            tally.check("the Island shows one activity for the batch, no file named", [live?.title, live?.subtitle, live?.persistent, JSON.stringify(live).indexOf(".png")], ["Converting", "3 running", true, -1]);
            fake.play(h.job("ffmpeg")[0], [], 0);
            fake.play(h.job("ffmpeg")[1], [], 1);
        }, () => {
            h.go();
            tally.check("an ended job lets the third start", [h.job("ffmpeg").length, daemon.batch.files.map(f => f.state)], [3, ["done", "failed", "running"]]);
            tally.check("a failure is kept by name", Batch.failures(daemon.batch), ["b.png"]);
            tally.check("a batch file's toast stays quiet; the card speaks", daemon.batch.said, "");
            fake.play(h.job("ffmpeg")[2], [], 0);
        }, () => {
            tally.check("over: one line for all, on the card and the tile", [Batch.over(daemon.batch), daemon.batch.said, daemon.batch.ok, daemon.actedDone, daemon.actedOk], [true, "1 of 3 failed", false, "1 of 3 failed", false]);
            tally.check("each good result lands on the shelf", daemon.store.items.count, 5);
            // "Apply to all…" on the three ticked pictures
            daemon.batchClose();
            daemon.acted = null;
            const ids = ["a.png", "b.png", "c.png"].map(n => h.idOf(n));
            daemon.ticks = ids;
            tally.check("the bar offers Apply to all for ticked files", daemon.stackActions.some(a => a.id === "all"), true);
            h.ran = fake.calls.length;
            daemon.batchPick({
                "id": "act",
                "action": h.convert(),
                "choice": "PNG"
            });
            tally.check("its pick runs over the ticked files and clears the ticks", [daemon.batch?.files.length, daemon.ticks, daemon.acted], [3, [], null]);
            h.go();
        }, () => {
            const mine = h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran);
            tally.check("two of them run", mine.length, 2);
            daemon.batchCancel();
            tally.check("Cancel stops the running and drops the waiting", [mine.map(c => c.killed), daemon.batch.files[2].state], [[true, true], "dropped"]);
            mine.forEach(c => fake.play(c, [], 1));
        }, () => {
            tally.check("a cancelled batch says so", [Batch.over(daemon.batch), daemon.batch.cancelled, daemon.batch.said], [true, true, "Cancelled, 0 of 3 done"]);
            // A checksum batch: the copied hash is read once, at the start
            daemon.batchClose();
            daemon.feed.rows.append({
                "id": "c1",
                "kind": "text",
                "plain": h.hash,
                "time": 1,
                "src": ""
            });
            face.aimed = {
                "action": h.sum(),
                "choice": "SHA-256"
            };
            h.ran = fake.calls.length;
            dms.log = [];
            h.drop(["file:///data/x.iso", "file:///data/y.iso", "file:///data/z.iso"]);
        }, () => {
            h.go();
            tally.check("the batch holds the copied hash", daemon.batch?.against, h.hash);
            daemon.feed.rows.setProperty(0, "plain", "something else");
            const mine = h.work().filter(c => fake.calls.indexOf(c) >= h.ran);
            fake.play(mine[0], ["sha256 " + h.hash], 0);
        }, () => {
            h.go();
            tally.check("a file started later compares with the same hash", Object.values(daemon.jobs.live).filter(j => !j.ended).map(j => j.opts.against), [h.hash, h.hash]);
            tally.check("a batch never writes the clipboard", dms.log.filter(m => m === "clipboard.copy"), []);
            h.waitingOf(h.work().filter(c => fake.calls.indexOf(c) >= h.ran)).forEach(c => fake.play(c, ["sha256 " + h.hash], 0));
        }, () => {
            // Ready to share over two pictures: shrink, clean, then each result goes to the cloud
            daemon.batchClose();
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "exiftool": true,
                "rclone": true
            });
            const share = Batch.offer(["image"], daemon.clouds).find(a => a.label === "Ready to share");
            h.ran = fake.calls.length;
            daemon.batchStart([h.idOf("a.png"), h.idOf("b.png")], share, share.choices[0], false);
            h.go();
            const mine = h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran);
            tally.check("Ready to share shrinks each picture first", [mine.length, mine[0]?.argv.slice(-1)[0].endsWith(".jpg")], [2, true]);
            fake.play(mine[0], [], 0);
            fake.play(mine[1], [], 1);
            const clean = h.job("exiftool").filter(c => fake.calls.indexOf(c) >= h.ran);
            tally.check("then cleans the shrunk copy's metadata, never the original", [clean.length, clean[0]?.argv.includes("/data/a.png")], [1, false]);
            fake.play(clean[0], [], 0);
        }, () => {
            const list = h.waitingOf(h.job("rclone"));
            tally.check("its result lands, then the Cloud default sends it", list.map(c => c.argv[1]), ["listremotes"]);
            fake.play(list[0], ["gdrive:"], 0);
            fake.play(h.waitingOf(h.job("rclone"))[0], ['{ "Features": { "PublicLink": true } }'], 0);
            const up = h.waitingOf(h.job("rclone"))[0];
            tally.check("the shrunk copy is what goes up", [up?.argv[1], String(up?.argv[2]).endsWith(".jpg")], ["copyto", true]);
            tally.check("the batch waits for the send", [daemon.batch.files.map(f => f.state), Object.keys(daemon.sharing).length], [["running", "failed"], 1]);
            fake.play(up, [], 0);
        }, () => {
            h.waitingOf(h.job("rclone")).forEach(c => fake.play(c, ["https://drive.example/made-up"], 0));
            tally.check("the send ends the file in its batch", [daemon.batch.files.map(f => f.state), daemon.batch.said, daemon.sharing], [["done", "failed"], "1 of 2 failed", {}]);
            // A copied picture's Shrink: a private copy on the shelf, the action on it, then only
            // the result stays
            daemon.feed.rows.append({
                "id": "c2",
                "kind": "image",
                "plain": "",
                "time": 2,
                "src": "data:image/png;base64,iVBORw0KGgo="
            });
            h.count = daemon.store.items.count;
            h.ran = fake.calls.length;
            const shrink = Actions.actions("image", true).find(a => a.label === "Shrink");
            daemon.run(daemon.feed.rows, daemon.feed.rows.count - 1, shrink, "", false);
            tally.check("a copied picture waits for its private copy", daemon.waiting.map(w => w.temp), [true]);
        }, () => {
            h.go();
            const mine = h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran);
            tally.check("the action runs on the copy in the cache", [daemon.temps.length, mine.length, String(mine[0]?.argv[mine[0].argv.indexOf("-i") + 1]).startsWith(daemon.store.cacheRoot + "/")], [1, 1, true]);
            fake.play(mine[0], [], 0);
        }, () => {
            tally.check("the copy leaves, the result stays and says so", [daemon.temps, daemon.store.items.count, ToastService.said.some(t => t.startsWith("Result on the shelf"))], [[], h.count + 1, true]);
            // The result banner is the tile's: a pane button, the menu or a batch from the bar
            // never raise it, a drop on a tile does
            daemon.acted = null;
            h.ran = fake.calls.length;
            const at = daemon.store.indexOf(h.idOf("a.png"));
            daemon.run(daemon.store.items, at, h.convert(), "PNG", false);
            tally.check("a pane button raises no banner", daemon.acted, null);
            h.go();
            fake.play(h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran)[0], [], 0);
        }, () => {
            h.ran = fake.calls.length;
            daemon.run(daemon.store.items, daemon.store.indexOf(h.idOf("a.png")), h.convert(), "PNG", true);
            tally.check("a drop on a tile raises it, on its row", [daemon.acted?.id, daemon.acted?.label], [h.idOf("a.png"), "Convert · PNG"]);
            h.go();
            fake.play(h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran)[0], [], 0);
            tally.check("and it says the outcome", [daemon.actedProgress, daemon.actedOk], [1, true]);
            // Cancel while a Ready to share result is on its way to the shelf: it is never sent
            daemon.batchClose();
            daemon.acted = null;
            const share = Batch.offer(["image"], daemon.clouds).find(a => a.label === "Ready to share");
            h.ran = fake.calls.length;
            daemon.batchStart([h.idOf("c.png")], share, share.choices[0], false);
            h.go();
            fake.play(h.job("ffmpeg").filter(c => fake.calls.indexOf(c) >= h.ran)[0], [], 0);
            fake.play(h.job("exiftool").filter(c => fake.calls.indexOf(c) >= h.ran)[0], [], 0);
            daemon.batchCancel();
        }, () => {
            tally.check("a cancelled batch never sends a result that lands late", [h.job("rclone").filter(c => fake.calls.indexOf(c) >= h.ran).length, daemon.batch?.said], [0, "Cancelled, 0 of 1 done"]);
            // Several pictures on Text: it makes no file per picture, so the first is read, as before
            daemon.batchClose();
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "tesseract": true
            });
            face.aimed = {
                "action": Actions.tiles("image")[1],
                "choice": ""
            };
            h.ran = fake.calls.length;
            h.drop(["file:///data/d.png", "file:///data/e.png"]);
        }, () => {
            h.go();
            tally.check("a tile that makes no file runs on the first file only, no batch", [daemon.batch, h.job("tesseract").filter(c => fake.calls.indexOf(c) >= h.ran).length], [null, 1]);
            h.waitingOf(h.job("tesseract")).forEach(c => fake.play(c, [], 0));
            // A Cloud fix picked for several files (no account yet) is done once, not per file
            daemon.cloud.error = "made-up";
            const cloud = Actions.tiles("image", false, daemon.clouds).find(a => a.icon === "cloud_upload");
            h.count = Quickshell.detached.length;
            daemon.batchStart([h.idOf("a.png"), h.idOf("b.png")], cloud, I18n.trFor("shelf", "Set up in a terminal"), false);
            tally.check("a cloud fix runs once and makes no batch", [Quickshell.detached.length - h.count, daemon.batch], [1, null]);
            daemon.cloud.error = "";
            // Cancel while the accounts are still being listed: the queued sends never start
            daemon.cloud.loaded = false;
            h.ran = fake.calls.length;
            daemon.batchStart([h.idOf("a.png"), h.idOf("b.png")], cloud, "", false);
            daemon.batchCancel();
            h.waitingOf(h.job("rclone")).forEach(c => fake.play(c, ["gdrive:"], 0));
        }, () => {
            h.waitingOf(h.job("rclone")).forEach(c => fake.play(c, ['{ "Features": { "PublicLink": true } }'], 0));
        }, () => {
            const mine = h.job("rclone").filter(c => fake.calls.indexOf(c) >= h.ran);
            tally.check("a batch cancelled before the accounts came sends nothing", [mine.some(c => c.argv[1] === "copyto"), daemon.batch?.said], [false, "Cancelled, 0 of 2 done"]);
        }]

    Timer {
        property int step: 0

        interval: 150
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length) {
                stop();
                return tally.finish();
            }
            try {
                h.steps[step++]();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
        }
    }
}
