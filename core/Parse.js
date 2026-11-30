.pragma library

// Reads what the shelf's tools print (ffmpeg, ffprobe, 7z, the hash helper, gs, pdftoppm,
// rclone) into progress numbers and listings, and turns sizes and durations into short text.
// Pure, so tests/parse.test.js can feed it the tools' real output.

// A percent between 0 and 100, or null when the total is unknown
function percent(part, total) {
    return total > 0 ? Math.min(100, Math.max(0, part / total * 100)) : null;
}

// ffmpeg -progress pipe:1 prints key=value lines; out_time_us is "N/A" before the first frame.
// exec loops, not matchAll, here and below: QML's engine (Qt 6.11) lacks String.matchAll.
function ffmpegProgress(chunk, durationSec) {
    const done = /^progress=end$/m.test(chunk);
    const re = /^out_time_us=(\d+)$/gm;
    let m, last = null;
    while ((m = re.exec(chunk)))
        last = Number(m[1]);
    const pct = done ? 100 : last !== null ? percent(last, durationSec * 1e6) : null;
    return { "pct": pct, "done": done };
}

function ffprobeDuration(stdout) {
    const sec = parseFloat(stdout);
    return sec > 0 ? sec : null;
}

// 7z -bsp1 redraws one line with \b and \r, so a chunk may hold several percents: keep the last
function sevenZipProgress(chunk) {
    let pct = null;
    for (const part of chunk.split(/[\r\b]/)) {
        const m = part.match(/^\s*(\d+)%/);
        if (m)
            pct = Number(m[1]);
    }
    return pct;
}

// scripts/hash.py prints "P <pct>" while reading, then one "<algo> <hex>" line per hash
function hashLine(line) {
    let m = line.match(/^P (\d+)$/);
    if (m)
        return { "pct": Number(m[1]) };
    m = line.match(/^(sha256|sha1|md5|sha512) ([0-9a-f]+)$/);
    return m ? { "algo": m[1], "hex": m[2] } : null;
}

// gs announces "Processing pages 1 through N." then prints "Page K" as it goes
function gsPage(line, total) {
    let m = line.match(/^Processing pages \d+ through (\d+)\.$/);
    if (m)
        return { "total": Number(m[1]), "pct": 0 };
    m = line.match(/^Page (\d+)$/);
    return m ? { "page": Number(m[1]), "pct": percent(Number(m[1]), total) } : null;
}

// pdftoppm -progress prints "<page> <last page> <file written>" on stderr
function pdftoppmPage(line) {
    const m = line.match(/^(\d+) (\d+) /);
    return m ? percent(Number(m[1]), Number(m[2])) : null;
}

// rclone --use-json-log --stats 1s writes one JSON object per stderr line; only stats lines count
function rcloneStats(line) {
    let o;
    try {
        o = JSON.parse(line);
    } catch (e) {
        return null;
    }
    const s = o && o.stats;
    return s ? { "bytes": s.bytes, "totalBytes": s.totalBytes, "speed": s.speed, "eta": s.eta } : null;
}

// 7z l -slt -ba: one "Key = value" block per entry, blocks split by an empty line; at most
// `limit` blocks are read when it is given
function sevenZipList(stdout, limit) {
    return stdout.split(/\n\s*\n/, limit).map(block => {
        const f = {}, re = /^(\w[\w ]*?) = (.*)$/gm;
        let m;
        while ((m = re.exec(block)))
            f[m[1]] = m[2];
        return f;
    }).filter(f => "Path" in f).map(f => ({
        "path": f.Path,
        "size": Number(f.Size) || 0,
        "folder": f.Folder === "+" || /^D/.test(f.Attributes || "")
    }));
}

// Every size Shelf shows (rows, pane, listing, results, Flash to USB): binary units as the clipboard
// backend prints them, one decimal under 10, none above. The next unit from 1000 of one, so a
// size never takes four digits ("1 MiB", not "1020 KiB").
function size(bytes) {
    const units = ["B", "KiB", "MiB", "GiB", "TiB"];
    let v = Math.max(0, bytes || 0), i = 0;
    // 999.5 would round up to "1000"
    while (v >= 999.5 && i < units.length - 1) {
        v /= 1024;
        i++;
    }
    return (i === 0 || v >= 10 ? Math.round(v) : Math.round(v * 10) / 10) + " " + units[i];
}

// "1:05", or "1:02:03" past an hour
function duration(sec) {
    const s = Math.floor(Math.max(0, sec || 0));
    const pad = n => String(n).padStart(2, "0");
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
    return h ? h + ":" + pad(m) + ":" + pad(s % 60) : m + ":" + pad(s % 60);
}

// An image entry's preview string, e.g. "[[ image 2 MiB png 1920x1080 ]]"
function parsePreviewImage(preview) {
    const m = (preview || "").match(/^\[\[\s*image\s+(.+?)\s+(\w+)\s+(\d+)x(\d+)\s*\]\]$/);
    return m ? { "size": m[1], "format": m[2], "w": Number(m[3]), "h": Number(m[4]) } : null;
}
