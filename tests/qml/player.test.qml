import QtQuick
import qs.Common
import "run"
import "scripts/preview"
import "core/Music.js" as Music

// The music player (run/Player.qml) with a fake runner in place of mkdir, mpv, find and ffprobe,
// and a stand-in for mpv's socket (scripts/preview/FakeMpv.qml): nothing runs before Play; the
// private folder, the stale socket removed, mpv's command line; the dial tries again; Play
// loads the file and queues its folder in the album's order; the transport; a change made
// from outside (as DMS's media widget does through MPRIS) reaches the state; mpv going by
// itself, and the next Play starting it again. Nothing is played. Run with tests/qml/run.sh.
Item {
    id: h

    property var runs: []
    property var killed: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => h.killed.push(argv[0])
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    // The next run must be that program: it ends with the code, after saying out
    function answer(name, out, code) {
        const run = h.runs.shift();
        if (run?.argv[0] !== name)
            return tally.check("the next program is " + name, run?.argv[0], name);
        if (out)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    function words() {
        return mpv.take().filter(c => c[0] !== "observe_property" && c[0] !== "get_property");
    }

    Tools {
        id: tools
        runner: fake
    }
    QtObject {
        id: store
        readonly property string cacheRoot: "/c/dms-shelf"
    }
    FakeMpv {
        id: mpv
        refuse: 2
    }
    Player {
        id: player
        tools: tools
        store: store
        link: mpv
        startVolume: 75
    }
    Tally {
        id: tally
    }

    readonly property string dir: "/m/Made Up Album"
    readonly property var steps: [() => {
            take();
            tools.present = { "ffprobe": true };
            tally.check("without mpv Play is refused and nothing runs", [player.play(dir + "/b.flac"), player.state, take().length], [false, "off", 0]);
            tools.present = { "mpv": true, "ffprobe": true, "mpris:/usr/lib64/mpv/mpris.so": true };
            tally.check("at rest: off, nothing ran, the bridge known", [player.state, player.mpris, take().length], ["off", true, 0]);
            tally.check("a path that is not absolute is refused", player.play("b.flac"), false);
            player.setVolume(60);
            player.setMute(true);
            tally.check("the volume and mute asked before mpv are kept", [player.volume, player.muted, take().length], [60, true, 0]);
            player.play(dir + "/b.flac");
            tally.check("Play: starting", player.state, "starting");
            const sock = player.sock;
            tally.check("the socket in a folder of its own", sock.file, sock.dir + "/mpv.sock");
            tally.check("the folder for the user alone", h.runs[0].argv, ["mkdir", "-p", "-m", "700", "--", sock.dir]);
            answer("mkdir");
            tally.check("narrowed if it was there", h.runs[0].argv, ["chmod", "700", "--", sock.dir]);
            answer("chmod");
            tally.check("a socket left by a dead run goes", h.runs[0].argv, ["rm", "-f", "--", sock.file]);
            answer("rm");
            tally.check("mpv: no window, the socket, the volume and mute asked before, the bridge", h.runs[0].argv, Music.argv(sock.file, "/usr/lib64/mpv/mpris.so", 60, true));
        }, () => {
            tally.check("the dial tried again until the socket answered", [mpv.dials, player.state], [3, "playing"]);
            const sent = mpv.take().filter(c => c[0] !== "get_property");
            tally.check("every followed property is observed first", sent.slice(0, Music.watched.length).map(c => c[2]), Music.watched);
            tally.check("then the volume and mute asked before, the file loaded and played", sent.slice(Music.watched.length), [["set_property", "volume", 60], ["set_property", "mute", true], ["loadfile", dir + "/b.flac", "replace"], ["set_property", "pause", false]]);
            tally.check("the state follows mpv", [player.path, player.duration, player.index, player.count], [dir + "/b.flac", 200, 0, 1]);
            tally.check("its folder is listed", h.runs[1].argv, Music.listArgv(dir));
            h.runs.shift();
            answer("find", "c.flac\0cover.jpg\0a.flac\0b.flac\0");
            tally.check("the track numbers are read in one run", h.runs[0].argv, Music.numbersArgv([dir + "/a.flac", dir + "/b.flac", dir + "/c.flac"]));
            // As ffprobe prints them: over several lines, a "#" line after each file
            answer("sh", [2, 3, 1].map(n => "{\n    \"format\": {\n        \"tags\": {\n            \"track\": \"" + n + "\"\n        }\n    }\n}\n\n#").join("\n"));
            tally.check("the album around the track: the others appended, the playing one moved to its place", words(), [["loadfile", dir + "/c.flac", "append"], ["loadfile", dir + "/a.flac", "append"], ["playlist-move", 0, 3]]);
            tally.check("mpv's queue is the album, the played track last", [mpv.list.map(p => p.slice(dir.length + 1)), player.index, player.count], [["c.flac", "a.flac", "b.flac"], 2, 3]);
            player.toggle();
            tally.check("pause", [words(), player.state], [[["cycle", "pause"]], "paused"]);
            player.toggle();
            words();
            mpv.time = 1;
            player.ask();
            player.previous();
            tally.check("Previous in the first seconds: the track before", [words(), player.path], [[["playlist-prev", "weak"]], dir + "/a.flac"]);
            player.next();
            tally.check("Next", [words(), player.path], [[["playlist-next", "weak"]], dir + "/b.flac"]);
            player.seek(90);
            tally.check("a seek moves the playhead at once", [words(), Math.round(player.clock())], [[["seek", 90, "absolute+exact"]], 90]);
            player.previous();
            tally.check("Previous later in the track: from its start", [words(), player.path], [[["seek", 0, "absolute+exact"]], dir + "/b.flac"]);
            player.seek(900);
            tally.check("never past the end", words(), [["seek", 200, "absolute+exact"]]);
            player.setShuffle(true);
            tally.check("shuffle: the queue shuffled, then the property DMS reads", [words(), player.shuffle], [[["playlist-shuffle"], ["set_property", "shuffle", true]], true]);
            // A Play with shuffle on: mpv appends the folder in album order, the player shuffles it
            player.play(dir + "/a.flac");
            answer("find", "a.flac\0b.flac\0");
            answer("sh", "");
            tally.check("a new Play with shuffle on: its queue is shuffled too", [words(), player.shuffle], [[["loadfile", dir + "/a.flac", "replace"], ["set_property", "pause", false], ["loadfile", dir + "/b.flac", "append"], ["playlist-shuffle"]], true]);
            player.setShuffle(false);
            tally.check("and put back", [words(), player.shuffle], [[["playlist-unshuffle"], ["set_property", "shuffle", false]], false]);
            player.turnRepeat();
            tally.check("repeat all", [words(), player.repeat], [[["set_property", "loop-playlist", "inf"], ["set_property", "loop-file", "no"]], "all"]);
            player.turnRepeat();
            player.turnRepeat();
            tally.check("then one, then off", [words().length, player.repeat], [4, "off"]);
            player.setVolume(140);
            tally.check("the volume, bounded", [words(), player.volume], [[["set_property", "volume", 100]], 100]);
            mpv.change("volume", 40);
            mpv.change("pause", true);
            mpv.change("loop-file", "inf");
            tally.check("a change made from outside reaches the state", [player.volume, player.state, player.repeat], [40, "paused", "one"]);
            mpv.change("pause", false);
            mpv.take();
        }, () => {
            tally.check("no face shows the card: mpv is not asked for its time", mpv.take().length, 0);
            player.watch();
        }, () => {
            tally.check("a face watches: asked once a second", mpv.take().some(c => c[0] === "get_property" && c[1] === "time-pos"), true);
            player.unwatch();
            take();
            player.play("/m/other.mp3");
            tally.check("another Play replaces the queue, with no new mpv", [words(), player.path, h.runs.map(r => r.argv[0])], [[["loadfile", "/m/other.mp3", "replace"], ["set_property", "pause", false]], "/m/other.mp3", ["find"]]);
            answer("find", "other.mp3\0", 0);
            tally.check("alone in its folder: a queue of one", [words(), take().length], [[], 0]);
            mpv.say({ "event": "end-file", "reason": "error" });
            tally.check("a file mpv cannot play is said", player.fault, "This sound cannot be played");
            mpv.die();
            tally.check("mpv went by itself: off, said, its process let go", [player.state, player.path, player.fault, h.killed], ["off", "", "The player stopped", ["mpv"]]);
            mpv.refuse = 0;
            mpv.dials = 0;
            player.play(dir + "/a.flac");
            answer("mkdir");
            answer("chmod");
            answer("rm");
            tally.check("the next Play starts it again, at the setting's volume", [h.runs[0].argv, player.fault], [Music.argv(player.sock.file, "/usr/lib64/mpv/mpris.so", 75), ""]);
        }, () => {
            tally.check("and plays", [player.state, player.path], ["playing", dir + "/a.flac"]);
            mpv.take();
            player.quit();
            tally.check("quit: mpv is told, then let go", [mpv.sent.map(c => c[0]), player.state, h.killed.length], [["quit"], "off", 2]);
            tools.present = { "mpv": true };
            take();
            mpv.take();
            player.play(dir + "/a.flac");
            answer("mkdir");
            answer("chmod");
            answer("rm");
            tally.check("without the bridge: no script, said off", [h.runs[0].argv.some(w => w.startsWith("--script")), player.mpris], [false, false]);
        }, () => {
            answer("mpv");
            tally.check("its process ending is the end of it: off, nothing new started", [player.state, take().map(r => r.argv[0])], ["off", ["find"]]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
