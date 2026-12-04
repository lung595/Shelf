import QtQuick
import "run"
import "core/Catalogue.js" as Catalogue
import "core/Music.js" as Music

// run/Tools.qml and run/Jobs.qml against a fake runner (the harness has no Process): the tool
// probe and the install flow, then jobs from the real Catalogue choices: folder, duration probe,
// progress, the checksum compare, a mount's second step, cancel, failures, the safe delete,
// and the remembered choices. Nothing runs for real. Made-up paths and hashes only.
// Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string base: "/made/up/.cache/dms-shelf"
    readonly property string sha: "0f".repeat(32)
    property var ended: []

    // Records every process asked for; a test plays its output and its exit
    QtObject {
        id: fake
        property var calls: []
        function spawn(argv, on) {
            const call = { argv, on, "killed": false };
            calls.push(call);
            return { "kill": () => call.killed = true };
        }
        function lastCall() {
            return calls[calls.length - 1];
        }
        function play(lines, code, stream) {
            const call = lastCall();
            // Plain calls: on Qt 6.11 for...of over a method's array argument sees nothing, and
            // an optional call on a computed member (o[k]?.()) is skipped or crashes the engine
            const read = call.on[stream || "stdout"];
            for (let i = 0; read && i < lines.length; i++)
                read(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }
    Tools {
        id: tools
        runner: fake
    }
    Jobs {
        id: jobs
        tools: tools
        cache: h.base
        onFinished: (id, ok, out, error) => h.ended.push([ok, out, error])
    }
    Tally {
        id: tally
    }

    function pick(kind, action, choice) {
        return Catalogue.tiles(kind).find(a => a.id === action).choices.find(c => c.id === choice);
    }
    function row(id) {
        return jobs.items.get(jobs.indexOf(id));
    }
    function argv() {
        return fake.lastCall().argv;
    }
    // A finished job's folder goes through realpath, then rm when it resolves inside the cache
    function resolve(real) {
        fake.play([h.base, real], 0);
    }

    // After every child's onCompleted, so the load probe has been asked for
    Timer {
        running: true
        onTriggered: {
            try {
                h.steps();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
            tally.finish();
        }
    }

    function steps() {
        // --- Tools
        const first = fake.calls[0].argv;
        tally.check("one probe at load, fixed script, names as arguments", [fake.calls.length, first.slice(0, 4), first.length - 4], [1, ["sh", "-c", "PATH=$PATH:/usr/sbin:/sbin; for t; do command -v \"$t\" >/dev/null 2>&1 && echo \"$t\"; done; tesseract --list-langs 2>/dev/null | sed 's/^/lang:/'; zbarimg --help 2>/dev/null | grep -q -- --nodbus && echo zbar:nodbus; [ -n \"$(xdg-mime query default x-scheme-handler/geo 2>/dev/null)\" ] && echo geo:handler; for f in " + Music.scripts.join(" ") + "; do [ -f \"$f\" ] && echo mpv-mpris && echo \"mpris:$f\" && break; done; true", "sh"], Object.keys(Catalogue.pkgs).length + Catalogue.managers.length]);
        fake.play(["ffmpeg", "ffprobe", "ffplay", "7z", "python3", "udisksctl", "dnf"], 0);
        tally.check("has() follows the probe", [tools.has("ffmpeg"), tools.has("gs"), tools.probing], [true, false, false]);
        tally.check("an unknown package is not installed", [tools.install("rm -rf"), fake.calls.length], [false, 1]);
        const got = [];
        tools.installed.connect((pkg, ok) => got.push([pkg, ok]));
        tally.check("an install runs pkexec dnf", [tools.install("ghostscript"), argv(), tools.installing], [true, ["pkexec", "dnf", "install", "-y", "ghostscript"], "ghostscript"]);
        tally.check("one install at a time", tools.install("qpdf"), false);
        fake.play([], 126);
        tally.check("126 is a refusal, then a new probe", [tools.installError, got, tools.installing, argv()[0]], ["The authorisation was refused.", [["ghostscript", false]], "", "sh"]);
        fake.play(["ffmpeg", "ffprobe", "ffplay", "7z", "python3", "udisksctl", "dnf"], 0);
        tools.install("ghostscript");
        fake.play([], 0);
        fake.play(["ffmpeg", "ffprobe", "ffplay", "7z", "python3", "udisksctl", "gs", "dnf"], 0);
        tally.check("after a good install the probe finds it", [tools.installError, tools.has("gs")], ["", true]);
        tally.check("missing: each package with a command not found, once", [tools.missing.includes("ghostscript"), tools.missing.includes("ffmpeg-free"), tools.missing.filter(p => p === "poppler-utils").length], [false, false, 1]);
        const lot = tools.missing.slice();
        tally.check("install all: one pkexec dnf for every missing package, tesseract with its languages and script detection", [tools.installAll(), argv().slice(0, 4), argv().slice(4).filter(p => !p.startsWith("tesseract-langpack-") && p !== "tesseract-osd"), argv().includes("tesseract-langpack-eng"), argv().includes("tesseract-osd"), tools.installing], [true, ["pkexec", "dnf", "install", "-y"], lot, true, true, "*"]);
        tally.check("nothing else starts meanwhile", [tools.install("qpdf"), tools.installAll()], [false, false]);
        fake.play([], 0);
        fake.play(Object.keys(Catalogue.pkgs).concat(["dnf"]), 0);
        tally.check("then nothing is missing, and install all has nothing to do", [tools.missing, tools.installAll(), got[got.length - 1]], [[], false, ["*", true]]);
        tools.probe();
        fake.play(["tesseract", "lang:eng", "lang:osd", "dnf"], 0);
        tools.langs = "fra+eng";
        tally.check("tesseract without a language set counts as missing; Install brings the packs", [tools.has("tesseract"), tools.missing.includes("tesseract"), tools.install("tesseract"), argv().slice(4)], [false, true, true, ["tesseract", "tesseract-langpack-fra", "tesseract-langpack-eng", "tesseract-osd"]]);
        fake.play([], 0);
        fake.play(["tesseract", "lang:eng", "lang:fra", "dnf"], 0);
        tools.langs = "eng";
        tally.check("with its languages it is there", tools.has("tesseract"), true);
        // Live Text's offer: language packs alone, in one prompt; while they come, installing
        // names the first one's package
        tally.check("language packs install by their codes, in one prompt", [tools.installLangs(["jpn", "jpn_vert"]), argv(), tools.installing], [true, ["pkexec", "dnf", "install", "-y", "tesseract-langpack-jpn", "tesseract-langpack-jpn_vert"], "tesseract-langpack-jpn"]);
        tally.check("nothing else starts meanwhile, another pack neither", [tools.installLangs(["vie"]), tools.install("qpdf")], [false, false]);
        fake.play([], 0);
        fake.play(["tesseract", "lang:eng", "lang:fra", "lang:jpn", "lang:jpn_vert", "dnf"], 0);
        tally.check("no pack, or a made-up one, is never installed", [tools.installLangs([]), tools.installLangs(["x; rm"]), tools.installing], [false, false, ""]);
        tools.saw("Japanese");
        tools.saw("");
        tools.saw("Japanese");
        tools.saw("Han");
        tally.check("the scripts met, each once, in that order", tools.scripts, ["Japanese", "Han"]);
        tools.langs = "";
        // mpv-mpris is a file and no command: the probe names it, then where it found it
        tools.probe();
        fake.play(["mpv", "mpv-mpris", "mpris:/usr/lib64/mpv/mpris.so", "dnf"], 0);
        tally.check("the probe's mpris: line is the bridge mpv loads", [tools.mprisScript, tools.has("mpv-mpris"), tools.missing.includes("mpv-mpris")], ["/usr/lib64/mpv/mpris.so", true, false]);
        tools.probe();
        fake.play(["mpv", "dnf"], 0);
        tally.check("without that line: no bridge, and its package is missing", [tools.mprisScript, tools.has("mpv-mpris"), tools.missing.includes("mpv-mpris")], ["", false, true]);
        // Another package manager: its own names and command line; without one, no Install at all
        tools.probe();
        fake.play(["apt-get"], 0);
        tally.check("apt-get: Debian's names and its install", [tools.manager, tools.nameOf("perl-Image-ExifTool"), tools.can("bat"), tools.install("perl-Image-ExifTool"), argv()], ["apt-get", "libimage-exiftool-perl", false, true, ["pkexec", "apt-get", "install", "-y", "libimage-exiftool-perl"]]);
        fake.play([], 0);
        fake.play([], 0);
        tally.check("no package manager found: nothing to install, not even all", [tools.manager, tools.can("qpdf"), tools.install("qpdf"), tools.missing, tools.installAll(), argv()[0]], ["", false, false, [], false, "sh"]);
        // Back to the few tools the rest of this test counts on
        tools.probe();
        fake.play(["ffmpeg", "ffprobe", "ffplay", "7z", "python3", "udisksctl", "gs", "dnf"], 0);

        // --- A checksum: folder, helper, progress, compare, the file-less folder removed
        const id = jobs.start(pick("iso", "checksum", "sha256"), "/made/up/disk.iso", { "kind": "iso", "action": "checksum", "against": h.sha + "  disk.iso" });
        const dir = h.base + "/jobs/" + id;
        tally.check("a fresh 0700 folder first", argv(), ["mkdir", "-p", "-m", "700", h.base, h.base + "/jobs", dir]);
        tally.check("the row starts at 0", [row(id).kind, row(id).label, row(id).progress, row(id).done], ["iso", "SHA-256", 0, false]);
        fake.play([], 0);
        tally.check("then the helper", [argv()[0], argv()[1].endsWith("/scripts/hash.py"), argv()[2]], ["python3", true, "/made/up/disk.iso"]);
        fake.play(["P 0", "P 50"]);
        tally.check("P lines move the bar", row(id).progress, 0.5);
        fake.play(["P 100", "sha256 " + h.sha, "sha1 " + "1e".repeat(20), "md5 " + "2d".repeat(16)], 0);
        tally.check("done: the hash shown, identical to the clipboard's", [row(id).done, row(id).ok, row(id).progress, row(id).text, row(id).verdict, row(id).out], [true, true, 1, h.sha, "identical", ""]);
        tally.check("no folder to keep: it is resolved", argv(), ["realpath", "-e", "--", h.base, dir]);
        resolve(dir);
        tally.check("and removed inside the cache", argv(), ["rm", "-rf", "--", dir]);
        tally.check("finished signal", h.ended[0], [true, "", ""]);
        tally.check("the clipboard text reached no row", JSON.stringify([jobs.items.get(0), jobs.remembered()]).includes("disk.iso"), false);
        tally.check("the last choice is remembered", [jobs.lastChoice("iso", "checksum"), jobs.lastChoice("iso", "mount")], ["sha256", ""]);

        // A different clipboard hash, or none
        const id2 = jobs.start(pick("file", "checksum", "md5"), "/made/up/a.bin", { "kind": "file", "action": "checksum", "against": "ff".repeat(20) });
        fake.play([], 0);
        fake.play(["sha256 " + h.sha, "sha1 " + "1e".repeat(20), "md5 " + "2d".repeat(16)], 0);
        tally.check("a SHA-1 in the clipboard is compared as SHA-1", [row(id2).text, row(id2).verdict], ["1e".repeat(20), "different"]);
        const id3 = jobs.start(pick("file", "checksum", "md5"), "/made/up/a.bin", { "kind": "file", "action": "checksum" });
        fake.play([], 0);
        fake.play(["sha256 " + h.sha, "md5 " + "2d".repeat(16)], 0);
        tally.check("no clipboard hash: the chosen one, no verdict", [row(id3).text, row(id3).verdict, jobs.lastChoice("file", "checksum")], ["2d".repeat(16), "", "md5"]);

        // --- Video to GIF: duration probe, ffmpeg progress, cancel
        const v = jobs.start(pick("video", "gif", "gif"), "/made/up/clip.mp4", { "kind": "video", "action": "gif" });
        fake.play([], 0);
        tally.check("the duration probe comes first", argv(), Catalogue.probe("/made/up/clip.mp4"));
        fake.play(["4.000000"], 0);
        tally.check("then the choice's own argv", argv(), pick("video", "gif", "gif").argv("/made/up/clip.mp4", h.base + "/jobs/" + v, {}));
        fake.play(["out_time_us=1000000", "progress=continue"]);
        tally.check("ffmpeg progress over the duration", row(v).progress, 0.25);
        tally.check("cancel terminates", [jobs.cancel(v), fake.lastCall().killed], [true, true]);
        fake.play([], 255);
        tally.check("a cancelled job says so, no result", [row(v).done, row(v).ok, row(v).error, row(v).out], [true, false, "Cancelled.", ""]);
        tally.check("its folder goes too", argv(), ["realpath", "-e", "--", h.base, h.base + "/jobs/" + v]);
        resolve(h.base + "/jobs/" + v);
        tally.check("cancel twice does nothing", jobs.cancel(v), false);
        const w = jobs.start(pick("video", "gif", "gif"), "/made/up/clip.mp4", { "kind": "video", "action": "gif" });
        fake.play([], 0);
        fake.play(["N/A"], 1);
        fake.play(["out_time_us=1000000", "progress=continue"]);
        tally.check("a failed duration probe: indeterminate, no percent", [argv()[0], row(w).progress], ["ffmpeg", -1]);
        jobs.cancel(w);
        fake.play([], 255);
        resolve(h.base + "/jobs/" + w);

        // --- A file result: kept; 7z reads raw chunks
        const z = jobs.start(pick("archive", "extract", "extract"), "/made/up/src.zip", { "kind": "archive" });
        fake.play([], 0);
        tally.check("7z reads chunks, not lines", fake.lastCall().on.chunks, true);
        fake.play(["  12%\b\b\b\b 64%"]);
        tally.check("7z progress", row(z).progress, 0.64);
        const calls = fake.calls.length;
        fake.play([], 0);
        tally.check("a result folder stays, nothing deleted", [row(z).ok, row(z).out, fake.calls.length], [true, h.base + "/jobs/" + z + "/src", calls]);
        tally.check("no action, nothing remembered", jobs.lastChoice("archive", "extract"), "");

        // --- Mount: loop-setup, then the mount its output names
        const m = jobs.start(pick("iso", "mount", "mount"), "/made/up/disk.iso", { "kind": "iso", "action": "mount" });
        fake.play([], 0);
        tally.check("no parser: indeterminate", row(m).progress, -1);
        fake.play(["Mapped file /made/up/disk.iso as /dev/loop7."], 0);
        tally.check("the second step", argv(), ["udisksctl", "mount", "-b", "/dev/loop7", "--no-user-interaction"]);
        fake.play(["Mounted /dev/loop7 at /run/media/u/DISK"], 0);
        tally.check("its line is the result", [row(m).ok, row(m).text], [true, "Mounted /dev/loop7 at /run/media/u/DISK"]);
        resolve(h.base + "/jobs/" + m);

        // --- Failures
        const f = jobs.start(pick("audio", "convert", "flac"), "/made/up/a.wav", { "kind": "audio" });
        fake.play([], 0);
        fake.play([], 0);
        fake.play(["Error opening input"], 1, "stderr");
        tally.check("a tool error is one plain sentence", [row(f).ok, row(f).error], [false, "The action stopped with an error."]);
        resolve(h.base + "/jobs/" + f);
        const s = jobs.start(pick("audio", "convert", "flac"), "/made/up/a.wav", { "kind": "audio" });
        fake.play([], 0);
        fake.play([], 0);
        fake.play([], -1);
        tally.check("a tool that did not start", row(s).error, "The tool could not be started.");
        resolve(h.base + "/jobs/" + s);
        const p = jobs.start(pick("pdf", "text", "text"), "/made/up/a.pdf", { "kind": "pdf" });
        tally.check("a missing tool ends at once", [row(p).done, row(p).ok, row(p).error], [true, false, "pdftotext is not installed."]);
        fake.play([], 1);
        const mk = jobs.start(pick("file", "zip", "zip"), "/made/up/a.bin", {});
        fake.play([], 1);
        tally.check("no folder, no run", [row(mk).error, argv()[0]], ["The output folder could not be made.", "realpath"]);
        fake.play([], 1);

        // --- The safe delete refuses what resolves outside the cache
        const before = fake.calls.length;
        jobs.remove("/made/up/Pictures/photo.png");
        resolve("/made/up/Pictures/photo.png");
        jobs.remove(h.base + "/../Documents");
        resolve("/made/up/.cache/Documents");
        jobs.remove(h.base + "/jobs/link");
        resolve("/made/up/elsewhere");
        jobs.remove(h.base);
        resolve(h.base);
        tally.check("an original, a .. path, a symlink out and the cache itself: no rm", fake.calls.slice(before).map(c => c.argv[0]), ["realpath", "realpath", "realpath", "realpath"]);
        // The same guard as the shelf's own delete (core/Store.js): a root not named dms-shelf is no cache
        const odd = fake.calls.length;
        jobs.cache = "/made/up/.cache/other";
        jobs.remove("/made/up/.cache/other/f");
        fake.play(["/made/up/.cache/other", "/made/up/.cache/other/f"], 0);
        jobs.cache = h.base;
        tally.check("a cache root not named dms-shelf: no rm", fake.calls.slice(odd).map(c => c.argv[0]), ["realpath"]);

        // --- Remembered choices
        tally.check("what to persist", jobs.remembered(), { "iso/checksum": "sha256", "file/checksum": "md5", "video/gif": "gif", "iso/mount": "mount" });
        jobs.restore({ "image/convert": "avif" });
        tally.check("restored", [jobs.lastChoice("image", "convert"), jobs.lastChoice("iso", "checksum")], ["avif", ""]);
        const n = jobs.items.count;
        jobs.forget(z);
        tally.check("forget drops a finished row", [jobs.items.count, jobs.indexOf(z)], [n - 1, -1]);

        // --- What the action card reads: one record per job (core/Details.js)
        const rec = jobs.records[id];
        tally.check("a checksum's record: the hash compared and how", [rec.algo, rec.hash, rec.verdict, rec.ok, rec.ended > 0], ["sha256", h.sha, "identical", true, true]);
        tally.check("the clipboard text is in no record", JSON.stringify(rec).includes("  disk.iso"), false);
        tally.check("forget lets its record go", jobs.records[z], undefined);

        // A hybrid ISO keeps its filesystem on the first partition: the whole device fails, then p1
        const hy = jobs.start(pick("iso", "mount", "mount"), "/made/up/hybrid.iso", { "kind": "iso", "action": "mount" });
        fake.play([], 0);
        fake.play(["Mapped file /made/up/hybrid.iso as /dev/loop3."], 0);
        fake.play(["Object /org/freedesktop/UDisks2/block_devices/loop3 is not a mountable filesystem."], 1, "stderr");
        tally.check("a hybrid ISO: its first partition next", argv(), ["udisksctl", "mount", "-b", "/dev/loop3p1", "--no-user-interaction"]);
        fake.play(["Mounted /dev/loop3p1 at /run/media/u/Fedora"], 0);
        tally.check("mounted from p1, its folder kept", [row(hy).ok, jobs.records[hy].mounted, jobs.records[hy].commands.length], [true, "/run/media/u/Fedora", 3]);
        resolve(h.base + "/jobs/" + hy);
        // No filesystem at all: the loop device is let go, the sentence is plain, stderr stays for Details
        const bad = jobs.start(pick("iso", "mount", "mount"), "/made/up/broken.iso", { "kind": "iso", "action": "mount" });
        fake.play([], 0);
        fake.play(["Mapped file /made/up/broken.iso as /dev/loop4."], 0);
        fake.play(["Object loop4 is not a mountable filesystem."], 1, "stderr");
        fake.play(["Object loop4p1 does not exist"], 1, "stderr");
        tally.check("nothing mounts: the loop device is let go", argv(), ["udisksctl", "loop-delete", "-b", "/dev/loop4", "--no-user-interaction"]);
        fake.play([], 0);
        const broke = jobs.records[bad];
        tally.check("in plain words, raw lines kept", [row(bad).ok, row(bad).error, broke.log, broke.commands.slice(1).map(c => c[1] + " " + c[3])],
            [false, "The file is not a valid ISO image.", ["Object loop4 is not a mountable filesystem.", "Object loop4p1 does not exist"], ["mount /dev/loop4", "mount /dev/loop4p1", "loop-delete /dev/loop4"]]);
        resolve(h.base + "/jobs/" + bad);

        // stderr: only the last lines are kept, however much a tool prints
        const loud = jobs.start(pick("audio", "convert", "flac"), "/made/up/a.wav", { "kind": "audio" });
        fake.play([], 0);
        fake.play([], 0);
        fake.play(Array.from({ "length": 30 }, (_, i) => "e " + i), 1, "stderr");
        tally.check("the stderr tail is bounded", [jobs.records[loud].log.length, jobs.records[loud].log[9]], [10, "e 29"]);
        resolve(h.base + "/jobs/" + loud);

        // 7z sums up an extraction on stdout
        const x = jobs.start(pick("archive", "extract", "extract"), "/made/up/src.zip", { "kind": "archive", "action": "extract" });
        fake.play([], 0);
        fake.play(["\nEverything is Ok\n\nFolders: 1\nFiles: 12\nSize:       3\n"]);
        fake.play([], 0);
        tally.check("an extraction counts its files", jobs.records[x].count, 12);

        // Before and after, once the result has its place; an ISO's facts
        const notes = [];
        jobs.noted.connect(rid => notes.push(rid));
        const pic = { "id": "r1", "kind": "image", "action": "convert", "before": {}, "after": {} };
        jobs.measure(pic, "/made/up/a b.png", "/made/up/a b.webp");
        tally.check("sizes first, argv only", argv(), ["stat", "-L", "-c", "%s %F", "--", "/made/up/a b.png", "/made/up/a b.webp"]);
        fake.play(["2048 regular file", "512 regular file"], 0);
        tally.check("then the pixels, headers only", argv(), Catalogue.measure("/made/up/a b.png"));
        fake.play(['{"streams":[{"width":64,"height":48}]}'], 0);
        fake.play(['{"streams":[{"width":32,"height":24}]}'], 0);
        tally.check("the record learns both sides", [pic.before, pic.after, notes], [{ "name": "a b.png", "size": 2048, "w": 64, "h": 48 }, { "name": "a b.webp", "size": 512, "w": 32, "h": 24 }, ["r1", "r1"]]);
        const disc = { "id": "r2", "kind": "iso", "action": "checksum", "iso": null };
        jobs.measure(disc, "/made/up/disk.iso", "");
        tally.check("an ISO: file -b on the path, as an argument", argv(), ["file", "-b", "--", "/made/up/disk.iso"]);
        fake.play(["ISO 9660 CD-ROM filesystem data 'MADE_UP' (bootable)"], 0);
        tally.check("then its volume date", argv(), ["dd", "if=/made/up/disk.iso", "bs=1", "skip=33581", "count=16", "status=none"]);
        fake.play(["2026103112051500"], 0);
        tally.check("label, date, bootable", disc.iso, { "label": "MADE_UP", "bootable": true, "date": "2026-10-31 12:05" });

        // "Ready to share": every tool it names must be there, then the shrink and the clean in turn
        const share = Catalogue.menu("image").find(a => a.id === "share").choices[0];
        const lack = jobs.start(share, "/made/up/photo.png", { "kind": "image" });
        tally.check("a recipe ends at once on its first missing tool", [row(lack).done, row(lack).error], [true, "exiftool is not installed."]);
        fake.play([], 1);
        tools.probe();
        fake.play(["ffmpeg", "exiftool", "rclone"], 0);
        const sh = jobs.start(share, "/made/up/photo.png", { "kind": "image" });
        const out = h.base + "/jobs/" + sh + "/photo-share.jpg";
        fake.play([], 0);
        tally.check("the shrink first, into the job's folder", argv().slice(-1), [out]);
        fake.play([], 0);
        tally.check("then exiftool on that result only", argv(), ["exiftool", "-all=", "-overwrite_original", out]);
        tally.check("not done before the last step", row(sh).done, false);
        fake.play([], 0);
        tally.check("both steps worked: the result is out", [row(sh).ok, row(sh).out, jobs.records[sh].commands.length], [true, out, 2]);
        const broken = jobs.start(share, "/made/up/photo.png", { "kind": "image" });
        fake.play([], 0);
        fake.play([], 0);
        fake.play(["Error: bad"], 1, "stderr");
        tally.check("a failed clean fails the job, nothing kept", [row(broken).ok, row(broken).out, argv()[0]], [false, "", "realpath"]);
    }
}
