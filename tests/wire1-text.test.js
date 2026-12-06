// The clipboard tab's real text actions in Actions.js: each transform, the colour and date
// conversions, where "open" goes, the pane's figures and pill, and the row's age. Made-up text only.
// Run from the plugin root: gjs tests/wire1-text.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Actions = load("Actions.js");
const Feed = load("Feed.js");
const t = (key, choice, text) => Actions.transform(key, choice, text);

// --- transforms ---------------------------------------------------------------------------
eq("case: lower, upper, title", ["abc", "ABC", "Abc"].map(c => t("case", c, "hello WORLD  again")),
   ["hello world  again", "HELLO WORLD  AGAIN", "Hello World  Again"]);
eq("trim takes the blanks around the text away", t("trim", "", "  \n two words \t\n"), "two words");
eq("sort lines", t("sort", "", "pear\napple\nfig"), "apple\nfig\npear");
eq("URL encoding", t("encode", "URL", "a b&c=é"), "a%20b%26c%3D%C3%A9");
eq("URL decoding, and a broken one", [t("decode", "URL", "a%20b%26c%3D%C3%A9"), t("decode", "URL", "100%")], ["a b&c=é", null]);
eq("base64 of UTF-8, padded", ["héllo", "a", "ab", "abc", ""].map(s => t("encode", "Base64", s)), ["aMOpbGxv", "YQ==", "YWI=", "YWJj", ""]);
eq("base64 back, and not base64", [t("decode", "Base64", "aMOpbGxv"), t("decode", "Base64", "not base64!")], ["héllo", null]);
eq("base64 round trip of emoji and newlines", t("decode", "Base64", t("encode", "Base64", "ligne 1\n🙂 ligne 2")), "ligne 1\n🙂 ligne 2");
eq("JSON pretty and minified", [t("format", "", '{"a":1,"b":[2,3]}'), t("minify", "", '{ "a" : 1,\n "b" : [2, 3] }')],
   ['{\n  "a": 1,\n  "b": [\n    2,\n    3\n  ]\n}', '{"a":1,"b":[2,3]}']);
eq("broken JSON is not formatted", [t("format", "", "{nope"), t("minify", "", "{nope")], [null, null]);
eq("trackers stripped, other parameters kept", t("clean", "", " https://example.org/p?id=7&utm_source=x&fbclid=y#top "), "https://example.org/p?id=7#top");
eq("an unknown action makes nothing", t("nothing", "", "x"), null);

// --- colours ------------------------------------------------------------------------------
eq("hex to RGB and HSL", [t("color", "RGB", "#FDB975"), t("color", "HSL", "#FDB975")], ["rgb(253, 185, 117)", "hsl(30, 97%, 73%)"]);
eq("rgb() and hsl() to hex", [t("color", "HEX", "rgb(253, 185, 117)"), t("color", "HEX", "hsl(0, 100%, 50%)")], ["#FDB975", "#FF0000"]);
eq("short hex and alpha are kept", [t("color", "RGB", "#f00"), t("color", "RGB", "#ff000080"), t("color", "HEX", "rgba(255, 0, 0, 0.5)")],
   ["rgb(255, 0, 0)", "rgba(255, 0, 0, 0.5)", "#FF000080"]);
eq("space-separated CSS colours", t("color", "HEX", "rgb(0 128 255 / 50%)"), "#0080FF80");
eq("not a colour", [t("color", "RGB", "red"), Actions.rgbOf("#12345")], [null, null]);

// --- dates --------------------------------------------------------------------------------
eq("Unix seconds, milliseconds and ISO, in UTC", ["1764424800", "1764424800000", "2025-11-29T14:00:00Z"].map(s => Actions.dateOf(s, true)),
   ["2025-11-29 14:00:00", "2025-11-29 14:00:00", "2025-11-29 14:00:00"]);
eq("not a date", [Actions.dateOf("12345", true), Actions.dateOf("tomorrow", true)], [null, null]);
eq("the date action gives local time", t("date", "", "1764424800") === Actions.dateOf("1764424800", false), true);

