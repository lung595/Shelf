import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek
import "core/peek/Audio.js" as Audio

// The Audio family's preview (ui/peek/AudioPeek.qml) on a real store row, with a fake runner in
// place of ffprobe, mkdir and ffmpeg: without ffprobe the plain preview keeps its Install; with
// it the tags are read and cover the plain preview, the cover is drawn into the row's cache
// folder; wide (Space) the waveform and the spectrogram too. Play makes Qt's player for the file
// (ui/peek/Player.qml; a made-up file never plays), a seek moves the playhead, the player goes
// when the selection moves and stays when the wide preview closes. Every file is made up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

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
    function answer(run, out, code) {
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
        return find(face, o => o.waving !== undefined && o.wave !== undefined && o.host !== null);
    }
    function button(tip) {
        return find(face, o => o.iconName !== undefined && o.tooltipText === tip && o.visible);
    }

    readonly property string json: JSON.stringify({
        "streams": [{ "codec_type": "audio", "codec_name": "flac", "sample_rate": "44100", "channels": 2, "channel_layout": "stereo" },
                    { "codec_type": "video", "codec_name": "mjpeg" }],
        "format": { "duration": "120", "bit_rate": "900000", "tags": { "TITLE": "Made Up", "ARTIST": "Nobody", "DATE": "2001" } }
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
            const probe = take();
            tally.check("ffprobe reads its tags, the path after --", probe.map(r => r.argv), [Audio.probeArgv(song)]);
            tally.check("nothing covers before it answered", view().covers, false);
            answer(probe[0], json);
            tally.check("the tags cover the plain preview", [view().covers, view().info.title, view().info.picture], [true, "Made Up", true]);
            const dir = Peek.pagesDir(daemon.store.cacheRoot, h.ids["song.flac"]);
            h.file = dir + "/" + Peek.hash(song);
            const mkdir = take();
            tally.check("the row's folder, private, under the cache", mkdir.map(r => r.argv), [["mkdir", "-p", "-m", "700", "--", daemon.store.cacheRoot + "/preview", dir]]);
            answer(mkdir[0], "");
            const cover = take();
            tally.check("narrow: only the cover is drawn", cover.map(r => r.argv), [Audio.coverArgv(song, h.file + "-cover.png")]);
            answer(cover[0], "");
            tally.check("and shown", view().cover, "file://" + h.file + "-cover.png");
            face.previewing = true;
        }, () => {
            answer(take()[0], "");
            const wave = take();
            tally.check("wide: the waveform in the theme's colour", wave.map(r => r.argv), [Audio.waveArgv(song, String(Theme.primary), h.file + "-wave.png")]);
            answer(wave[0], "");
            tally.check("and shown, with a natural height", [view().wave, view().natural > 0], ["file://" + h.file + "-wave.png", true]);
            const spectrum = take();
            tally.check("then the spectrogram, one ffmpeg at a time", spectrum.map(r => r.argv), [Audio.spectrumArgv(song, h.file + "-spectrum.png")]);
            answer(spectrum[0], "");
            tally.check("and shown under it", view().spectrum, "file://" + h.file + "-spectrum.png");
            button("Play").clicked();
            tally.check("Play: Qt's player for this file, no program run", [view().player?.path, take().length], [song, 0]);
            view().seek(30);
            tally.check("a seek moves the playhead", view().at, 30);
            const track = find(view(), o => o.objectName === "track" && o.visible);
            const played = Array.from(track.parent.children).find(o => o.isPlaying !== undefined);
            tally.check("the plain line starts at the playhead: never under the played wave", [track.x, track.x + track.width], [played.x + played.width * 0.25, played.x + played.width]);
            pick("other.mp3");
        }, () => {
            tally.check("moving on lets the player go", view().player, null);
            const probe = take();
            tally.check("the next file is read", probe.map(r => r.argv), [Audio.probeArgv("/made/up/other.mp3")]);
            answer(probe[0], JSON.stringify({ "streams": [{ "codec_type": "audio", "codec_name": "mp3" }], "format": { "duration": "10" } }));
            answer(take()[0], "");
            const wave = take();
            tally.check("no cover in it: only the waveform", wave.map(r => r.argv[0] + " " + r.argv[r.argv.length - 1].endsWith("-wave.png")), ["ffmpeg true"]);
            answer(wave[0], "");
            take();
            button("Play").clicked();
            take();
            face.previewing = false;
        }, () => {
            tally.check("closing the wide preview: the player stays for the pane, nothing killed", [kills(), view().player?.path], [[], "/made/up/other.mp3"]);
            pick("song.flac");
        }, () => {
            const probe = take();
            answer(probe[0], "", 1);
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
