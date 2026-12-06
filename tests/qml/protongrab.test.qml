import QtQuick
import QtTest
import "ui"
import "scripts/preview"

// A file of the drive grabbed with a real mouse (ui/Row.qml): its drag starts the download,
// which locks its row from inside Qt's own mouse handler. The shell used to crash there (the
// drag's target went null under Qt); the row now comes down and wears its ring, the press goes on.
// A folder of the drive grabbed comes down whole (rclone sync into the cache), then leaves as a
// folder of this computer; Esc stops a download and leaves the row as it was.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function rowOf(name) {
        return walk(face, c => c.entry !== undefined && c.at !== undefined && c.entry?.title === name && c.visible, [])[0] ?? null;
    }
    function state(name) {
        const r = h.get(name);
        return r ? [r.cloud, r.op !== ""] : null;
    }
    function get(name) {
        const rows = daemon.places.rows;
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).title === name)
                return Object.assign({
                    "at": i
                }, rows.get(i));
        return null;
    }
    function grab(name) {
        h.row = h.rowOf(name);
        ev.mousePress(h.row, 40, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        for (let i = 1; i <= 8; i++)
            ev.mouseMove(h.row, 40 + i * 8, h.row.height / 2, 0, Qt.LeftButton, Qt.NoModifier);
    }
    // An entry of the folder's columns shown, and a drag on it with a real mouse
    function entryOf(name) {
        return walk(face.columns.shownList(), c => c.objectName === "columnRow" && c.modelData?.name === name, [])[0] ?? null;
    }
    function pick(name) {
        face.columns.pick(face.columns.rows.findIndex(e => e.name === name), false);
    }
    function drag(name) {
        h.row = h.entryOf(name);
        ev.mousePress(h.row, 40, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        for (let i = 1; i <= 8; i++)
            ev.mouseMove(h.row, 40 + i * 8, h.row.height / 2, 0, Qt.LeftButton, Qt.NoModifier);
    }
    function ring(name) {
        return walk(h.entryOf(name), c => c.objectName === "columnRing" && c.visible, []).length > 0;
    }
    function carrier() {
        return daemon.data.find(c => c.Drag && c.Drag.dragType === Drag.Automatic);
    }

    FakePlaces {
        id: fake
        moveMs: 400
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }
    TestEvent {
        id: ev
    }
    // run/Rclone.qml's job(), up: each transfer kept with its callbacks, played by hand
    QtObject {
        id: rcd
        property var asks: []
        function job(ask, on) {
            const j = {
                "ask": ask,
                "on": on,
                "killed": false
            };
            asks.push(j);
            return {
                "kill": () => j.killed = true
            };
        }
        function argv(ask) {
            return null;
        }
    }
    Component.onCompleted: fake.wire(daemon)

    property var row: null
    property int shelf: 0
    property int syncs: 0
    property int copies: 0
    property var words: []
    function hear(w) {
        h.words = h.words.concat([w]);
    }
    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.places.glance(true);
        }, () => {
            face.openPlace(daemon.places.tiles.findIndex(t => t.id === "proton"));
        }, () => {
            h.row = h.rowOf("Passeport.pdf");
            tally.check("the drive's file is on the drive only, its row drawn", [h.state("Passeport.pdf"), h.row !== null], [["online", false], true]);
            ev.mousePress(h.row, 40, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            for (let i = 1; i <= 8; i++)
                ev.mouseMove(h.row, 40 + i * 8, h.row.height / 2, 0, Qt.LeftButton, Qt.NoModifier);
            tally.check("the drag starts the download: the row is locked and wears its ring", h.state("Passeport.pdf"), ["online", true]);
            for (let i = 1; i <= 4; i++)
                ev.mouseMove(h.row, 104 + i * 8, h.row.height / 2 + i, 0, Qt.LeftButton, Qt.NoModifier);
        }, () => {
            ev.mouseRelease(h.row, 140, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("the press went on and let go: the file came down, ready for the next drag", h.state("Passeport.pdf"), ["local", false]);
            tally.check("a folder of the drive may be dragged, unlike one offline", [h.get("Documents").lock, daemon.places.online(h.get("Documents"))], [false, true]);
            h.grab("Documents");
            const calls = fake.calls.filter(a => a[1] === "sync").map(a => a.slice(0, 3).join(" "));
            tally.check("its drag brings it down whole into the cache, the row wearing its ring", [calls, h.get("Documents").op !== "", h.get("Documents").lock], [["rclone sync Proton:Documents"], true, true]);
        }, () => {
            for (let i = 0; i < 10; i++)
                fake.step();
            ev.mouseRelease(h.row, 140, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            const d = h.get("Documents");
            tally.check("then it is a folder of this computer, in the cache", [d.op, d.lock, /\/dms-shelf\/drive\/[0-9a-f]{16}\/Documents$/.test(d.path), d.url.startsWith("file:///"), daemon.places.online(d)], ["", false, true, true, false]);
            daemon.grab(daemon.places.rows, d.at, {
                "text/uri-list": d.url
            }, "");
            const mime = Object.assign({}, h.carrier().Drag.mimeData);
            // Ends before lift fires, so no real drag starts offscreen
            daemon.release(Qt.IgnoreAction);
            tally.check("and the next drag carries it as a folder of this computer", mime["text/uri-list"].trim(), d.url);
            fake.frozen = true;
            h.grab("Photos");
            face.select(h.get("Photos").at);
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("a folder coming down", [h.get("Photos").op !== "", fake.moves.length], [true, 1]);
            face.key({
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
        }, () => {
            const p = h.get("Photos");
            tally.check("Esc stops it: the row is as it was, said stopped, the place still open", [p.op, p.lock, p.path, p.done, fake.moves.length, face.browsing], ["", false, "", "Download stopped", 0, true]);
            tally.check("a sync stopped halfway is not taken for a copy", Object.keys(daemon.places.pulled).some(k => k.endsWith("/Photos")), false);
            fake.frozen = false;
            // A ticked row's drag first brings down the ticked rows on the drive only (more below, in Documents)
            ["Passeport.pdf", "Documents", "Photos"].forEach(n => face.tick(daemon.places.rows.get(h.get(n).at)));
            h.grab("Passeport.pdf");
            const calls = fake.calls.filter(a => a[1] === "sync").map(a => a.slice(0, 3).join(" "));
            tally.check("a ticked row's drag brings the ticked folder of the drive down first", [calls[calls.length - 1], h.get("Photos").op !== ""], ["rclone sync Proton:Photos", true]);
            daemon.places.cancel(h.get("Photos").at);
        }, () => {
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            face.select(h.get("Passeport.pdf").at);
            h.shelf = daemon.shelfItems.count;
            face.key({
                "key": Qt.Key_S,
                "modifiers": Qt.ControlModifier,
                "accepted": false
            });
            const fx = h.walk(face, o => o.play !== undefined && o.look !== undefined && o.count !== undefined, [])[0];
            tally.check("Ctrl+S on ticked rows: the face shows those of this computer leaving together (shelved); the drive's follows once down", [fx.visible, fx.coming], [true, 2]);
        }, () => {
            for (let i = 0; i < 10; i++)
                fake.step();
            tally.check("every ticked row is kept, the drive's folder once down", daemon.shelfItems.count - h.shelf, 3);
            h.row = h.rowOf("Documents");
            ev.mouseClick(h.row, 40, h.row.height / 2, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a right click on a place's row opens its own menu", [face.menu.renderActive, face.menu.row.place, face.menu.row.name], [true, true, "Documents"]);
            face.menu.hide();
            // With rcd up, a download is its job: the ring follows the polled stats, Esc stops it
            daemon.places.rcd = rcd;
            daemon.places.fetch(h.get("film-vacances.mp4").at);
        }, () => {
            const j = rcd.asks[0];
            tally.check("a download with rcd up is an rcd job into the cache", [rcd.asks.length, j?.ask[0], j?.ask[1].srcRemote, /\/dms-shelf\/drive\/[0-9a-f]{16}$/.test(j?.ask[1].dstFs ?? "")], [1, "operations/copyfile", "film-vacances.mp4", true]);
            j.on.progress(0.4);
            tally.check("its polled stats move the ring", h.get("film-vacances.mp4").progress, 0.4);
            face.select(h.get("film-vacances.mp4").at);
            face.key({
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
            tally.check("Esc stops the job", j.killed, true);
            j.on.exit(1, "context canceled", null);
            const b = h.get("film-vacances.mp4");
            tally.check("stopped: the row as it was, said stopped", [b.op, b.lock, b.cloud, b.done], ["", false, "online", "Download stopped"]);
            daemon.places.fetch(h.get("film-vacances.mp4").at);
        }, () => {
            rcd.asks[1].on.exit(1, "object not found", null);
            const b = h.get("film-vacances.mp4");
            tally.check("a job that failed says why as plain rclone did: the download failed, the file gone", [b.op, b.done, b.missing, daemon.places.proton], ["", "The download failed", true, "ok"]);
            daemon.places.fetch(h.get("Projets").at);
            daemon.places.rows.setProperty(h.get("film-vacances.mp4").at, "missing", false);
            daemon.places.fetch(h.get("film-vacances.mp4").at);
        }, () => {
            const file = rcd.asks.find(j => j.ask[0] === "operations/copyfile" && j !== rcd.asks[0] && j !== rcd.asks[1]);
            const pull = rcd.asks.find(j => j.ask[0] === "sync/sync");
            file.on.exit(0, "", null);
            const b = h.get("film-vacances.mp4");
            tally.check("a job done: the file is here", [b.op, b.cloud, /\/film-vacances\.mp4$/.test(b.path)], ["", "local", true]);
            tally.check("a folder comes down as sync/sync, its empty folders too", [pull.ask[1].srcFs, pull.ask[1].createEmptySrcDirs, /\/Projets$/.test(pull.ask[1].dstFs)], ["Proton:Projets", true, true]);
            pull.on.exit(1, "couldn't initialize a new proton drive instance: 401 Unauthorized", null);
            tally.check("a job the session refused: it expired", daemon.places.proton, "expired");
            daemon.places.rcd = null;
            daemon.places.proton = "ok";
        }, () => {
            h.syncs = fake.calls.filter(a => a[1] === "sync").length;
            daemon.places.ticks = [];
            // Its rows made anew from the listing, as reading it again does when it changed
            daemon.places.show();
        }, () => {
            const d = h.get("Documents");
            tally.check("made again, a folder brought down whole stays on this computer; one never brought down does not", [/\/drive\/[0-9a-f]{16}\/Documents$/.test(d.path), d.url.startsWith("file:///"), daemon.places.online(d), daemon.places.online(h.get("Projets"))], [true, true, false, true]);
            h.grab("Documents");
            const mime = Object.assign({}, h.carrier().Drag.mimeData);
            daemon.release(Qt.IgnoreAction);
            tally.check("its next drag carries the copy, with no second sync", [mime["text/uri-list"].trim(), fake.calls.filter(a => a[1] === "sync").length - h.syncs], [d.url, 0]);
        }, () => {
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            face.tick(daemon.places.rows.get(h.get("Documents").at));
            daemon.places.refresh();
            tally.check("F5 forgets it: on the drive only again, still ticked", [h.get("Documents").path, daemon.places.online(h.get("Documents")), daemon.places.chosen(-1).map(i => daemon.places.rows.get(i).title)], ["", true, ["Documents"]]);
            daemon.places.ticks = [];
        }, () => {
            h.grab("Documents");
            tally.check("so its next drag syncs it anew", fake.calls.filter(a => a[1] === "sync").length - h.syncs, 1);
            for (let i = 0; i < 10; i++)
                fake.step();
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            // --- a folder's columns (ui/Columns.qml): a drive-only entry dragged comes down first ---
            face.select(h.get("Documents").at);
            face.key({
                "key": Qt.Key_Space,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
        }, () => {
            const cols = face.columns;
            tally.check("Space on the drive's folder: its columns", [cols !== null && cols.cloud, cols.fileOf(cols.rows.find(e => e.name === "attestation-domicile.pdf"))], [true, ""]);
            h.copies = fake.calls.filter(a => a[1] === "copyto").length;
            h.pick("attestation-domicile.pdf");
            h.drag("attestation-domicile.pdf");
            const argv = fake.calls.filter(a => a[1] === "copyto").slice(h.copies).map(a => a.slice(0, 3).join(" "));
            tally.check("its drag brings it down, its glyph ringed, nothing grabbed yet", [argv, h.ring("attestation-domicile.pdf"), cols.fileOf(cols.entry)], [["rclone copyto Proton:Documents/attestation-domicile.pdf"], true, ""]);
        }, () => {
            for (let i = 0; i < 10; i++)
                fake.step();
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            const cols = face.columns;
            const file = cols.fileOf(cols.entry);
            tally.check("once down it is a file of this computer, unringed", [/\/drive\/[0-9a-f]{16}\/attestation-domicile\.pdf$/.test(file), h.ring("attestation-domicile.pdf")], [true, false]);
            h.drag("attestation-domicile.pdf");
            const mime = Object.assign({}, h.carrier().Drag.mimeData);
            daemon.release(Qt.IgnoreAction);
            tally.check("and the next drag carries it", [mime["text/uri-list"].trim().startsWith("file:///"), mime["text/uri-list"].trim().endsWith("/attestation-domicile.pdf")], [true, true]);
        }, () => {
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            fake.frozen = true;
            // Dragged without being chosen (the file above still is): Esc stops it all the same
            h.drag("Contrats");
            const calls = fake.calls.filter(a => a[1] === "sync").map(a => a.slice(0, 3).join(" "));
            tally.check("a folder of the drive in the columns comes down whole, ringed", [calls[calls.length - 1], h.ring("Contrats")], ["rclone sync Proton:Documents/Contrats", true]);
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            // Closed and opened again while it comes down: the new columns ring it too
            face.previewing = false;
            face.select(h.get("Documents").at);
            face.key({
                "key": Qt.Key_Space,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
        }, () => {
            tally.check("the preview opened again still rings it", [face.columns !== null, h.ring("Contrats")], [true, true]);
            face.key({
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
        }, () => {
            const cols = face.columns;
            tally.check("Esc stops it and keeps the preview: no ring, nothing kept", [h.ring("Contrats"), fake.moves.length, face.previewing, cols.fileIn(cols.here, cols.rows.find(e => e.name === "Contrats"))], [false, 0, true, ""]);
            fake.frozen = false;
            h.drag("Contrats");
            for (let i = 0; i < 10; i++)
                fake.step();
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("dragged again it comes down, then is a folder of this computer", /\/drive\/[0-9a-f]{16}\/Contrats$/.test(cols.fileIn(cols.here, cols.rows.find(e => e.name === "Contrats"))), true);
            // A download that fails once the preview is closed: the toast still says so
            fake.instant = false;
            fake.net = "offline";
            daemon.places.failed.connect(h.hear);
            h.drag("relevé-novembre.pdf");
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            face.previewing = false;
        }, () => {
            tally.check("a download that fails after the preview closed still says so", h.words, ["The download failed"]);
            daemon.places.failed.disconnect(h.hear);
            h.words = [];
            fake.instant = true;
            fake.net = "ok";
            daemon.places.proton = "ok";
            daemon.places.goto(["Documents"]);
            daemon.places.said.connect(h.hear);
        }, () => {
            // --- ticked rows: those on the drive only come down first, then all leave together ---
            ["relevé-novembre.pdf", "lettre-motivation.docx", "CV-2026.pdf"].forEach(n => face.tick(daemon.places.rows.get(h.get(n).at)));
            h.copies = fake.calls.filter(a => a[1] === "copyto").length;
            h.grab("CV-2026.pdf");
            const argv = fake.calls.filter(a => a[1] === "copyto").slice(h.copies).map(a => a[2]).sort();
            tally.check("a ticked row's drag brings the ticked drive-only rows down, each ringed, and says so", [argv, h.state("relevé-novembre.pdf"), h.state("lettre-motivation.docx"), h.words], [["Proton:Documents/lettre-motivation.docx", "Proton:Documents/relevé-novembre.pdf"], ["online", true], ["online", true], ["Coming down from Proton (2): drag them again once they are here"]]);
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            h.grab("CV-2026.pdf");
            tally.check("dragged again while they come down: nothing more starts, nothing leaves", [fake.calls.filter(a => a[1] === "copyto").length - h.copies, h.words.length], [2, 2]);
        }, () => {
            for (let i = 0; i < 10; i++)
                fake.step();
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("once down they are still ticked", [h.state("relevé-novembre.pdf"), h.state("lettre-motivation.docx"), daemon.places.chosen(-1).length], [["local", false], ["local", false], 3]);
            h.grab("CV-2026.pdf");
            const mime = Object.assign({}, h.carrier().Drag.mimeData);
            daemon.release(Qt.IgnoreAction);
            tally.check("and the next drag carries all three", mime["text/uri-list"].trim().split(/\r?\n/).map(u => decodeURIComponent(u.slice(u.lastIndexOf("/") + 1))).sort(), ["CV-2026.pdf", "lettre-motivation.docx", "relevé-novembre.pdf"]);
        }, () => {
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            daemon.places.ticks = [];
            ["Factures", "CV-2026.pdf"].forEach(n => face.tick(daemon.places.rows.get(h.get(n).at)));
            daemon.places.proton = "offline";
            h.words = [];
            h.grab("CV-2026.pdf");
            const mime = Object.assign({}, h.carrier().Drag.mimeData);
            daemon.release(Qt.IgnoreAction);
            tally.check("offline: the drive-only row stays and is said, the file of this computer leaves", [h.words, mime["text/uri-list"].trim().endsWith("/CV-2026.pdf"), h.get("Factures").op, daemon.places.online(h.get("Factures"))], [["Files on Proton only stay there while it does not answer"], true, "", true]);
        }, () => {
            ev.mouseRelease(h.row, 104, h.row.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            daemon.places.said.disconnect(h.hear);
            daemon.places.proton = "ok";
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
