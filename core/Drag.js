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
