// Qr.js: every version and every mask matches another encoder bit for bit (Kazuhiko
// Arase's, vendored by npm's qrcode-terminal; the fixtures were made once with node), UTF-8
// text, the smallest version is picked, a text too long gives null, and the drawn path.
// Run from the plugin root: gjs tests/qr.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const Qr = load("Qr.js");

const text = (v, n) => Array.from({ length: n }, (_, i) => String.fromCharCode(32 + (i * 7 + v) % 95)).join("");
const bits = rows => rows.map(r => r.map(d => d ? 1 : 0).join("")).join("\n");
const sha = rows => GLib.compute_checksum_for_string(GLib.ChecksumType.SHA256, bits(rows), -1);

// [version, longest text in bytes at level M, mask, sha256 of the rows as 0/1 lines]
const reference = [
    [1, 14, 1, "91de8fde7c91b0e769de66178ecb42804371514d1959c908fa5012c2ded1e563"], [2, 26, 2, "bcddb43469ca5345f695362ed5840dfb83439b2c60e4202498377e86ebea900b"],
    [3, 42, 3, "ddd0b1e5405de7224529d105616b4bfc3d5c858d326a6b148dd68aa2fd1c1000"], [4, 62, 4, "69be47505b4607fde1333c12313ab4b776a02a70a95ab0eeedf7c5e34c24934a"],
    [5, 84, 5, "3c495d65946bd33b46067e762551dfe724c57839a95ba51236b3a835fc9ac582"], [6, 106, 6, "943b9de831d41e64963dbf22d8b568e2cff85f217cd7dcbb23baebe81dab338d"],
    [7, 122, 7, "8279e0f8a61a7add2677dd451456398fa0f783eb6de71cc1f0fb87cb7df263ed"], [8, 152, 0, "5182f000dc163998c170f5bd2dd9b726cf8dcce5b7b603ce2ee2ae7d1af1d26a"],
    [9, 180, 1, "11bbac02ef9515bf2ad22f733e6f512bc06ac6af21b3684889ccdd4c93b43a12"], [10, 213, 2, "e558f06c140fa73e90b36e3030336a06c38b0a8927196e10536a8ec73f20b9ae"],
    [11, 251, 3, "dbb6a9ead1ebe91c5199f6def5055198f18cf2c2299031d45be6678cd5dca9a3"], [12, 287, 4, "aee713eb7f43a0841b1c7cab88b5dad38963f8db35e7f8b2cf495c22cfec1159"],
    [13, 331, 5, "56fc235f8ca1e835f356a5ec27265d5b7e7a3dd201cec5482e2a6f146c1bd91c"], [14, 362, 6, "b8e54aad3458a47fa7c5642e68d736e5b9d659f1f980d68075f1eba8cc5a6ea0"],
    [15, 412, 7, "ccda8ac02e1604c94cf6a4f9b7a6781f4b67895e30a5885b136b8727dbb296c6"], [16, 450, 0, "44680c5ae668309ccd2511c0a18ee4eefce72739983b02c15f3de0aa75867f24"],
    [17, 504, 1, "3c77c37eb6e3073dd8d94a5185f52b3c4cf1a9bb12f5ea0ffc19a155c1469af4"], [18, 560, 2, "8080862f950e099ad1178db63dfa9da89306306d1c4658d769983238e47f7425"],
    [19, 624, 3, "b7068f0460421551c8683615d9d2c7f7ba756a52d3717bf422ffc20db7d0b393"], [20, 666, 4, "5edb03b50a449a21709421dec2a2bc604589c446608cb7aca51fa4ac402533f1"],
    [21, 711, 5, "eb1653c1836d1e9711d77763f0c6ef6cc0d1e36689cea0db3207bb3f895badab"], [22, 779, 6, "42e17946d6ab83f0ab1bae65684ec84992c62272174806c6521415784d550b41"],
    [23, 857, 7, "a53ec04222cecf0ed4c3f2cc567eb2088c2caaf15720d7b0b8a0fda0e546d520"], [24, 911, 0, "6b6f6e15f9b5672823f87141fbb7e3ba28236c4ca8e38ccb6b03618be973d5d2"],
    [25, 997, 1, "85610c728fe518ac23e8b52c3ce9a7b0d2c25d65031e9e8a07f50c9508c44784"], [26, 1059, 2, "8d6dfd18cc02a80646b427eea9ddb3a607f8c456c6c6fb2974adf886c890eed5"],
    [27, 1125, 3, "1b03acd42a11e4195f5afaf9ce2ecfdd29cb2981131890915462c8a8e58e09c0"], [28, 1190, 4, "cdb7435f638346b87a2cff63c9366964d50a5f7c8ef6b2511a701f575daaf43d"],
    [29, 1264, 5, "1463875b44cef4153fd78e3c18e9909ee99753e9ced3eaf5bf636b1f852fed9b"], [30, 1370, 6, "c94f7720ff1f7d1f89009f8ee835dc6f2e32fdaffa3e8fa53b2ec43d9fa1fbd1"],
    [31, 1452, 7, "3341e1a60e55be11800256f8e53e2b0e9a4b4f60d4750603de4e633c99b4401d"], [32, 1538, 0, "98df64bc064b466e4c09cad6b52c18778f68e58f9779a7ddfebdca32f170b651"],
    [33, 1628, 1, "3dffcffe1f1a0ac5b3868b979a2ae52a969d7a72f40716316574f4bfbaa66a9a"], [34, 1722, 2, "4b7d2438342eace8ee7aebe5cc08b124a7589b95069efdc88b095aea449d589c"],
    [35, 1809, 3, "921251ba666380572d1fedcdaf1fdd638b7e36504e930388a74234c7311268c0"], [36, 1911, 4, "995d60e4d9d20af62fbff4a6f12ca4426a8ee78576ce2f1699cd2f1f8547d6b6"],
    [37, 1989, 5, "c27fb2184da51d0ff990f0a665c4544bead0cd96ce0d231f786f6267101f9bca"], [38, 2099, 6, "9509e3fdc24789a53e7303902ce2360356539fb68527104a7dd10bf8cd129da4"],
    [39, 2213, 7, "95eec2edc67e85e0499d5882c8acb9834b1876a3ca558dfff7554a876619274a"], [40, 2331, 0, "532f796f0a5846191993cab4850de5817d59f643e84fbd0a0f98703f99fbb0ab"],
];
const small = [
    "1111111010100011001111111",
    "1000001010100001001000001",
    "1011101001100100101011101",
    "1011101010111101001011101",
    "1011101000110010001011101",
    "1000001000101101101000001",
    "1111111010101010101111111",
    "0000000011111011000000000",
    "1011011100011010101001011",
    "1101010000011100111100010",
    "0000001100000101010010000",
    "1010010110110110100101010",
    "0110011001111111011011000",
    "0000100011111111011010010",
    "0110111000110000000101001",
    "1000000111110010011001110",
    "0000011100101010111110110",
    "0000000010000001100010000",
    "1111111010100110101010010",
    "1000001010010111100010000",
    "1011101001000110111110010",
    "1011101011000000011011011",
    "1011101011000010101000010",
    "1000001000011110000011000",
    "1111111010110000000001011"
];

