import QtQuick
import Quickshell.Io
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek
import "core/Lyrics.js" as Lyrics
import "core/peek/Audio.js" as Audio

// The Audio family's preview (ui/peek/AudioPeek.qml) on a real store row, with a fake runner in
// place of ffprobe, mkdir, ffmpeg and head: without ffprobe the plain preview keeps its Install;
// with it the tags are read and cover the plain preview, the cover is drawn into the row's
// cache folder and the lyrics are looked for beside the file; without mpv the card offers its
// Install in the buttons' place, which brings mpv-mpris too, and nothing plays. Wide (Space),
// the technical sheet lists the file's facts and the studio's waveform and spectrogram are
// drawn when it first opens. The player itself is tests/qml/musiccard.test.qml's.
// Every file is made up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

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
    // The first waiting run of that program ends with the code, after saying out; its argv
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
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": "",
            "missing": false
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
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
        return find(face, o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }

    readonly property string json: JSON.stringify({
        "streams": [{ "codec_type": "audio", "codec_name": "flac", "sample_rate": "44100", "channels": 2, "channel_layout": "stereo", "bits_per_raw_sample": "16" },
                    { "codec_type": "video", "codec_name": "mjpeg" }],
        "format": { "format_name": "flac", "duration": "120", "bit_rate": "900000", "size": "13500000", "tags": { "TITLE": "Made Up", "ARTIST": "Nobody", "DATE": "2001", "GENRE": "Ambient" } }
    })
    readonly property string song: "/made/up/song.flac"
    property string file: ""

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => {};
            // Before any row: a row added is selected at once
            daemon.tools.present = { "dnf": true };
            h.add("other.mp3");
            h.add("song.flac");
            pick("song.flac");
        }, () => {
            tally.check("without ffprobe nothing runs, the Install is greyed", [take().length, view(), button("Install ffmpeg-free")?.iconColor === Theme.onSurface_38], [0, null, true]);
            daemon.tools.present = { "dnf": true, "ffprobe": true, "ffmpeg": true };
        }, () => {
            tally.check("ffprobe reads its tags, the path after --", h.runs.map(r => r.argv), [Audio.probeArgv(song)]);
            tally.check("nothing covers before it answered", view().covers, false);
            answer("ffprobe", json);
            tally.check("the tags cover the plain preview", [view().covers, view().info.title, view().info.picture], [true, "Made Up", true]);
            // What LRCLIB said before, kept in the cache (FileView's pretend disk): "not found"
            Disk.files[daemon.store.cacheRoot + "/lyrics/" + Lyrics.cacheName(view().info)] = "{}";
            tally.check("the lyrics are looked for beside the file", answer("head", "", 1), Lyrics.fileArgv(song));
            const dir = Peek.pagesDir(daemon.store.cacheRoot, h.ids["song.flac"]);
            h.file = dir + "/" + Peek.hash(song);
            tally.check("the row's folder, private, under the cache", answer("mkdir"), ["mkdir", "-p", "-m", "700", "--", daemon.store.cacheRoot + "/preview", dir]);
            tally.check("narrow: only the cover is drawn", h.runs.map(r => r.argv), [Audio.coverArgv(song, h.file + "-cover.png")]);
            answer("ffmpeg");
            tally.check("and shown", view().cover, "file://" + h.file + "-cover.png");
            const install = find(view(), o => o.text !== undefined && o.maximumWidth !== undefined && o.visible);
            tally.check("no mpv: its Install in the buttons' place, no Play", [install?.text, install?.enabled, button("Play")], ["Install mpv to play", true, null]);
            install.clicked();
            tally.check("one click brings mpv and its bridge in one prompt", answer("pkexec"), ["pkexec", "dnf", "install", "-y", "mpv", "mpv-mpris"]);
            take();
            tally.check("nothing plays, no player started", [daemon.player.state, view().mine], ["off", false]);
            daemon.tools.present = { "dnf": true, "ffprobe": true, "ffmpeg": true };
            face.previewing = true;
        }, () => {
            tally.check("a kept \"not found\" in the cache: nothing is asked online, none are said", [view().words.state, h.runs.some(r => r.argv[0] === "dms")], ["none", false]);
            tally.check("wide: a natural height, and nothing drawn before the sheet opens", [view().natural > 0, view().wide, take().length], [true, true, 0]);
            find(view(), o => o.objectName === "sheetChip").clicked(null);
        }, () => {
            const sheet = find(view(), o => o.rows !== undefined && o.labels !== undefined);
            tally.check("the sheet lists what the file is", sheet.rows.map(r => r[0] + "=" + r[1]),
                        ["format=FLAC", "codec=FLAC", "bitrate=900 kb/s", "rate=44.1 kHz", "bits=16 bit", "channels=stereo", "length=2:00", "genre=Ambient", "year=2001", "size=13 MiB", "path=" + song]);
            answer("mkdir");
            tally.check("its first opening draws the waveform in the theme's colour", h.runs.map(r => r.argv), [Audio.waveArgv(song, String(Theme.primary), h.file + "-wave.png")]);
            answer("ffmpeg");
            tally.check("and shows it", view().wave, "file://" + h.file + "-wave.png");
            tally.check("then the spectrogram, one ffmpeg at a time", h.runs.map(r => r.argv), [Audio.spectrumArgv(song, h.file + "-spectrum.png")]);
            answer("ffmpeg");
            tally.check("and shown under it", view().spectrum, "file://" + h.file + "-spectrum.png");
            // Closed: in a pane this short the open sheet takes the names' place
            find(view(), o => o.rows !== undefined && o.labels !== undefined).open = false;
            face.previewing = false;
            pick("other.mp3");
        }, () => {
            tally.check("the next file is read", answer("ffprobe", JSON.stringify({ "streams": [{ "codec_type": "audio", "codec_name": "mp3" }], "format": { "duration": "10" } })), Audio.probeArgv("/made/up/other.mp3"));
            answer("head", "[00:01.00]Words of a file", 0);
            tally.check("no tag: the file's name is the title; no cover, nothing drawn", [view().info.title, find(view(), o => o.text === "other" && o.visible) !== null, view().cover, take().length], ["", true, "", 0]);
            tally.check("the .lrc beside it gives its lyrics", [view().words.state, view().words.source, view().words.synced], ["ready", "file", true]);
            pick("song.flac");
        }, () => {
            answer("ffprobe", "", 1);
            tally.check("ffprobe cannot read it: said, the plain preview kept", [view().covers, view().fault], [false, "ffprobe cannot read this file"]);
        }, () => {
            tally.check("at rest nothing runs", take().length, 0);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
