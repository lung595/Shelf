.pragma library
.import "../Catalogue.js" as Catalogue
.import "../Parse.js" as Parse

// The Audio family's programs and what they say (ui/peek/AudioPeek.qml): ffprobe for the tags
// and facts, ffmpeg for the cover and the waveform into the row's cache folder (ui/peek/Player.qml plays).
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
// theme colour; ffmpeg's own for any other), to out. sqrt lifts the quiet parts, as a studio's
// meter does
function waveArgv(path, colour, out) {
    const c = hex(colour);
    return ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", Catalogue.safe(path),
            "-filter_complex", "showwavespic=s=" + wave.w + "x" + wave.h + ":split_channels=1:scale=sqrt" + (c ? ":colors=" + c + "|" + c : ""),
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

// "0xrrggbb" for ffmpeg; "" for anything else (a name, a bad string)
function hex(colour) {
    const m = /^#(?:[0-9a-f]{2})?([0-9a-f]{6})$/i.exec(String(colour ?? ""));
    return m ? "0x" + m[1].toLowerCase() : "";
}

// ffprobe's JSON: { title, artist, album, year, track, duration (s), codec, bitrate (kb/s), rate
// (Hz), channels (a layout's name or a count), picture (a cover stream is there), disc, genre,
// bits (a sample's, 0 for a lossy codec), gain (ReplayGain in dB, "" for none), size (bytes),
// container (ffprobe's format names), lyrics (the words a tag holds) }, "" or 0 for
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
    // ReplayGain's tag says dB; Opus's R128 gain counts 256ths of one
    const rg = parseFloat(tag("replaygain_track_gain", "replaygain_album_gain"));
    const r128 = parseInt(tag("r128_track_gain", "r128_album_gain"));
    // The words of the song: the usual tags, else one named by its language ("lyrics-eng").
    // ffprobe does not read ID3's timed SYLT frames: a file with only those has none here
    const words = tag("lyrics", "unsyncedlyrics", "syncedlyrics") || tags[Object.keys(tags).find(k => k.startsWith("lyrics") && tags[k]) ?? ""] || "";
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
        "picture": streams.some(s => s.codec_type === "video"),
        "disc": tag("disc", "discnumber"),
        "genre": tag("genre"),
        "bits": num(sound.bits_per_raw_sample) || ({ "u8": 8, "s16": 16, "s16p": 16, "s32": 32, "s32p": 32 })[sound.sample_fmt] || 0,
        "gain": Number.isFinite(rg) ? rg : Number.isFinite(r128) ? Math.round(r128 / 256 * 100) / 100 : "",
        "size": num(v.format?.size),
        "container": String(v.format?.format_name ?? ""),
        "lyrics": words
    };
}

// Where the playhead is, 0 to 1, from the seconds played and the length
function share(at, duration) {
    return duration > 0 ? Math.min(1, Math.max(0, at / duration)) : 0;
}

// The loudness of the whole sound, ten values a second, for the glow's pulse: mono at 8 kHz,
// the RMS level of each 800 samples printed as text, nothing written. Under nice: it never
// competes with the music
function envelopeArgv(path) {
    return ["nice", "-n", "19", "ffmpeg", "-v", "error", "-nostdin", "-i", Catalogue.safe(path), "-vn",
            "-af", "aformat=sample_rates=8000:channel_layouts=mono,asetnsamples=800,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level:file=-", "-f", "null", "-"];
}

// A sound longer than this (s) gets no envelope: its glow holds still
const longest = 1800;
// The quietest level that still moves the glow, in dB under the sound's own loudest tenth
const span = 20;

// ffmpeg's lines for envelopeArgv as values from 0 (silence, "-inf") to 1 (the sound's own
// loudest tenth of a second); [] when it printed none
function levels(out) {
    const db = [];
    const line = /RMS_level=(-?inf|-?[\d.]+)/g;
    let m;
    while ((m = line.exec(String(out))) !== null)
        db.push(m[1].endsWith("inf") ? -Infinity : Number(m[1]));
    const peak = Math.max(...db.filter(Number.isFinite));
    return Number.isFinite(peak) ? db.map(v => Math.min(1, Math.max(0, 1 + (v - peak) / span))) : [];
}