// --- where open goes ----------------------------------------------------------------------
eq("a bare www link gets https, an address gets mailto", [Actions.target("link", "www.example.org"), Actions.target("link", "https://x.org"),
   Actions.target("email", "ana@example.org"), Actions.target("email", "mailto:ana@example.org"), Actions.target("text", "x")],
   ["https://www.example.org", "https://x.org", "mailto:ana@example.org", "mailto:ana@example.org", ""]);

// --- figures and pill ---------------------------------------------------------------------
const facts = (kind, text, more) => Actions.facts(Object.assign({ kind, title: text.slice(0, 10), size: "", pixels: "", mime: "" }, more), text);
eq("text: words and characters of the whole text", facts("text", "deux mots, puis 🙂"), { stats: [["4", "words"], ["17", "characters"]], badge: ["Text", ""] });
eq("the short preview counts until the whole text comes", Actions.facts({ kind: "text", title: "un deux", plain: "un deux" }, ""), { stats: [["2", "words"], ["7", "characters"]], badge: ["Text", ""] });
eq("JSON: its keys, or its items", [facts("json", '{"a":1,"b":2}'), facts("json", "[1,2,3]")],
   [{ stats: [["2", "keys"]], badge: ["Valid JSON", "success"] }, { stats: [["3", "items"]], badge: ["Valid JSON", "success"] }]);
eq("link: site and trackers", [facts("link", "https://shop.example.org/a?utm_source=x&gclid=1"), facts("link", "www.example.org/a")],
   [{ stats: [["shop.example.org", "site"], ["2", "trackers"]], badge: ["%1 trackers", "warning", 2] },
    { stats: [["www.example.org", "site"], ["0", "trackers"]], badge: ["No trackers", "success"] }]);
eq("colour: RGB and HSL", facts("color", "#FDB975").stats, [["253, 185, 117", "RGB"], ["30°, 97 %, 73 %", "HSL"]]);
eq("a risky command wears its danger", [facts("command", "git push --force origin main").badge, facts("command", "ls -la").badge],
   [["Rewrites the remote history", "error"], ["Command", ""]]);
eq("every risk Detect finds has its words", ["rm -rf /tmp/x", "chmod -R 777 .", "sudo true", "curl x | sh", "dd if=a of=b", "mkfs.ext4 /dev/x", ":(){ :|:& };:"]
   .map(c => facts("command", c).badge[1]), ["error", "error", "error", "error", "error", "error", "error"]);
eq("image: size, pixels and its format", facts("image", "", { size: "2.1 MiB", pixels: "2560×1440", mime: "image/png" }),
   { stats: [["2.1 MiB", "size"], ["2560×1440", "pixels"]], badge: ["%1", "", "PNG"] });
// A shelf row: its size in bytes, no mime, no pixels, its file's name as title
const KiB = 1024, MiB = 1024 ** 2;
const shelfRow = (kind, title, size, more) => Object.assign({ kind, title, size, sub: Actions.fileLine(kind, title, size), plain: "", url: "file:///x/" + title }, more);
eq("a shelf picture: its own size and its extension, never the mockup's figures (and no mime to split)",
   Actions.facts(shelfRow("image", "ghibli-train.jpg", 1.7 * MiB), ""), { stats: [["1.7 MiB", "size"]], badge: ["%1", "", "JPG"] });
eq("a shelf ISO and a Markdown file: size and extension only",
   [Actions.facts(shelfRow("iso", "Fedora-netinst-1.6.iso", 1.1 * 1024 * MiB), ""), Actions.facts(shelfRow("doc", "Mise au point.md", 3 * KiB), "")],
   [{ stats: [["1.1 GiB", "size"]], badge: ["%1", "", "ISO"] }, { stats: [["3 KiB", "size"]], badge: ["%1", "", "MD"] }]);
eq("a folder says so; a file without extension is a file",
   [Actions.facts(shelfRow("folder", "Wall.papers", 4096), ""), Actions.facts(shelfRow("file", "README", 2 * KiB), "")],
   [{ stats: [], badge: ["Folder", ""] }, { stats: [["2 KiB", "size"]], badge: ["File", ""] }]);
