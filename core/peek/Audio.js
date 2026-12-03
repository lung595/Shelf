.pragma library
.import "../Catalogue.js" as Catalogue

// The Audio family's programs and what they say (ui/peek/AudioPeek.qml): ffprobe for the tags
// and facts, ffmpeg for the cover and the waveform into the row's cache folder, ffplay to play.
// Fixed words; the path after "--" where the program takes it, after "-i" for ffmpeg (whose
// output comes last), always through Catalogue.safe so it never reads as an option or protocol.

// ffprobe's answer is read up to this much: tags may hold whole lyrics
const most = { "bytes": 262144 };
// The studio view's pictures (Space): the waveform, one lane per channel, and the spectrogram.
// Their pixels, whatever the window: the view stretches them, so one size serves all
const wave = { "w": 1600, "h": 320 };
const spectrum = { "w": 1600, "h": 256 };
// The ruler's steps, in seconds: the first that keeps the marks a slot apart is taken
const steps = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600];
// A cover is drawn no larger than this, a small one never blown up
const side = 512;

function probeArgv(path) {
    return ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", "--", Catalogue.safe(path)];
}

// The first picture stream (an attached cover), bounded, to out
function coverArgv(path, out) {
    return ["ffmpeg", "-v", "error", "-nostdin", "-y", "-an", "-i", Catalogue.safe(path), "-map", "0:v:0", "-frames:v", "1",
            "-vf", "scale='min(" + side + ",iw)':'min(" + side + ",ih)':force_original_aspect_ratio=decrease", out];
}

// The whole sound as one picture, a lane per channel, in colour (a "#rrggbb" or "#aarrggbb"
// theme colour), to out. sqrt lifts the quiet parts, as a studio's meter does
function waveArgv(path, colour, out) {
    return ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", Catalogue.safe(path),
            "-filter_complex", "showwavespic=s=" + wave.w + "x" + wave.h + ":split_channels=1:scale=sqrt:colors=" + hex(colour) + "|" + hex(colour),
            "-frames:v", "1", out];
}

// Its frequencies over time, all channels in one, log-scaled, no legend: the low notes at the foot
function spectrumArgv(path, out) {
    return ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", Catalogue.safe(path),
            "-filter_complex", "showspectrumpic=s=" + spectrum.w + "x" + spectrum.h + ":legend=0:mode=combined:color=magma:scale=log:fscale=log",
            "-frames:v", "1", out];
}

// The ruler's marks, in seconds from 0: as many as fit slots of the width, at a round step
function ticks(duration, slots) {
    if (!(duration > 0) || !(slots >= 1))
        return [];
    const step = steps.find(s => duration / s <= slots) ?? Math.ceil(duration / slots / 3600) * 3600;
    const out = [];
    for (let t = 0; t <= duration; t += step)
        out.push(t);
    return out;
}

// From at seconds, no window, gone at the end; quiet so nothing it says matters
function playArgv(path, at) {
    const from = at > 0 ? ["-ss", (Math.floor(at * 100) / 100).toFixed(2)] : [];
    return ["ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet"].concat(from, ["--", Catalogue.safe(path)]);
}

// "0xrrggbb" for ffmpeg; anything else (a name, a bad string) is white
function hex(colour) {
    const m = /^#(?:[0-9a-f]{2})?([0-9a-f]{6})$/i.exec(String(colour ?? ""));
    return m ? "0x" + m[1].toLowerCase() : "white";
}

// ffprobe's JSON: { title, artist, album, year, track, duration (s), codec, bitrate (kb/s), rate
// (Hz), channels (a layout's name or a count), picture (a cover stream is there) }, "" or 0 for
// what it does not say; null when it is not ffprobe's JSON or holds no sound
function facts(json) {
    let v;
    try {
        v = JSON.parse(json);
    } catch (e) {
        return null;
    }
    const streams = Array.isArray(v?.streams) ? v.streams : [];
    const sound = streams.find(s => s.codec_type === "audio");
    if (!sound)
        return null;
    // Tags sit on the format (MP3, FLAC) or on the stream (Ogg, Opus), in any case
    const tags = {};
    for (const from of [sound.tags, v.format?.tags])
        for (const k in from ?? {})
            if (tags[k.toLowerCase()] === undefined)
                tags[k.toLowerCase()] = String(from[k]).trim();
    const tag = (...keys) => keys.map(k => tags[k]).find(t => t) ?? "";
    const num = x => Number(x) > 0 ? Number(x) : 0;
    const year = /\d{4}/.exec(tag("date", "year", "originaldate"));
    return {
        "title": tag("title"),
        "artist": tag("artist", "album_artist", "albumartist"),
        "album": tag("album"),
        "year": year ? year[0] : "",
        // "3/12" stays as it is: it says how many
        "track": tag("track", "tracknumber"),
        "duration": num(v.format?.duration) || num(sound.duration),
        "codec": String(sound.codec_name ?? ""),
        "bitrate": Math.round((num(sound.bit_rate) || num(v.format?.bit_rate)) / 1000),
        "rate": num(sound.sample_rate),
        "channels": sound.channel_layout ? String(sound.channel_layout) : num(sound.channels) ? String(sound.channels) : "",
        "picture": streams.some(s => s.codec_type === "video")
    };
}

// Where the playhead is, 0 to 1, from the seconds played and the length
function share(at, duration) {
    return duration > 0 ? Math.min(1, Math.max(0, at / duration)) : 0;
}
