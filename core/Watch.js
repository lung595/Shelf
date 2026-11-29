.pragma library

// The password-manager watch's logic, kept out of store/Watch.qml so gjs tests cover it. DMS's
// backend skips any copy offered with x-kde-passwordManagerHint, so the shelf watches the
// selection itself: wl-paste --watch runs "wl-paste --list-types" on each change, which prints
// MIME types only (the content goes to its stdin and is never read), and a hint line asks for
// one typed read of the text.

const HINT = "x-kde-passwordManagerHint";

// The watcher: one MIME type per stdout line, for every new selection
function watchArgv(primary) {
    const p = primary ? ["--primary"] : [];
    return ["wl-paste"].concat(p, ["--watch", "wl-paste"], p, ["--list-types"]);
}

// The read of a sensitive copy, as text, without the newline wl-paste would add
function readArgv(primary) {
    return ["wl-paste"].concat(primary ? ["--primary"] : [], ["--no-newline", "--type", "text"]);
}

// A line of the watcher's stdout. Exact match: a type is a whole line
function isHint(line) {
    return String(line).trim() === HINT;
}

// Restart delay after the watcher died: 1 s after a healthy run, then 2 s, 4 s... capped at a
// minute. A run that lasted stableMs counts as healthy and resets the count, so one crash a day
// never waits a minute. Past maxFails quick deaths in a row (no data-control protocol, no
// wl-paste) the watch gives up, so no timer ticks forever.
const stableMs = 30000;
const maxFails = 6;
function backoff(fails) {
    return Math.min(1000 * Math.pow(2, Math.max(0, fails)), 60000);
}
function failsAfter(fails, uptimeMs) {
    return uptimeMs >= stableMs ? 0 : fails + 1;
}
