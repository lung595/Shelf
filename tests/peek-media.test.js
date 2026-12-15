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
const rest = { "played": false, "position": 0, "scrubbing": true, "step": 39 };
eq("Shift+arrows before Play: a step, within the steps; nothing without frames", [Media.press("shift+right", rest), Media.press("shift+left", rest),
   Media.press("shift+left", Object.assign({}, rest, { "step": 0 })), Media.press("shift+right", Object.assign({}, rest, { "scrubbing": false }))],
   [{ "step": 39 }, { "step": 38 }, { "step": 0 }, null]);
eq("played: 5 s, never before the start", [Media.press("shift+right", { "played": true, "position": 12 }), Media.press("shift+left", { "played": true, "position": 3 })],
   [{ "seek": 17 }, { "seek": 0 }]);
eq("another key is not the video's", Media.press("", rest), null);
eq("the poster a tenth in, the first frame for an unknown length", [Media.poster(100), Media.poster(0)], [4, 0]);
eq("a frame kept with its row, as a PDF page is", Media.frameFile("/c", "7", "/v/a.mp4", "1700", 0), Peek.pageFile("/c", "7", "/v/a.mp4", "1700", 1) + ".png");
eq("each step its own file", Media.frameFile("/c", "7", "/v/a.mp4", "1700", 3) !== Media.frameFile("/c", "7", "/v/a.mp4", "1700", 4), true);

done();
