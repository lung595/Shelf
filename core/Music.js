.pragma library
.import "Peek.js" as Peek

// The music player's rules (run/Player.qml): mpv's command line, where its private socket
// lives, the JSON lines Shelf sends it and reads from it, the order of an album's queue, the
// repeat cycle and the clock between two answers. Pure, so tests/music.test.js checks every
// line. mpv runs without a window and without the user's own setup: Shelf drives it alone.

// Where the distributions put mpv-mpris's bridge; the first that exists is loaded (run/Tools.qml)
const scripts = ["/etc/mpv/scripts/mpris.so", "/usr/lib64/mpv/mpris.so", "/usr/lib/mpv/mpris.so", "/usr/lib/mpv-mpris/mpris.so",
                 "/usr/lib/x86_64-linux-gnu/mpv/mpris.so", "/usr/share/mpv/scripts/mpris.so"];
// What Shelf follows of mpv, each an observe_property
const watched = ["pause", "path", "duration", "playlist-pos", "playlist-count", "volume", "mute", "loop-file", "loop-playlist", "shuffle", "idle-active"];
// A queue never holds more files than this; a line of mpv's longer than this is dropped
const most = { "tracks": 500, "line": 65536 };
// The id of the one question whose answer Shelf reads: where the playhead is
const asked = { "time": 1 };
// Previous goes to the track before only within these first seconds; later it starts the track again
const again = 3;

// --no-config and --load-scripts=no: nothing of the user's mpv setup (scripts, key bindings)
// runs in a player Shelf drives; --script still loads the one file Shelf names. The auto=no
// words: mpv opens the file it is given and nothing beside it.
function argv(sock, script, volume, muted) {
    return ["mpv", "--no-config", "--load-scripts=no", "--no-terminal", "--msg-level=all=no", "--idle=yes",
            "--no-video", "--audio-display=no", "--ytdl=no",
            "--autoload-files=no", "--cover-art-auto=no", "--sub-auto=no", "--audio-file-auto=no",
            "--input-ipc-server=" + sock, "--volume=" + loud(volume)].concat(muted ? ["--mute=yes"] : [], script ? ["--script=" + script] : []);
}

// A volume mpv takes: 0 to 100, 100 for anything that is not a number
function loud(volume) {
    const n = Number(volume);
    return Number.isFinite(n) ? Math.round(Math.min(100, Math.max(0, n))) : 100;
}

// The socket's folder and file: under the session's runtime folder, else under Shelf's cache.
// The folder is made for the user alone (run/Player.qml): whoever can write to mpv's socket
// can make it run programs.
function sock(runtime, cacheRoot) {
    const dir = String(runtime ?? "").startsWith("/") ? runtime.replace(/\/+$/, "") + "/dms-shelf" : cacheRoot + "/music";
    return { "dir": dir, "file": dir + "/mpv.sock" };
}

// One line for mpv's socket: a command and its words, with an id when its answer is read.
// JSON carries every path whole, whatever its name holds
function say(words, id) {
    return JSON.stringify(id ? { "command": words, "request_id": id } : { "command": words }) + "\n";
}

// The lines that make mpv tell Shelf each change of what it follows
function observe() {
    return watched.map((name, i) => say(["observe_property", i + 1, name]));
}

// The file played now, in place of whatever played; "" for a path that is not absolute, which
// mpv could read as a URL or a protocol
function file(path, append) {
    return String(path ?? "").startsWith("/") ? say(["loadfile", path, append ? "append" : "replace"]) : "";
}

// The rest of an album around the track that already plays: every other track appended in the
// album's order, then the playing one (mpv's entry 0) moved to its own place among them
function around(order, index) {
    const lines = order.filter((p, i) => i !== index).map(p => file(p, true)).filter(l => l !== "");
    return index > 0 ? lines.concat([say(["playlist-move", 0, index + 1])]) : lines;
}

// The repeat modes, in the order the button turns them, and what mpv is told for each: the two
// properties mpv-mpris reads its LoopStatus from
const repeats = ["off", "all", "one"];
function loop(mode) {
    return [say(["set_property", "loop-playlist", mode === "all" ? "inf" : "no"]), say(["set_property", "loop-file", mode === "one" ? "inf" : "no"])];
}

function turn(mode) {
    return repeats[(repeats.indexOf(mode) + 1) % repeats.length];
}

// One line of mpv's: { kind: "change", name, data }, { kind: "event", name, reason },
// { kind: "reply", id, data, ok } or { kind: "junk" } for anything else
function heard(line) {
    let v = null;
    if (String(line).length <= most.line)
        try {
            v = JSON.parse(line);
        } catch (e) {}
    if (v === null || typeof v !== "object")
        return { "kind": "junk" };
    if (v.event === "property-change")
        return { "kind": "change", "name": String(v.name ?? ""), "data": v.data ?? null };
    if (typeof v.event === "string")
        return { "kind": "event", "name": v.event, "reason": String(v.reason ?? "") };
    if (v.error !== undefined)
        return { "kind": "reply", "id": Number(v.request_id) || 0, "data": v.data ?? null, "ok": v.error === "success" };
    return { "kind": "junk" };
}

