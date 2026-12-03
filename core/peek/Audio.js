.pragma library
.import "../Catalogue.js" as Catalogue

// The Audio family's programs and what they say (ui/peek/AudioPeek.qml): ffprobe for the tags
// and facts, ffmpeg for the cover and the waveform into the row's cache folder, ffplay to play.
// Fixed words; the path after "--" where the program takes it, after "-i" for ffmpeg (whose
// output comes last), always through Catalogue.safe so it never reads as an option or protocol.

// ffprobe's answer is read up to this much: tags may hold whole lyrics
const most = { "bytes": 262144 };
// The waveform's pixels, whatever the window: the view stretches it, so one size serves all
const wave = { "w": 1200, "h": 160 };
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

// The whole sound as one picture, in colour (a "#rrggbb" or "#aarrggbb" theme colour), to out
function waveArgv(path, colour, out) {
    return ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", Catalogue.safe(path),
            "-filter_complex", "showwavespic=s=" + wave.w + "x" + wave.h + ":colors=" + hex(colour), "-frames:v", "1", out];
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
