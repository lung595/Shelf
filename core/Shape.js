.pragma library

// Where a Material shape's weight sits, for what is centred on it (the contact card's monogram,
// ui/Preview.qml). Pure, so tests/shape.test.js pins the arithmetic.

// The centre of area of an outline given as DMS's MorphShape gives it (fromProfile, toProfile):
// its radii from the middle of its box, in shares of the box's side, at even angles from -π.
// { x, y } from that middle, in the same shares: a pentagon's is 3 % lower than its box's
// middle, a cookie's on it. No radius (a shape that tells none): the middle
function centroid(radii) {
    let area = 0, x = 0, y = 0;
    (radii ?? []).forEach((r, i) => {
        const angle = -Math.PI + 2 * Math.PI * i / radii.length;
        area += r * r;
        x += r * r * r * Math.cos(angle);
        y += r * r * r * Math.sin(angle);
    });
    return area > 0 ? {
        "x": 2 * x / (3 * area),
        "y": 2 * y / (3 * area)
    } : {
        "x": 0,
        "y": 0
    };
}
