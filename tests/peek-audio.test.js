// Pure logic of core/peek/Audio.js: the fixed argv of ffprobe and ffmpeg (cover, waveform,
// spectrogram), the path never read as an option, the theme colour ffmpeg gets, ffprobe's JSON read
// into tags and facts, and the playhead's bounds. Every name is made up.
// Run from the plugin root: gjs tests/peek-audio.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Audio = load("peek/Audio.js");

// --- argv --------------------------------------------------------------------------------
const odd = "/home/u/-x $(rm) \"y\".mp3";
eq("ffprobe: JSON, format and streams, the path after --", Audio.probeArgv(odd), ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", "--", odd]);
eq("a relative path never reads as an option", [Audio.probeArgv("-x.mp3").slice(-1)[0], Audio.coverArgv("-i", "/c/o.png")[7]], ["./-x.mp3", "./-i"]);
eq("the cover: the first picture, one frame, never larger than 512, out last", Audio.coverArgv(odd, "/c/cover.png"),
   ["ffmpeg", "-v", "error", "-nostdin", "-y", "-an", "-i", odd, "-map", "0:v:0", "-frames:v", "1",
    "-vf", "scale='min(512,iw)':'min(512,ih)':force_original_aspect_ratio=decrease", "/c/cover.png"]);
eq("the waveform: a fixed size, a lane per channel, the theme colour", Audio.waveArgv(odd, "#FF80CBC4", "/c/wave.png"),
   ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", odd, "-filter_complex", "showwavespic=s=1600x320:split_channels=1:scale=sqrt:colors=0x80cbc4|0x80cbc4", "-frames:v", "1", "/c/wave.png"]);
eq("the spectrogram: fixed words, the path after -i, the picture last", [Audio.spectrumArgv(odd, "/c/s.png").slice(-3), Audio.spectrumArgv(odd, "/c/s.png")[6]], [["-frames:v", "1", "/c/s.png"], odd]);
eq("the ruler: a round step that fits, from 0", [Audio.ticks(30, 8), Audio.ticks(12, 20), Audio.ticks(600, 5), Audio.ticks(0, 8), Audio.ticks(30, 0)],
   [[0, 5, 10, 15, 20, 25, 30], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], [0, 120, 240, 360, 480, 600], [], []]);
eq("a colour ffmpeg would misread is none", ["#abcdef", "red", "#12", "x:y", undefined].map(Audio.hex), ["0xabcdef", "", "", "", ""]);
eq("the waveform without a colour: ffmpeg's own", Audio.waveArgv(odd, "red", "/c/wave.png")[8], "showwavespic=s=1600x320:split_channels=1:scale=sqrt");

// --- ffprobe's answer ----------------------------------------------------------------------
const mp3 = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "mp3", "sample_rate": "44100", "channels": 2, "channel_layout": "stereo", "bit_rate": "320000" },
                { "codec_type": "video", "codec_name": "png", "disposition": { "attached_pic": 1 } }],
    "format": { "duration": "245.5", "bit_rate": "321000", "tags": { "title": "Song", "artist": "Band", "album": "Record", "date": "2019-04-01", "track": "3/12" } }
});
eq("tags on the format, facts on the stream, a cover", Audio.facts(mp3),
   { "title": "Song", "artist": "Band", "album": "Record", "year": "2019", "track": "3/12", "duration": 245.5, "codec": "mp3", "bitrate": 320, "rate": 44100, "channels": "stereo", "picture": true,
     "disc": "", "genre": "", "bits": 0, "gain": "", "size": 0, "container": "", "lyrics": "" });
const opus = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "opus", "sample_rate": "48000", "channels": 1, "duration": "12", "tags": { "TITLE": "Voice", "ARTIST": "", "ALBUMARTIST": "Me", "TRACKNUMBER": "7", "R128_TRACK_GAIN": "1280" } }],
    "format": { "bit_rate": "64000" }
});
eq("Ogg tags on the stream, any case; the format's bitrate; a count of channels; no cover", Audio.facts(opus),
   { "title": "Voice", "artist": "Me", "album": "", "year": "", "track": "7", "duration": 12, "codec": "opus", "bitrate": 64, "rate": 48000, "channels": "1", "picture": false,
     "disc": "", "genre": "", "bits": 0, "gain": 5, "size": 0, "container": "", "lyrics": "" });
eq("not ffprobe's JSON, or no sound in it", [Audio.facts(""), Audio.facts("{oops"), Audio.facts("{\"streams\":[{\"codec_type\":\"video\"}]}"), Audio.facts("null")], [null, null, null, null]);
eq("the playhead stays on the waveform", [Audio.share(30, 120), Audio.share(-1, 120), Audio.share(500, 120), Audio.share(5, 0)], [0.25, 0, 1, 0]);

// --- the music card's facts -------------------------------------------------------------------
const flac = JSON.stringify({
    "streams": [{ "codec_type": "audio", "codec_name": "flac", "sample_rate": "96000", "channels": 2, "sample_fmt": "s32", "bits_per_raw_sample": "24" }],
    "format": { "format_name": "flac", "duration": "200", "size": "31457280", "bit_rate": "1258000",
                "tags": { "TITLE": "Made Up", "disc": "1/2", "GENRE": "Ambient", "REPLAYGAIN_TRACK_GAIN": "-6.50 dB", "LYRICS-ENG": "[00:01.00]Words" } }
});
const info = Audio.facts(flac);
eq("disc, genre, a sample's bits, ReplayGain, size, container, the words of a tag named by its language",
   [info.disc, info.genre, info.bits, info.gain, info.size, info.container, info.lyrics], ["1/2", "Ambient", 24, -6.5, 31457280, "flac", "[00:01.00]Words"]);
