import QtQuick
import "run"
import "core/Cloud.js" as CloudRules

// run/Cloud.qml against a fake runner (the harness has no Process, and rclone is never run):
// nothing at load, the remotes and their features on the first load(), the tile's choices,
// an upload with progress, "send and share" handing its link over, cancel, retry (the whole
// send, or only the link), the failure sentences and the terminal setup. Every rclone output
// below is written by hand; the URLs are made up. Run with tests/qml/run.sh.
Item {
    id: h

    property var linkedTo: []
    property var ended: []

    // Records every process asked for; a test plays one call's output and its exit
    QtObject {
        id: fake
        property var calls: []
        function spawn(argv, on) {
            const call = { argv, on, "killed": false };
            calls.push(call);
            return { "kill": () => call.killed = true };
        }
        function last(back) {
            return calls[calls.length - 1 - (back || 0)];
        }
        // Plain calls, as in jobs.test.qml: on Qt 6.11 for...of over a method's array argument sees nothing
        function play(call, lines, code, stream) {
            const read = call.on[stream || "stdout"];
            for (let i = 0; read && i < lines.length; i++)
                read(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }
    Tools {
        id: tools
        runner: fake
    }
    Cloud {
        id: cloud
        tools: tools
        onLinked: (id, url) => h.linkedTo.push([id, url])
        onFinished: (id, ok, error) => h.ended.push([id, ok, error])
    }
    Tally {
        id: tally
    }
    // run/Rclone.qml's job(): each ask kept with its callbacks; null while "up" is false
    QtObject {
        id: rcd
        property bool up: true
        property var asks: []
        property var login: ({ "RCLONE_USER": "shelf" })
        // run/Rclone.qml's argv(): the ask as rclone rc's argv once up
        function argv(ask) {
            return up ? ["rc", ask[0], JSON.stringify(ask[1])] : null;
        }
        function job(ask, on) {
            if (!up)
                return null;
            const j = { ask, on, "killed": false };
            asks.push(j);
            return { "kill": () => j.killed = true };
        }
    }

    function row(id) {
        return cloud.items.get(cloud.indexOf(id));
    }
    function stats(bytes, total) {
        return JSON.stringify({ "level": "notice", "msg": "Transferred", "stats": { "bytes": bytes, "totalBytes": total, "speed": 1024, "eta": 1 }, "time": "2026-11-29T20:00:00Z" });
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
        // --- Nothing at load: only Tools' own probe ran
        tally.check("no rclone at load", [fake.calls.length, fake.last().argv[0]], [1, "sh"]);
        fake.play(fake.last(), ["rclone"], 0);

        // --- The first load: listremotes, then features of each remote
        tally.check("load lists the remotes", [cloud.load(), fake.last().argv, cloud.loading], [true, ["rclone", "listremotes"], true]);
        tally.check("one load at a time", cloud.load(), false);
        fake.play(fake.last(), ["gdrive:", "proton:"], 0);
        tally.check("then the features of each", [fake.last(1).argv, fake.last().argv], [["rclone", "backend", "features", "gdrive:"], ["rclone", "backend", "features", "proton:"]]);
        const gdrive = fake.last(1), proton = fake.last();
        fake.play(gdrive, ["{", "\t\"Name\": \"gdrive\",", "\t\"Features\": {", "\t\t\"About\": true,", "\t\t\"PublicLink\": true", "\t}", "}"], 0);
        tally.check("still loading until every remote answered", [cloud.loading, cloud.remotes], [true, []]);
        fake.play(proton, ["{\"Name\": \"proton\", \"Features\": {\"PublicLink\": false}}"], 0);
        tally.check("remotes and links", [cloud.loading, cloud.loaded, cloud.remotes, cloud.links, cloud.error], [false, true, ["gdrive", "proton"], { "gdrive": true }, ""]);
        tally.check("choices: send for each, send and share where a link works", cloud.choices.map(c => [c.id, c.label, c.share]),
                    [["gdrive:send", "Send to gdrive", false], ["gdrive:share", "Send to gdrive and share", true], ["proton:send", "Send to proton", false]]);
        const calls = fake.calls.length;
        tally.check("loaded once: no second listing", [cloud.load(), fake.calls.length], [false, calls]);

        // --- Send and share: upload with progress, then the link, handed over by signal
        const a = cloud.send("/made/up/.cache/dms-shelf/jobs/1/photo.webp", cloud.choices[1], "", undefined, false);
        tally.check("the upload command, named after the file", fake.last().argv, CloudRules.upload("/made/up/.cache/dms-shelf/jobs/1/photo.webp", "gdrive", "photo.webp"));
        tally.check("the upload may replace a Proton draft left by a broken send, and only the upload", [fake.last().on.env, fake.last(1).on.env], [{ "RCLONE_PROTONDRIVE_REPLACE_EXISTING_DRAFT": "true" }, undefined]);
        tally.check("the row starts at 0", [row(a).remote, row(a).name, row(a).share, row(a).progress, row(a).done], ["gdrive", "photo.webp", true, 0, false]);
        const up = fake.last();
        fake.play(up, ["{\"level\":\"info\",\"msg\":\"Copied (new)\"}", "not JSON", stats(0, 0)], undefined, "stderr");
        tally.check("lines without a total leave the bar", row(a).progress, 0);
        fake.play(up, [stats(512, 2048)], undefined, "stderr");
        tally.check("stats move the bar", row(a).progress, 0.25);
        fake.play(up, [stats(2048, 2048)], 0, "stderr");
        tally.check("sent, then the link is asked", [row(a).sent, row(a).progress, row(a).done, fake.last().argv], [true, 1, false, ["rclone", "link", "gdrive:Shelf/photo.webp"]]);
        fake.play(fake.last(), ["https://drive.example/file/d/made-up/view"], 0);
        tally.check("the link goes out by signal, the row is done", [h.linkedTo, row(a).done, row(a).ok, row(a).error],
                    [[[a, "https://drive.example/file/d/made-up/view"]], true, true, ""]);
        tally.check("finished after linked", h.ended[h.ended.length - 1], [a, true, ""]);
        const seen = JSON.stringify(cloud.items.get(cloud.indexOf(a)));
        tally.check("the link reached no row", [seen.includes("photo.webp"), seen.includes("drive.example")], [true, false]);
        tally.check("a done send is not retried", cloud.retry(a), false);

        // --- A plain send that fails, then a retry of the whole send
        const b = cloud.send("/made/up/notes.txt", cloud.choices[2], "../-notes.txt", undefined, false);
        tally.check("the given name, made safe", fake.last().argv[3], "proton:Shelf/notes.txt");
        fake.play(fake.last(), [], 1);
        tally.check("an upload error is one sentence", [row(b).done, row(b).ok, row(b).sent, row(b).error], [true, false, false, CloudRules.errors.upload]);
        tally.check("retry runs the upload again", [cloud.retry(b), fake.last().argv[1], row(b).done, row(b).error], [true, "copyto", false, ""]);
        const n = fake.calls.length;
        fake.play(fake.last(), [], 0);
        tally.check("a plain send asks for no link", [row(b).ok, fake.calls.length, h.linkedTo.length], [true, n, 1]);

        // --- Cancel
        const c = cloud.send("/made/up/big.iso", cloud.choices[0], "", undefined, false);
        tally.check("cancel terminates", [cloud.cancel(c), fake.last().killed], [true, true]);
        fake.play(fake.last(), [], 143);
        tally.check("a cancelled send says so", [row(c).done, row(c).ok, row(c).error], [true, false, "Cancelled."]);
        tally.check("cancel twice does nothing", cloud.cancel(c), false);
        tally.check("a cancelled send can be retried", [cloud.retry(c), fake.last().argv[0], fake.last().killed], [true, "rclone", false]);
        fake.play(fake.last(), [], 0);
        tally.check("and ends", row(c).ok, true);

        // --- The link fails: retry asks only for the link
        const d = cloud.send("/made/up/report.pdf", cloud.choices[1], "", undefined, false);
        fake.play(fake.last(), [], 0);
        fake.play(fake.last(), [], 2);
        tally.check("sent, but no link", [row(d).sent, row(d).ok, row(d).error], [true, false, CloudRules.errors.link]);
        tally.check("retry asks for the link only", [cloud.retry(d), fake.last().argv], [true, ["rclone", "link", "gdrive:Shelf/report.pdf"]]);
        fake.play(fake.last(), ["Some notice, not a link"], 0);
        tally.check("output that is not a URL is no link", [row(d).ok, row(d).error, h.linkedTo.length], [false, CloudRules.errors.link, 1]);
        cloud.retry(d);
        fake.play(fake.last(), ["https://drive.example/file/d/other/view"], 0);
        tally.check("then it comes", [row(d).ok, h.linkedTo[1]], [true, [d, "https://drive.example/file/d/other/view"]]);

        // --- forget
        const count = cloud.items.count;
        cloud.forget(d);
        tally.check("forget drops a done row", [cloud.items.count, cloud.indexOf(d), cloud.retry(d)], [count - 1, -1, false]);

        // --- A send to the Proton drive rcd holds: its job, polled; any other cloud stays plain rclone
        cloud.rcd = rcd;
        cloud.proton = "proton";
        const spawned = fake.calls.length;
        const p = cloud.send("/made/up/scan.pdf", cloud.choices[2], "", undefined, false);
        const j = rcd.asks[0];
        tally.check("the Proton send is an rcd job, checked by checksum, no plain rclone", [rcd.asks.length, j?.ask, fake.calls.length], [1, CloudRules.uploadAsk("/made/up/scan.pdf", "proton", "scan.pdf"), spawned]);
        j.on.progress(0.5);
        tally.check("its polled stats move the bar", row(p).progress, 0.5);
        j.on.exit(0, "", { "fraction": 1, "transfers": 0 });
        tally.check("no transfer: it was there already, the send is done", [row(p).done, row(p).ok, row(p).already, row(p).progress], [true, true, true, 1]);
        const q = cloud.send("/made/up/scan2.pdf", cloud.choices[2], "", undefined, false);
        tally.check("cancel stops the job", [cloud.cancel(q), rcd.asks[1].killed], [true, true]);
        rcd.asks[1].on.exit(1, "context canceled", null);
        tally.check("a cancelled job says so", [row(q).done, row(q).ok, row(q).error], [true, false, "Cancelled."]);
        const r = cloud.send("/made/up/scan3.pdf", cloud.choices[2], "", undefined, false);
        rcd.asks[2].on.exit(1, "502 Bad Gateway", null);
        tally.check("a job that failed is the upload's sentence", [row(r).ok, row(r).already, row(r).error], [false, false, CloudRules.errors.upload]);
        const lost = cloud.send("/made/up/scan4.pdf", cloud.choices[2], "", undefined, false);
        const plain = rcd.asks[3].on.down();
        tally.check("rcd gone mid-way: the send runs again as plain rclone", [plain !== null, fake.last().argv.slice(0, 3), fake.last().on.env], [true, ["rclone", "copyto", "/made/up/scan4.pdf"], { "RCLONE_PROTONDRIVE_REPLACE_EXISTING_DRAFT": "true" }]);
        fake.play(fake.last(), [], 9);
        tally.check("and its exit 9 is there already, as before", [row(lost).ok, row(lost).already], [true, true]);
        cloud.send("/made/up/x.png", cloud.choices[0], "", undefined, false);
        tally.check("another cloud: plain rclone", [rcd.asks.length, fake.last().argv.slice(0, 3)], [4, ["rclone", "copyto", "/made/up/x.png"]]);
        fake.play(fake.last(), [], 0);

        // --- A folder: asked of the disk when the caller cannot tell, then of the drive, sent whole
        const f = cloud.send("/made/up/GSI", cloud.choices[2], "", "CPNV");
        tally.check("a source of unknown kind is asked of the disk first", [fake.last().argv, rcd.asks.length], [["test", "-d", "/made/up/GSI"], 4]);
        fake.play(fake.last(), [], 0);
        tally.check("a folder: is it on the drive already, asked through rcd", [fake.last().argv, fake.last().on.env, row(f).folder], [rcd.argv(CloudRules.statAsk("proton", "GSI", "CPNV")), rcd.login, true]);
        fake.play(fake.last(), ["{\"item\":null}"], 0);
        tally.check("it is not: Shelf makes it first, an empty folder copies none", fake.last().argv, rcd.argv(CloudRules.mkdirAsk("proton", "GSI", "CPNV")));
        fake.play(fake.last(), [], 0);
        tally.check("then the folder goes whole as sync/copy, Shelf made it", [rcd.asks[4]?.ask, row(f).made], [CloudRules.uploadAsk("/made/up/GSI", "proton", "GSI", "CPNV", true), true]);
        rcd.asks[4].on.exit(0, "", { "fraction": null, "transfers": 0 });
        tally.check("an empty folder sends nothing yet is sent, not there already", [row(f).done, row(f).ok, row(f).already, row(f).sent], [true, true, false, true]);
        const g = cloud.send("/made/up/GSI", cloud.choices[2], "", "CPNV", true);
        tally.check("a folder the caller knows asks the drive only", fake.last().argv[0], "rc");
        fake.play(fake.last(), ["{\"item\":{\"IsDir\":true}}"], 0);
        tally.check("there already: Shelf did not make it", [row(g).made, rcd.asks.length], [false, 6]);
        rcd.asks[5].on.exit(1, "directory not found", null);
        tally.check("a failed job keeps rclone's words under its sentence", [row(g).error, row(g).why], [CloudRules.errors.upload, "directory not found"]);
        cloud.retry(g);
        tally.check("retry asks nothing again", [rcd.asks.length, rcd.asks[6].ask[0]], [7, "sync/copy"]);
        rcd.asks[6].on.down();
        tally.check("rcd gone: plain rclone copy, empty folders made", fake.last().argv.slice(0, 5), ["rclone", "copy", "/made/up/GSI", "proton:CPNV/GSI", "--create-empty-src-dirs"]);
        fake.play(fake.last(), ["{\"level\":\"error\",\"msg\":\"Failed to copy: 422 token=abc\"}"], undefined, "stderr");
        fake.play(fake.last(), [], 9);
        tally.check("a folder's exit 9 is no success; the log's last ERROR is kept, its token cut", [row(g).ok, row(g).already, row(g).why], [false, false, "Failed to copy: 422 token=…"]);
        const k = cloud.send("/made/up/one.pdf", cloud.choices[2], "");
        fake.play(fake.last(), [], 1);
        const m = cloud.send("/made/up/New", cloud.choices[2], "", "", true);
        fake.play(fake.last(), ["{\"item\":null}"], 0);
        fake.play(fake.last(), ["{\"level\":\"error\",\"msg\":\"permission denied\"}"], 1, "stderr");
        tally.check("a folder that cannot be made fails, with rclone's words", [row(m).done, row(m).ok, row(m).why, rcd.asks.length], [true, false, "permission denied", 8]);
        tally.check("not a folder: the file's own job, the drive never asked", [rcd.asks[7]?.ask[0], row(k).folder], ["operations/copyfile", false]);
        rcd.asks[7].on.exit(0, "", { "fraction": 1, "transfers": 1 });
        rcd.up = false;
        cloud.send("/made/up/y.png", cloud.choices[2], "", undefined, false);
        tally.check("rcd not up yet: plain rclone", [rcd.asks.length, fake.last().argv[3]], [8, "proton:Shelf/y.png"]);
        fake.play(fake.last(), [], 0);
        // Two sends of folders of one name to one place at once: both stats say not there, only
        // the first made it, so Ctrl+Z on the second never purges what the first copied
        const s1 = cloud.send("/made/up/Two", cloud.choices[2], "", "CPNV", true), c1 = fake.last();
        const s2 = cloud.send("/other/Two", cloud.choices[2], "", "CPNV", true), c2 = fake.last();
        fake.play(c1, [], 3);
        const mk1 = fake.last();
        fake.play(c2, [], 3);
        tally.check("two sends to one path at once: only the first made the folder", [row(s1).made, row(s2).made], [true, false]);
        fake.play(fake.last(), [], 0);
        const cp2 = fake.last();
        fake.play(mk1, [], 0);
        fake.play(fake.last(), [], 0);
        fake.play(cp2, [], 0);
        const s3 = cloud.send("/made/up/Two", cloud.choices[2], "", "CPNV", true);
        fake.play(fake.last(), [], 3);
        tally.check("once those are done, a later send that finds none made it", [row(s1).ok, row(s2).ok, row(s3).made], [true, true, true]);
        fake.play(fake.last(), [], 0);
        fake.play(fake.last(), [], 0);
        cloud.rcd = null;

        // --- Set up in a terminal: an argv only, nothing started; the next load lists again
        const before = fake.calls.length;
        tally.check("setup gives the terminal's argv and starts nothing", [cloud.setup("alacritty"), fake.calls.length, cloud.loaded],
                    [["alacritty", "-e", "rclone", "config"], before, false]);
        tally.check("no terminal set: xterm", cloud.setup("")[0], "xterm");

        // --- No rclone, then no remote
        cloud.load();
        fake.play(fake.last(), [], -1);
        tally.check("rclone missing", [cloud.loading, cloud.loaded, cloud.remotes, cloud.choices, cloud.error], [false, false, [], [], CloudRules.errors.rclone]);
        tally.check("not loaded: the next open tries again", cloud.load(), true);
        fake.play(fake.last(), [], 0);
        tally.check("no remote yet", [cloud.loaded, cloud.error, fake.last().argv], [false, CloudRules.errors.remote, ["rclone", "listremotes"]]);
        cloud.load();
        fake.play(fake.last(), [], 1);
        tally.check("a listing that fails reads as no account", cloud.error, CloudRules.errors.remote);
        // A remote whose features fail is still offered, for send only
        cloud.load();
        fake.play(fake.last(), ["box:"], 0);
        fake.play(fake.last(), [], 1);
        tally.check("features that fail: send only", [cloud.loaded, cloud.choices.map(x => x.id)], [true, ["box:send"]]);
        const a2 = cloud.send("/made/up/x.bin", { "remote": "box" }, "", undefined, false);
        fake.play(fake.last(), [], 127);
        tally.check("rclone gone mid-way", [row(a2).share, row(a2).error], [false, CloudRules.errors.rclone]);
    }
}