// --- the same matrix as the reference ---------------------------------------------
for (const [v, n, mask, hash] of reference) {
    const rows = Qr.encode(text(v, n), mask);
    eq("version " + v + " holds " + n + " bytes", rows.length, 17 + 4 * v);
    eq("version " + v + ", mask " + mask + ": same modules", sha(rows), hash);
    if (v < 40)
        eq("one byte more needs version " + (v + 1), Qr.encode(text(v, n + 1), 0).length, 21 + 4 * v);
}
eq("UTF-8 text, version 2, mask 3", bits(Qr.encode("Été à Paris — ok", 3)), small.join("\n"));

// --- choices ------------------------------------------------------------------------
eq("a link fits a small code", Qr.encode("https://example.org/a/b?c=d").length, 29);
eq("too long for version 40", Qr.encode(text(40, 2332)), null);
eq("a lone surrogate cannot be encoded", Qr.encode("a\uD800b"), null);
const auto = Qr.encode("https://example.org/a/b?c=d");
eq("the chosen mask is one of the eight", [0, 1, 2, 3, 4, 5, 6, 7].some(m => sha(Qr.encode("https://example.org/a/b?c=d", m)) === sha(auto)), true);
eq("finder pattern top left", auto.slice(0, 7).map(r => r.slice(0, 7).map(d => d ? 1 : 0).join("")),
   ["1111111", "1000001", "1011101", "1011101", "1011101", "1000001", "1111111"]);
eq("dark module", auto[auto.length - 8][8], true);

// --- the drawn path -----------------------------------------------------------------
eq("runs of dark modules, after a quiet zone of four", Qr.path([[true, true, false, true]], 2), "M8 8h4v2h-4zM14 8h2v2h-2z");
eq("nothing dark, nothing drawn", Qr.path([[false, false]], 3), "");

// --- the picture --------------------------------------------------------------------
// Read back by GTK's own PNG reader (libpng, CRCs checked): its size, and each module's middle
// black where the code is dark. Not GdkPixbuf: in GNOME 51 it reads every picture through glycin,
// whose sandbox (flatpak-spawn --sandbox) cannot start inside the flatpak these tests run in.
imports.gi.versions.Gdk = "4.0";
const Gdk = imports.gi.Gdk;
const picture = rows => {
    const texture = Gdk.Texture.new_from_bytes(new GLib.Bytes(GLib.base64_decode(Qr.png(rows))));
    const [bytes, stride] = Gdk.TextureDownloader.new(texture).download_bytes();
    // Four bytes a pixel (GDK_MEMORY_DEFAULT): grey, so any colour byte tells dark from light
    return { "width": texture.get_width(), "height": texture.get_height(), "px": bytes.get_data(), stride };
};
const matches = (rows, pic) => {
    const cell = pic.width / (rows.length + 8);
    const dark = (x, y) => pic.px[Math.floor(y) * pic.stride + Math.floor(x) * 4] < 128;
    return rows.every((row, y) => row.every((d, x) => dark((x + 4.5) * cell, (y + 4.5) * cell) === !!d)) && !dark(cell, cell) && !dark(pic.width - 1, pic.height - 1);
};
const small_ = picture(auto), big = picture(Qr.encode(text(40, 2331)));
eq("a PNG of a small code: about 600 px, square, every module where it is, a white quiet zone", [small_.width, small_.height, matches(auto, small_)], [592, 592, true]);
eq("the largest code keeps 4 px a module, in more than one stored block", [big.width, matches(Qr.encode(text(40, 2331)), big)], [740, true]);

done();
