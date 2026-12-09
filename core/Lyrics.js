.pragma library
.import "Catalogue.js" as Catalogue
.import "Peek.js" as Peek

// A song's lyrics (run/Lyrics.qml): LRC and enhanced LRC read into the lines core/LyricsModel.js
// takes, the .lrc file beside a song, and the one question asked online: LRCLIB, with the
// title, artist, album and length, never the file or its name. Pure: tests/lyrics.test.js.

// Read no further than this: a text past it is cut, never refused
const most = { "bytes": 262144, "lines": 2000, "chars": 400 };
// How the card draws them, DMS's own numbers (its DashMetrics, which Shelf cannot import
// offscreen): how long a line takes to move in (a share of its length, bounded, in seconds),
// the size and ink of the lines not sung, the fill's soft lead (in line heights) and its
// smoothing window (s), the silence that counts as a break (s)
const look = { "moveShare": 0.3, "moveMin": 0.4, "moveMax": 1, "restScale": 0.8, "restAlpha": 0.55, "farAlpha": 0.35, "sweepLead": 0.9, "sweepWindow": 0.24, "breakGap": 5 };
// A last line with no known end is sung this long
const tail = 5;

const stamp = /^\[(\d+):(\d{1,2})(?::(\d{1,2}))?(?:\.(\d{1,3}))?\]/;
const cue = /<(\d+):(\d{1,2})(?:\.(\d{1,3}))?>/g;

// Seconds of a stamp's numbers: h:mm:ss with three, mm:ss with two; "5", "50" and "500" are half a second
function seconds(a, b, c, frac) {
    const whole = c === undefined ? Number(a) * 60 + Number(b) : Number(a) * 3600 + Number(b) * 60 + Number(c);
    return whole + (frac ? Number("0." + frac) : 0);
}

// The words of a line with <mm:ss.xx> stamps inside: { words: [{ x, t }], end }, each word's
// text as written (its spaces too, so the words joined are the line), end the time a last
// stamp gives the last word; no word for a line without stamps
function cues(text, t) {
    const out = [];
    let last = 0, at = t, m;
    cue.lastIndex = 0;
    while ((m = cue.exec(text)) !== null) {
        if (m.index > last)
            out.push({ "x": text.slice(last, m.index), "t": at });
        at = seconds(m[1], m[2], undefined, m[3]);
        last = m.index + m[0].length;
    }
    if (last === 0)
        return { "words": [], "end": undefined };
    if (last < text.length)
        out.push({ "x": text.slice(last), "t": at });
    // A stamp after the last word says when that word ends
    return { "words": out, "end": last >= text.length ? at : undefined };
}

