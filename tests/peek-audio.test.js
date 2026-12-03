// Pure logic of core/peek/Audio.js: the fixed argv of ffprobe, ffmpeg (cover, waveform) and
// ffplay, the path never read as an option, the theme colour ffmpeg gets, ffprobe's JSON read
// into tags and facts, and the playhead's bounds. Every name is made up.
// Run from the plugin root: gjs tests/peek-audio.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Audio = load("peek/Audio.js");

// --- argv --------------------------------------------------------------------------------
const odd = "/home/u/-x $(rm) \"y\".mp3";
eq("ffprobe: JSON, format and streams, the path after --", Audio.probeArgv(odd), ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", "--", odd]);
eq("a relative path never reads as an option", [Audio.probeArgv("-x.mp3").slice(-1)[0], Audio.playArgv("pipe:x", 0).slice(-1)[0], Audio.coverArgv("-i", "/c/o.png")[7]], ["./-x.mp3", "./pipe:x", "./-i"]);
eq("the cover: the first picture, one frame, never larger than 512, out last", Audio.coverArgv(odd, "/c/cover.png"),
   ["ffmpeg", "-v", "error", "-nostdin", "-y", "-an", "-i", odd, "-map", "0:v:0", "-frames:v", "1",
    "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease", "/c/cover.png"]);
eq("the waveform: a fixed size, a lane per channel, the theme colour", Audio.waveArgv(odd, "#FF80CBC4", "/c/wave.png"),
   ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", odd, "-filter_complex", "showwavespic=s=1600x320:split_channels=1:scale=sqrt:colors=0x80cbc4|0x80cbc4", "-frames:v", "1", "/c/wave.png"]);
eq("the spectrogram: fixed words, the path after -i, the picture last", [Audio.spectrumArgv(odd, "/c/s.png").slice(-3), Audio.spectrumArgv(odd, "/c/s.png")[6]], [["-frames:v", "1", "/c/s.png"], odd]);
eq("the ruler: a round step that fits, from 0", [Audio.ticks(30, 8), Audio.ticks(12, 20), Audio.ticks(600, 5), Audio.ticks(0, 8), Audio.ticks(30, 0)],
   [[0, 5, 10, 15, 20, 25, 30], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], [0, 120, 240, 360, 480, 600], [], []]);
eq("a colour ffmpeg would misread is white", ["#abcdef", "red", "#12", "x:y", undefined].map(Audio.hex), ["0xabcdef", "white", "white", "white", "white"]);
eq("ffplay: no window, gone at the end, quiet, the path after --", Audio.playArgv(odd, 0), ["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", "--", odd]);
eq("ffplay from a time, in hundredths", Audio.playArgv(odd, 61.239), ["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", "-ss", "61.23", "--", odd]);

// --- ffprobe's answer ----------------------------------------------------------------------
const mp3 = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "mp3", "sample_rate": "44100", "channels": 2, "channel_layout": "stereo", "bit_rate": "320000" },
                { "codec_type": "video", "codec_name": "png", "disposition": { "attached_pic": 1 } }],
    "format": { "duration": "245.5", "bit_rate": "321000", "tags": { "title": "Song", "artist": "Band", "album": "Record", "date": "2019-04-01", "track": "3/12" } }
});
eq("tags on the format, facts on the stream, a cover", Audio.facts(mp3),
   { "title": "Song", "artist": "Band", "album": "Record", "year": "2019", "track": "3/12", "duration": 245.5, "codec": "mp3", "bitrate": 320, "rate": 44100, "channels": "stereo", "picture": true });
const opus = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "opus", "sample_rate": "48000", "channels": 1, "duration": "12", "tags": { "TITLE": "Voice", "ARTIST": "", "ALBUMARTIST": "Me", "TRACKNUMBER": "7" } }],
    "format": { "bit_rate": "64000" }
});
eq("Ogg tags on the stream, any case; the format's bitrate; a count of channels; no cover", Audio.facts(opus),
   { "title": "Voice", "artist": "Me", "album": "", "year": "", "track": "7", "duration": 12, "codec": "opus", "bitrate": 64, "rate": 48000, "channels": "1", "picture": false });
eq("not ffprobe's JSON, or no sound in it", [Audio.facts(""), Audio.facts("{oops"), Audio.facts("{\"streams\":[{\"codec_type\":\"video\"}]}"), Audio.facts("null")], [null, null, null, null]);
eq("the playhead stays on the waveform", [Audio.share(30, 120), Audio.share(-1, 120), Audio.share(500, 120), Audio.share(5, 0)], [0.25, 0, 1, 0]);

done();
