import QtQuick
import QtTest
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek
import "core/peek/Media.js" as Media
import "core/Zoom.js" as Zoom

// The Media family's preview (ui/peek/MediaPeek.qml) on real store rows, with a fake runner in
// place of stat, exiftool, ffprobe, mkdir and ffmpeg: an image keeps the pane's own picture and
// gets its pixels and size laid over it, wide the shot's EXIF, a GPS position said only to be
// there; without exiftool nothing runs. A video is probed (its path after "--"), its poster drawn a
// tenth in to the row's cache folder, the bar scrubs it a step at a time, debounced, with at most
// two frames drawn at once (the oldest killed), wide Shift+Left and Shift+Right cue the player
// 5 s back or on (a plain Left narrows the preview), a frame drawn once is not
// drawn again, Play opens it in its app, and moving on kills what still runs. A video hides the
// plain preview from the start, with its round Play button on the stage. A stream whose level
// the decoder refuses (H.264 6.0) is drawn again with the level relabelled (a frame asked before
// that too), and played from a relabelled copy made first, once per mtime, its frames then drawn
// from it; Shift+Space plays through the face. The video plays inside its poster's zooming stage:
// Ctrl and the wheel, + and - zoom it with the poster, by the video's own pixels, not the poster's.
// A video ffmpeg cannot draw
// says so in a chip on its stage, not in the pane's line under the preview. Every file is made
// up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var runs: []
    property var killed: []
    property var opened: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            const run = {
                "argv": argv,
                "on": on,
                "ended": false
            };
            h.runs.push(run);
            // As a real one: killed, it ends
            return {
                "kill": () => {
                    if (run.ended)
                        return;
                    h.killed.push(argv[0]);
                    run.ended = true;
                    on.exit(143);
                }
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        run.ended = true;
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
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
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
    // Only for its event helpers: it runs nothing of its own
    TestCase {
        id: qt

        name: "events"
        when: false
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
    property var peek: null
    function media() {
        return find(peek, o => o.scrubbing !== undefined && o.made !== undefined);
    }
    function button(tip) {
        return find(peek, o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }
    // An arrow through the face: whether it took it, whether the preview is wide, the video's step
    function arrow(k, modifiers) {
        const e = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(e);
        return [e.accepted, face.previewing, media().step];
    }
    function stage() {
        return find(media(), o => o.objectName === "stage");
    }
    // An item's box on the stage, rounded to a hundredth of a pixel
    function box(item) {
        const r = item.mapToItem(h.stage(), 0, 0, item.width, item.height);
        return [r.x, r.y, r.width, r.height].map(v => Math.round(v * 100) / 100);
    }
    function frame(name, step) {
        return Media.frameFile(daemon.store.cacheRoot, String(h.ids[name]), path(name), "1700000000", step);
    }

    readonly property string exif: JSON.stringify([{ "Make": "Canon", "Model": "Canon EOS R6", "ExposureTime": 0.004, "FNumber": 4, "ISO": 200,
                                                     "FocalLength": 50, "DateTimeOriginal": "2024:05:01 12:30:45", "GPSLatitude": 48.85, "ImageWidth": 6000, "ImageHeight": 4000 }])
    readonly property string probe: JSON.stringify({ "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 1920, "height": 1080, "avg_frame_rate": "25/1" }],
                                                     "format": { "duration": "80" } })

    readonly property var steps: [() => {
            h.peek = find(face, o => o.want !== undefined && o.counted !== undefined);
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.files.runner = (argv, done) => h.opened.push(argv);
            daemon.tools.present = {
                "dnf": true,
                "ffprobe": true,
                "ffmpeg": true,
                "exiftool": true
            };
            ["photo.jpg", "clip.mkv", "plain.png"].forEach(n => h.add(n));
            pick("photo.jpg");
        }, () => {
            const ex = take();
            tally.check("an image: exiftool only, its path after --", ex.map(r => r.argv), [Media.exifArgv(path("photo.jpg"))]);
            answer(ex[0], h.exif);
            tally.check("the pane's own picture stays", [peek.shows, media().covers], [false, false]);
            tally.check("narrow: its pixels and its size only", media().lines, ["6000 × 4000 · 1 KiB"]);
            face.previewing = true;
        }, () => {
            const lines = media().lines;
            tally.check("wide: the shot's essentials", lines.slice(1), ["Camera: Canon EOS R6", "Exposure: 1/250 s · f/4", "ISO: 200", "Focal length: 50 mm",
                                                                         "Taken: 2024-05-01 12:30", "GPS position: Yes"]);
            tally.check("never where it was taken", lines.join(" ").includes("48.85"), false);
            face.previewing = false;
            daemon.tools.present = {
                "dnf": true,
                "ffprobe": true,
                "ffmpeg": true
            };
            pick("plain.png");
        }, () => {
            tally.check("no exiftool: nothing runs, the size still said", [take().length, media().lines], [0, ["1 KiB"]]);
            daemon.tools.present = {
                "dnf": true,
                "ffprobe": true,
                "ffmpeg": true,
                "exiftool": true
            };
            pick("clip.mkv");
        }, () => {
            const stat = take();
            tally.check("a video: stat first", stat.map(r => r.argv), [Peek.statArgv(path("clip.mkv"))]);
            answer(stat[0], "1700000000 1000");
            const probe = take();
            tally.check("then ffprobe, its path after --", probe.map(r => r.argv), [Media.probeArgv(path("clip.mkv"))]);
            answer(probe[0], h.probe);
            const mkdir = take();
            tally.check("the row's cache folder", mkdir.map(r => r.argv.slice(-1)[0]), [Peek.pagesDir(daemon.store.cacheRoot, String(h.ids["clip.mkv"]))]);
            answer(mkdir[0], "");
            const poster = take();
            tally.check("the poster a tenth in, to the row's folder", poster.map(r => r.argv), [Media.frameArgv(path("clip.mkv"), 8, frame("clip.mkv", 4))]);
            answer(poster[0], "");
            tally.check("the poster drawn, its facts said", [media().shot, media().lines], ["file://" + frame("clip.mkv", 4), ["1920 × 1080 · H264 · 25 fps · 1:20 · 1 KiB"]]);
            media().step = 10;
            media().step = 11;
        }, () => {
            const one = take();
            tally.check("a resting bar draws one frame, of where it rests", one.map(r => r.argv.slice(-1)[0]), [frame("clip.mkv", 11)]);
            media().step = 20;
        }, () => {
            tally.check("two at once", [take().length, kills()], [1, []]);
            media().step = 30;
        }, () => {
            tally.check("a third: the oldest is killed", [take().map(r => r.argv.slice(-1)[0]), kills()], [[frame("clip.mkv", 30)], ["ffmpeg"]]);
            tally.check("Shift+↑ is not the video's (it ticks rows), nor Ctrl+F", [media().key({ "key": Qt.Key_Up, "modifiers": Qt.ShiftModifier, "text": "" }), media().key({ "key": Qt.Key_F, "modifiers": Qt.ControlModifier, "text": "\x06" })], [false, false]);
            media().step = 31;
            // Through the face, wide: the plain arrows are the preview's own (Shift and an arrow
            // step, ShelfFace.key), never the video's: ← narrows it, → widens it again
            face.previewing = true;
            tally.check("wide, a plain ← narrows the preview, the frame stays", h.arrow(Qt.Key_Left), [true, false, 31]);
            tally.check("→ widens it again, the frame stays", h.arrow(Qt.Key_Right), [true, true, 31]);
            // The wide preview is the video's once its frame shows (covers): here a picture that
            // loads stands for the frames ffmpeg never drew
            const still = Qt.resolvedUrl("scripts/preview/mock/wallpaper.png").toString();
            media().made[31] = media().made[32] = media().shot = still;
        }, () => {
            tally.check("the frame shows: the wide preview is the video's", face.wideShown === peek, true);
            // Before Play the player is opened paused where the frame is (cue): 5 s on, then back
            tally.check("wide, Shift+→ reaches the video through the face: the player cued 5 s past the frame, still wide", [h.arrow(Qt.Key_Right, Qt.ShiftModifier), media().film?.position], [[true, true, 31], Media.at(31, 80) + 5]);
            tally.check("Shift+← 5 s back", [h.arrow(Qt.Key_Left, Qt.ShiftModifier), media().film?.position], [[true, true, 31], Media.at(31, 80)]);
            face.previewing = false;
            media().step = 4;
            tally.check("a frame drawn already: shown at once, nothing drawn", [media().shot, take().length], ["file://" + frame("clip.mkv", 4), 0]);
            // A poster narrower than the video, as ffmpeg draws one past 1280 px: 640 × 360 here
            media().made[4] = media().shot = Qt.resolvedUrl("scripts/preview/mock/wallpaper.png").toString();
        }, () => {
            tally.check("nothing drawn again, not even the step the bar only passed", [take().length, kills()], [0, []]);
            // The music's player, as if a song played: a link that only keeps what it is told
            const told = [];
            daemon.player.line = {
                "send": text => told.push(JSON.parse(text).command),
                "close": () => {}
            };
            // A click on the poster plays it, as its round Play does (YouTube's way)
            h.stage().clicked(false);
            tally.check("a click on the poster plays it, and pauses the music", told, [["set_property", "pause", true]]);
            daemon.player.line = null;
            tally.check("Play plays it here: Qt's player for the file, nothing opened elsewhere", [media().film?.path, media().film?.video, h.opened], [path("clip.mkv"), true, []]);
            const track = find(media(), o => o.objectName === "track" && o.visible);
            tally.check("the seekbar has M3E's handle on an opaque track", [track.showHandle, track.handleHeight, Qt.colorEqual(track.trackColor, Theme.secondaryContainer)], [true, Theme.sliderHandleHeight, true]);
            // All at once: the made-up file cannot be opened, and Qt's player says so a moment later
            const stage = h.stage(), film = media().film;
            let up = film;
            while (up !== null && up !== stage)
                up = up.parent;
            tally.check("the video plays inside the poster's stage, fitted to the video's own pixels", [up === stage, stage.visible, stage.pixels.width, stage.photo.sourceSize.width, Math.round(stage.fitFrame.width / stage.fitFrame.height * 100)], [true, true, 1920, 640, 178]);
            // Off the round Play button in the middle; each click pauses or plays on (stage.clicked)
            let clicks = 0;
            stage.clicked.connect(() => clicks++);
            // Each Play pauses the music: told once, the double click's second tap toggles nothing
            told.length = 0;
            daemon.player.line = {
                "send": text => told.push(JSON.parse(text).command),
                "close": () => {}
            };
            qt.mouseDoubleClickSequence(film, film.width * 0.3, film.height * 0.3);
            daemon.player.line = null;
            tally.check("a double click plays or pauses once, on its first tap", told.length, 1);
            tally.check("a double click on the video zooms it to its own pixels, as on a picture, each click told", [stage.goal, clicks], [Zoom.toggle(1, 1920 / stage.fitFrame.width, stage.most), 2]);
            stage.zoomTo(1, 0, 0, false);
            qt.mouseWheel(film, film.width / 2, film.height / 2, 0, 120, Qt.NoButton, Qt.ControlModifier);
            tally.check("Ctrl and the wheel over the playing video zoom it, the poster with it, the video still playing", [stage.zoom > 1, h.box(film), media().film === film], [true, h.box(stage.photo), true]);
            const ox = stage.ox;
            qt.mousePress(film, film.width * 0.3, film.height * 0.3);
            for (let i = 1; i <= 10; i++)
                qt.mouseMove(film, film.width * 0.3 + i * 4, film.height * 0.3);
            qt.mouseRelease(film, film.width * 0.3 + 40, film.height * 0.3);
            tally.check("zoomed, a drag on the video moves it, and is no click", [stage.ox > ox, clicks], [true, 2]);
            const pill = find(stage, o => o.objectName === "zoomPill");
            tally.check("its % counts the video's pixels, not the poster's", [pill.visible, find(pill, o => o.text !== undefined).text], [true, Zoom.percent(stage.zoom, 1920, stage.fitFrame.width) + " %"]);
            stage.zoomTo(stage.most, 0, 0, false);
            tally.check("past 400 % the playing video is drawn at its own pixels, magnified square", [stage.crisp, film.parent.layer.enabled, film.parent.layer.smooth, film.parent.layer.textureSize], [true, true, false, Qt.size(1920, 1080)]);
            stage.zoomTo(1.5, 0, 0, false);
            tally.check("below, smoothed, with no layer", [stage.crisp, film.parent.layer.enabled], [false, false]);
            face.previewing = true;
            const zoom = stage.zoom;
            face.key({
                "key": Qt.Key_Plus,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
            const plus = stage.goal;
            face.key({
                "key": Qt.Key_0,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
            tally.check("wide, + zooms the playing video further and 0 fits it again", [face.paneOn.shown.stage === stage, plus > zoom, stage.goal], [true, true, 1]);
            face.previewing = false;
            pick("photo.jpg");
        }, () => {
            tally.check("moving on kills the frames still drawn", kills().filter(k => k === "ffmpeg").length, 2);
            take().forEach(r => answer(r, "[]"));
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
            // A screen recording at 2880 × 1920 and 120 fps says level 6.0, which OpenH264 refuses
            h.add("screen.mp4");
            pick("screen.mp4");
        }, () => {
            answer(take()[0], "1700000000 1000");
            answer(take()[0], JSON.stringify({ "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 2880, "height": 1920, "level": 60, "avg_frame_rate": "120/1" }], "format": { "duration": "40" } }));
            tally.check("a video hides the plain preview before any frame, its Play on the stage", [media().covers, peek.shows, find(media(), o => o.objectName === "blank").visible, find(media(), o => o.objectName === "bigPlay").shown], [true, true, true, true]);
            answer(take()[0], "");
            const plain = take();
            tally.check("its poster asked as any other first", plain.map(r => r.argv), [Media.frameArgv(path("screen.mp4"), 4, frame("screen.mp4", 4))]);
            answer(plain[0], "", 69);
            const again = take();
            tally.check("refused: asked once more with its level relabelled, nothing said", [again.map(r => r.argv), media().fault], [[Media.frameArgv(path("screen.mp4"), 4, frame("screen.mp4", 4), true)], ""]);
            answer(again[0], "");
            tally.check("drawn so", [media().shot, media().relabelled], ["file://" + frame("screen.mp4", 4), true]);
            media().step = 12;
        }, () => {
            tally.check("the next frames are asked relabelled at once", take().map(r => r.argv), [Media.frameArgv(path("screen.mp4"), 12, frame("screen.mp4", 12), true)]);
            const e = {
                "key": Qt.Key_Space,
                "modifiers": Qt.ShiftModifier,
                "accepted": false
            };
            face.key(e);
            const kept = take();
            const file = Media.playFile(daemon.store.cacheRoot, String(h.ids["screen.mp4"]), path("screen.mp4"), "1700000000");
            tally.check("Shift+Space plays it, the preview stays narrow: a relabelled copy kept from before is looked for first", [e.accepted, face.previewing, kept.map(r => r.argv), media().film], [true, false, [Peek.statArgv(file)], null]);
            answer(kept[0], "", 1);
            const copy = take();
            tally.check("none: it is made, in the row's folder, under a name it takes once whole", copy.map(r => r.argv), [Media.playArgv(path("screen.mp4"), file + ".part")]);
            tally.check("Play waits meanwhile", [find(media(), o => o.objectName === "bigPlay").enabled, media().copying], [false, true]);
            answer(copy[0], "");
            const named = take();
            tally.check("then it takes its name", named.map(r => r.argv), [["mv", "-T", "--", file + ".part", file]]);
            answer(named[0], "");
            tally.check("then the copy is what plays", [media().film?.path, media().copying], [file, false]);
            media().step = 20;
            media().frame(20);
            const drawn = take();
            tally.check("frames are drawn from the copy as it is now, so an ffmpeg that cannot relabel its input draws them", drawn.map(r => r.argv), [Media.frameArgv(file, 20, frame("screen.mp4", 20))]);
            drawn.forEach(r => answer(r, ""));
            // Played again later (the copy forgotten as on the next pick): the kept one plays, nothing is made
            media().copy = "";
            media().recopy();
            answer(take()[0], "1700000000 1000");
            tally.check("a copy kept from before plays at once", [take().length, media().copy, media().copying], [0, file, false]);
            // stat's size, not the row's (it may be a formatted string), keeps a huge file from being copied
            media().copy = "";
            media().bytes = Media.most.copy + 1;
            media().recopy();
            answer(take()[0], "", 1);
            tally.check("a file over a GiB is not copied: it says it cannot be played", [take().length, media().fault], [0, "This video cannot be played"]);
            media().fault = "";
            h.add("race.mp4");
            pick("race.mp4");
        }, () => {
            kills();
            answer(take()[0], "1700000000 1000");
            answer(take()[0], JSON.stringify({ "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 2880, "height": 1920, "level": 60 }], "format": { "duration": "40" } }));
            answer(take()[0], "");
            const poster = take()[0];
            // The bar moved on before the poster's refusal came back: two frames asked as they are
            media().step = 30;
            media().frame(30);
            const later = take()[0];
            answer(poster, "", 69);
            take().forEach(r => answer(r, ""));
            answer(later, "", 69);
            const retried = take();
            tally.check("a frame asked before the level was relabelled is asked again so, not said undrawable", [retried.map(r => r.argv), media().fault], [[Media.frameArgv(path("race.mp4"), 30, frame("race.mp4", 30), true)], ""]);
            retried.forEach(r => answer(r, ""));
            h.add("odd.mkv");
            pick("odd.mkv");
        }, () => {
            kills();
            answer(take()[0], "1700000000 1000");
            answer(take()[0], h.probe);
            answer(take()[0], "");
            answer(take()[0], "", 1);
            const chip = find(media(), o => o.objectName === "faultChip");
            tally.check("a video ffmpeg cannot draw is not asked twice", [take().length, media().relabelled], [0, false]);
            tally.check("it says so in a chip on its stage, above the bar; the pane's line under the preview stays silent", [chip.visible, find(chip, o => o.text !== undefined).text, chip.y + chip.height <= find(media(), o => o.objectName === "track").parent.y, peek.said],
                        [true, "ffmpeg cannot draw this video", true, ""]);
            tally.check("its Play is still offered", find(media(), o => o.objectName === "bigPlay").shown, true);
            pick("photo.jpg");
        }, () => {
            take().forEach(r => answer(r, "[]"));
        }]

    // One shot, restarted after each step: a step that blocks (Qt's player starting) must not
    // leave an overdue tick that runs the next steps back to back under load
    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
