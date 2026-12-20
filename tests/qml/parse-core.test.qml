import QtQuick
import "core/Parse.js" as Parse
import "core/Jobs.js" as Jobs
import "core/Detect.js" as Detect
import "core/Places.js" as Places
import "core/Path.js" as Path
import "core/Music.js" as Music

// core/Parse.js and core/Jobs.js in the real QML engine, not gjs: gjs has String.matchAll and
// Qt 6.11's engine does not, so a gjs-only test missed it. Made-up tool output only.
// Run with tests/qml/run.sh.
Item {
    Tally {
        id: tally
    }

    // A missing method throws: catch it so the test fails at once instead of hanging
    Component.onCompleted: {
        try {
            tally.check("ffmpeg: the last time of a chunk wins", Parse.ffmpegProgress("out_time_us=1000000\nspeed=1x\nout_time_us=3000000\n", 4), { "pct": 75, "done": false });
            tally.check("ffmpeg: progress=end is done", Parse.ffmpegProgress("out_time_us=N/A\nprogress=end\n", 2), { "pct": 100, "done": true });
            tally.check("ffmpeg: nothing yet", Parse.ffmpegProgress("out_time_us=N/A\n", 2), { "pct": null, "done": false });
            tally.check("7z list: two entries, one folder", Parse.sevenZipList("Path = a/b.txt\nSize = 12\nAttributes = A\n\nPath = a\nSize = 0\nAttributes = D\n"),
                        [{ "path": "a/b.txt", "size": 12, "folder": false }, { "path": "a", "size": 0, "folder": true }]);
            // V4 backtracks like any engine: a long dot-free run once took seconds in the JWT search
            const start = Date.now();
            tally.check("Detect.secret on 200 kB with no dot", Detect.secret("a".repeat(200000)), null);
            tally.check("... returns in under 50 ms", Date.now() - start < 50, true);
            // Qt's localeCompare drops { numeric: true }: digit runs must sort by value here too
            const names = list => list.map(e => e.name);
            tally.check("Places.sorted: f2 before f10", names(Places.sorted([{ "name": "f10" }, { "name": "F2" }, { "name": "f1" }], "name", false)), ["f1", "F2", "f10"]);
            tally.check("Path.matches: f2 before f10", names(Path.matches([{ "name": "f10" }, { "name": "f2" }], "f")), ["f2", "f10"]);
            tally.check("Music.sounds: track 2 before track 10", Music.sounds(["10 b.mp3", "2 a.mp3", "1 c.mp3", ""].join("\0")), ["1 c.mp3", "2 a.mp3", "10 b.mp3"]);
            tally.check("Jobs.step reads one ffmpeg line", Jobs.step("ffmpeg", "out_time_us=500000", { "duration": 2 }), 0.25);
        } catch (e) {
            tally.check("no exception", String(e), "");
        }
        tally.finish();
    }
}
