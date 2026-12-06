.pragma library
.import "Catalogue.js" as Catalogue

// The cloud behind the Cloud tile, through rclone: the user's remotes, which of them can make a
// public link, the tile's choices, the commands that list, upload and link, a remote file name
// that stays inside Shelf/, and the sentence each failure shows. Catalogue builds the rclone
// command lines; this file makes their names safe first. Pure, so tests/cloud.test.js checks it
// on made-up rclone output (rclone is never run by the tests).

// English sentences, translated by run/Cloud.qml (tests/i18n.test.js reads them from here)
const errors = {
    "rclone": "rclone is not installed: install it to send files to the cloud.",
    "remote": "rclone has no cloud account yet: set one up in a terminal.",
    "upload": "The upload failed.",
    "link": "The file was sent, but no link could be made."
};

// Set while an upload runs. Proton Drive keeps a hidden draft of a send that broke off (a 502 on one
// block is enough), then refuses every send of that name, rclone's own retries included: this lets
// rclone replace that draft, never a real file. Other clouds and older rclones ignore it, where the
// --protondrive-replace-existing-draft flag would fail a send on an rclone without Proton Drive.
const env = { "RCLONE_PROTONDRIVE_REPLACE_EXISTING_DRAFT": "true" };

// The choice labels, %1 being the remote
const labels = { "send": "Send to %1", "share": "Send to %1 and share" };

function listing() {
    return ["rclone", "listremotes"];
}

// rclone refuses names that start with "-" or a space, or hold ":" or "/": anything else is not a remote
function remotes(stdout) {
    return Catalogue.remotes(stdout).filter(r => r !== "" && !/^[-\s]/.test(r) && !/[:\/]/.test(r));
}

function features(remote) {
    return Catalogue.features(remote);
}

// "rclone backend features remote:" prints JSON; "Features": { "PublicLink": true } when "rclone link" works
function canLink(stdout) {
    try {
        return JSON.parse(stdout).Features.PublicLink === true;
    } catch (e) {
        return false;
    }
}

// The name under Shelf/: the last part of a path, with no leading "-" or space, and never "." or "..",
// which would climb out of Shelf/. "file" when nothing is left.
function fileName(name) {
    const base = String(name || "").split("/").pop().replace(/^[-\s]+/, "").trim();
    return /^\.*$/.test(base) ? "file" : base;
}

// The same file already in Shelf/ is skipped (see already()), another of that name replaced.
// dir: a folder of the remote instead of Shelf/ (the places: "a/b", "" for the root)
function upload(src, remote, name, dir) {
    return Catalogue.upload(src, remote, fileName(name), dir);
}

function uploadAsk(src, remote, name, dir) {
    return Catalogue.uploadAsk(String(src), remote, fileName(name), dir);
}

function link(remote, name) {
    return Catalogue.link(remote, fileName(name));
}

// "rclone link" prints the URL; anything but one http(s) URL is no link
function linkOf(stdout) {
    const url = String(stdout || "").trim();
    return /^https?:\/\/\S+$/.test(url) ? url : "";
}

// Each remote once as "send" and, when it can make a link (links[remote]), once as "send and share",
// that one first with shareFirst (the "Share by default" setting: a quick drop takes the first)
function choices(names, links, shareFirst) {
    const list = [];
    for (let i = 0; i < names.length; i++) {
        const r = names[i];
        const pair = [{ "id": r + ":send", "remote": r, "share": false, "label": labels.send }];
        if (links[r] === true)
            pair[shareFirst ? "unshift" : "push"]({ "id": r + ":share", "remote": r, "share": true, "label": labels.share });
        list.push(...pair);
    }
    return list;
}

// An upload's exit 9, or an rcd job done with no transfer (stats: Drive.progress): nothing
// sent, the same file is in Shelf/ already (run/Cloud.qml: a send done)
function already(code, stats) {
    return code === 9 || code === 0 && stats?.transfers === 0;
}

// The sentence for a step ("remote", "upload" or "link") that ended with code; 127 and -1 mean
// rclone could not be started. A listing that fails reads as "no account": rclone config mends both.
function failure(step, code) {
    return errors[code === 127 || code === -1 ? "rclone" : step];
}

// "Set up in a terminal": rclone's own interactive setup, "-e" as DMS's launcher passes it, xterm as its fallback
function setup(terminal) {
    return [terminal || "xterm", "-e", "rclone", "config"];
}
