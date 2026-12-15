import QtQuick
import qs.Common
import "ui"
import "scripts/preview"
import "core/Actions.js" as Actions
import "core/Music.js" as Music
import "core/peek/Audio.js" as Audio

// The music card (ui/peek/AudioPeek.qml) with the daemon's player (run/Player.qml) on a
// stand-in for mpv's socket (scripts/preview/FakeMpv.qml) and a fake runner for every program:
// Play starts the player on the selected file and queues its folder; the cover grows and the
// bar waves while it plays; the song's loudness is heard once for the glow; a click on a
// lyric line seeks; selecting another file leaves the music alone and shows a "Now playing"
// line; the card follows the album to the next track; with DMS's motion off nothing pulses;
// the card lays itself out for a narrow column, the pane and the wide preview; a long
// "Now playing" name stays on one line; the sheet in a short pane keeps Play in reach and
// fills the card to its foot with whole rows.
// A step runs when what it reads is there (`ready`) and a frame was drawn since (Row and
// Column lay themselves out with the frame), never after a set time: a busy machine only
// makes the test slower.
// Every file is made up, nothing is read or played. Run with tests/qml/run.sh.
Item {
    id: h
    width: 860
    height: 860

    property var runs: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => {}
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    function answer(name, out, code) {
        const at = h.runs.findIndex(r => r.argv[0] === name);
        if (at < 0) {
            tally.check("a run of " + name + " waits", h.runs.map(r => r.argv[0]), [name]);
            return [];
        }
        const run = h.runs.splice(at, 1)[0];
        if (out && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
        return run.argv;
    }

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, dir + "/" + name, 1000, Date.now(), false, ""), {
            "src": "",
            "missing": false
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    // ffprobe's answer for a song, and the programs the card runs after it, all answered
    function read(title, lrc) {
        answer("ffprobe", JSON.stringify({
            "streams": [{ "codec_type": "audio", "codec_name": "flac", "sample_rate": "44100", "channels": 2, "bits_per_raw_sample": "16" }],
            "format": { "format_name": "flac", "duration": "20", "tags": { "TITLE": title, "ARTIST": "Nobody", "ALBUM": "Record" } }
        }));
        // A song whose lyrics the daemon still holds is not looked for again
        if (h.runs.some(r => r.argv[0] === "head"))
            answer("head", lrc ?? "", lrc ? 0 : 1);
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
    FakeMpv {
        id: mpv
        length: 20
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
        return find(face, o => o.linked !== undefined && o.shown !== undefined && o.host !== null);
    }
    function button(tip) {
        return find(view(), o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }
    function art() {
        return find(view(), o => o.wash !== undefined && o.tones !== undefined);
    }
    function wavy() {
        return find(view(), o => o.isPlaying !== undefined);
    }
    function lines() {
        return walk(view(), o => o.sung !== undefined && o.group !== undefined && o.visible, []);
    }

    readonly property string dir: "/made/up/Album"
    readonly property var player: daemon.player
    // The clock stands still unless the test moves it
    property real clock: 0

    function asked(name) {
        return h.runs.some(r => r.argv[0] === name);
    }
    function sheet() {
        return find(view(), o => o.rows !== undefined && o.labels !== undefined);
    }
    // A made-up title far longer than any card is wide
    readonly property string long: "A Very Long Title ".repeat(7).trim()

    // What each step waits for, in the steps' order
    readonly property var ready: [() => true, () => asked("ffprobe"), () => player.state === "playing" && asked("find"), () => view().at === 7, () => asked("ffprobe"), () => asked("ffprobe"),
        () => player.path === dir + "/b.flac" && asked("ffprobe"), () => !view().moving, () => sheet().slid === 1, () => sheet().tight, () => sheet().slid === 0 && view().two,
        () => !view().two && player.mpris, () => player.state === "off" && asked("ffprobe")]

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => {};
            player.link = mpv;
            player.now = () => h.clock;
            daemon.tools.present = { "ffprobe": true, "ffmpeg": true, "mpv": true };
            h.add("b.flac");
            h.add("a.flac");
            pick("a.flac");
        }, () => {
            read("First", "[00:02.00]One two three\n[00:06.00]Four five six\n[00:10.00]Seven eight");
            take();
            tally.check("the card covers the plain preview: a Play, nothing started", [view().covers, view().mine, button("Play") !== null, player.state], [true, false, true, "off"]);
            tally.check("at rest: the cover stands back, the bar is flat and takes no seek", [art().playing, wavy().isPlaying, wavy().value], [false, false, 0]);
            tally.check("without the bridge the media keys are said off", find(view(), o => o.objectName === "bridge").visible, true);
            tally.check("not its song: the lyrics are plain lines", [lines().length, walk(view(), o => o.text === "One two three" && o.visible, []).length], [0, 1]);
            button("Play").clicked();
            answer("mkdir");
            answer("chmod");
            answer("rm");
        }, () => {
            tally.check("Play: the player loads this file", [player.state, player.path, view().mine, view().linked], ["playing", dir + "/a.flac", true, true]);
            answer("find", "b.flac\0a.flac\0");
            answer("sh", "");
            tally.check("and queues its folder around it", mpv.list, [dir + "/a.flac", dir + "/b.flac"]);
            tally.check("playing: the cover grows, the bar waves, Pause is offered", [art().playing, wavy().isPlaying, button("Pause") !== null], [true, true, true]);
            tally.check("its loudness is heard once, for the glow", answer("nice", "lavfi.astats.Overall.RMS_level=-30.0\nlavfi.astats.Overall.RMS_level=-12.0\nlavfi.astats.Overall.RMS_level=-12.0\n"), Audio.envelopeArgv(dir + "/a.flac"));
            tally.check("and kept by the daemon", [view().levels.length, player.envelopes.keys], [3, [dir + "/a.flac"]]);
            tally.check("a face shows the card: it watches the player", player.watchers, 1);
            mpv.time = 7;
            player.ask();
        }, () => {
            tally.check("the playhead follows mpv", [view().at, Math.round(wavy().value * 100)], [7, 35]);
            const sung = lines().filter(l => l.sung);
            tally.check("its song: the lyrics are timed lines, the one sung now lit", [lines().length, sung.length, sung[0]?.group.x], [3, 1, "Four five six"]);
            lines()[2].picked();
            tally.check("a click on a line goes to its start", [mpv.sent.filter(c => c[0] === "seek").pop(), view().at], [["seek", 10, "absolute+exact"], 10]);
            button("Pause").clicked();
            tally.check("paused: the cover steps back, the bar lies flat", [player.state, art().playing, wavy().isPlaying], ["paused", false, false]);
            button("Play").clicked();
            take();
            player.titles[dir + "/a.flac"] = h.long;
            pick("b.flac");
        }, () => {
            read("Second");
            tally.check("another file selected: the music plays on, untouched", [player.state, player.path, mpv.sent.filter(c => c[0] === "loadfile" && c[2] === "replace").length], ["playing", dir + "/a.flac", 1]);
            tally.check("the card shows that file, with a Play", [view().shown, view().mine, view().linked, button("Play") !== null, wavy().value, art().playing], [dir + "/b.flac", false, false, true, 0, false]);
            const now = find(view(), o => o.objectName === "now");
            const name = find(now, o => o.objectName === "nowText");
            tally.check("and names the song that plays, on one line inside its pill however long the name",
                        [now.visible, h.long.length >= 120 && name.text === "Now playing: " + h.long, name.lineCount, name.truncated, now.height, now.width <= view().column, name.mapToItem(now, 0, 0).x + name.width <= now.width],
                        [true, true, 1, true, Theme.buttonHeightXS, true, true]);
            tally.check("its other buttons are greyed; nothing watches the player", [find(view(), o => o.tooltipText === "Next" && o.visible).enabled, player.watchers], [false, 0]);
            pick("a.flac");
        }, () => {
            read("First");
            take();
            tally.check("back on the playing file: the card is its own again", [view().mine, view().linked, button("Pause") !== null], [true, true, true]);
            button("Next").clicked();
        }, () => {
            tally.check("Next: the card follows the album, the selection stays", [player.path, view().shown, face.it.name], [dir + "/b.flac", dir + "/b.flac", "a.flac"]);
            read("Second");
            tally.check("the next track's tags show", [view().info.title, view().mine], ["Second", true]);
            take();
            tally.check("motion on: the frame clock runs", find(view(), o => o.running !== undefined && o.frameTime !== undefined).running, true);
            Theme.currentAnimationBaseDuration = 0;
        }, () => {
            tally.check("motion off: no frame clock, no wave, no pulse, nothing heard", [find(view(), o => o.running !== undefined && o.frameTime !== undefined).running, wavy().isPlaying, view().pulse, take().length], [false, false, 0, 0]);
            tally.check("the song still plays and the card still says so", [player.state, art().playing], ["playing", true]);
            Theme.currentAnimationBaseDuration = 500;
            tally.check("the pane: one column", [view().two, view().tiny, view().width >= 260], [false, false, true]);
            const glow = find(view(), o => o.rx !== undefined && o.ry !== undefined);
            tally.check("the pane: the volume shows, the glow ends inside the card, no large figure under it",
                        [button("Volume") !== null, glow.cx + glow.dx - glow.rx >= 0 && glow.cy + glow.dy - glow.ry >= 0 && glow.cx + glow.dx + glow.rx <= glow.width && glow.cy + glow.dy + glow.ry <= glow.height, find(face, o => o.objectName === "figures").height],
                        [true, true, 0]);
            find(view(), o => o.objectName === "sheetChip").clicked(null);
        }, () => {
            tally.check("the sheet: named, with its own way out", [find(view(), o => o.text === "Technical details" && o.visible) !== null, button("Close") !== null], [true, true]);
            const next = find(view(), o => o.tooltipText === "Next" && o.visible);
            const rows = find(sheet(), o => o.objectName === "sheetRows");
            tally.check("it lies on the lyrics only, as tall as its rows, none hidden: the cover, the bar and the buttons stay in reach",
                        [art().visible, wavy().visible, button("Pause") !== null, sheet().mapToItem(view(), 0, 0).y >= next.mapToItem(view(), 0, next.height).y, sheet().height, rows.contentHeight <= rows.height],
                        [true, true, true, true, sheet().fit, true]);
            // The Island's smallest size: room for some of its rows only
            h.height = 480;
            h.width = 500;
        }, () => {
            const rows = find(sheet(), o => o.objectName === "sheetRows");
            tally.check("a short pane: the buttons' line leaves, Play stays beside the names, the cover and the bar too",
                        [find(view(), o => o.tooltipText === "Next" && o.visible), button("Pause") !== null, art().visible, wavy().visible], [null, true, true, true]);
            tally.check("too short for every row, the sheet runs to the card's foot and shows whole rows",
                        [sheet().pitch > 0, rows.contentHeight > rows.height, (rows.height + Theme.spacingXS) % sheet().pitch, sheet().mapToItem(view(), 0, sheet().height).y, sheet().height - sheet().frame - rows.height < sheet().seen],
                        [true, true, 0, view().height - Theme.spacingS, true]);
            button("Pause").clicked();
            tally.check("that Play pauses the song", [player.state, button("Play") !== null], ["paused", true]);
            button("Play").clicked();
            button("Close")?.clicked();
            h.height = 860;
            h.width = 860;
            face.previewing = true;
        }, () => {
            const glow = find(view(), o => o.rx !== undefined && o.ry !== undefined);
            tally.check("wide: the volume shows, the glow ends inside the card", [button("Volume") !== null, glow.cx + glow.dx - glow.rx >= 0 && glow.cx + glow.dx + glow.rx <= glow.width && glow.cy + glow.dy + glow.ry <= glow.height], [true, true]);
            tally.check("wide (Space): two columns, the lyrics beside the player", [view().two, view().natural > 0], [true, true]);
            const shiftSpace = () => face.key({
                    "key": Qt.Key_Space,
                    "modifiers": Qt.ShiftModifier,
                    "accepted": false
                });
            shiftSpace();
            tally.check("Shift+Space pauses the song and the preview stays wide", [player.state, face.previewing], ["paused", true]);
            shiftSpace();
            tally.check("and plays it again, still wide", [player.state, face.previewing], ["playing", true]);
            // The video's keys where a song has them (AudioPeek.key, Media.press): what reaches mpv
            const press = (k, text, mods, held) => {
                const e = {
                    "key": k,
                    "text": text,
                    "modifiers": mods ?? Qt.NoModifier,
                    "accepted": false,
                    "isAutoRepeat": held ?? false
                };
                face.key(e);
                return e.accepted;
            };
            const last = name => mpv.sent.filter(c => c[0] === name || c[1] === name).pop();
            const foot = find(face, o => o.itemAt !== undefined && o.model?.length > 0 && Array.from(o.model).some(x => x?.[0] === "F1"));
            tally.check("the foot names the song's keys", Array.from(foot?.model ?? []).map(x => x[0]).slice(0, 3), ["K", ["J", "L"], "↑↓"]);
            press(Qt.Key_5, "5");
            tally.check("5 goes halfway through the song", last("seek"), ["seek", 10, "absolute+exact"]);
            press(Qt.Key_L, "l");
            tally.check("L 10 s on, within the song", last("seek"), ["seek", 20, "absolute+exact"]);
            press(Qt.Key_J, "j");
            press(Qt.Key_Left, "", Qt.ShiftModifier);
            tally.check("J 10 s back, Shift+← 5 s", [view().at, last("seek")], [5, ["seek", 5, "absolute+exact"]]);
            press(Qt.Key_Down, "");
            tally.check("↓ is mpv's volume, 5 less", [last("volume"), player.volume], [["set_property", "volume", 95], 95]);
            press(Qt.Key_M, "m");
            press(Qt.Key_M, "m", Qt.NoModifier, true);
            tally.check("M mutes, held it does not flip back", [last("mute"), player.muted], [["set_property", "mute", true], true]);
            press(Qt.Key_Up, "");
            tally.check("↑ unmutes and is louder", [player.muted, player.volume], [false, 100]);
            press(Qt.Key_K, "k");
            tally.check("K pauses", player.state, "paused");
            // Without mpv the song's keys do nothing: none is taken, the foot names none
            daemon.tools.present = { "ffprobe": true, "ffmpeg": true };
            tally.check("without mpv no key is the song's, the foot names none", [view().keyed, view().key({ "key": Qt.Key_5, "text": "5", "modifiers": Qt.NoModifier, "accepted": false, "isAutoRepeat": false }), Array.from(foot?.model ?? []).some(x => x[0] === "K")], [false, false, false]);
            daemon.tools.present = { "ffprobe": true, "ffmpeg": true, "mpv": true };
            const seeks = mpv.sent.length;
            tally.check("a frame, a speed or another letter is taken and does nothing; the song stays wide, nothing typed",
                        [press(Qt.Key_Period, "."), press(Qt.Key_Greater, ">", Qt.ShiftModifier), press(Qt.Key_X, "x"), mpv.sent.length, face.previewing, face.searching], [true, true, true, seeks, true, false]);
            tally.check("/ still searches", press(Qt.Key_Slash, "/"), true);
            tally.check("and then a letter is the search's", [face.searching, press(Qt.Key_X, "x")], [true, false]);
            face.wantSearch = false;
            press(Qt.Key_K, "k");
            face.previewing = false;
            daemon.tools.present = { "ffprobe": true, "ffmpeg": true, "mpv": true, "mpris:/usr/lib/mpv/mpris.so": true };
        }, () => {
            tally.check("with the bridge nothing is said about media keys", find(view(), o => o.objectName === "bridge").visible, false);
            mpv.die();
        }, () => {
            read("First");
            tally.check("mpv went: said in the card, Play offered again", [player.state, view().mine, find(view(), o => o.text === "The player stopped" && o.visible) !== null, button("Play") !== null], ["off", false, true, true]);
            take();
        }]

    // Frames drawn so far
    property int frames: 0
    Connections {
        target: h.Window.window
        function onFrameSwapped() {
            h.frames++;
        }
    }

    // A step that is not ready within ten seconds runs all the same, and says so
    Timer {
        property int step: 0
        property int waited: 0
        // The frame count when the step was found ready, -1 before
        property int since: -1
        interval: 50
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length) {
                stop();
                return tally.finish();
            }
            // Ask for a frame even where nothing changed, so the count moves
            h.Window.window.update();
            const late = (waited += interval) >= 10000;
            if (!late && !h.ready[step]())
                return since = -1;
            if (!late && since < 0)
                return since = h.frames;
            if (!late && h.frames === since)
                return;
            if (late)
                tally.check("step " + step + " was ready within ten seconds", false, true);
            waited = 0;
            since = -1;
            h.steps[step++]();
        }
    }
}