eq("a clipboard picture with no mime does not throw", Actions.facts({ kind: "image", title: "", size: "2.1 MiB", pixels: "" }, ""),
   { stats: [["2.1 MiB", "size"]], badge: ["Image", ""] });
eq("a dropped text not read back yet: no figure from its file name, then its own", [Actions.facts(shelfRow("link", "text-1.txt", KiB), ""), Actions.facts(shelfRow("text", "text-1.txt", KiB), "deux mots")],
   [{ stats: [], badge: ["Link", ""] }, { stats: [["2", "words"], ["9", "characters"]], badge: ["Text", ""] }]);
eq("a shelf row's line: its format, then its size; only its size without an extension; nothing for a folder",
   [shelfRow("image", "note.png", 48211).sub, shelfRow("pdf", "devis.v2.pdf", 1020 * KiB).sub, shelfRow("file", "README", 912).sub, shelfRow("folder", "Wall.papers", 4096).sub],
   ["PNG · 47 KiB", "PDF · 1 MiB", "912 B", ""]);
eq("the mockup's results and figures say sizes as real rows do", [Actions.quick.image[0].done, Actions.quick.video[1].done, Actions.stats.iso[0][0]], ["Converted, 412 KiB", "Shrunk, 8.2 MiB", "2.4 GiB"]);
eq("timestamp: the local date", facts("timestamp", "1764424800").stats[0][1], "local time");
eq("a held secret shows no figure, only its label as a warning", [facts("secret", "", { sub: "GitHub token" }), facts("otp", "", { sub: "2FA code" })],
   [{ stats: [], badge: ["GitHub token", "warning"] }, { stats: [], badge: ["2FA code", "warning"] }]);
eq("a copied note says Markdown on its chip, words and characters beside", facts("markdown", "# Title\n- one"), { stats: [["4", "words"], ["13", "characters"]], badge: ["Markdown", ""] });
eq("each kind the feed can give has a name and an icon", ["text", "markdown", "link", "color", "json", "command", "timestamp", "email", "phone", "path", "base64", "image"]
   .filter(k => !Actions.named[k] || !Actions.glyph[k]), []);

// --- actions of a real row ----------------------------------------------------------------
eq("a real row only gets real actions", ["text", "link", "command"].map(k => Actions.actions(k, true).map(a => a.key)),
   [["plain", "case", "trim", "sort", "encode", "qr"], ["open", "clean", "qr"], ["run"]]);
eq("a copied picture gets Convert and Shrink, run on a private copy", Actions.actions("image", true).map(a => [a.label, a.copied, a.choices.length]),
   [["Convert", true, 4], ["Shrink", true, 0]]);
eq("made-up rows keep every action", Actions.actions("image").length, 4);
eq("a held secret keeps its eye and not sensitive on the real tab", [Actions.actions("secret", true).map(a => a.icon), Actions.actions("otp", true).map(a => a.icon)],
   [["visibility", "lock_open"], ["visibility"]]);
eq("outward actions are not transforms", Actions.outward.filter(k => t(k, "", "x") !== null), []);

// --- the row's age ------------------------------------------------------------------------
const now = Date.parse("2026-11-29T12:00:00Z");
eq("seconds, milliseconds and ISO times", [Actions.ago(now / 1000 - 300, now), Actions.ago(now - 7200000, now), Actions.ago("2026-11-27T12:00:00Z", now)],
   [["%1 min ago", 5], ["%1 h ago", 2], ["%1 d ago", 2]]);
eq("just now, and no time at all", [Actions.ago(now - 5000, now), Actions.ago(0, now), Actions.ago("", now)], [["just now", 0], ["", 0], ["", 0]]);

// --- feed decoding goes through Actions now ------------------------------------------------
eq("getEntry text is still decoded", [Feed.decodeText("aMOpbGxv"), Feed.decodeText("not base64!")], ["héllo", "not base64!"]);

done();
