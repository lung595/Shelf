.pragma library

// Zooming into a picture where it is shown (ui/Preview.qml): how far it goes, where the
// picture sits so the point under the pointer stays under it, and the loupe's slowed pointer.
// The picture is drawn at `zoom` times its fitted size, its top left corner at an offset
// (0 or less) from the frame's. Pure, so tests/zoom.test.js pins the arithmetic.

// One notch of the wheel
const notch = 1.25;
// The deepest zoom, in the pill's terms: eight times the picture's own pixels (800 %); past
// four times (400 %) its pixels are drawn square, not smoothed into a blur
const deepest = 8, sharp = 4;
// How much the loupe enlarges what the frame shows, and how much it slows the pointer
const lens = 2, slowed = 0.5;

// The most a picture zooms: eight of the screen's pixels to one of its own, twice the fit at least
function most(sourceWidth, shownWidth) {
    return Math.max(2, shownWidth > 0 ? deepest * sourceWidth / shownWidth : 2);
}

// Whether its pixels are drawn crisp at this zoom: past four times their own size
function crisp(zoom, sourceWidth, shownWidth) {
    return sourceWidth > 0 && zoom * shownWidth / sourceWidth > sharp;
}

// The zoom after so many notches of the wheel (negative: out), between the fit and `top`.
// The fit and the top are sticky: the last step lands on them, never just beside.
function step(zoom, notches, top) {
    const z = Math.min(top, Math.max(1, zoom * Math.pow(notch, notches)));
    return z < 1.05 ? 1 : z > top / 1.05 ? top : z;
}

