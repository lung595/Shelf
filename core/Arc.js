.pragma library

// The way of a file's icon from its row to the Shelf pill when it is kept from a place or a
// folder's columns (ui/Shelved.qml). Pure, so tests/arc.test.js pins the arithmetic.

// How far towards the pill the curve leans before it has risen: a third of the way, so it
// leaves upward without running along the header for a row just under it
const lean = 0.35;
// The way, in px, that takes the whole spatial duration
const whole = 420;

// Where the icon's centre is at t (0 on its row, 1 on the pill; a spring's t past 1 goes on a
// little past the pill). One curve from `from` to `to` ({ x, y }): it leaves upward and comes in
// level, as a thing put on a shelf, never a straight line across the rows
function at(from, to, t) {
    const u = 1 - t;
    const cx = from.x + (to.x - from.x) * lean;
    return {
        "x": u * u * from.x + 2 * u * t * cx + t * t * to.x,
        "y": u * u * from.y + 2 * u * t * to.y + t * t * to.y
    };
}

// The share of the spatial duration the way takes: a short hop is quicker, a long one never drags
function pace(from, to) {
    return Math.max(0.7, Math.min(1.15, Math.hypot(to.x - from.x, to.y - from.y) / whole));
}

// The icon on its way: it swells a little as it lifts, stays so for half the way, then shrinks
// to `small` of itself as it comes in ({ scale, opacity } at t), and is gone once on the pill
function look(t, small) {
    const lift = Math.min(1, t / 0.18);
    const fall = Math.max(0, Math.min(1, (t - 0.5) / 0.5));
    return {
        "scale": t < 0.5 ? 1 + 0.12 * lift : 1.12 + (small - 1.12) * fall * fall * (3 - 2 * fall),
        "opacity": Math.max(0, Math.min(1, (1 - t) / 0.15))
    };
}
