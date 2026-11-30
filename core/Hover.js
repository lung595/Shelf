.pragma library

// The tab that joins a row to the pane (ui/ShelfFace.qml): where it aims while the pointer
// moves, how each of its two edges springs there, and how far it may stretch between them.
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