// What Shelf knows of mpv before it said anything
function fresh() {
    return { "pause": false, "path": "", "duration": 0, "index": -1, "count": 0, "volume": 100, "muted": false, "shuffle": false,
             "loopFile": false, "loopList": false, "idle": true, "at": 0, "stamp": 0, "failed": false };
}

// The state after one heard line (now: the clock's ms, for the playhead's stamp). A new state
// each time, so bindings follow it
function next(state, said, now) {
    const s = Object.assign({}, state);
    const num = x => Number(x) > 0 ? Number(x) : 0;
    const on = x => x === true || x === "inf" || x === "yes" || Number(x) > 0;
    if (said.kind === "change") {
        const d = said.data;
        if (said.name === "pause") {
            // The playhead stands where the clock had it when the pause came
            s.at = clock(s.at, s.stamp, now, !s.pause && !s.idle, s.duration);
            s.stamp = now;
            s.pause = d === true;
        } else if (said.name === "path") {
            s.path = typeof d === "string" ? d : "";
            s.at = 0;
            s.stamp = now;
            if (s.path !== "")
                s.failed = false;
        } else if (said.name === "duration")
            s.duration = num(d);
        else if (said.name === "playlist-pos")
            s.index = Number.isInteger(d) ? d : -1;
        else if (said.name === "playlist-count")
            s.count = num(d);
        else if (said.name === "volume")
            s.volume = loud(d);
        else if (said.name === "mute")
            s.muted = d === true;
        else if (said.name === "shuffle")
            s.shuffle = d === true;
        else if (said.name === "loop-file")
            s.loopFile = on(d);
        else if (said.name === "loop-playlist")
            s.loopList = on(d);
        else if (said.name === "idle-active")
            s.idle = d === true;
    } else if (said.kind === "event" && said.name === "end-file" && said.reason === "error")
        s.failed = true;
    else if (said.kind === "reply" && said.id === asked.time && said.ok) {
        s.at = num(said.data);
        s.stamp = now;
    }
    return s;
}

// What the card calls it: "idle" with nothing loaded, else "playing" or "paused"
function phase(state) {
    return state.idle || state.path === "" ? "idle" : state.pause ? "paused" : "playing";
}

function repeat(state) {
    return state.loopFile ? "one" : state.loopList ? "all" : "off";
}

// Where the playhead is between two answers of mpv: at (seconds) was true at stamp (ms)
function clock(at, stamp, now, playing, duration) {
    const t = playing ? at + Math.max(0, now - stamp) / 1000 : at;
    return Math.max(0, duration > 0 ? Math.min(duration, t) : t);
}

// A folder's file names as find prints them, one per NUL: its sounds only, in name order
function sounds(out) {
    return String(out).split("\0").filter(name => name !== "" && Peek.form(name, "") === "audio")
        .sort((a, b) => a.localeCompare(b, undefined, { "numeric": true })).slice(0, most.tracks);
}

function listArgv(dir) {
    return ["find", "-H", dir, "-mindepth", "1", "-maxdepth", "1", "-type", "f", "-printf", "%f\\0"];
}

// The disc and track numbers of each file. ffprobe prints its JSON over several lines, and "{ }"
// for a file it cannot read, so a line holding only "#" closes each file's answer: one answer
// a file whatever ffprobe said. The script is fixed and the names travel as its arguments
function numbersArgv(paths) {
    return ["sh", "-c", "for f; do ffprobe -v error -of json -show_entries format_tags=track,disc:stream_tags=track,disc -- \"$f\" 2>/dev/null; echo; echo '#'; done", "sh"].concat(paths);
}

// ffprobe's answers for numbersArgv, in the files' order: [{ disc, track }], 0 for none ("3/12"
// is 3) and for an answer that is not JSON. What follows the last "#" is no answer
function numbers(out) {
    return String(out).split(/^#$/m).slice(0, -1).map(answer => {
        let v = {};
        try {
            v = JSON.parse(answer) ?? {};
        } catch (e) {}
        const tags = {};
        for (const from of [v.format?.tags].concat((Array.isArray(v.streams) ? v.streams : []).map(s => s?.tags)))
            for (const k in from ?? {})
                tags[k.toLowerCase()] = String(from[k]);
        return { "disc": parseInt(tags.disc) || 0, "track": parseInt(tags.track) || 0 };
    });
}

// An album's queue: { order: [names], index } of the played one. By disc then track when every
// file says its track, so one untagged file never jumps the line; else by name, as sounds() left them
function album(names, tags, played) {
    const order = names.slice();
    if (tags.length === names.length && tags.every(t => t.track > 0)) {
        const at = name => tags[names.indexOf(name)];
        order.sort((a, b) => at(a).disc - at(b).disc || at(a).track - at(b).track || names.indexOf(a) - names.indexOf(b));
    }
    return { "order": order, "index": Math.max(0, order.indexOf(played)) };
}
