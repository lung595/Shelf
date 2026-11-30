.pragma library

// Zooming into a picture where it is shown (ui/Preview.qml): how far it goes, where the
// picture sits so the point under the pointer stays under it, and the loupe's slowed pointer.
// The picture is drawn at `zoom` times its fitted size, its top left corner at an offset
// (0 or less) from the frame's. Pure, so tests/zoom.test.js pins the arithmetic.

// One notch of the wheel
const notch = 1.25;
// How much the loupe enlarges what the frame shows, and how much it slows the pointer
const lens = 2, slowed = 0.5;

// The most a picture zooms: one of its pixels on one of the screen's, twice the fit at least
function most(sourceWidth, shownWidth) {
    return Math.max(2, shownWidth > 0 ? sourceWidth / shownWidth : 2);
}

// The zoom after so many notches of the wheel (negative: out), between the fit and `top`.
// The fit and the top are sticky: the last step lands on them, never just beside.
function step(zoom, notches, top) {
    const z = Math.min(top, Math.max(1, zoom * Math.pow(notch, notches)));
    return z < 1.05 ? 1 : z > top / 1.05 ? top : z;
}

// An offset kept inside the frame: the picture never shows a band beside it
function hold(offset, zoom, size) {
    return Math.min(0, Math.max(size - size * zoom, offset));
}

// Where the picture goes when its zoom changes from `from` to `to` and the point (px, py) of
// the frame keeps what it shows: { x, y }
function about(from, to, px, py, ox, oy, width, height) {
    return {
        "x": hold(px - (px - ox) / from * to, to, width),
        "y": hold(py - (py - oy) / from * to, to, height)
    };
}

// What the picture shows of its fitted self, 0..1 on each side, at a point of the frame
function under(px, py, ox, oy, zoom, width, height) {
    return { "x": width > 0 ? (px - ox) / zoom / width : 0, "y": height > 0 ? (py - oy) / zoom / height : 0 };
}

// The loupe's own pointer: it leaves from where the real one was when the loupe opened, and
// goes half as far, so a small thing is easy to aim at
function slow(start, now) {
    return start + (now - start) * slowed;
}

// How large the picture is shown, in percent of its own pixels
function percent(zoom, sourceWidth, shownWidth) {
    return sourceWidth > 0 ? Math.round(zoom * shownWidth / sourceWidth * 100) : 0;
}
