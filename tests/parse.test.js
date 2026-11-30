// Parse.js on output shaped like the tools' real output (captured here, values made up):
// progress of ffmpeg, 7z, the hash helper, gs, pdftoppm and rclone, 7z listings, sizes,
// durations and the clipboard's image preview string.
// Run from the plugin root: gjs tests/parse.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Parse = load("Parse.js");

// --- ffmpeg -----------------------------------------------------------------------
const ffBlock = "frame=12\nfps=0.0\nbitrate=  43.9kbits/s\ntotal_size=10964\nout_time_us=1500000\nout_time_ms=1500000\n" +
                "out_time=00:00:01.500000\ndup_frames=0\ndrop_frames=0\nspeed= 379x\nprogress=continue\n";
eq("ffmpeg: out_time_us over the duration", Parse.ffmpegProgress(ffBlock, 6), { pct: 25, done: false });
eq("ffmpeg: the last time of a chunk wins", Parse.ffmpegProgress("out_time_us=1000000\nout_time_us=3000000\n", 4), { pct: 75, done: false });
eq("ffmpeg: one line at a time, as a SplitParser hands them", Parse.ffmpegProgress("out_time_us=500000", 2), { pct: 25, done: false });
eq("ffmpeg: progress=end is done and full", Parse.ffmpegProgress("out_time_us=2000000\nprogress=end\n", 2), { pct: 100, done: true });
eq("ffmpeg: no duration, no percent", Parse.ffmpegProgress(ffBlock, 0), { pct: null, done: false });
eq("ffmpeg: N/A before the first frame, and other lines", [Parse.ffmpegProgress("out_time_us=N/A\n", 5), Parse.ffmpegProgress("speed=1x", 5)],
   [{ pct: null, done: false }, { pct: null, done: false }]);
eq("ffmpeg: never past 100", Parse.ffmpegProgress("out_time_us=9000000", 2).pct, 100);
eq("ffmpeg: progress=continue is not the end", Parse.ffmpegProgress("progress=continue", 2).done, false);

// --- ffprobe ----------------------------------------------------------------------
eq("ffprobe: seconds", [Parse.ffprobeDuration("2.000000\n"), Parse.ffprobeDuration("84.533333")], [2, 84.533333]);
eq("ffprobe: N/A, empty or zero is unknown", ["N/A\n", "", "0.000000"].map(Parse.ffprobeDuration), [null, null, null]);

// --- 7z ---------------------------------------------------------------------------
eq("7z: the scan line has no percent", Parse.sevenZipProgress("0M Scan\b\b\b\b\b\b\b\b\b\b      \b\b\b\b\b\b"), null);
eq("7z: percents drawn over each other, last wins", Parse.sevenZipProgress("  0%\b\b\b\b    \b\b\b\b 12% 3 + a.txt\b\b\b\b\b\b\b\b\b\b\b\b\b 47% 9 + sub/b.txt"), 47);
eq("7z: carriage returns split too", Parse.sevenZipProgress(" 5%\r 63%\r"), 63);
eq("7z: 100 percent", Parse.sevenZipProgress("100%"), 100);
eq("7z: a digit inside a file name is no percent", Parse.sevenZipProgress("+ report 50%.txt"), null);

