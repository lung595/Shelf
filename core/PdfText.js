.pragma library

.import "Catalogue.js" as Catalogue
.import "Ocr.js" as Ocr

// The text a PDF page already holds, for the Live Text overlay (ui/LiveText.qml) on its preview
// (ui/FilePreview.qml): what to read for the page shown, pdftotext's fixed argv, and its XHTML
// answer turned into the scan core/Ocr.js makes of a picture, so the same overlay, selection
// and copy serve both. No OCR: a scanned PDF has no words. Pure functions so gjs tests cover
// them; run/Ocr.qml runs pdftotext, only for the page shown.

// What to read for a PDF page FilePreview made (its done: { key, path, page }); null for none.
// The key holds the row's id second, as Ocr.owner reads it, then the file's mtime and the page:
// an edited file and another page are read again.
function wants(shown) {
    return shown && shown.page > 0 && String(shown.path ?? "").startsWith("/") ? { "key": "shelf|" + shown.key, "path": shown.path, "page": shown.page } : null;
}

// pdftotext -bbox-layout -f N -l N FILE -: that page only, to stdout, as XHTML with the page's
// size and the box of every block, line and word, in points from its top left corner
function argv(path, page) {
    const n = String(Math.max(1, Math.floor(page)));
    return ["pdftotext", "-bbox-layout", "-f", n, "-l", n, Catalogue.safe(path), "-"];
}

// The few entities pdftotext writes; "&amp;" last, so "&amp;lt;" stays "&lt;"
function plain(s) {
    return s.replace(/&#(\d+);/g, (all, n) => String.fromCodePoint(Number(n))).replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&");
}

// pdftotext's answer as Ocr.parse's scan: { width, height, words: [{ x, y, w, h, text, line }],
// lines: [{ from, to, x, y, w, h, block }], blocks (Ocr.shape) }, sizes in points, words in
// pdftotext's reading order. Only the first page; an empty word or one without a box is left out.
function parse(xhtml) {
    const scan = { "width": 0, "height": 0, "words": [], "lines": [] };
    const attr = (tag, name) => Number((new RegExp("\\b" + name + "=\"([^\"]*)\"").exec(tag) ?? [])[1]);
    let pages = 0, block = 0, fresh = false;
    // exec in a loop: QML's JavaScript has no String.matchAll
    const tags = /<(page|block|line)\b([^>]*)>|<word\b([^>]*)>([^<]*)<\/word>/g, src = String(xhtml ?? "");
    for (let m; (m = tags.exec(src)) !== null;) {
        if (m[1] === "page") {
            if (++pages > 1)
                break;
            scan.width = attr(m[2], "width") || 0;
            scan.height = attr(m[2], "height") || 0;
        } else if (m[1] === "block") {
            block++;
            fresh = true;
        } else if (m[1] === "line") {
            fresh = true;
        } else {
            const x = attr(m[3], "xMin"), y = attr(m[3], "yMin"), w = attr(m[3], "xMax") - x, h = attr(m[3], "yMax") - y;
            const text = plain(m[4]).trim();
            if (text === "" || !(w > 0) || !(h > 0))
                continue;
            if (scan.words.length >= Ocr.most.words)
                break;
            const n = scan.words.length;
            if (fresh || scan.lines.length === 0) {
                fresh = false;
                scan.lines.push({ "from": n, "to": n, "x": x, "y": y, "w": w, "h": h, "block": String(block) });
            } else {
                const l = scan.lines[scan.lines.length - 1];
                const right = Math.max(l.x + l.w, x + w), bottom = Math.max(l.y + l.h, y + h);
                l.x = Math.min(l.x, x);
                l.y = Math.min(l.y, y);
                l.w = right - l.x;
                l.h = bottom - l.y;
                l.to = n;
            }
            scan.words.push({ "x": x, "y": y, "w": w, "h": h, "text": text, "line": scan.lines.length - 1 });
        }
    }
    // pdftotext gives a page turned a quarter (/Rotate 90) its size before the turn, and its
    // words after it: words past one side that fit the other way say so, and the size is turned
    const right = scan.words.reduce((most, o) => Math.max(most, o.x + o.w), 0), bottom = scan.words.reduce((most, o) => Math.max(most, o.y + o.h), 0);
    if ((right > scan.width + 1 || bottom > scan.height + 1) && right <= scan.height + 1 && bottom <= scan.width + 1)
        [scan.width, scan.height] = [scan.height, scan.width];
    // Its blocks made even silhouettes, as a picture's are; nothing is filtered: a PDF's words are exact
    return Ocr.shape(scan);
}
