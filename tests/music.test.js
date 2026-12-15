// Pure logic of core/Music.js: mpv's command line and private socket, the JSON lines Shelf
// sends and reads, the state that follows them, an album's queue and the clock. Every name is made up.
// Run from the plugin root: gjs tests/music.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Music = load("Music.js");

// --- mpv's command line ---------------------------------------------------------------------
const fixed = ["mpv", "--no-config", "--load-scripts=no", "--no-terminal", "--msg-level=all=no", "--idle=yes", "--no-video", "--audio-display=no", "--ytdl=no",
               "--autoload-files=no", "--cover-art-auto=no", "--sub-auto=no", "--audio-file-auto=no"];
eq("no window, no user setup, the socket, the volume; no script without the bridge", Music.argv("/run/u/dms-shelf/mpv.sock", "", 75), fixed.concat(["--input-ipc-server=/run/u/dms-shelf/mpv.sock", "--volume=75"]));
eq("the bridge by its path, last", Music.argv("/s", "/usr/lib64/mpv/mpris.so", 100).slice(-2), ["--volume=100", "--script=/usr/lib64/mpv/mpris.so"]);
eq("muted from the start, before the bridge", Music.argv("/s", "/b.so", 60, true).slice(-3), ["--volume=60", "--mute=yes", "--script=/b.so"]);
eq("a volume out of bounds or not a number", [250, -3, "x", undefined, 33.4].map(Music.loud), [100, 0, 100, 100, 33]);
eq("the socket under the runtime folder", Music.sock("/run/user/1000/", "/c"), { "dir": "/run/user/1000/dms-shelf", "file": "/run/user/1000/dms-shelf/mpv.sock" });
eq("no runtime folder, or a relative one: under the cache", [Music.sock("", "/c").file, Music.sock("run", "/c").file, Music.sock(undefined, "/c").dir], ["/c/music/mpv.sock", "/c/music/mpv.sock", "/c/music"]);

// --- what Shelf says ------------------------------------------------------------------------
eq("a command is one JSON line", Music.say(["cycle", "pause"]), "{\"command\":[\"cycle\",\"pause\"]}\n");
eq("with an id when its answer is read", Music.say(["get_property", "time-pos"], 1), "{\"command\":[\"get_property\",\"time-pos\"],\"request_id\":1}\n");
const odd = "/m/a \"b\"\n$(rm) -x.flac";
eq("an odd name stays one line and comes back whole", [Music.file(odd).split("\n").length, JSON.parse(Music.file(odd)).command], [2, ["loadfile", odd, "replace"]]);
eq("a path that is not absolute is never sent", [Music.file("x.mp3"), Music.file("http://x/y.mp3"), Music.file("")], ["", "", ""]);
eq("every followed property is observed, each with its own id", Music.observe().map(l => JSON.parse(l).command), Music.watched.map((n, i) => ["observe_property", i + 1, n]));
eq("the album around the third track: the others appended, then the playing one moved to its place",
   Music.around(["/a/1", "/a/2", "/a/3", "/a/4"], 2).map(l => JSON.parse(l).command),
   [["loadfile", "/a/1", "append"], ["loadfile", "/a/2", "append"], ["loadfile", "/a/4", "append"], ["playlist-move", 0, 3]]);
eq("the first track stays where it is; a queue of one says nothing", [Music.around(["/a/1", "/a/2"], 0).length, Music.around(["/a/1"], 0)], [1, []]);
eq("repeat: the two properties mpv-mpris reads", ["off", "all", "one"].map(m => Music.loop(m).map(l => JSON.parse(l).command.slice(1))),
   [[["loop-playlist", "no"], ["loop-file", "no"]], [["loop-playlist", "inf"], ["loop-file", "no"]], [["loop-playlist", "no"], ["loop-file", "inf"]]]);
eq("the repeat button turns off, all, one, off", ["off", "all", "one", "x"].map(Music.turn), ["all", "one", "off", "off"]);

// --- what mpv says --------------------------------------------------------------------------
eq("a property's change", Music.heard("{\"event\":\"property-change\",\"id\":1,\"name\":\"pause\",\"data\":true}"), { "kind": "change", "name": "pause", "data": true });
eq("an event", Music.heard("{\"event\":\"end-file\",\"reason\":\"error\"}"), { "kind": "event", "name": "end-file", "reason": "error" });
eq("an answer", [Music.heard("{\"data\":12.5,\"request_id\":1,\"error\":\"success\"}"), Music.heard("{\"request_id\":0,\"error\":\"invalid parameter\"}")],
   [{ "kind": "reply", "id": 1, "data": 12.5, "ok": true }, { "kind": "reply", "id": 0, "data": null, "ok": false }]);
eq("anything else is dropped", ["", "oops", "null", "[1]", "{}", "{\"event\":\"x\"" + " ".repeat(70000) + "}"].map(l => Music.heard(l).kind), ["junk", "junk", "junk", "junk", "junk", "junk"]);

