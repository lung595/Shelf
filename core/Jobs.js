.pragma library
.import "Parse.js" as Parse

// The pure rules behind run/Jobs.qml: which stream carries a choice's progress, how one line
// of tool output moves the bar, how a finished checksum compares with a hash in the
// clipboard, and whether a resolved path may be deleted. Pure, so tests/jobs.test.js checks them.

// pdftoppm and rclone report on stderr, every other parser on stdout
function progressOn(parser) {
    return parser === "pdftoppm" || parser === "rclone" ? "stderr" : "stdout";
}

// One line (or, for 7z, one raw chunk) of output: a fraction 0..1, or null when it says nothing new.
// state is the job's own { duration, total, hashes }, filled as lines arrive.
function step(parser, line, state) {
    let pct = null;
    // Not Parse.ffmpegProgress: it uses String.matchAll, which QML's engine (Qt 6.11) lacks,
    // and a SplitParser hands one line at a time anyway
    if (parser === "ffmpeg") {
        const m = line.match(/^out_time_us=(\d+)$/);
        pct = line === "progress=end" ? 100 : m ? Parse.percent(Number(m[1]), (state.duration || 0) * 1e6) : null;
    }
    else if (parser === "7z")
        pct = Parse.sevenZipProgress(line);
    else if (parser === "hash") {
        const h = Parse.hashLine(line);
        if (h && h.algo)
            state.hashes[h.algo] = h.hex;
        pct = h && !h.algo ? h.pct : null;
    } else if (parser === "gs") {
        const g = Parse.gsPage(line, state.total);
        if (g && g.total)
            state.total = g.total;
        pct = g ? g.pct : null;
    } else if (parser === "pdftoppm")
        pct = Parse.pdftoppmPage(line);
    else if (parser === "rclone") {
        const s = Parse.rcloneStats(line);
        pct = s ? Parse.percent(s.bytes, s.totalBytes) : null;
    }
    return pct === null || pct === undefined ? null : pct / 100;
}

const lengths = { "64": "sha256", "40": "sha1", "32": "md5" };

// A hash in the clipboard ("<hex>" or sha256sum's "<hex>  name") of a length the helper printed:
// { algo, verdict: "identical" | "different" }, else null (nothing to compare, copy the hash instead)
function compare(clip, hashes) {
    const token = String(clip || "").trim().split(/\s+/)[0].toLowerCase();
    const algo = /^[0-9a-f]+$/.test(token) ? lengths[token.length] : undefined;
    if (!algo || !hashes[algo])
        return null;
    return { "algo": algo, "verdict": hashes[algo] === token ? "identical" : "different" };
}

// real and base are both realpath output: only a path strictly below the cache may go
function inCache(real, base) {
    return base.startsWith("/") && base.length > 1 && real.startsWith(base + "/") && !real.split("/").includes("..");
}
