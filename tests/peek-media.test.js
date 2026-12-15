// Pure logic of core/peek/Media.js: the fixed argv of exiftool, ffprobe and ffmpeg (the path
// last, after "--", or ffmpeg's input as a "file:" only), what their answers say (a turned
// video, a cover picture, the GPS position only as yes or no), the scrubbing steps and where a
// frame is kept. Every name and answer is made up.
// Run from the plugin root: gjs tests/peek-media.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Media = load("peek/Media.js");
const Peek = load("Peek.js");

// --- programs ------------------------------------------------------------------------------
eq("ffprobe: JSON of the format and the streams, the path after --", Media.probeArgv("/v/-x.mkv"),
   ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", "--", "/v/-x.mkv"]);
const ex = Media.exifArgv("/p/a.jpg");
eq("exiftool: JSON, numbers, the shown tags only, the path after --", [ex.slice(0, 4), ex.slice(-2), ex.includes("-GPSLatitude"), ex.includes("-GPSLongitude")],
   [["exiftool", "-j", "-n", "-fast"], ["--", "/p/a.jpg"], true, false]);
const fr = Media.frameArgv("/v/pipe:x.mp4", 12.3456, "/c/f.png");
eq("ffmpeg: one frame, its input only a file, the output after --", [fr[0], fr.slice(fr.indexOf("-ss"), fr.indexOf("-ss") + 4), fr.slice(fr.indexOf("-frames:v"), fr.indexOf("-frames:v") + 2), fr.slice(-2)],
   ["ffmpeg", ["-ss", "12.346", "-i", "file:/v/pipe:x.mp4"], ["-frames:v", "1"], ["--", "/c/f.png"]]);
// A stream that says a level OpenH264 refuses (6.0: a 2880 × 1920 recording at 120 fps), tried
// again with its level said as 5.2 before it is decoded; the plain command stays as it was
const again = Media.frameArgv("/v/-x.mp4", 3.3, "/c/f.png", true);
eq("relabelled: the level rewritten in the stream before the input, the rest the same", [again.slice(0, 7), again.slice(7), Media.frameArgv("/v/-x.mp4", 3.3, "/c/f.png", false)],
   [["ffmpeg", "-nostdin", "-v", "error", "-y", "-bsf:v", "h264_mp4toannexb,h264_metadata=level=5.2"], Media.frameArgv("/v/-x.mp4", 3.3, "/c/f.png").slice(5), Media.frameArgv("/v/-x.mp4", 3.3, "/c/f.png")]);
eq("only H.264 above level 5.2 is tried so", [{ "codec": "H264", "level": 60 }, { "codec": "H264", "level": 52 }, { "codec": "H264", "level": 0 }, { "codec": "HEVC", "level": 153 }, null].map(Media.relabels),
   [true, false, false, false, false]);
eq("the copy played: nothing encoded again, its input only a file, the output after --", Media.playArgv("/v/-x.mp4", "/c/p.mkv"),
   ["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", "file:/v/-x.mp4", "-map", "0:v:0", "-map", "0:a?", "-c", "copy", "-bsf:v", "h264_metadata=level=5.2", "-f", "matroska", "--", "/c/p.mkv"]);
eq("it is kept with its row, beside its frames", [Media.playFile("/c", "7", "/v/a.mp4", "1700"), Media.playFile("/c", "7", "/v/a.mp4", "1700").startsWith(Peek.pagesDir("/c", "7") + "/")],
   [Peek.pageFile("/c", "7", "/v/a.mp4", "1700", 1).slice(0, -2) + "-play.mkv", true]);
eq("never wider than its bound, nor a negative time", [fr[fr.indexOf("-vf") + 1], Media.seconds(-3), Media.seconds("x")], ["scale='min(1280,iw)':-2", "0.000", "0.000"]);

// --- ffprobe -------------------------------------------------------------------------------
const probe = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "aac" },
                { "codec_type": "video", "codec_name": "mjpeg", "width": 300, "height": 300, "disposition": { "attached_pic": 1 } },
                { "codec_type": "video", "codec_name": "h264", "width": 1920, "height": 1080, "avg_frame_rate": "30000/1001", "disposition": { "attached_pic": 0 } }],
    "format": { "duration": "65.5", "size": "1000" }
});
eq("the first real video stream, not its cover picture", Media.probed(probe), { "duration": 65.5, "width": 1920, "height": 1080, "codec": "H264", "fps": 29.97, "level": 0 });
eq("the level as the stream says it", Media.probed(JSON.stringify({ "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 2880, "height": 1920, "level": 60 }], "format": {} })).level, 60);
eq("a phone's turned video plays upright", [Media.probed(JSON.stringify({ "streams": [{ "codec_type": "video", "width": 1920, "height": 1080, "side_data_list": [{ "rotation": -90 }] }], "format": {} })),
   Media.probed(JSON.stringify({ "streams": [{ "codec_type": "video", "width": 1920, "height": 1080, "tags": { "rotate": "180" } }], "format": {} })).width],
   [{ "duration": 0, "width": 1080, "height": 1920, "codec": "", "fps": 0, "level": 0 }, 1920]);
eq("no frame rate, no stream, no answer", [Media.rate("0/0"), Media.rate("25/1"), Media.probed("{}").width, Media.probed("not json"), Media.probed("")], [0, 25, 0, null, null]);

// --- exiftool ------------------------------------------------------------------------------
const shot = Media.exif(JSON.stringify([{ "SourceFile": "a.jpg", "Make": "Canon", "Model": "Canon EOS R6", "LensModel": "RF24-105mm F4 L IS USM",
    "ExposureTime": 0.004, "FNumber": 4, "ISO": 200, "FocalLength": 50, "DateTimeOriginal": "2024:05:01 12:30:45", "GPSLatitude": 48.85, "ImageWidth": 6000, "ImageHeight": 4000 }]));
eq("a photo's essentials, the make said once", shot, { "width": 6000, "height": 4000, "camera": "Canon EOS R6", "lens": "RF24-105mm F4 L IS USM",
   "exposure": "1/250 s · f/4", "iso": "200", "focal": "50 mm", "date": "2024-05-01 12:30", "gps": true });
eq("a position is said to be there, never where", JSON.stringify(shot).includes("48.85"), false);
const plain = Media.exif(JSON.stringify([{ "SourceFile": "b.png", "Make": "Apple", "Model": "iPhone 12", "ExposureTime": 2.5, "ImageWidth": 10, "ImageHeight": 20 }]));
eq("both names when the model does not repeat the make; a long exposure in seconds; no GPS", [plain.camera, plain.exposure, plain.gps, plain.lens, plain.iso], ["Apple iPhone 12", "2.5 s", false, "", ""]);
eq("nothing said, not an answer", [Media.exif("[{}]").camera, Media.exif("[{}]").gps, Media.exif("nope"), Media.exif("[]"), Media.exif("{\"a\":1}")], ["", false, null, null, null]);
eq("only text and numbers are shown", Media.exif(JSON.stringify([{ "Make": { "x": 1 }, "Model": ["a"] }])).camera, "");
eq("a date in another form stays as it is", Media.date("yesterday"), "yesterday");

// --- scrubbing -----------------------------------------------------------------------------
eq("a place on the bar is a step within the steps", [Media.stepAt(0), Media.stepAt(0.5), Media.stepAt(1), Media.stepAt(-1), Media.stepAt(2)], [0, 20, 39, 0, 39]);
eq("a step's time stays inside the video", [Media.at(0, 80), Media.at(20, 80), Media.at(39, 80), Media.at(99, 80), Media.at(5, 0)], [0, 40, 78, 78, 0]);
// --- the wide video's keys -----------------------------------------------------------------
const at = { "position": 30, "duration": 80, "level": 60, "muted": true, "rate": 1, "fps": 25 };
const with_ = o => Object.assign({}, at, o);
eq("J and L: 10 s, within the video", [Media.press("j", at), Media.press("l", at), Media.press("j", with_({ "position": 4 })), Media.press("l", with_({ "position": 75 }))],
   [{ "seek": 20 }, { "seek": 40 }, { "seek": 0 }, { "seek": 80 }]);
eq("Shift and an arrow: 5 s always", [Media.press("shift+left", at), Media.press("shift+right", at), Media.press("shift+left", with_({ "position": 2 }))],
   [{ "seek": 25 }, { "seek": 35 }, { "seek": 0 }]);
eq("an unknown length bounds nothing past the start", Media.press("l", with_({ "duration": 0 })), { "seek": 40 });
eq("1 to 9: a tenth of the length each; nothing without one", [Media.press("1", at), Media.press("4", at), Media.press("9", at), Media.press("5", with_({ "duration": 0 }))],
   [{ "seek": 8 }, { "seek": 32 }, { "seek": 72 }, {}]);
eq("K plays or pauses, M mutes or unmutes", [Media.press("k", at), Media.press("m", at), Media.press("m", with_({ "muted": false }))],
   [{ "toggle": true }, { "muted": false }, { "muted": true }]);
eq("Up and Down: 5 points within 0 to 100, Up unmutes too", [Media.press("up", at), Media.press("down", at), Media.press("up", with_({ "level": 98 })), Media.press("down", with_({ "level": 3, "muted": false }))],
   [{ "level": 65, "muted": false }, { "level": 55, "muted": true }, { "level": 100, "muted": false }, { "level": 0, "muted": false }]);
eq("< and >: YouTube's speeds, held at their ends", [Media.press(">", at), Media.press("<", at), Media.press(">", with_({ "rate": 2 })), Media.press("<", with_({ "rate": 0.25 }))],
   [{ "rate": 1.25 }, { "rate": 0.75 }, { "rate": 2 }, { "rate": 0.25 }]);
eq("a speed off the list goes to the next one on it", [Media.speed(1.1, 1), Media.speed(1.1, -1), Media.speed(3, -1), Media.speed(0.1, 1)], [1.25, 1, 2, 0.25]);
eq(", and .: one frame, paused, by its index", [Media.press(".", at), Media.press(",", at), Media.press(",", with_({ "position": 0 }))],
   [{ "pause": true, "seek": 30.041 }, { "pause": true, "seek": 29.961 }, { "pause": true, "seek": 0.001 }]);
// 23.976 fps: a hundred steps on from frame 1000 land on frame 1100, not short of it
let t = Media.frameAt(1000 / 23.976, 23.976, 0);
for (let i = 0; i < 100; i++)
    t = Media.frameAt(t, 23.976, 1);
eq("23.976 fps never drifts; an unknown rate steps as 25 fps", [Math.round(t * 23.976), Media.frameAt(1, 0, 1)], [1100, 1.041]);
eq("another key is not the video's", [Media.press("x", at), Media.press("", at)], [null, null]);
// Qt's values as QML has them, for named()
const q = { "ShiftModifier": 0x02000000, "ControlModifier": 0x04000000, "AltModifier": 0x08000000, "MetaModifier": 0x10000000,
            "Key_Left": 0x01000012, "Key_Up": 0x01000013, "Key_Right": 0x01000014, "Key_Down": 0x01000015 };
const ev = (key, text, modifiers) => ({ key, text, "modifiers": modifiers ?? 0 });
eq("a key's name: Shift and an arrow, a plain ↑ ↓, a character typed (Shift allowed), lower case",
   [Media.named(ev(q.Key_Left, "", q.ShiftModifier), q), Media.named(ev(q.Key_Right, "", q.ShiftModifier), q), Media.named(ev(q.Key_Up, ""), q), Media.named(ev(q.Key_Down, ""), q),
    Media.named(ev(0x4b, "K"), q), Media.named(ev(0x3c, "<", q.ShiftModifier), q), Media.named(ev(0x35, "5", q.ShiftModifier), q)],
   ["shift+left", "shift+right", "up", "down", "k", "<", "5"]);
eq("Ctrl, Alt or Meta, a plain ← →, Ctrl+↑, a space or Delete: no name",
   [Media.named(ev(0x4b, "k", q.ControlModifier), q), Media.named(ev(0x4b, "k", q.AltModifier), q), Media.named(ev(q.Key_Left, ""), q), Media.named(ev(q.Key_Up, "", q.ControlModifier), q),
    Media.named(ev(0x20, " "), q), Media.named(ev(0x01000007, "\x7f"), q)],
   ["", "", "", "", "", ""]);
eq("the level as Qt's volume: mpv's cube, within 0 to 1", [Media.gain(100), Math.round(Media.gain(60) * 1000) / 1000, Media.gain(0), Media.gain(150)], [1, 0.216, 0, 1]);
eq("the poster a tenth in, the first frame for an unknown length", [Media.poster(100), Media.poster(0)], [4, 0]);
eq("a frame kept with its row, as a PDF page is", Media.frameFile("/c", "7", "/v/a.mp4", "1700", 0), Peek.pageFile("/c", "7", "/v/a.mp4", "1700", 1) + ".png");
eq("each step its own file", Media.frameFile("/c", "7", "/v/a.mp4", "1700", 3) !== Media.frameFile("/c", "7", "/v/a.mp4", "1700", 4), true);

done();