// The level at a time (s), between its two neighbours; 0 past either end
function level(levels, at) {
    const i = at * 10, a = Math.floor(i);
    if (!(i >= 0) || a >= levels.length)
        return 0;
    return levels[a] + ((levels[a + 1] ?? levels[a]) - levels[a]) * (i - a);
}

// The glow's level one frame later: it rises fast toward the sound's level and falls slower,
// so it breathes with a beat and never flickers. dt: the frame's seconds; none, it jumps there
function breathe(now, want, dt) {
    return dt > 0 ? now + (want - now) * Math.min(1, dt * (want > now ? 14 : 6)) : want;
}

// A colour's hue (0 to 360), saturation and lightness (0 to 1), from its r, g, b (0 to 1)
function hsl(c) {
    const max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b), l = (max + min) / 2, d = max - min;
    if (d === 0)
        return { "h": 0, "s": 0, "l": l };
    const h = max === c.r ? (c.g - c.b) / d % 6 : max === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4;
    return { "h": (h * 60 + 360) % 360, "s": d / (1 - Math.abs(2 * l - 1)), "l": l };
}

// The cover's colour worth a glow, as { h, s, l }: the most vivid of colours ({ r, g, b }, 0 to
// 1) that is neither grey nor near black or white, its lightness brought where it glows on the
// theme's glass; null when the cover has none (the theme's own colour then)
function tone(colours, dark) {
    const vivid = (colours ?? []).map(hsl).filter(c => c.s >= 0.25 && c.l >= 0.12 && c.l <= 0.92).sort((a, b) => b.s - a.s)[0];
    if (!vivid)
        return null;
    // On light glass a pale tint washes out: a little more colour there, never lighter than 0.6
    const [low, high] = dark ? [0.45, 0.7] : [0.45, 0.6];
    return { "h": vivid.h, "s": dark ? vivid.s : Math.min(1, vivid.s * 1.2), "l": Math.min(high, Math.max(low, vivid.l)) };
}

// DMS's categorical accent slots (Theme.accents), in their order round the colour wheel
const slots = ["red", "orange", "yellow", "green", "teal", "blue", "purple", "pink"];

// Two neighbouring accent slots of the theme for the picture of a sound that holds none: always
// the same for one title, and drawn in the user's theme's own colours
function wash(title) {
    let h = 0;
    for (const ch of String(title ?? ""))
        h = (h * 31 + ch.codePointAt(0)) % slots.length;
    return [slots[h], slots[(h + 1) % slots.length]];
}

// The technical sheet's rows, [id, value] with the empty ones left out; tr(text) gives a
// unit's pattern in the user's language ("%1 kHz"), each written out so extraction finds it
function sheet(info, path, tr) {
    const unit = (pattern, n) => pattern.replace("%1", n);
    const ext = Catalogue.extOf(path).toLowerCase();
    const kinds = info.container.split(",");
    return [["format", (kinds.includes(ext) || kinds.length === 0 ? ext : kinds[0]).toUpperCase()],
            ["codec", info.codec.toUpperCase()],
            ["bitrate", info.bitrate > 0 ? unit(tr("%1 kb/s"), info.bitrate) : ""],
            ["rate", info.rate > 0 ? unit(tr("%1 kHz"), info.rate / 1000) : ""],
            ["bits", info.bits > 0 ? unit(tr("%1 bit"), info.bits) : ""],
            ["channels", info.channels],
            ["length", info.duration > 0 ? Parse.duration(info.duration) : ""],
            ["track", info.track],
            ["disc", info.disc],
            ["genre", info.genre],
            ["year", info.year],
            ["gain", info.gain === "" ? "" : unit(tr("%1 dB"), (info.gain > 0 ? "+" : "") + info.gain)],
            ["size", info.size > 0 ? Parse.size(info.size) : ""],
            ["path", path]].filter(row => row[1] !== "");
}
