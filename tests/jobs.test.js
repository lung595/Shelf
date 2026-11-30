// core/Jobs.js: the stream each parser reads, progress per line for every parser, the checksum
// compare against a clipboard hash, and the cache rule for deletes. Made-up values only.
// Run from the plugin root: gjs tests/jobs.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Jobs = load("Jobs.js");
const fresh = () => ({ "duration": null, "total": 0, "hashes": {} });

eq("streams: pdftoppm and rclone on stderr, the rest on stdout",
   ["ffmpeg", "7z", "hash", "gs", "pdftoppm", "rclone", null].map(Jobs.progressOn),
   ["stdout", "stdout", "stdout", "stdout", "stderr", "stderr", "stdout"]);

let s = fresh();
s.duration = 4;
eq("ffmpeg: a fraction of the probed duration", Jobs.step("ffmpeg", "out_time_us=1000000", s), 0.25);
eq("ffmpeg: no duration, no news until the end", [Jobs.step("ffmpeg", "out_time_us=1000000", fresh()), Jobs.step("ffmpeg", "progress=end", fresh())], [null, 1]);
eq("7z: the last percent of a redrawn chunk", Jobs.step("7z", "  10%\b\b\b\b  42% 3 + a.txt", fresh()), 0.42);
s = fresh();
eq("hash: P lines move the bar", Jobs.step("hash", "P 50", s), 0.5);
eq("hash: result lines say nothing new but are kept", [Jobs.step("hash", "sha1 " + "ab".repeat(20), s), s.hashes], [null, { "sha1": "ab".repeat(20) }]);
s = fresh();
eq("gs: the page count first, then pages", [Jobs.step("gs", "Processing pages 1 through 4.", s), Jobs.step("gs", "Page 2", s), s.total], [0, 0.5, 4]);
eq("gs: a page before the count is no news", Jobs.step("gs", "Page 2", fresh()), null);
eq("pdftoppm: page over last page", Jobs.step("pdftoppm", "1 4 /x/page-1.png", fresh()), 0.25);
eq("rclone: bytes over total", Jobs.step("rclone", JSON.stringify({ "stats": { "bytes": 30, "totalBytes": 120 } }), fresh()), 0.25);
eq("rclone: not a stats line", Jobs.step("rclone", "{\"msg\":\"hi\"}", fresh()), null);
eq("no parser: indeterminate", Jobs.step(null, "P 50", fresh()), null);

const hashes = { "sha256": "0f".repeat(32), "sha1": "1e".repeat(20), "md5": "2d".repeat(16) };
eq("compare: same SHA-256", Jobs.compare("0f".repeat(32), hashes), { "algo": "sha256", "verdict": "identical" });
eq("compare: upper case, spaces and sha256sum's file name", Jobs.compare("  " + "0F".repeat(32) + "  disk.iso\n", hashes), { "algo": "sha256", "verdict": "identical" });
eq("compare: a different SHA-1", Jobs.compare("ff".repeat(20), hashes), { "algo": "sha1", "verdict": "different" });
eq("compare: MD5 by its length", Jobs.compare("2d".repeat(16), hashes).verdict, "identical");
eq("compare: nothing to compare", ["", null, "hello", "0f".repeat(31), "zz".repeat(32), "0f".repeat(32) + "g"].map(c => Jobs.compare(c, hashes)),
   [null, null, null, null, null, null]);
eq("compare: a length the job did not print", Jobs.compare("0f".repeat(32), { "md5": "2d".repeat(16) }), null);
eq("compare: 128 hex digits are SHA-512", [Jobs.compare("3c".repeat(64), Object.assign({ "sha512": "3c".repeat(64) }, hashes)), Jobs.compare("4b".repeat(64), Object.assign({ "sha512": "3c".repeat(64) }, hashes))],
   [{ "algo": "sha512", "verdict": "identical" }, { "algo": "sha512", "verdict": "different" }]);

const base = "/home/u/.cache/dms-shelf";
eq("cache: a job folder may go", Jobs.inCache(base + "/jobs/abc", base), true);
eq("cache: an original is refused", Jobs.inCache("/home/u/Pictures/photo.png", base), false);
eq("cache: a .. path is refused", Jobs.inCache(base + "/../Documents", base), false);
eq("cache: a symlink resolved out of the cache is refused", Jobs.inCache("/home/u/Documents/real", base), false);
eq("cache: the cache itself and a look-alike are refused", [Jobs.inCache(base, base), Jobs.inCache(base + "-other/x", base)], [false, false]);
eq("cache: an empty or relative base is refused", [Jobs.inCache("/x/y", ""), Jobs.inCache("a/b", "a"), Jobs.inCache("/x", "/")], [false, false, false]);

done();
