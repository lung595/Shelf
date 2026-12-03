.pragma library

// The tab that joins a row to the pane (ui/ShelfFace.qml): where it aims while the pointer
// moves, how each of its two edges springs there, and how far it may stretch between them.
// And the trip to the pane: the rows crossed on the way there are not chosen.
// Pure, so tests/hover.test.js pins the arithmetic.

// The pointer speed, in px per ms, from which the tab follows the pointer fully; under it the
// row pulls the tab back
const fast = 0.6;

// The pointer's speed after a move of dy px in dt ms, evened with the speed before: two
// samples a few ms apart are too rough to steer by
function pace(was, dy, dt) {
    return dt > 0 ? (was + Math.abs(dy) / dt) / 2 : was;
}

// The top of the tab for a pointer at y, over a row whose top is `top`. At rest it is the
// row's; the faster the pointer goes, the nearer the tab sits centred on it, never more than
// half a row away from the row. Squared, so a slow pointer hardly moves it: the magnet.
function magnet(y, top, row, speed) {
    const pull = Math.max(0, Math.min(1, speed / fast));
    const free = Math.max(top - row / 2, Math.min(top + row / 2, y - row / 2));
    return top + (free - top) * pull * pull;
}

// DMS's spring made livelier: `quicker` times stiffer, and damped to the ratio `bounce` (1 lands
// without passing its goal, 0.5 passes it clearly and comes back once), whatever DMS's own was.
// The shell's presets land softly; the tab is small and near the pointer, and reads as slow.
function lively(preset, quicker, bounce) {
    const stiffness = preset.stiffness * quicker;
    return { "stiffness": stiffness, "damping": 2 * bounce * Math.sqrt(stiffness) };
}

// One frame (dt seconds) of a damped spring of unit mass from x, at v px per second, to `to`:
// [x, v]. A new `to` keeps the speed, so a target that moves mid-flight gives no jolt. Cut in
// steps short enough for the stiffest spring; close and slow enough, it lands exactly.
function spring(x, v, to, stiffness, damping, dt) {
    const steps = Math.max(1, Math.ceil(dt * Math.max(damping, Math.sqrt(stiffness)) * 4));
    const h = dt / steps;
    for (let i = 0; i < steps; i++) {
        v += (stiffness * (to - x) - damping * v) * h;
        x += v * h;
    }
    return Math.abs(to - x) < 0.05 && Math.abs(v) < 1 ? [to, 0] : [x, v];
}

// The tab as drawn, [top, bottom], from where its two edges are on their way to `goal` (the
// top) and goal + row (the bottom): never shorter than a row, never longer than `most` rows.
// The edge further from its goal is the one trailing, and the one brought along.
function stretch(top, bottom, goal, row, most) {
    const size = Math.max(row, Math.min(row * most, bottom - top));
    return Math.abs(top - goal) > Math.abs(bottom - goal - row) ? [bottom - size, bottom] : [top, top + size];
}

// --- the trip to the pane ---------------------------------------------------------------
// From its row to the pane on its right the pointer crosses other rows, and none of them is
// what the user wants (the "menu aim" of good submenus). A trip is a move that goes right fast
// enough along a line that meets the pane's left edge; it ends when the pointer slows, turns
// away or stops, and the row it is on then is chosen as any other.

// Px per ms rightwards from which a move may be a trip: a hand going to a button does 0.5 to 3,
// a pointer drifting while its row is read stays well under
const brisk = 0.3;
// A move is judged over this many ms at least: two samples a few ms apart say little of its line
const span = 24;
// Samples further apart than this (ms) are not one move: the pointer rested in between
const gap = 100;
// No sample for this long (ms): the pointer stopped, the trip is over
const still = 80;

// A move from (x0, y0) to (x1, y1) in dt ms heads to the pane, whose left edge is at x = edge
// from top to bottom: brisk to the right, and its line meets that edge. The same as (x1, y1)
// being in the triangle of (x0, y0) and the edge's two ends.
function aims(x0, y0, x1, y1, dt, edge, top, bottom) {
    const dx = x1 - x0;
    if (dt <= 0 || dx / dt < brisk)
        return false;
    const hit = y0 + (y1 - y0) * (edge - x0) / dx;
    return hit >= top && hit <= bottom;
}

// The trail of the pointer, [x, y, ms, on a trip], after a sample at (x, y) at `now`. Kept as
// it was until `span` ms passed, so each move is judged from where the pointer was then.
function trip(trail, x, y, now, edge, top, bottom) {
    const dt = now - trail[2];
    if (dt >= 0 && dt < span)
        return trail;
    return [x, y, now, dt <= gap && aims(trail[0], trail[1], x, y, dt, edge, top, bottom)];
}

// The pointer is on a trip at `now`: its last move was one, and it did not stop since
function heading(trail, now) {
    return trail[3] === true && now - trail[2] < still;
}
