// QR codes for a text or a link, drawn in the pane when no device can take it (lot 6).
// Byte mode, error correction level M, versions 1 to 40; no network and no dependency.
// Steps follow ISO/IEC 18004; tests/qr.test.js checks them against another encoder.
// Kept in process rather than dms qr: the code often stands in for a secret, which then never
// leaves the shell, and the pane draws it as a path in Theme colours as it is typed, no PNG to wait for.
.pragma library

// Level M, index = version: error correction codewords per block, and blocks
const ECC = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24, 28, 28, 26, 26, 26, 26, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28];
const BLOCKS = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10, 10, 11, 13, 14, 16, 17, 17, 18, 20, 21, 23, 25, 26, 28, 29, 31, 33, 35, 37, 38, 40, 43, 45, 47, 49];

// x is the column, y the row
const MASKS = [
    (x, y) => (x + y) % 2 === 0,
    (x, y) => y % 2 === 0,
    (x, y) => x % 3 === 0,
    (x, y) => (x + y) % 3 === 0,
    (x, y) => (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0,
    (x, y) => x * y % 2 + x * y % 3 === 0,
    (x, y) => (x * y % 2 + x * y % 3) % 2 === 0,
    (x, y) => ((x + y) % 2 + x * y % 3) % 2 === 0
];

// Modules left for data and error correction once the fixed patterns are drawn
function raw(v) {
    let n = (16 * v + 128) * v + 64;
    if (v >= 2) {
        const a = Math.floor(v / 7) + 2;
        n -= (25 * a - 10) * a - 55;
        if (v >= 7)
            n -= 36;
    }
    return n;
}

// Data codewords of a version
function capacity(v) {
    return Math.floor(raw(v) / 8) - ECC[v] * BLOCKS[v];
}

function utf8(text) {
    const s = encodeURIComponent(text);
    const out = [];
    for (let i = 0; i < s.length; i++) {
        if (s[i] === "%") {
            out.push(parseInt(s.substr(i + 1, 2), 16));
            i += 2;
        } else {
            out.push(s.charCodeAt(i));
        }
    }
    return out;
}

// Multiplication in GF(256) over the QR polynomial 0x11D
function mul(x, y) {
    let z = 0;
    for (let i = 7; i >= 0; i--) {
        z = (z << 1) ^ ((z >>> 7) * 0x11D);
        z ^= ((y >>> i) & 1) * x;
    }
    return z;
}

function divisor(degree) {
    const r = new Array(degree).fill(0);
    r[degree - 1] = 1;
    let root = 1;
    for (let i = 0; i < degree; i++) {
        for (let j = 0; j < degree; j++) {
            r[j] = mul(r[j], root);
            if (j + 1 < degree)
                r[j] ^= r[j + 1];
        }
        root = mul(root, 2);
    }
    return r;
}

function remainder(data, div) {
    const r = div.map(() => 0);
    for (const b of data) {
        const f = b ^ r.shift();
        r.push(0);
        div.forEach((c, i) => r[i] ^= mul(c, f));
    }
    return r;
}

// The codewords of a version: data, padding, then the blocks' error correction interleaved
function codewords(data, v) {
    const bits = [];
    const put = (val, n) => {
        for (let i = n - 1; i >= 0; i--)
            bits.push((val >>> i) & 1);
    };
    const room = capacity(v) * 8;
    put(4, 4);
    put(data.length, v < 10 ? 8 : 16);
    data.forEach(b => put(b, 8));
    put(0, Math.min(4, room - bits.length));
    put(0, (8 - bits.length % 8) % 8);
    for (let pad = 0xEC; bits.length < room; pad ^= 0xEC ^ 0x11)
        put(pad, 8);
    const words = [];
    for (let i = 0; i < bits.length; i += 8)
        words.push(bits.slice(i, i + 8).reduce((a, b) => a << 1 | b, 0));

    const nb = BLOCKS[v], ec = ECC[v], all = Math.floor(raw(v) / 8);
    const short = nb - all % nb, len = Math.floor(all / nb);
    const div = divisor(ec);
    const blocks = [];
    for (let i = 0, k = 0; i < nb; i++) {
        const dat = words.slice(k, k + len - ec + (i < short ? 0 : 1));
        k += dat.length;
        const tail = remainder(dat, div);
        if (i < short)
            dat.push(0);
        blocks.push(dat.concat(tail));
    }
    const out = [];
    for (let i = 0; i < blocks[0].length; i++)
        blocks.forEach((b, j) => {
            if (i !== len - ec || j >= short)
                out.push(b[i]);
        });
    return out;
}

function align(v) {
    if (v === 1)
        return [];
    const n = Math.floor(v / 7) + 2;
    const step = v === 32 ? 26 : Math.ceil((v * 4 + 4) / (n * 2 - 2)) * 2;
    const out = [6];
    for (let p = v * 4 + 10; out.length < n; p -= step)
        out.splice(1, 0, p);
    return out;
}

// The 15 format cells, twice: [x, y, bit]
function formatCells(size) {
    const c = [];
    for (let i = 0; i <= 5; i++)
        c.push([8, i, i]);
    c.push([8, 7, 6], [8, 8, 7], [7, 8, 8]);
    for (let i = 9; i < 15; i++)
        c.push([14 - i, 8, i]);
    for (let i = 0; i < 8; i++)
        c.push([size - 1 - i, 8, i]);
    for (let i = 8; i < 15; i++)
        c.push([8, size - 15 + i, i]);
    return c;
}

function format(mask) {
    let rem = mask;
    for (let i = 0; i < 10; i++)
        rem = (rem << 1) ^ ((rem >>> 9) * 0x537);
    return (mask << 10 | rem) ^ 0x5412;
}

// Rules N1 to N4 of the standard; the mask with the lowest score is kept
function penalty(grid) {
    const n = grid.length;
    let score = 0, dark = 0;
    for (let i = 0; i < n; i++) {
        for (const line of [grid[i], grid.map(r => r[i])]) {
            for (let s = 0, e; s < n; s = e) {
                for (e = s; e < n && line[e] === line[s]; e++);
                if (e - s >= 5)
                    score += e - s - 2;
            }
            const str = "0000" + line.map(d => d ? "1" : "0").join("") + "0000";
            score += (str.match(/(?=00001011101|10111010000)/g) || []).length * 40;
        }
        for (let j = 0; j < n; j++) {
            dark += grid[i][j] ? 1 : 0;
            if (i + 1 < n && j + 1 < n && grid[i][j] === grid[i][j + 1] && grid[i][j] === grid[i + 1][j] && grid[i][j] === grid[i + 1][j + 1])
                score += 3;
        }
    }
    return score + (Math.ceil(Math.abs(dark * 20 - n * n * 10) / (n * n)) - 1) * 10;
}

// Rows of booleans (true = dark), without the quiet zone; null when the text does not fit.
// mask: 0 to 7 forces one (tests), otherwise the best is chosen.
function encode(text, mask) {
    let data;
    try {
        data = utf8(text);
    } catch (e) {
        return null; // a lone surrogate
    }
    let v = 1;
    while (v <= 40 && 4 + (v < 10 ? 8 : 16) + data.length * 8 > capacity(v) * 8)
        v++;
    if (v > 40)
        return null;

    const size = v * 4 + 17;
    const dark = [...Array(size)].map(() => new Array(size).fill(false));
    const fixed = [...Array(size)].map(() => new Array(size).fill(false));
    const set = (x, y, on) => {
        dark[y][x] = on;
        fixed[y][x] = true;
    };
    for (let i = 0; i < size; i++) {
        set(6, i, i % 2 === 0);
        set(i, 6, i % 2 === 0);
    }
    for (const [cx, cy] of [[3, 3], [size - 4, 3], [3, size - 4]])
        for (let dy = -4; dy <= 4; dy++)
            for (let dx = -4; dx <= 4; dx++) {
                const d = Math.max(Math.abs(dx), Math.abs(dy));
                if (cx + dx >= 0 && cx + dx < size && cy + dy >= 0 && cy + dy < size)
                    set(cx + dx, cy + dy, d !== 2 && d !== 4);
            }
    const pos = align(v), last = pos.length - 1;
    pos.forEach((a, i) => pos.forEach((b, j) => {
        if (i === 0 && j === 0 || i === 0 && j === last || i === last && j === 0)
            return;
        for (let dy = -2; dy <= 2; dy++)
            for (let dx = -2; dx <= 2; dx++)
                set(a + dx, b + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1);
    }));
    const cells = formatCells(size);
    cells.forEach(([x, y]) => set(x, y, false));
    set(8, size - 8, true);
    if (v >= 7) {
        let rem = v;
        for (let i = 0; i < 12; i++)
            rem = (rem << 1) ^ ((rem >>> 11) * 0x1F25);
        const bits = v << 12 | rem;
        for (let i = 0; i < 18; i++) {
            const on = (bits >>> i & 1) === 1, a = size - 11 + i % 3, b = Math.floor(i / 3);
            set(a, b, on);
            set(b, a, on);
        }
    }

    const words = codewords(data, v);
    let k = 0;
    for (let right = size - 1; right >= 1; right -= 2) {
        if (right === 6)
            right = 5;
        for (let vert = 0; vert < size; vert++)
            for (let j = 0; j < 2; j++) {
                const x = right - j, y = ((right + 1) & 2) === 0 ? size - 1 - vert : vert;
                if (!fixed[y][x] && k < words.length * 8) {
                    dark[y][x] = (words[k >>> 3] >>> (7 - (k & 7)) & 1) === 1;
                    k++;
                }
            }
    }

    const masked = m => {
        const grid = dark.map((r, y) => r.map((d, x) => fixed[y][x] ? d : d !== MASKS[m](x, y)));
        const f = format(m);
        cells.forEach(([x, y, i]) => grid[y][x] = (f >>> i & 1) === 1);
        return grid;
    };
    if (mask >= 0 && mask < 8)
        return masked(mask);
    let best = null, low = Infinity;
    for (let m = 0; m < 8; m++) {
        const grid = masked(m), p = penalty(grid);
        if (p < low) {
            best = grid;
            low = p;
        }
    }
    return best;
}

// An SVG path of the dark runs, `cell` pixels a module, with a quiet zone of four modules
function path(rows, cell) {
    let d = "";
    rows.forEach((row, y) => {
        for (let s = 0, e; s < row.length; s = e) {
            for (e = s; e < row.length && row[e] === row[s]; e++);
            if (row[s])
                d += "M" + (s + 4) * cell + " " + (y + 4) * cell + "h" + (e - s) * cell + "v" + cell + "h-" + (e - s) * cell + "z";
        }
    });
    return d;
}

// --- the code as a picture ------------------------------------------------------------
// A PNG to copy, save or send: black on white whatever the theme, as cameras read best, about
// `printed` px wide with a whole number of pixels a module (4 at least), the quiet zone of four
// modules. One bit a pixel, stored without compression: a code is small. Returned as base64,
// for scripts/cache.sh (binary bytes do not survive a QML string).
const printed = 600;

// The CRC-32 of PNG's chunks, its table made once
const crcTable = Array.from({ "length": 256 }, (_, n) => {
    let c = n;
    for (let k = 0; k < 8; k++)
        c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
    return c >>> 0;
});

function crc(bytes) {
    let c = 0xFFFFFFFF;
    for (const b of bytes)
        c = crcTable[(c ^ b) & 255] ^ (c >>> 8);
    return (c ^ 0xFFFFFFFF) >>> 0;
}

function u32(n) {
    return [n >>> 24 & 255, n >>> 16 & 255, n >>> 8 & 255, n & 255];
}

function chunk(type, data) {
    const body = Array.from(type, c => c.charCodeAt(0)).concat(data);
    return u32(data.length).concat(body, u32(crc(body)));
}

// zlib's stream of stored blocks (no compression), with its Adler-32
function stored(raw) {
    const out = [0x78, 0x01];
    let a = 1, b = 0;
    for (let at = 0; at < raw.length || at === 0; at += 65535) {
        const part = raw.slice(at, at + 65535), n = part.length;
        out.push(at + 65535 >= raw.length ? 1 : 0, n & 255, n >>> 8, ~n & 255, ~n >>> 8 & 255);
        for (const v of part) {
            out.push(v);
            a = (a + v) % 65521;
            b = (b + a) % 65521;
        }
    }
    return out.concat(u32((b << 16 | a) >>> 0));
}

const letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
function base64(bytes) {
    let out = "";
    for (let i = 0; i < bytes.length; i += 3) {
        const n = bytes[i] << 16 | (bytes[i + 1] ?? 0) << 8 | (bytes[i + 2] ?? 0);
        out += letters[n >> 18 & 63] + letters[n >> 12 & 63] + (i + 1 < bytes.length ? letters[n >> 6 & 63] : "=") + (i + 2 < bytes.length ? letters[n & 63] : "=");
    }
    return out;
}

// The rows (encode()) as a PNG, base64
function png(rows) {
    const cell = Math.max(4, Math.round(printed / (rows.length + 8)));
    const side = (rows.length + 8) * cell, stride = Math.ceil(side / 8);
    const raw = [];
    for (let y = 0; y < side; y++) {
        const row = rows[Math.floor(y / cell) - 4] ?? [];
        // Each line starts with its filter: none
        raw.push(0);
        for (let i = 0; i < stride; i++) {
            let byte = 0;
            // 1 is white: the quiet zone and the bits past the last pixel
            for (let k = 0; k < 8; k++)
                byte = byte << 1 | (row[Math.floor((i * 8 + k) / cell) - 4] ? 0 : 1);
            raw.push(byte);
        }
    }
    // Grey, one bit deep
    const head = u32(side).concat(u32(side), [1, 0, 0, 0, 0]);
    return base64([137, 80, 78, 71, 13, 10, 26, 10].concat(chunk("IHDR", head), chunk("IDAT", stored(raw)), chunk("IEND", [])));
}