// --- hash helper ------------------------------------------------------------------
eq("hash: progress", Parse.hashLine("P 42"), { pct: 42 });
eq("hash: results", ["sha256 e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855", "sha1 da39a3ee5e6b4b0d3255bfef95601890afd80709",
                     "md5 d41d8cd98f00b204e9800998ecf8427e", "sha512 " + "cf83".repeat(32)].map(Parse.hashLine),
   [{ algo: "sha256", hex: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855" },
    { algo: "sha1", hex: "da39a3ee5e6b4b0d3255bfef95601890afd80709" }, { algo: "md5", hex: "d41d8cd98f00b204e9800998ecf8427e" },
    { algo: "sha512", hex: "cf83".repeat(32) }]);
eq("hash: anything else is nothing", ["", "P", "P x", "sha384 abcd", "md5 XYZ", "hash.py: No such file or directory: /x"].map(Parse.hashLine),
   [null, null, null, null, null, null]);

// --- gs ---------------------------------------------------------------------------
eq("gs: the total line", Parse.gsPage("Processing pages 1 through 12.", 0), { total: 12, pct: 0 });
eq("gs: a page with a known total", Parse.gsPage("Page 3", 12), { page: 3, pct: 25 });
eq("gs: a page without a total", Parse.gsPage("Page 3", 0), { page: 3, pct: null });
eq("gs: other lines", ["GPL Ghostscript 10.04.0 (2024-09-18)", "Pages 3", ""].map(l => Parse.gsPage(l, 12)), [null, null, null]);

// --- pdftoppm ---------------------------------------------------------------------
eq("pdftoppm: page over last page", Parse.pdftoppmPage("1 4 /tmp/out/devis-1.png"), 25);
eq("pdftoppm: other lines", [Parse.pdftoppmPage("Syntax Error: bad xref"), Parse.pdftoppmPage("")], [null, null]);

// --- rclone -----------------------------------------------------------------------
const stats = '{"level":"notice","msg":"\\nTransferred: 1 MiB / 4 MiB, 25%, 512 KiB/s, ETA 6s\\n","source":"accounting/stats.go:482",' +
              '"stats":{"bytes":1048576,"checks":0,"elapsedTime":2.0,"errors":0,"eta":6,"speed":524288,"totalBytes":4194304,"transfers":0},' +
              '"time":"2026-11-29T17:00:00.000000+01:00"}';
eq("rclone: the stats of a JSON log line", Parse.rcloneStats(stats), { bytes: 1048576, totalBytes: 4194304, speed: 524288, eta: 6 });
eq("rclone: eta unknown stays null", Parse.rcloneStats('{"stats":{"bytes":0,"totalBytes":0,"speed":0,"eta":null}}').eta, null);
eq("rclone: a log line without stats, or not JSON", ['{"level":"error","msg":"Failed to copy"}', "2026/11/29 NOTICE: plain", "", "null"].map(Parse.rcloneStats),
   [null, null, null, null]);

// --- 7z listing -------------------------------------------------------------------
const list = "Path = sub\nSize = 0\nPacked Size = 0\nModified = 2026-11-29 17:15:09.8617639\nAttributes = D drwxr-xr-x\nCRC = \nEncrypted = -\nMethod = \nBlock = \n\n" +
             "Path = a.txt\nSize = 5\nPacked Size = 34\nModified = 2026-11-29 17:15:09.8614049\nAttributes = A -rw-r--r--\nCRC = 3610A686\nEncrypted = -\nMethod = LZMA2:12\nBlock = 0\n\n" +
             "Path = sub/notes = draft.txt\nSize = 3000\nPacked Size = \nAttributes = A -rw-r--r--\n\n";
eq("7z list: path, size, folder", Parse.sevenZipList(list),
   [{ path: "sub", size: 0, folder: true }, { path: "a.txt", size: 5, folder: false }, { path: "sub/notes = draft.txt", size: 3000, folder: false }]);
eq("7z list: zip archives mark folders with Folder = +", Parse.sevenZipList("Path = docs\nFolder = +\nSize = 0\n"), [{ path: "docs", size: 0, folder: true }]);
eq("7z list: empty output, no entries", [Parse.sevenZipList(""), Parse.sevenZipList("\n\n")], [[], []]);

// --- size -------------------------------------------------------------------------
eq("size: bytes, then binary units", [0, 512, 1024, 1258291, 15728640, 2.5 * 1024 ** 3].map(Parse.size),
   ["0 B", "512 B", "1 KiB", "1.2 MiB", "15 MiB", "2.5 GiB"]);
eq("size: never four digits, the next unit from 1000", [999, 1000, 1020 * 1024, 999.6 * 1024 ** 2, 1023 * 1024 ** 3].map(Parse.size),
   ["999 B", "1 KiB", "1 MiB", "1 GiB", "1 TiB"]);
eq("size: nonsense is zero", [Parse.size(-3), Parse.size(undefined)], ["0 B", "0 B"]);

// --- duration ---------------------------------------------------------------------
eq("duration: minutes, then hours", [0, 5, 65, 222.9, 3723].map(Parse.duration), ["0:00", "0:05", "1:05", "3:42", "1:02:03"]);
eq("duration: nonsense is zero", [Parse.duration(-1), Parse.duration(NaN)], ["0:00", "0:00"]);

// --- image preview ----------------------------------------------------------------
eq("preview: size, format and pixels", Parse.parsePreviewImage("[[ image 2 MiB png 1920x1080 ]]"), { size: "2 MiB", format: "png", w: 1920, h: 1080 });
eq("preview: a decimal size", Parse.parsePreviewImage("[[ image 412.5 KiB jpeg 640x480 ]]"), { size: "412.5 KiB", format: "jpeg", w: 640, h: 480 });
eq("preview: text is no image", ["hello", "[[ image ]]", "", undefined].map(Parse.parsePreviewImage), [null, null, null, null]);

done();
