.pragma library

.import "../Peek.js" as Peek

// The Media family of ui/peek/ (images and videos): the fixed argv of exiftool, ffprobe and
// ffmpeg, what their answers say, and the steps a video is scrubbed by. Pure functions so gjs
// tests cover them; ui/peek/MediaPeek.qml runs the programs and shows the answers.

// What one preview reads of an answer before it stops the program, how many frames a video is
// cut into (each a PNG kept with its row), how wide one is drawn, and how many render at once
const most = { "probe": 262144, "exif": 65536, "steps": 40, "width": 1280, "flying": 2 };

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
// option or another protocol; "--" still ends the options before the output
function frameArgv(path, at, out) {
    return ["ffmpeg", "-nostdin", "-v", "error", "-y", "-ss", seconds(at), "-i", "file:" + path, "-frames:v", "1",
            "-vf", "scale='min(" + most.width + ",iw)':-2", "-update", "1", "--", out];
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

// ffprobe's answer: { duration, width, height, codec, fps } of its first video stream (width
// and height as it plays: a phone's turned video swaps them); null when it is not one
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
        "fps": rate(v?.avg_frame_rate) || rate(v?.r_frame_rate)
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

// The poster: a tenth in, past a black start; the first frame when the length is not known
function poster(duration) {
    return positive(duration) > 0 ? Math.round(most.steps / 10) : 0;
}

// A frame's PNG, kept with its row as a PDF's pages are (Peek.pagesDir): per file, mtime and step
function frameFile(root, id, path, stamp, step) {
    return Peek.pageFile(root, id, path, stamp, step + 1) + ".png";
}
