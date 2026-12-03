.pragma library

// The Misc family's Space preview (ui/peek/MiscPeek.qml): a font (fc-scan names it, Qt draws its
// sample), a folder (du weighs it, the daemon's listing counts it) and any other file (file says
// what it is, od shows its first bytes). The fixed argv of each, the path last after "--", and
// the readers of their answers, bounded. Pure, so tests/peek-misc.test.js covers it.

// What is read at most: fc-scan's answer (a collection holds many faces, the first is shown),
// the bytes od shows, file's description, and how long du may weigh a folder, in ms
const most = { "names": 4096, "hex": 256, "about": 300, "weigh": 5000 };

// --- a font ---------------------------------------------------------------------------
function fontArgv(path) {
    return ["fc-scan", "--format", "%{family}|%{style}|%{fullname}|%{fontversion}\n", "--", path];
}

// { family, style, full, version } of the first face, null when fc-scan named none. A name may
// come in several languages, comma separated: the first is the font's own. fontversion is 16.16
// fixed point (65536 is 1.0)
function fontNames(out) {
    const line = String(out ?? "").slice(0, most.names).split("\n").find(l => l.trim() !== "") ?? "";
    const [family, style, full, version] = line.split("|").map(f => (f ?? "").split(",")[0].trim());
    if (!family)
        return null;
    const v = Number(version);
    return { "family": family, "style": style ?? "", "full": full || family, "version": version && v > 0 ? (v / 65536).toFixed(3).replace(/0{1,2}$/, "") : "" };
}

// A local path as a file:// URL Qt reads back to the same path: "#", "?" or "%" in a name stay
// part of it
function fileUrl(path) {
    return "file://" + String(path).split("/").map(encodeURIComponent).join("/");
}

// --- a folder -------------------------------------------------------------------------
// -s: one total; -b: apparent size in bytes, as the pane says a file's size
function duArgv(path) {
    return ["du", "-sb", "--", path];
}

// du's total in bytes, -1 when it gave none. A folder it could not wholly read still gets its
// total (du then ends with 1)
function weighed(out) {
    const m = /^(\d+)\t/.exec(String(out ?? ""));
    return m ? Number(m[1]) : -1;
}

// { folders, files, more } of the daemon's listing ({ total, entries }): its entries one level
// down, more those it only counted. null without one or when it could not be read
function counts(listing) {
    if (!listing || listing.error !== undefined)
        return null;
    const entries = listing.entries ?? [];
    const folders = entries.filter(e => e.folder === true).length;
    return { "folders": folders, "files": entries.length - folders, "more": Math.max(0, (listing.total ?? 0) - entries.length) };
}

// --- any other file -------------------------------------------------------------------
function mimeArgv(path) {
    return ["file", "-b", "--mime-type", "--", path];
}

function aboutArgv(path) {
    return ["file", "-b", "--", path];
}

// file's first line, at most "about" characters
function about(out) {
    return String(out ?? "").split("\n")[0].trim().slice(0, most.about);
}

// Hex offsets, each byte in hex, its printable text beside: the first 256 bytes only. -v: a run of
// equal lines is shown, not squeezed into a "*"
function hexArgv(path) {
    return ["od", "-v", "-A", "x", "-t", "x1z", "-N", String(most.hex), "--", path];
}

// od's lines without the last offset alone on its line; 16 bytes a line, so 16 lines at most
function hex(out) {
    return String(out ?? "").split("\n").filter(l => /\s/.test(l.trim())).slice(0, Math.ceil(most.hex / 16)).join("\n");
}