// A lyrics text: { synced, lines, plain }. Stamped lines ([mm:ss.xx], several on one line,
// [offset:±ms]) give lines: [{ t, e, x, move, parts: [{ x, t, e, w, background }] }] in time
// order, a line ending where the next starts and the last at duration (s; unknown: a few
// seconds later). plain: every line's words, for a card with no clock. Text with no stamp is
// plain only. Id tags ([ar:], [ti:]…) are dropped.
function read(text, duration) {
    const rows = String(text ?? "").slice(0, most.bytes).split(/\r?\n/).slice(0, most.lines);
    const long = duration > 0 ? duration : 0;
    let offset = 0;
    const timed = [], loose = [];
    for (const raw of rows) {
        let rest = raw.trim().slice(0, most.chars);
        const shift = /^\[offset:\s*([+-]?\d+)\s*\]$/i.exec(rest);
        if (shift) {
            // A positive offset makes the words come sooner, as the players read it
            offset = -Number(shift[1]) / 1000;
            continue;
        }
        const times = [];
        let m;
        while ((m = stamp.exec(rest)) !== null) {
            times.push(seconds(m[1], m[2], m[3], m[4]));
            rest = rest.slice(m[0].length).replace(/^\s+/, "");
        }
        if (times.length === 0) {
            if (!/^\[[a-z#]+:.*\]$/i.test(rest))
                loose.push(rest);
            continue;
        }
        for (const t of times)
            timed.push({ "t": t, "text": rest });
    }
    if (timed.length === 0) {
        // Blank lines part the verses: one is kept between two, none at either end
        const plain = loose.filter((l, i) => l !== "" || i > 0 && loose[i - 1] !== "");
        while (plain.length > 0 && plain[plain.length - 1] === "")
            plain.pop();
        return { "synced": false, "lines": [], "plain": plain };
    }
    const kept = timed.map(l => ({ "t": Math.max(0, l.t + offset), "text": l.text }))
        .filter(l => !(long > 0) || l.t <= long + 10).sort((a, b) => a.t - b.t);
    const lines = [];
    kept.forEach((l, i) => {
        // A stamp with no words only ends the line before it
        if (l.text.replace(cue, "").trim() === "")
            return;
        const e = i + 1 < kept.length ? kept[i + 1].t : long > l.t ? long : l.t + tail;
        const { words, end } = cues(l.text, l.t);
        // A last word with no closing stamp is not sung through the whole silence after it:
        // it takes no longer than the longest word before it, so it fills while the line is lit
        const longest = Math.max(0, ...words.slice(1).map((c, k) => c.t - words[k].t));
        const w = words.map((c, k) => ({ "x": c.x, "t": c.t, "e": k + 1 < words.length ? words[k + 1].t : end ?? (longest > 0 ? Math.min(e, c.t + longest) : e) }));
        const x = w.length > 0 ? w.map(c => c.x).join("") : l.text;
        lines.push({
            "t": l.t, "e": e, "x": x,
            "move": Math.min(look.moveMax, Math.max(look.moveMin, look.moveShare * (e - l.t))),
            "parts": [{ "x": x, "t": l.t, "e": e, "w": w, "background": false }]
        });
    });
    return { "synced": lines.length > 0, "lines": lines, "plain": lines.map(l => l.x.trim()) };
}

// The .lrc a player would look for beside a song: the same name, its extension changed
function lrcPath(path) {
    return path.slice(0, path.lastIndexOf("/") + 1) + Catalogue.stem(path) + ".lrc";
}

// The first 256 KiB of that file; it exits with 1 when there is none
function fileArgv(path) {
    return ["head", "-c", String(most.bytes), "--", lrcPath(path)];
}

// The most of LRCLIB's answer read: dms dl has no cap of its own, so takeArgv checks the file
const answerBytes = 524288;

// The question for LRCLIB: its https URL, built here so it never goes anywhere else, each tag
// encoded so none can change the question; null for a song with no title or no artist, about
// which nothing is asked
function askUrl(track) {
    if (!track?.title || !track?.artist)
        return null;
    const field = (name, value) => value ? [name + "=" + encodeURIComponent(value)] : [];
    return "https://lrclib.net/api/get?" + field("track_name", track.title).concat(field("artist_name", track.artist), field("album_name", track.album),
        track.duration > 0 ? field("duration", String(Math.round(track.duration))) : []).join("&");
}

// A private file for the answer under the cache's lyrics folder (dir): its path on stdout
function partArgv(dir) {
    return ["sh", "-c", "umask 077; mkdir -p \"$1\" && mktemp \"$1/.ask.XXXXXX\"", "sh", dir];
}

// DMS's own download of that URL into the file part, in 8 s at most
function askArgv(url, part) {
    return ["dms", "dl", "--timeout", "8", "--user-agent", "Shelf (DMS plugin)", "-o", part, url];
}

// The answer in part, read only when it is no bigger than answerBytes (exit 1 otherwise), then
// removed whatever it held
function takeArgv(part) {
    return ["sh", "-c", "[ \"$(stat -c %s -- \"$1\")\" -le " + answerBytes + " ] && cat -- \"$1\"; s=$?; rm -f -- \"$1\"; exit $s", "sh", part];
}

// LRCLIB's answer: { text, instrumental }, the timed words before the plain ones; null for
// none (a 404's body, or not its JSON)
function answer(json) {
    let v = null;
    try {
        v = JSON.parse(json);
    } catch (e) {}
    if (v === null || typeof v !== "object")
        return null;
    const text = [v.syncedLyrics, v.plainLyrics].find(t => typeof t === "string" && t.trim() !== "") ?? "";
    return text !== "" || v.instrumental === true ? { "text": text, "instrumental": text === "" } : null;
}

// The cache's file of a song's answer, under <cache>/lyrics: by its tags, never its name
function cacheName(track) {
    return Peek.hash([track.artist, track.title, track.album ?? "", Math.round(track.duration ?? 0)].join("|")) + ".json";
}

// What the card gets: { state: "ready" | "none", synced, lines, plain, source, instrumental }
function found(text, duration, source, instrumental) {
    const got = read(text, duration);
    const any = got.lines.length > 0 || got.plain.length > 0 || instrumental === true;
    return Object.assign(got, { "state": any ? "ready" : "none", "source": any ? source : "", "instrumental": instrumental === true });
}
