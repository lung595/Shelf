.pragma library

.import "../Peek.js" as Peek

// The Media family of ui/peek/ (images and videos): the fixed argv of exiftool, ffprobe and
// ffmpeg, what their answers say, and the steps a video is scrubbed by. Pure functions so gjs
// tests cover them; ui/peek/MediaPeek.qml runs the programs and shows the answers.

// What one preview reads of an answer before it stops the program, how many frames a video is
// cut into (each a PNG kept with its row), how wide one is drawn, how many render at once, and
// the largest video copied into the cache to be played (playArgv)
const most = { "probe": 262144, "exif": 65536, "steps": 40, "width": 1280, "flying": 2, "copy": 1073741824 };

// OpenH264, the only H.264 decoder of a stock Fedora ffmpeg (and of Qt's player there), refuses
// a stream that says a level above 5.2, which a 2880 × 1920 screen recording at 120 fps must
// say (6.0), though it decodes its pictures. The level is a label: said as 5.2, the same
// stream is drawn. h264_mp4toannexb first, so the label is rewritten in the stream itself
const relabel = "h264_metadata=level=5.2";

// Whether a probed video is such a stream: tried only once ffmpeg failed on it as it is
function relabels(info) {
    return info?.codec === "H264" && info.level > 52;
}

// --- programs: the path always last, after "--" -----------------------------------------
function probeArgv(path) {
    return ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", "--", path];
}

// Only the tags shown, so the answer stays small; -n gives numbers, -fast stops at the image data
function exifArgv(path) {
    return ["exiftool", "-j", "-n", "-fast", "-Make", "-Model", "-LensModel", "-ExposureTime", "-FNumber", "-ISO",
            "-FocalLength", "-DateTimeOriginal", "-GPSLatitude", "-ImageWidth", "-ImageHeight", "--", path];
}

// One frame at `at` seconds to the PNG `out`, never wider than most.width. ffmpeg takes its
// input after -i, not after "--": the "file:" protocol makes the path only a file, never an
// option or another protocol; "--" still ends the options before the output. relabelled: the
// stream's level said as 5.2 before it is decoded (relabels; an input -bsf needs ffmpeg 7.1)
function frameArgv(path, at, out, relabelled) {
    return ["ffmpeg", "-nostdin", "-v", "error", "-y"].concat(relabelled ? ["-bsf:v", "h264_mp4toannexb," + relabel] : [],
           ["-ss", seconds(at), "-i", "file:" + path, "-frames:v", "1", "-vf", "scale='min(" + most.width + ",iw)':-2", "-update", "1", "--", out]);
}

// The same video with its level said as 5.2, for Qt's player: its first picture stream and its
// sounds copied as they are (no picture is encoded again) into the Matroska file `out`
function playArgv(path, out) {
    return ["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", "file:" + path, "-map", "0:v:0", "-map", "0:a?", "-c", "copy",
            "-bsf:v", relabel, "-f", "matroska", "--", out];
}

function seconds(at) {
    return (Math.max(0, Number(at) || 0)).toFixed(3);
}

// --- answers -------------------------------------------------------------------------------
function json(out) {
    try {
        return JSON.parse(String(out ?? ""));
    } catch (e) {
        return null;
    }
}

// A number above 0, else 0
function positive(v) {
    const n = Number(v);
    return isFinite(n) && n > 0 ? n : 0;
}

// "30000/1001" -> 29.97; 0 for none ("0/0")
function rate(text) {
    const [a, b] = String(text ?? "").split("/").map(Number);
    const fps = b ? a / b : a;
    return positive(Math.round(fps * 100) / 100);
}

// ffprobe's answer: { duration, width, height, codec, fps, level } of its first video stream
// (width and height as it plays: a phone's turned video swaps them; level as the stream says
// it, 60 for 6.0, 0 for none); null when it is not one
function probed(out) {
    const all = json(out);
    if (!all || typeof all !== "object")
        return null;
    const streams = Array.isArray(all.streams) ? all.streams : [];
    // A cover picture in a video file is a stream too: it is not the video
    const v = streams.find(s => s?.codec_type === "video" && s.disposition?.attached_pic !== 1) ?? null;
    const turn = Math.abs(Number((v?.side_data_list ?? []).find(d => d?.rotation !== undefined)?.rotation ?? v?.tags?.rotate ?? 0)) % 180 === 90;
    const w = positive(v?.width), h = positive(v?.height);
    return {
        "duration": positive(all.format?.duration ?? v?.duration),
        "width": turn ? h : w,
        "height": turn ? w : h,
        "codec": String(v?.codec_name ?? "").toUpperCase(),
        "fps": rate(v?.avg_frame_rate) || rate(v?.r_frame_rate),
        "level": positive(v?.level)
    };
}

// exiftool's answer, each value as shown: { width, height, camera, lens, exposure, iso, focal,
// date, gps } ("" or 0 for what the file does not say); gps says only whether a position is
// there, never where. null when it is not an answer
function exif(out) {
    const all = json(out);
    const t = Array.isArray(all) && all[0] && typeof all[0] === "object" ? all[0] : null;
    if (!t)
        return null;
    const text = v => typeof v === "string" || typeof v === "number" ? String(v).trim() : "";
    const make = text(t.Make), model = text(t.Model);
    // "Canon" and "Canon EOS R6" say Canon once
    const camera = model.toLowerCase().startsWith(make.toLowerCase().split(" ")[0]) ? model : [make, model].filter(s => s).join(" ");
    const time = positive(t.ExposureTime), f = positive(t.FNumber);
    const focal = positive(t.FocalLength);
    return {
        "width": positive(t.ImageWidth),
        "height": positive(t.ImageHeight),
        "camera": camera,
        "lens": text(t.LensModel),
        "exposure": [time ? shutter(time) : "", f ? "f/" + Math.round(f * 10) / 10 : ""].filter(s => s).join(" · "),
        "iso": positive(t.ISO) ? String(Math.round(positive(t.ISO))) : "",
        "focal": focal ? Math.round(focal * 10) / 10 + " mm" : "",
        "date": date(text(t.DateTimeOriginal)),
        "gps": t.GPSLatitude !== undefined && t.GPSLatitude !== ""
    };
}

