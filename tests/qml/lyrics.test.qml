import QtQuick
import qs.Common
import "run"
import "core/Lyrics.js" as Rules

// The lyrics finder (run/Lyrics.qml) with a fake runner in place of head, dms dl and sh: the
// song's own tag wins; then the .lrc beside it; then what an earlier answer left in the cache;
// then LRCLIB, through a private file that is read back and removed, its answer written to the
// cache; the setting off, a song without a title or the made-up daemon ask nothing; "not found"
// is kept, a failed request or an answer too big is not.
// Every song is made up and nothing is read or sent. Run with tests/qml/run.sh.
Item {
    id: h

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
    function answer(name, out, code, err) {
        const run = h.runs.shift();
        if (run?.argv[0] !== name)
            return tally.check("the next program is " + name, run?.argv[0], name);
        if (out)
            run.on.stdout(out);
        if (err)
            run.on.stderr(err);
        run.on.exit(code ?? 0);
    }
    function song(name, more) {
        return Object.assign({ "path": "/m/" + name, "title": "Made Up", "artist": "Nobody", "album": "Record", "duration": 60, "lyrics": "" }, more ?? {});
    }
    function got(name) {
        const f = lyrics.found["/m/" + name];
        return f ? [f.state, f.source, f.synced, f.plain] : null;
    }

    Tools {
        id: tools
        runner: fake
    }
    QtObject {
        id: store
        readonly property string cacheRoot: "/c/dms-shelf"
    }
    Lyrics {
        id: lyrics
        tools: tools
        store: store
    }
    Tally {
        id: tally
    }

    readonly property string cached: "/c/dms-shelf/lyrics/" + Rules.cacheName(song("x"))
    readonly property string part: "/c/dms-shelf/lyrics/.ask.AbC123"
    readonly property var steps: [() => {
            take();
            lyrics.want(song("tag.flac", { "lyrics": "[00:01.00]From the tag" }));
            tally.check("the tag wins, and nothing runs", [got("tag.flac"), take().length], [["ready", "tag", true, ["From the tag"]], 0]);
            lyrics.want(song("file.flac"));
            tally.check("no tag: loading, the .lrc beside it is read", [got("file.flac")[0], h.runs.map(r => r.argv)], ["loading", [Rules.fileArgv("/m/file.flac")]]);
            lyrics.want(song("file.flac"));
            tally.check("asked once", h.runs.length, 1);
            answer("head", "Plain words\nof a file\n");
            tally.check("the file's words", [got("file.flac"), take().length], [["ready", "file", false, ["Plain words", "of a file"]], 0]);
            lyrics.want(song("kept.flac"));
            answer("head", "", 1);
            tally.check("no .lrc: the cache is read before anything is asked", h.runs.map(r => r.argv), [["head", "-c", "262144", "--", h.cached]]);
            answer("head", "{\"syncedLyrics\":\"[00:02.00]Kept\"}");
            tally.check("an earlier answer serves again, nothing sent", [got("kept.flac"), take().length], [["ready", "lrclib", true, ["Kept"]], 0]);
            lyrics.want(song("ask.flac"));
            answer("head", "", 1);
            answer("head", "", 1);
            tally.check("nothing kept: a private file is made under the cache", h.runs.map(r => r.argv), [Rules.partArgv("/c/dms-shelf/lyrics")]);
            answer("sh", h.part + "\n");
            tally.check("LRCLIB is asked into it, with the tags only", h.runs.map(r => r.argv), [Rules.askArgv(Rules.askUrl(song("ask.flac")), h.part)]);
            answer("dms");
            tally.check("then read back and removed", h.runs.map(r => r.argv), [Rules.takeArgv(h.part)]);
            answer("sh", "{\"plainLyrics\":\"Found\\nonline\"}");
            tally.check("its answer shows", got("ask.flac"), ["ready", "lrclib", false, ["Found", "online"]]);
            tally.check("and is kept, private, written whole then renamed, the body on stdin", [h.runs[0].argv.slice(0, 2).concat(h.runs[0].argv.slice(3)), h.runs[0].argv[2].includes("umask 077"), h.runs[0].on.input],
                        [["sh", "-c", "sh", "/c/dms-shelf/lyrics", h.cached], true, "{\"plainLyrics\":\"Found\\nonline\"}"]);
            take();
            lyrics.want(song("none.flac"));
            answer("head", "", 1);
            answer("head", "", 1);
            answer("sh", h.part);
            answer("dms", "", 1, "HTTP 404");
            tally.check("the file is removed whatever came", h.runs.map(r => r.argv), [Rules.takeArgv(h.part)]);
            answer("sh", "", 1);
            tally.check("not found: said, and kept so it is not asked twice", [got("none.flac")[0], h.runs[0]?.on.input], ["none", "{}"]);
            take();
            lyrics.want(song("empty.flac"));
            answer("head", "", 1);
            answer("head", "{}");
            tally.check("a kept \"not found\" asks nothing", [got("empty.flac")[0], take().length], ["none", 0]);
            lyrics.want(song("slow.flac"));
            answer("head", "", 1);
            answer("head", "", 1);
            answer("sh", h.part);
            answer("dms", "", 1, "download failed: Get \"https://lrclib.net/api/get\": context deadline exceeded");
            answer("sh", "", 1);
            tally.check("a timeout, or a refusal that is no 404: none, nothing kept", [got("slow.flac")[0], take().length], ["none", 0]);
            lyrics.want(song("big.flac"));
            answer("head", "", 1);
            answer("head", "", 1);
            answer("sh", h.part);
            answer("dms");
            answer("sh", "", 1);
            tally.check("an answer past 512 KiB is not read: none, nothing kept", [got("big.flac")[0], take().length], ["none", 0]);
            lyrics.want(song("nofile.flac"));
            answer("head", "", 1);
            answer("head", "", 1);
            answer("sh", "", 1);
            tally.check("no private file: nothing asked", [got("nofile.flac")[0], take().length], ["none", 0]);
            lyrics.want(song("untitled.flac", { "title": "" }));
            answer("head", "", 1);
            tally.check("a song without a title asks nothing", [got("untitled.flac")[0], take().length], ["none", 0]);
            lyrics.online = false;
            tally.check("the setting changed: everything is forgotten", Object.keys(lyrics.found).length, 0);
            lyrics.want(song("off.flac"));
            answer("head", "", 1);
            tally.check("the setting off: the tag and the file only", [got("off.flac")[0], take().length], ["none", 0]);
            lyrics.online = true;
            lyrics.mock = true;
            lyrics.want(song("mock.flac"));
            answer("head", "", 1);
            tally.check("the made-up daemon asks nothing online", [got("mock.flac")[0], take().length], ["none", 0]);
            lyrics.mock = false;
            for (let i = 0; i < 12; i++)
                lyrics.want(song("many" + i + ".flac", { "lyrics": "words" }));
            tally.check("the last ten songs stay", [Object.keys(lyrics.found).length, got("many0.flac"), got("many11.flac")[0]], [10, null, "ready"]);
        }]

    Timer {
        property int step: 0
        interval: 300
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
