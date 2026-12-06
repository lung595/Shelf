// core/Shape.js: the centre of area of a Material shape's outline, where the contact card's
// monogram sits. Run from the plugin root: gjs tests/shape.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Shape = load("Shape.js");
const r = v => Math.round(v * 1000) / 1000 || 0;
const at = p => [r(p.x), r(p.y)];
// A polygon's radii as MorphShape samples them: n corners on a circle of radius 0.5, the first at `turn`
const polygon = (n, turn) => Array.from({ "length": 720 }, (_, i) => {
    const step = 2 * Math.PI / n;
    const a = ((-Math.PI + 2 * Math.PI * i / 720 - turn) % step + step) % step;
    return 0.5 * Math.cos(step / 2) / Math.cos(a - step / 2);
});

eq("a circle's is its middle", at(Shape.centroid(Array(128).fill(0.5))), [0, 0]);
eq("so is a square's, and a shape's with as much on either side", [at(Shape.centroid(polygon(4, Math.PI / 4))), at(Shape.centroid(polygon(6, 0)))], [[0, 0], [0, 0]]);
eq("a triangle around its own centre: the middle", at(Shape.centroid(polygon(3, -Math.PI / 2))), [0, 0]);
const high = Array.from({ "length": 720 }, (_, i) => {
    // The same triangle seen from 0.1 below its centre: every radius is the distance to its edge from there
    const a = -Math.PI + 2 * Math.PI * i / 720, dx = Math.cos(a), dy = Math.sin(a);
    const corners = [[0, -0.6], [0.433, 0.15], [-0.433, 0.15]];
    return Math.min(...corners.map((p, k) => {
        const q = corners[(k + 1) % 3], ex = q[0] - p[0], ey = q[1] - p[1];
        const det = dx * ey - dy * ex;
        const t = (p[0] * ey - p[1] * ex) / det;
        return det !== 0 && t > 0 ? t : Infinity;
    }));
});
eq("the same triangle seen from 0.1 below its centre: 0.1 above", at(Shape.centroid(high)), [0, -0.1]);
eq("no outline told: the middle", [at(Shape.centroid([])), at(Shape.centroid(undefined))], [[0, 0], [0, 0]]);

done();
