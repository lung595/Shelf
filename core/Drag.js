.pragma library
// Pure helpers for a row dragged out of the shelf: the file URL another app can
// read back, and the mime map of the drag. The keys follow quickCapture's
// FloatWindow.qml (same author), which already drags files to other apps.

// The local path of a path or of a file URL; "" for anything else. QML prints a
// file URL half decoded (spaces and accents plain, "%" still "%25"), so decoding
// it once gives the name on disk.
function pathOf(where) {
    if (where.startsWith("/"))
        return where;
    if (!where.startsWith("file://"))
        return "";
    try {
        return decodeURIComponent(where.slice(7));
    } catch (e) {
        return where.slice(7); // a lone "%": the URL was never encoded
    }
}

// A path or a file URL as a file URL with each segment encoded: a "#", "?" or "%"
// left in a name cuts the URL short for the app that reads it. Other links pass as they are.
function uri(where) {
    const path = pathOf(where);
    return path === "" ? where : "file://" + path.split("/").map(encodeURIComponent).join("/");
}

// What the other app reads: a uri-list whose lines end in CRLF (RFC 2483), the list
// file managers paste from, and the document portal's key that lets a sandboxed
// (Flatpak) app open the files.
function mime(urls, portalKey) {
    const data = {
        "text/uri-list": urls.map(url => url + "\r\n").join("")
    };
    if (urls.every(url => url.startsWith("file://")))
        data["x-special/gnome-copied-files"] = "copy\n" + urls.join("\n");
    if (portalKey)
        data["application/vnd.portal.filetransfer"] = portalKey;
    return data;
}

// A text leaves as its words; a link also as itself (uri-list), which a browser opens as a link
function text(words, link) {
    return link ? Object.assign({ "text/plain": words }, mime([words.trim()], "")) : { "text/plain": words };
}

// Each base64 character's six bits, by char code
const sextet = (() => {
    const table = new Uint8Array(128);
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".split("").forEach((c, i) => table[c.charCodeAt(0)] = i);
    return table;
})();

// A copied picture leaves as its bytes under its own type, as an app's copied picture does: read
// from the data: URL its thumbnail holds. Qt hands an ArrayBuffer over as raw bytes. null for
// anything else, such as a thumbnail not read yet.
function picture(src) {
    const m = /^data:(image\/[\w.+-]+);base64,([A-Za-z0-9+/]*)=*$/.exec(String(src ?? ""));
    if (!m)
        return null;
    const b64 = m[2];
    const bytes = new Uint8Array(Math.floor(b64.length * 3 / 4));
    let bits = 0, value = 0, n = 0;
    for (let i = 0; i < b64.length; i++) {
        // A lookup by char code, not indexOf: a screenshot is millions of characters
        value = (value << 6) | sextet[b64.charCodeAt(i)];
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            bytes[n++] = (value >> bits) & 0xff;
        }
    }
    return { [m[1]]: bytes.buffer };
}