// 0.004 -> "1/250 s", 2 -> "2 s"
function shutter(sec) {
    return sec >= 1 ? Math.round(sec * 10) / 10 + " s" : "1/" + Math.round(1 / sec) + " s";
}

// EXIF's "2024:05:01 12:30:45" -> "2024-05-01 12:30"; another form stays as it is
function date(text) {
    const m = /^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2})/.exec(text);
    return m ? m[1] + "-" + m[2] + "-" + m[3] + " " + m[4] + ":" + m[5] : text;
}

// --- scrubbing -----------------------------------------------------------------------------
// A step from a place on the bar (0 to 1), within the steps
function stepAt(x) {
    return Math.max(0, Math.min(most.steps - 1, Math.floor((Number(x) || 0) * most.steps)));
}

// The time of a step: within the video, never at its very end, where there is no frame
function at(step, duration) {
    return positive(duration) * Math.max(0, Math.min(most.steps - 1, step)) / most.steps;
}

// The speeds < and > step through, as YouTube's
const speeds = [0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75, 2];

// A key of the wide video, by name: "k", "j", "l", "m", "up", "down", ",", ".", "<", ">", "1"
// to "9", "shift+left", "shift+right" (any other: null, not the video's). s is where it is:
// { position, duration (s, 0 unknown), level (0 to 100), muted, rate, fps (0 unknown) }. What to
// do, each only when it changes: { toggle } play or pause, { seek } (seconds, within the video),
// { pause, seek } one frame back or on, { level, muted }, { rate }; {} for nothing (1 to 9 with
// no length known)
function press(name, s) {
    const end = positive(s.duration) || Infinity;
    const to = t => ({ "seek": Math.max(0, Math.min(end, t)) });
    const by = ({ "j": -10, "l": 10, "shift+left": -5, "shift+right": 5 })[name];
    if (by !== undefined)
        return to(s.position + by);
    if (/^[1-9]$/.test(name))
        return positive(s.duration) > 0 ? to(s.duration * Number(name) / 10) : {};
    if (name === "k")
        return { "toggle": true };
    if (name === "m")
        return { "muted": !s.muted };
    // Up also unmutes, as YouTube's does
    if (name === "up" || name === "down")
        return { "level": Math.max(0, Math.min(100, s.level + (name === "up" ? 5 : -5))), "muted": name === "up" ? false : s.muted };
    if (name === "," || name === ".")
        return { "pause": true, "seek": frameAt(s.position, s.fps, name === "." ? 1 : -1) };
    if (name === "<" || name === ">")
        return { "rate": speed(s.rate, name === ">" ? 1 : -1) };
    return null;
}

// A key event's name for press(), q being QML's Qt (its key and modifier values): Shift and an
// arrow, a plain ↑ or ↓, else the character typed, lower case, Shift allowed (a French
// keyboard's < . and digits need it); "" for any other key
function named(event, q) {
    const mods = event.modifiers & (q.ControlModifier | q.AltModifier | q.ShiftModifier | q.MetaModifier);
    const text = (event.text ?? "").toLowerCase();
    return mods === q.ShiftModifier && event.key === q.Key_Left ? "shift+left"
           : mods === q.ShiftModifier && event.key === q.Key_Right ? "shift+right"
           : mods === 0 && event.key === q.Key_Up ? "up"
           : mods === 0 && event.key === q.Key_Down ? "down"
           : (mods & ~q.ShiftModifier) === 0 && text.length === 1 && text > " " && text !== "\x7f" ? text : "";
}

// The next speed of speeds that way from rate, held at the list's ends
function speed(rate, way) {
    const next = way > 0 ? speeds.find(v => v > rate) : speeds.slice().reverse().find(v => v < rate);
    return next ?? (way > 0 ? speeds[speeds.length - 1] : speeds[0]);
}

// The time of the frame before or after the one at position (s), by its index, not by adding
// 1000 / fps, so 23.976 fps never drifts; a millisecond past its start, so it reads back as the
// same frame. shortcut: an unknown rate steps as 25 fps; read Qt's VideoFrameRate if ffprobe often says none
function frameAt(position, fps, way) {
    const f = positive(fps) || 25;
    const n = Math.max(0, Math.round(position * f) + way);
    return (Math.ceil(n * 1000 / f) + 1) / 1000;
}

// A level (0 to 100) as Qt's linear volume: the cube, as mpv's own scale (run/Player.qml), so a
// video at 60 sounds as loud as the music at 60
function gain(level) {
    return Math.pow(Math.max(0, Math.min(100, level)) / 100, 3);
}

// The poster: a tenth in, past a black start; the first frame when the length is not known
function poster(duration) {
    return positive(duration) > 0 ? Math.round(most.steps / 10) : 0;
}

// A frame's PNG, kept with its row as a PDF's pages are (Peek.pagesDir): per file, mtime and step
function frameFile(root, id, path, stamp, step) {
    return Peek.pageFile(root, id, path, stamp, step + 1) + ".png";
}

// The relabelled copy played (playArgv), kept with its row beside its frames
function playFile(root, id, path, stamp) {
    return Peek.pageFile(root, id, path, stamp, 1).replace(/-1$/, "-play.mkv");
}