// An offset kept inside its bounds (bounds())
function hold(offset, zoom, size) {
    const b = bounds(zoom, size);
    return Math.min(b.hi, Math.max(b.lo, offset));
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

// Gestures: a pinch on a touchpad or a touchscreen, two fingers that move, a glide after them.
// Calibrated on a touchpad and a touchscreen recorded with Qt's own handlers (~140 events a
// second on the pad, ~120 on the screen; the pad sends no momentum phase, so the glide is ours).

// The pad's angleDelta is 12 times its pixelDelta, which Qt rounds to whole pixels (0 to 5 an
// event, 0 or 1 when the fingers slow): the angle is read, at 1/12 px a unit (as far as the
// fingers, without the rounding), so the recorded swipes (340 to 880 units) move 28 to 73 px and
// a pinch's drift (38 to 92) 3 to 8 px. A mouse's notch (120) moves 60 px.
const padPx = 1 / 12, wheelPx = 0.5;
// Two fingers that only move still wobble the screen's pinch by 5 %, and by up to 12 % on the
// last frame before they lift: on a touchscreen a pinch zooms past 10 % only. The pad's does not.
const dead = Math.log(1.1);
// The glide: the speed of the last 100 ms of the move, none if the fingers rested 60 ms before
// they lifted; it fades with a time constant of 325 ms, 40 ms past an edge, and stops under
// 20 px/s
const recentMs = 100, still = 60, tau = 0.325, tauOut = 0.04, rest = 20;
// Two fingers on a fitted PDF page slide it, with the fingers then with rubber; let go past
// `page` px it turns one page, however far (twice a pinch's drift, about half the shortest
// recorded swipe: 28 px on the pad, 60 on the screen). A quick flick (`flick` px/s, a quarter
// of the way) turns one too. A zoomed page read to its edge needs a pull past the largest
// recorded swipe (73 px) and no flick, so reading down to the bottom never turns it
const page = 16, flick = 500, pageZoomed = 80;
// Two taps (or clicks) are a double one within the system's interval and `tapRoom` px: Qt's
// own touch distance is a few px, and a finger lands further (the recorded double tap, 153 ms
// apart, came as two single taps)
const tapRoom = 40;
// How long two fingers on a pad stay quiet, ms, before their move counts as over when its end
// event never came: the pad sends one each 7 ms while they move, and the end 7 to 28 ms after
// the last. Fingers resting past an edge are not over: that move waits for its end
const lapse = 300;
// How far past the fit or the top a pinch goes, in log units, before it stops giving
const zoomGive = 0.4;
// From the fit to twice it, the room to pan past the picture's edges grows from none to half
// of what is seen
const freeAt = 2;

// How far a pull of `over` past an edge shows, giving less and less, never more than `dim`
// (the rubber band of iOS, c = 0.55)
function rubber(over, dim) {
    return dim > 0 ? dim * (1 - 1 / (over * 0.55 / dim + 1)) : 0;
}

// A value pulled past lo or hi, with rubber
function stretch(v, lo, hi, dim) {
    return v > hi ? hi + rubber(v - hi, dim) : v < lo ? lo - rubber(lo - v, dim) : v;
}

// One side of the frame: its size, or { size, view, at, a, b, start, end, free } when the
// picture zoomed in may fill a larger view (the stage) that the frame sits in at `at`; what is
// seen of the frame runs from `a` to `b` (between the bars; all of it by default), the picture
// from `start` to `end` of it as fitted (a tall page: the part of it in the frame's window), and
// `free` false keeps it covering what is seen (a PDF page's height: a pull past it turns the page)
function side(s) {
    const o = typeof s === "number" ? { "size": s } : s;
    return {
        "size": o.size,
        "view": o.view ?? o.size,
        "at": o.at ?? 0,
        "a": o.a ?? 0,
        "b": o.b ?? o.size,
        "start": o.start ?? 0,
        "end": o.end ?? o.size,
        "free": o.free !== false
    };
}

// Where the picture's corner may be on one side at this zoom. Just past the fit its edges stop
// at those of what is seen; the further in, the further they go, until at `freeAt` times the
// fit any point of it, its edges too, may be brought to the middle of what is seen (a side not
// free stays covered). At the fit or under, it stays centred on the frame, slid only as far as
// keeps it in the view
function bounds(zoom, size) {
    const s = side(size);
    if (zoom > 1) {
        // A ramp, not a jump: just past the fit, a point under the pointer stays inside
        const t = s.free ? Math.min(1, (zoom - 1) / (freeAt - 1)) : 0, mid = (s.a + s.b) / 2;
        return { "lo": s.b + t * (mid - s.b) - s.end * zoom, "hi": s.a + t * (mid - s.a) - s.start * zoom };
    }
    const shown = s.size * zoom, c = Math.min(s.view - s.at - shown, Math.max(-s.at, (s.size - shown) / 2));
    return { "lo": c, "hi": c };
}

// An offset as a gesture shows it: free inside, with rubber past an edge
function give(offset, zoom, size) {
    const b = bounds(zoom, size);
    return stretch(offset, b.lo, b.hi, side(size).view);
}

// A zoom a pinch asked for, shown with rubber under the fit and over the top
function band(zoom, top) {
    return Math.exp(stretch(Math.log(zoom), 0, Math.log(top), zoomGive));
}

// A pinch's scale less the dead zone (log units, 0 on a pad): the zoom moves on from the edge
// of the zone, never jumps
function pinchScale(scale, deadZone) {
    const l = Math.log(scale);
    return Math.abs(l) <= deadZone ? 1 : Math.exp(l - Math.sign(l) * deadZone);
}

// What a pinch shows: `from` is where it began ({ zoom, ox, oy, cx, cy }), the point under the
// fingers then stays under them now at (cx, cy). The centroid, not Qt's translation, moves it:
// that translation is the centroid itself on a pad, and after a hand-over on a screen.
// { zoom, x, y, rx, ry }: rx and ry where the fingers ask, before the rubber
function pinched(from, scale, cx, cy, top, width, height, deadZone) {
    const zoom = band(from.zoom * pinchScale(scale, deadZone), top);
    const ux = (from.cx - from.ox) / from.zoom, uy = (from.cy - from.oy) / from.zoom;
    const rx = cx - ux * zoom, ry = cy - uy * zoom;
    // A fitted picture two fingers only move does not move (a page slides: ui/Zoomable.qml)
    if (zoom === 1 && from.zoom === 1)
        return { "zoom": 1, "x": 0, "y": 0, "rx": rx, "ry": ry };
    return { "zoom": zoom, "x": give(rx, zoom, width), "y": give(ry, zoom, height), "rx": rx, "ry": ry };
}

// How far an offset is past its bounds ({ lo, hi }), signed; 0 inside
function past(v, b) {
    return v > b.hi ? v - b.hi : v < b.lo ? v - b.lo : 0;
}

// The page a page pulled `travel` px past its edge turns as the fingers lift at `speed` px/s:
// up (negative) the next one (1), down the one before (-1); one a swipe, as viewers do
function pages(travel, speed, zoomed) {
    const d = Math.abs(travel);
    const n = zoomed ? (d >= pageZoomed ? 1 : 0)
        : d >= page || d >= page / 4 && Math.abs(speed) >= flick && speed * travel > 0 ? 1 : 0;
    return travel < 0 ? n : -n;
}

// Where a fitted page two fingers slide `travel` px shows: with them for a quarter of its
// height, then with rubber
function swiped(travel, size) {
    return stretch(travel, -size / 4, size / 4, size);
}

// A tap or click at { t (ms), x, y } is the second of a double one after `prev` (null: none)
function twice(prev, now, interval) {
    return prev !== null && now.t - prev.t <= interval && Math.hypot(now.x - prev.x, now.y - prev.y) <= tapRoom;
}

// Where a gesture lands: the zoom back between the fit and the top about (px, py), the picture
// back inside the frame. { zoom, x, y }
function settle(zoom, ox, oy, px, py, top, width, height) {
    const to = Math.min(top, Math.max(1, zoom));
    const o = about(zoom, to, px, py, ox, oy, width, height);
    return { "zoom": to, "x": o.x, "y": o.y };
}

// The speed, px/s, of a move from its last steps [{ t (ms), dx, dy }] as the fingers lift at `now`
function pace(trail, now) {
    const last = trail.length > 0 ? trail[trail.length - 1] : null;
    if (last === null || now - last.t > still)
        return { "x": 0, "y": 0 };
    const recent = trail.filter(s => last.t - s.t <= recentMs);
    const span = (last.t - recent[0].t) / 1000;
    if (recent.length < 2 || span <= 0)
        return { "x": 0, "y": 0 };
    const sum = recent.slice(1).reduce((a, s) => ({ "x": a.x + s.dx, "y": a.y + s.dy }), { "x": 0, "y": 0 });
    return { "x": sum.x / span, "y": sum.y / span };
}

// A glide's speed after dt seconds, past an edge (out) or not
function coast(v, dt, out) {
    return v * Math.exp(-dt / (out ? tauOut : tau));
}

// How far a wheel's delta moves the picture, px. A pad's (precise) follows the fingers, as the
// page under them would, whether the system scrolls naturally (inverted) or not
function wheelPan(angle, precise, inverted) {
    return precise ? (inverted ? 1 : -1) * angle * padPx : angle * wheelPx;
}

// A zoom times a factor, between the fit and the top, without the wheel's sticky edges
function scaled(zoom, factor, top) {
    return Math.min(top, Math.max(1, zoom * factor));
}

// A double click: zoomed, back to the fit; fitted, to the picture's own pixels (`natural`
// times the fit), or twice the fit when those are about the fit or smaller
function toggle(zoom, natural, top) {
    return zoom > 1.01 ? 1 : Math.min(top, natural > 1.1 ? natural : 2);
}