const tagged = tags => Audio.facts(JSON.stringify({ "streams": [{ "codec_type": "audio", "sample_fmt": "s16" }], "format": { "tags": tags } }));
eq("the usual lyrics tags come first; 16 bits by the sample format; a lossy codec says none",
   [tagged({ "UNSYNCEDLYRICS": "plain", "lyrics-fra": "autre" }).lyrics, tagged({}).lyrics, tagged({}).bits, Audio.facts(mp3).bits], ["plain", "", 16, 0]);
const say = (pattern) => pattern;
eq("the sheet's rows, the empty ones left out", Audio.sheet(info, "/m/Al/01 - made up.flac", say),
   [["format", "FLAC"], ["codec", "FLAC"], ["bitrate", "1258 kb/s"], ["rate", "96 kHz"], ["bits", "24 bit"], ["channels", "2"], ["length", "3:20"], ["disc", "1/2"],
    ["genre", "Ambient"], ["gain", "-6.5 dB"], ["size", "30 MiB"], ["path", "/m/Al/01 - made up.flac"]]);
eq("a container of many names shows the file's own; a gain above 0 says +",
   [Audio.sheet(Object.assign({}, info, { "container": "mov,mp4,m4a,3gp" }), "/m/a.M4A", say)[0], Audio.sheet(Object.assign({}, info, { "container": "ogg" }), "/m/a.opus", say)[0], Audio.sheet(Object.assign({}, info, { "gain": 2 }), "/m/a.flac", say)[9]],
   [["format", "M4A"], ["format", "OGG"], ["gain", "+2 dB"]]);

// --- the glow: its pulse and its colour -------------------------------------------------------
eq("the envelope: under nice, mono 8 kHz, a level per tenth of a second, nothing written", Audio.envelopeArgv(odd),
   ["nice", "-n", "19", "ffmpeg", "-v", "error", "-nostdin", "-i", odd, "-vn",
    "-af", "aformat=sample_rates=8000:channel_layouts=mono,asetnsamples=800,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level:file=-", "-f", "null", "-"]);
const out = "frame:0    pts:0       pts_time:0\nlavfi.astats.Overall.RMS_level=-40.000000\nframe:1 pts:800 pts_time:0.1\nlavfi.astats.Overall.RMS_level=-10.000000\nlavfi.astats.Overall.RMS_level=-inf\nlavfi.astats.Overall.RMS_level=-25.0\nlavfi.astats.Overall.RMS_le";
eq("ffmpeg's lines: the loudest tenth is 1, 20 dB under it and silence are 0; a cut line is left out", Audio.levels(out), [0, 1, 0, 0.25]);
eq("nothing printed, or only silence", [Audio.levels(""), Audio.levels("lavfi.astats.Overall.RMS_level=-inf")], [[], []]);
eq("the level at a time, between its neighbours; 0 out of the sound", [0.1, 0.05, 0.35, -1, 9, NaN].map(t => Math.round(Audio.level([0, 1, 0, 0.5], t) * 100) / 100), [1, 0.5, 0.5, 0, 0, 0]);
eq("the glow rises fast and falls slower, a frame at a time; with no frame time it jumps", [Audio.breathe(0, 1, 0.016), Audio.breathe(1, 0, 0.016), Audio.breathe(0.2, 1, 0), Audio.breathe(0, 1, 5)].map(v => Math.round(v * 1000) / 1000), [0.224, 0.904, 1, 1]);
const rgb = (r, g, b) => ({ "r": r / 255, "g": g / 255, "b": b / 255 });
const round = c => c && [Math.round(c.h), Math.round(c.s * 100), Math.round(c.l * 100)];
eq("a red and black cover glows red", round(Audio.tone([rgb(10, 10, 10), rgb(200, 30, 30), rgb(250, 250, 250)], true)), [0, 74, 45]);
eq("on light glass: a little more colour, the same bounds of lightness", [round(Audio.tone([rgb(200, 30, 30)], false)), round(Audio.tone([rgb(8, 16, 90)], false))[2]], [[0, 89, 45], 45]);
eq("a grey cover, or none, has no colour of its own", [Audio.tone([rgb(40, 40, 40), rgb(128, 130, 128), rgb(240, 240, 240)], true), Audio.tone([], true), Audio.tone(undefined, false)], [null, null, null]);
eq("the most vivid wins; its lightness is brought into each theme's bounds",
   [round(Audio.tone([rgb(120, 110, 100), rgb(20, 40, 200)], true)), round(Audio.tone([rgb(8, 16, 90)], true))[2], round(Audio.tone([rgb(200, 220, 255)], true))[2], round(Audio.tone([rgb(200, 220, 255)], false))[2]],
   [[233, 82, 45], 45, 70, 60]);
eq("no cover: two neighbouring accent slots from the title, always the same; pink wraps to red", [Audio.wash("Made Up"), Audio.wash(""), Audio.wash("g"), Audio.wash("Other")[0] !== Audio.wash("Made Up")[0]], [Audio.wash("Made Up"), ["red", "orange"], ["pink", "red"], true]);

done();