const hear = (state, obj, now) => Music.next(state, Music.heard(JSON.stringify(obj)), now ?? 0);
const change = (state, name, data, now) => hear(state, { "event": "property-change", "name": name, "data": data }, now);
let s = Music.fresh();
eq("before mpv spoke: idle, nothing loaded", [Music.phase(s), s.path, Music.repeat(s)], ["idle", "", "off"]);
s = change(change(change(s, "idle-active", false), "path", "/a/1.flac", 1000), "duration", 200);
eq("a file loaded plays", [Music.phase(s), s.path, s.duration, s.at], ["playing", "/a/1.flac", 200, 0]);
s = change(s, "pause", true, 5000);
eq("paused: the playhead stands where the clock had it", [Music.phase(s), s.at], ["paused", 4]);
s = hear(s, { "data": 42.5, "request_id": 1, "error": "success" }, 9000);
eq("mpv's own time replaces the guess", [s.at, s.stamp], [42.5, 9000]);
s = change(change(change(change(change(s, "playlist-pos", 2), "playlist-count", 9), "volume", 61.6), "mute", true), "shuffle", true);
eq("the queue's place and size, the volume, mute, shuffle", [s.index, s.count, s.volume, s.muted, s.shuffle], [2, 9, 62, true, true]);
eq("repeat one, all, off as mpv says them", [Music.repeat(change(s, "loop-file", "inf")), Music.repeat(change(s, "loop-playlist", "inf")), Music.repeat(change(s, "loop-playlist", false)), Music.repeat(change(s, "loop-file", 3))], ["one", "all", "off", "one"]);
const failed = hear(s, { "event": "end-file", "reason": "error" });
eq("a file mpv could not play is said, until the next one loads", [failed.failed, change(failed, "path", "/a/2.flac").failed, hear(s, { "event": "end-file", "reason": "eof" }).failed], [true, false, false]);
eq("the end of the queue: idle again", Music.phase(change(change(s, "path", null), "idle-active", true)), "idle");
eq("an answer that failed, or another's, changes nothing", [hear(s, { "request_id": 1, "error": "property unavailable" }).at, hear(s, { "data": 3, "request_id": 7, "error": "success" }).at], [42.5, 42.5]);

// --- the clock ------------------------------------------------------------------------------
eq("playing, it runs from the last answer; paused, it stands; never past the end or before 0",
   [Music.clock(10, 1000, 3500, true, 200), Music.clock(10, 1000, 3500, false, 200), Music.clock(199, 0, 5000, true, 200), Music.clock(10, 5000, 1000, true, 200), Music.clock(10, 0, 2000, true, 0)], [12.5, 10, 200, 10, 12]);

// --- the queue ------------------------------------------------------------------------------
eq("a folder's sounds only, in name order, 2 before 10", Music.sounds("10 - j.flac\0cover.jpg\0002 - b.flac\0notes.txt\0001 - a.FLAC\0"), ["1 - a.FLAC", "2 - b.flac", "10 - j.flac"]);
eq("500 at most", Music.sounds(Array.from({ "length": 600 }, (x, i) => "t" + i + ".mp3").join("\0")).length, 500);
eq("the folder listed flat, names ended by NUL", Music.listArgv("/m/Album"), ["find", "-H", "/m/Album", "-mindepth", "1", "-maxdepth", "1", "-type", "f", "-printf", "%f\\0"]);
eq("the numbers: a fixed script, the files as its arguments", [Music.numbersArgv(["/m/-a.flac", odd]).slice(3), Music.numbersArgv([])[2].includes("$f")], [["sh", "/m/-a.flac", odd], true]);
// ffprobe's own answers, as numbersArgv's script prints them: JSON over several lines, "{ }" for
// a file it cannot read, a "#" line after each
const real = "{\n    \"streams\": [\n        {\n            \"side_data_list\": [\n                {\n\n                }\n            ]\n        },\n        {\n            \"tags\": {\n\n            }\n        }\n    ],\n    \"format\": {\n        \"tags\": {\n            \"track\": \"3/12\",\n            \"DISC\": \"2\"\n        }\n    }\n}\n\n#\n";
eq("ffprobe's answer over several lines is one file's; 3/12 is 3, any case", Music.numbers(real), [{ "disc": 2, "track": 3 }]);
eq("a file ffprobe cannot read keeps its place, with no number",
   Music.numbers(real + "{\n\n}\n\n#\n" + "{\n    \"streams\": [\n        {\n            \"tags\": {\n                \"TRACK\": \"7\"\n            }\n        }\n    ]\n}\n\n#\n" + "\n#\noops\n#\n"),
   [{ "disc": 2, "track": 3 }, { "disc": 0, "track": 0 }, { "disc": 0, "track": 7 }, { "disc": 0, "track": 0 }, { "disc": 0, "track": 0 }]);
eq("nothing said, or an answer cut before its end: no number at all", [Music.numbers(""), Music.numbers("{\n  \"format\": {")], [[], []]);
eq("the script closes each file's answer, read or not", Music.numbersArgv([])[2].includes("2>/dev/null; echo; echo '#'; done"), true);
const names = ["a.flac", "b.flac", "c.flac", "d.flac"];
const tag = (disc, track) => ({ "disc": disc, "track": track });
eq("by disc then track when every file says its track", Music.album(names, [tag(2, 1), tag(1, 2), tag(1, 1), tag(2, 2)], "a.flac"), { "order": ["c.flac", "b.flac", "a.flac", "d.flac"], "index": 2 });
eq("one untagged file: the names' order for all", Music.album(names, [tag(1, 4), tag(1, 3), tag(0, 0), tag(1, 1)], "c.flac"), { "order": names, "index": 2 });
eq("numbers that did not all come: the names' order", Music.album(names, [tag(1, 2)], "b.flac"), { "order": names, "index": 1 });

done();
