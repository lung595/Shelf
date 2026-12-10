// Catalogue.js: the tiles match the mockup's (Actions.js), every command line has the
// shape the plan's "Tools" section gives, results never land on the input, a relative
// path cannot pass for an option, and every tool has a Fedora package to install.
// Run from the plugin root: gjs tests/catalogue.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Cat = load("Catalogue.js");
const Actions = load("Actions.js");

// Every file kind the face offers tiles for, so a kind the catalogue lacks shows here
const kinds = Actions.files;
const D = "/c/job";
const opts = { script: "/p/scripts/hash.py" };
const find = (list, id) => list.find(a => a.id === id);
const pick = (kind, id, choice) => {
    const a = find(Cat.tiles(kind).concat(Cat.menu(kind)), id);
    return choice ? find(a.choices, choice) : a.choices[0];
};
const argv = (kind, id, choice, input, o) => pick(kind, id, choice).argv(input, D, o || opts);
const FF = ["ffmpeg", "-nostdin", "-y", "-v", "error", "-progress", "pipe:1", "-nostats", "-i"];

// --- the mockup's tiles -----------------------------------------------------------
eq("same icons and labels as the mockup, Cloud last", kinds.map(k => Cat.tiles(k).map(a => a.icon + " " + a.label)),
   kinds.map(k => Actions.tiles(k).map(a => a.icon + " " + a.label)));
eq("same choices as the mockup where it has some", kinds.map(k => Cat.tiles(k).slice(0, 3).map(a => a.choices.length > 1 ? a.choices.map(c => c.label) : [])),
   kinds.map(k => Actions.tiles(k).slice(0, 3).map(a => a.choices)));
eq("a text kind or an unknown one has no file action", [Cat.tiles("link"), Cat.tiles(""), Cat.menu("video")], [[], [], []]);
eq("menu-only actions", ["image", "pdf", "doc"].map(k => Cat.menu(k).map(a => a.id + ":" + a.choices.map(c => c.id).join("/"))),
   [["clean:clean", "resize:resize", "share:share", "print:print"], ["clean:clean", "merge:merge", "pages:first/last/odd/even", "print:print"], ["pandoc:md/html/docx", "print:print"]]);
eq("Print sends the file to lp, writing nothing", [Cat.menu("pdf").find(a => a.id === "print").choices[0].argv("/t/a.pdf", "/o"), Cat.menu("pdf").find(a => a.id === "print").choices[0].out("/t/a.pdf", "/o")], [["lp", "--", "/t/a.pdf"], ""]);
eq("Extract pages: the odd ones as a new PDF in the job's folder", Cat.menu("pdf").find(a => a.id === "pages").choices[2].argv("/t/a.pdf", "/o"), ["qpdf", "--empty", "--pages", "/t/a.pdf", "1-z:odd", "--", "/o/a-odd.pdf"]);
eq("a move to the cloud is undone by deleting that one file", [Cat.unsend("proton", "a/b.pdf"), Cat.unsend("proton", "b.pdf", "Docs/2026"), Cat.unsend("proton", "b.pdf", "")], [["rclone", "deletefile", "proton:Shelf/a_b.pdf"], ["rclone", "deletefile", "proton:Docs/2026/b.pdf"], ["rclone", "deletefile", "proton:b.pdf"]]);

// --- image ------------------------------------------------------------------------
eq("image to WebP", argv("image", "convert", "webp", "/h/photo.png"), FF.concat(["/h/photo.png", "-c:v", "libwebp", "-quality", "80", "/c/job/photo.webp"]));
eq("image to PNG, JPG, AVIF", ["png", "jpg", "avif"].map(c => argv("image", "convert", c, "/h/photo.heic").slice(10)),
   [["/c/job/photo.png"], ["-q:v", "3", "/c/job/photo.jpg"], ["-c:v", "libaom-av1", "-still-picture", "1", "-crf", "30", "/c/job/photo.avif"]]);
eq("a still gives no progress and needs no probe", ["webp", "png", "jpg", "avif"].map(c => [pick("image", "convert", c).parser, pick("image", "convert", c).probe]),
   [[null, false], [null, false], [null, false], [null, false]]);
eq("image text by OCR, on stdout, in the languages given (English when none is)", [argv("image", "ocr", "", "/h/scan.png"), pick("image", "ocr").argv("/h/scan.png", D, { "langs": "fra+eng+vie" }), pick("image", "ocr").out("/h/scan.png", D, opts)],
   [["tesseract", "/h/scan.png", "stdout", "-l", "eng"], ["tesseract", "/h/scan.png", "stdout", "-l", "fra+eng+vie"], ""]);
eq("image shrink never upscales", argv("image", "shrink", "", "/h/photo.png").slice(10), ["-vf", "scale='min(1920,iw)':-2", "-q:v", "3", "/c/job/photo-small.jpg"]);
eq("image clean metadata writes a copy in outDir", argv("image", "clean", "", "/h/photo.jpg"), ["exiftool", "-all=", "-o", "/c/job/photo-clean.jpg", "/h/photo.jpg"]);
eq("image resize to the given width, 1280 by default", [argv("image", "resize", "", "/h/a.png", { width: 800 }).slice(10), argv("image", "resize", "", "/h/a.png").slice(11, 12)],
   [["-vf", "scale=800:-2", "/c/job/a-resized.png"], ["scale=1280:-2"]]);

// --- pdf --------------------------------------------------------------------------
eq("pdf shrink with gs", argv("pdf", "shrink", "", "/h/devis.pdf"),
   ["gs", "-sDEVICE=pdfwrite", "-dPDFSETTINGS=/ebook", "-dNOPAUSE", "-dBATCH", "-sOutputFile=/c/job/devis-small.pdf", "/h/devis.pdf"]);
eq("gs reads %d in a name as a page number", argv("pdf", "shrink", "", "/h/a%d.pdf")[5], "-sOutputFile=/c/job/a%%d-small.pdf");
eq("pdf pages to PNG or JPG", ["png", "jpg"].map(c => argv("pdf", "pages", c, "/h/devis.pdf")),
   [["pdftoppm", "-png", "-r", "150", "-progress", "/h/devis.pdf", "/c/job/devis-page"], ["pdftoppm", "-jpeg", "-r", "150", "-progress", "/h/devis.pdf", "/c/job/devis-page"]]);
eq("pdf text on stdout", argv("pdf", "text", "", "/h/devis.pdf"), ["pdftotext", "-layout", "/h/devis.pdf", "-"]);
eq("pdf clean metadata", argv("pdf", "clean", "", "/h/devis.pdf"), ["exiftool", "-all=", "-o", "/c/job/devis-clean.pdf", "/h/devis.pdf"]);
eq("pdf merge, the dropped one first", argv("pdf", "merge", "", "/h/a.pdf", { with: ["/h/b.pdf", "-c.pdf"] }),
   ["qpdf", "--empty", "--pages", "/h/a.pdf", "/h/b.pdf", "./-c.pdf", "--", "/c/job/a-merged.pdf"]);
eq("pdf parsers", ["shrink", "pages", "text"].map(id => pick("pdf", id).parser), ["gs", "pdftoppm", null]);

// --- doc --------------------------------------------------------------------------
eq("doc to PDF with soffice", [argv("doc", "pdf", "", "/h/rapport.docx"), pick("doc", "pdf").out("/h/rapport.docx", D, opts)],
   [["soffice", "--headless", "--convert-to", "pdf", "--outdir", "/c/job", "/h/rapport.docx"], "/c/job/rapport.pdf"]);
eq("doc to ZIP with 7z", argv("doc", "zip", "", "/h/rapport.docx"), ["7z", "a", "-bsp1", "-bso0", "-tzip", "-spd", "/c/job/rapport.zip", "/h/rapport.docx"]);
eq("doc with pandoc", ["md", "html", "docx"].map(c => argv("doc", "pandoc", c, "/h/notes.odt")),
   [["pandoc", "--sandbox", "/h/notes.odt", "-o", "/c/job/notes.md"], ["pandoc", "--sandbox", "/h/notes.odt", "-o", "/c/job/notes.html"], ["pandoc", "--sandbox", "/h/notes.odt", "-o", "/c/job/notes.docx"]]);

// --- checksum ---------------------------------------------------------------------
eq("checksum runs the helper, whatever the hash shown", ["sha256", "sha1", "md5"].map(c => argv("file", "checksum", c, "/h/f.bin")),
   [["python3", opts.script, "/h/f.bin"], ["python3", opts.script, "/h/f.bin"], ["python3", opts.script, "/h/f.bin"]]);
eq("checksum is the same action on every kind that has it", ["doc", "iso", "archive", "audio", "file"].map(k => pick(k, "checksum").parser), ["hash", "hash", "hash", "hash", "hash"]);

// --- iso --------------------------------------------------------------------------
const mount = pick("iso", "mount");
eq("iso mount sets up a read-only loop device", argv("iso", "mount", "", "/h/Fedora.iso"), ["udisksctl", "loop-setup", "-r", "-f", "/h/Fedora.iso", "--no-user-interaction"]);
eq("then mounts the device loop-setup named, else its first partition (a hybrid image)", [mount.next("Mapped file /h/Fedora.iso as /dev/loop3.\n"), mount.next("Error setting up loop device")],
   [[["udisksctl", "mount", "-b", "/dev/loop3", "--no-user-interaction"], ["udisksctl", "mount", "-b", "/dev/loop3p1", "--no-user-interaction"]], null]);
eq("a device nothing mounted is let go", [mount.undo("Mapped file /h/Fedora.iso as /dev/loop3.\n"), mount.undo("")],
   [["udisksctl", "loop-delete", "-b", "/dev/loop3", "--no-user-interaction"], null]);
eq("the card's measure reads headers only, as JSON", Cat.measure("a b.png"), ["ffprobe", "-v", "error", "-show_entries", "stream=width,height:format=size,duration", "-of", "json", "./a b.png"]);
eq("iso reveal in the file manager, the URI encoded", argv("iso", "reveal", "", "/h/my disk's #1.iso"),
   ["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path", "/org/freedesktop/FileManager1",
    "--method", "org.freedesktop.FileManager1.ShowItems", "['file:///h/my%20disk%27s%20%231.iso']", ""]);

// --- archive ----------------------------------------------------------------------
eq("archive extract into a new folder", argv("archive", "extract", "", "/h/sources.tar.gz"), ["7z", "x", "-bsp1", "-bso1", "-y", "-o/c/job/sources.tar", "/h/sources.tar.gz"]);
eq("archive list", argv("archive", "list", "", "/h/a.zip"), ["7z", "l", "-slt", "-ba", "/h/a.zip"]);
eq("7z parsers", [pick("archive", "extract").parser, pick("archive", "list").parser, pick("doc", "zip").parser], ["7z", null, "7z"]);

// --- video and audio --------------------------------------------------------------
eq("video to GIF with a palette", argv("video", "gif", "", "/h/demo.mkv").slice(10),
   ["-vf", "fps=12,scale=480:-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse", "/c/job/demo.gif"]);
eq("video shrink to H.264", argv("video", "shrink", "balanced", "/h/demo.mkv").slice(10),
   ["-c:v", "libx264", "-crf", "28", "-preset", "medium", "-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", "/c/job/demo-small.mp4"]);
eq("video audio to MP3", argv("video", "audio", "", "/h/demo.mkv").slice(10), ["-vn", "-c:a", "libmp3lame", "-q:a", "2", "/c/job/demo.mp3"]);
eq("video audio's other formats", ["flac", "ogg", "wav", "m4a", "opus"].map(c => argv("video", "audio", c, "/h/demo.mkv").slice(10)),
   [["-vn", "-c:a", "flac", "/c/job/demo.flac"], ["-vn", "-c:a", "libvorbis", "-q:a", "5", "/c/job/demo.ogg"], ["-vn", "/c/job/demo.wav"],
    ["-vn", "-c:a", "aac", "-b:a", "192k", "/c/job/demo.m4a"], ["-vn", "-c:a", "libopus", "-b:a", "96k", "/c/job/demo.opus"]]);
eq("the menu's label runs its recipe: FLAC", Cat.pick(Cat.find("video", Actions.tiles("video")[2]).choices, "FLAC", "mp3", "").argv("/h/demo.mkv", D, opts).slice(-4), ["-vn", "-c:a", "flac", "/c/job/demo.flac"]);
eq("GIF widths, 480 px first", ["gif320", "gif720"].map(c => argv("video", "gif", c, "/h/demo.mkv")[11]),
   ["fps=12,scale=320:-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse", "fps=12,scale=720:-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse"]);
eq("video shrink's sizes set their own crf and bitrate, whatever the setting", ["smaller", "balanced", "better"].map(c => ((a) => [a[a.indexOf("-crf") + 1], a[a.indexOf("-b:a") + 1]])(argv("video", "shrink", c, "/h/v.mov", Object.assign({ quality: "better" }, opts)))),
   [["32", "96k"], ["28", "128k"], ["23", "192k"]]);
eq("audio convert", ["mp3", "flac", "ogg", "wav"].map(c => argv("audio", "convert", c, "/h/song.opus").slice(10)),
   [["-vn", "-c:a", "libmp3lame", "-q:a", "2", "/c/job/song.mp3"], ["-vn", "-c:a", "flac", "/c/job/song.flac"],
    ["-vn", "-c:a", "libvorbis", "-q:a", "5", "/c/job/song.ogg"], ["-vn", "/c/job/song.wav"]]);
eq("timed media read ffmpeg progress after a probe", [["video", "gif"], ["video", "shrink"], ["video", "audio"], ["audio", "convert"]].map(([k, id]) => [pick(k, id).parser, pick(k, id).probe]),
   [["ffmpeg", true], ["ffmpeg", true], ["ffmpeg", true], ["ffmpeg", true]]);
eq("the duration probe", Cat.probe("/h/demo.mkv"), ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", "/h/demo.mkv"]);

// --- file -------------------------------------------------------------------------
eq("file open", argv("file", "open", "", "/h/notes.xyz"), ["xdg-open", "/h/notes.xyz"]);

// --- cloud ------------------------------------------------------------------------
eq("remotes from rclone listremotes", Cat.remotes("gdrive:\nproton:\n\n"), ["gdrive", "proton"]);
eq("no remote", [Cat.remotes(""), Cat.remotes("2026/11/29 NOTICE: Config file not found")], [[], []]);
eq("upload into Shelf/ with JSON stats, the same file skipped by its checksum", Cat.upload("/c/job/photo.webp", "gdrive", "photo.webp"),
   ["rclone", "copyto", "/c/job/photo.webp", "gdrive:Shelf/photo.webp", "--checksum", "--error-on-no-transfer", "--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"]);
eq("a slash in the name makes no sub-folder", Cat.upload("/h/a", "gdrive", "a/b.txt")[3], "gdrive:Shelf/a_b.txt");
eq("a folder is sent whole by copy, its empty folders made, never read as already there", Cat.upload("/h/CPNV/GSI", "Proton", "GSI", "CPNV", true),
   ["rclone", "copy", "/h/CPNV/GSI", "Proton:CPNV/GSI", "--create-empty-src-dirs", "--checksum", "--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"]);
eq("a folder's rcd job is sync/copy of the folder into one of its name", Cat.uploadAsk("/h/CPNV/GSI", "Proton", "GSI", "CPNV", true),
   ["sync/copy", { "srcFs": "/h/CPNV/GSI", "dstFs": "Proton:CPNV/GSI", "createEmptySrcDirs": true, "_config": { "CheckSum": true } }, 30]);
eq("a folder made by the send is purged on undo", Cat.unsend("Proton", "GSI", "CPNV", true), ["rclone", "purge", "Proton:CPNV/GSI"]);
eq("an empty folder is made first, rclone copying none", [Cat.mkdir("Proton", "GSI", "CPNV"), Cat.mkdirAsk("Proton", "GSI", "")], [["rclone", "mkdir", "Proton:CPNV/GSI"], ["operations/mkdir", { "fs": "Proton:", "remote": "GSI" }, 60]]);
eq("whether the name is there first", [Cat.stat("Proton", "GSI", "CPNV"), Cat.statAsk("Proton", "GSI", "")], [["rclone", "lsjson", "--stat", "Proton:CPNV/GSI"], ["operations/stat", { "fs": "Proton:", "remote": "GSI" }, 30]]);
eq("link and features", [Cat.link("gdrive", "photo.webp"), Cat.features("gdrive")],
   [["rclone", "link", "gdrive:Shelf/photo.webp"], ["rclone", "backend", "features", "gdrive:"]]);
eq("cloud reads rclone stats", [Cat.tiles("image")[3].tool, Cat.tiles("image")[3].parser], ["rclone", "rclone"]);

// --- every choice -----------------------------------------------------------------
const all = [];
for (const k of kinds)
    for (const a of Cat.tiles(k).concat(Cat.menu(k)))
        for (const c of a.choices)
            all.push([k + "/" + a.id + "/" + c.id, c]);

eq("every choice: an argv array of strings starting with its tool", all.filter(([, c]) => {
    const v = c.argv("/h/x.bin", D, Object.assign({ with: ["/h/y.pdf"] }, opts));
    return !Array.isArray(v) || v[0] !== c.tool || v.some(s => typeof s !== "string");
}).map(([n]) => n), []);
eq("every tool has a Fedora package", all.concat([["probe", { tool: "ffprobe", pkg: Cat.pkgs.ffprobe }], ["cloud", Cat.tiles("file")[3]]])
   .filter(([, c]) => !c.pkg || c.pkg !== Cat.pkgs[c.tool]).map(([n]) => n), []);
eq("every parser is one Parse.js reads", all.filter(([, c]) => ![null, "ffmpeg", "7z", "hash", "gs", "pdftoppm"].includes(c.parser)).map(([n]) => n), []);

// The shelf's cache copy of an original can sit in outDir: the result must still be a new name
const twins = { image: "photo.png", pdf: "devis.pdf", doc: "rapport", iso: "Fedora.iso", archive: "sources", video: "demo.mp4", audio: "song.mp3", file: "x.zip" };
eq("no result is the input, even an input inside outDir", all.filter(([n, c]) => {
    const input = D + "/" + twins[n.split("/")[0]];
    const out = c.out(input, D, opts);
    return out === input || (out && !out.startsWith(D + "/"));
}).map(([n]) => n), []);
eq("a twin gets -shelf", [pick("image", "convert", "png").out(D + "/photo.png", D, opts), pick("archive", "extract").out(D + "/sources", D, opts)],
   [D + "/photo-shelf.png", D + "/sources-shelf"]);

// --- a relative path cannot pass for an option ------------------------------------
eq("every choice puts ./ before a path starting with -", all.filter(([, c]) => c.argv("-rf.png", "-out", Object.assign({ with: ["-b.pdf"] }, opts))
    .some((s, i) => i > 0 && /^(-rf\.png|-out\/|-b\.pdf)/.test(s))).map(([n]) => n), []);
eq("so do the probe and the upload", [Cat.probe("-x.mkv").pop(), Cat.upload("-x", "r", "-x")[2]], ["./-x.mkv", "./-x"]);
eq("an absolute path stays as it is, other relative ones get ./ too", [argv("file", "open", "", "/h/-a"), argv("file", "open", "", "pipe:1")],
   [["xdg-open", "/h/-a"], ["xdg-open", "./pipe:1"]]);

// --- the Quality setting --------------------------------------------------------------
const at = (kind, id, choice, input, quality) => argv(kind, id, choice, input, Object.assign({}, opts, { quality }));
// "Ready to share": shrink, then clean Shelf's own copy in the job's folder, then the daemon sends it
const share = pick("image", "share");
eq("ready to share: the shrink writes <stem>-share.jpg in the job's folder", argv("image", "share", "", "/h/photo.png"),
   FF.concat(["/h/photo.png", "-vf", "scale='min(1920,iw)':-2", "-q:v", "3", "/c/job/photo-share.jpg"]));
eq("then exiftool cleans that result in place, never the original", share.after("/h/photo.png", "/c/job/photo-share.jpg", opts),
   [["exiftool", "-all=", "-overwrite_original", "/c/job/photo-share.jpg"]]);
eq("every step of the chain works under the job's folder", share.after("/h/photo.png", share.out("/h/photo.png", D, opts), opts).every(a => a[a.length - 1].startsWith(D + "/")), true);
eq("and it is sent with the Cloud default once done", [share.send, share.tools], [true, ["exiftool", "rclone"]]);
eq("a relative name cannot pass for an option in the chain", share.after("-x.png", "-x-share.jpg", opts)[0].slice(-1), ["./-x-share.jpg"]);
eq("WebP quality follows the setting, balanced when unset",
   ["smaller", "balanced", "better", undefined].map(l => at("image", "convert", "webp", "/h/p.png", l)[at("image", "convert", "webp", "/h/p.png", l).indexOf("-quality") + 1]), ["60", "80", "92", "80"]);
eq("PDF shrink picks gs's preset", ["smaller", "better"].map(l => at("pdf", "shrink", "", "/h/a.pdf", l).find(a => a.startsWith("-dPDFSETTINGS="))), ["-dPDFSETTINGS=/screen", "-dPDFSETTINGS=/printer"]);
eq("video shrink: the Quality setting picks its size", Cat.pick(Cat.find("video", Actions.tiles("video")[1]).choices, "", "", "smaller").id, "smaller");
eq("MP3 quality and FLAC untouched", [at("audio", "convert", "mp3", "/h/s.wav", "better").slice(-3, -1), at("audio", "convert", "flac", "/h/s.wav", "smaller").slice(-3)], [["-q:a", "0"], ["-c:a", "flac", "/c/job/s.flac"]]);

// --- what a missing tool greys, and the package that mends it -------------------------
const none = () => false, only = (...t) => tool => t.includes(tool);
const conv = Actions.tiles("image")[0];
eq("nothing missing: null", Cat.lacks("image", conv, "WebP", () => true), null);
eq("a tile without a choice: its tool and package", Cat.lacks("image", conv, "", none), { tools: ["ffmpeg"], pkg: "ffmpeg-free" });
eq("a choice by its label", Cat.lacks("pdf", Actions.tiles("pdf")[1], "JPG", none), { tools: ["pdftoppm"], pkg: "poppler-utils" });
eq("a timed video choice needs ffprobe too", [Cat.lacks("video", Actions.tiles("video")[0], "", none), Cat.lacks("video", Actions.tiles("video")[0], "", only("ffmpeg"))],
   [{ tools: ["ffmpeg", "ffprobe"], pkg: "ffmpeg-free" }, { tools: ["ffprobe"], pkg: "ffmpeg-free" }]);
eq("each kind's tiles name their own package", kinds.map(k => Actions.tiles(k).slice(0, 3).map(a => Cat.lacks(k, a, "", none).pkg)),
   [["ffmpeg-free", "tesseract", "ffmpeg-free"], ["ghostscript", "poppler-utils", "poppler-utils"], ["libreoffice-writer", "7zip", "python3"],
    ["python3", "udisks2", "glib2"], ["7zip", "7zip", "python3"], ["ffmpeg-free", "ffmpeg-free", "ffmpeg-free"],
    ["ffmpeg-free", "7zip", "python3"], ["python3", "7zip", "xdg-utils"], ["xdg-utils", "7zip", "rclone"]]);
eq("the Cloud tile, whatever account is named, needs rclone", [Cat.lacks("pdf", Actions.tiles("pdf")[3], "gdrive", none), Cat.lacks("pdf", Actions.tiles("pdf")[3], "", only("rclone"))],
   [{ tools: ["rclone"], pkg: "rclone" }, null]);
eq("a menu-only action, found by itself", [Cat.lacks("doc", Cat.menu("doc")[0], "HTML", none).pkg, Cat.lacks("image", Cat.menu("image")[0], "", none).pkg, Cat.lacks("pdf", Cat.menu("pdf")[1], "", none).pkg],
   ["pandoc-cli", "perl-Image-ExifTool", "qpdf"]);
const ready = Cat.menu("image").find(a => a.id === "share");
eq("ready to share greys on any of its three tools, ffmpeg's package first",
   [Cat.lacks("image", ready, "", none), Cat.lacks("image", ready, "", only("ffmpeg")), Cat.lacks("image", ready, "", only("ffmpeg", "exiftool", "rclone"))],
   [{ tools: ["ffmpeg", "exiftool", "rclone"], pkg: "ffmpeg-free" }, { tools: ["exiftool", "rclone"], pkg: "perl-Image-ExifTool" }, null]);
eq("a text action or an unknown kind runs no tool", [Cat.lacks("text", Actions.tiles("text")[0], "", none), Cat.lacks("", conv, "", none)],
   [null, null]);
eq("a folder opens and zips as a file does", [argv("folder", "open", "", "/h/proj"), argv("folder", "zip", "", "/h/proj")],
   [["xdg-open", "/h/proj"], ["7z", "a", "-bsp1", "-bso0", "-tzip", "-spd", "/c/job/proj.zip", "/h/proj"]]);
eq("a folder's ZIP keeps its whole name, dots and all", [argv("folder", "zip", "", "/h/photos.2024", { "kind": "folder" }).slice(-2), argv("file", "zip", "", "/h/notes.txt", { "kind": "file" }).slice(-2)],
   [["/c/job/photos.2024.zip", "/h/photos.2024"], ["/c/job/notes.zip", "/h/notes.txt"]]);

// --- the face's action to the catalogue's, and the choice it runs ---------------------
eq("find: a tile by its icon and label", Cat.find("image", Actions.tiles("image")[0]).id, "convert");
eq("find: a menu-only action too", [Cat.find("image", { "icon": "ios_share", "label": "Ready to share" }).id, Cat.find("pdf", { "icon": "merge", "label": "Merge" }).id], ["share", "merge"]);
eq("find: none for a kind without it", Cat.find("video", Actions.tiles("image")[0]), undefined);
const convert = Cat.find("image", Actions.tiles("image")[0]).choices;
eq("pick: the choice named by its label first", Cat.pick(convert, "PNG", "avif", "jpg").id, "png");
eq("pick: else the one used last", Cat.pick(convert, "", "avif", "jpg").id, "avif");
eq("pick: else the setting's first", Cat.pick(convert, "", "", "jpg").id, "jpg");
eq("pick: a last choice it no longer has falls to the setting's", Cat.pick(convert, "", "heic", "jpg").id, "jpg");
eq("pick: nothing it knows, none (the caller takes the first)", Cat.pick(convert, "", "", ""), undefined);

// --- Install with the manager found -------------------------------------------------------
const found = names => tool => names.includes(tool);
eq("manager: dnf first, then zypper, pacman, apt-get; none is \"\"", [Cat.manager(found(["apt-get", "dnf"])), Cat.manager(found(["apt-get"])), Cat.manager(found(["pacman"])), Cat.manager(found(["zypper", "apt-get"])), Cat.manager(found(["apk"]))], ["dnf", "apt-get", "pacman", "zypper", ""]);
eq("nameFor: Fedora's own on dnf, renamed elsewhere, null where there is none or for an unknown manager or package",
   [Cat.nameFor("dnf", "ffmpeg-free"), Cat.nameFor("apt-get", "ffmpeg-free"), Cat.nameFor("pacman", "python3"), Cat.nameFor("zypper", "poppler-utils"), Cat.nameFor("apt-get", "qpdf"), Cat.nameFor("apt-get", "bat"), Cat.nameFor("zypper", "tesseract"), Cat.nameFor("", "qpdf"), Cat.nameFor("apk", "qpdf"), Cat.nameFor("dnf", "rm -rf")],
   ["ffmpeg-free", "ffmpeg", "python", "poppler-tools", "qpdf", null, "tesseract-ocr", null, null, null]);
eq("every manager names every package, or says null", Object.keys(Cat.renames).map(m => [...new Set(Object.values(Cat.pkgs))].every(p => Cat.nameFor(m, p) === null || typeof Cat.nameFor(m, p) === "string")), [true, true, true, true]);
eq("a rename only renames a package Shelf has", Object.values(Cat.renames).flatMap(r => Object.keys(r)).filter(p => !Object.values(Cat.pkgs).includes(p)), []);
eq("installArgv: pkexec, each manager's non-interactive install, its names and tesseract's languages with its script detection",
   [Cat.installArgv("dnf", ["ghostscript", "tesseract"], "deu"), Cat.installArgv("apt-get", ["ffmpeg-free", "tesseract"], "fra+eng"), Cat.installArgv("pacman", ["poppler-utils", "tesseract"], "eng"), Cat.installArgv("zypper", ["perl-Image-ExifTool"]), Cat.installArgv("zypper", ["tesseract"], "fra+eng")],
   [["pkexec", "dnf", "install", "-y", "ghostscript", "tesseract", "tesseract-langpack-deu", "tesseract-osd"],
    ["pkexec", "apt-get", "install", "-y", "ffmpeg", "tesseract-ocr", "tesseract-ocr-fra", "tesseract-ocr-eng", "tesseract-ocr-osd"],
    ["pkexec", "pacman", "-S", "--needed", "--noconfirm", "poppler", "tesseract", "tesseract-data-eng", "tesseract-data-osd"],
    ["pkexec", "zypper", "--non-interactive", "install", "exiftool"],
    ["pkexec", "zypper", "--non-interactive", "install", "tesseract-ocr", "tesseract-ocr-traineddata-fra", "tesseract-ocr-traineddata-eng", "tesseract-ocr-traineddata-osd"]]);
eq("a language pack by its code: Fedora's name, Debian's with a dash for the underscore, Arch's, openSUSE's; the script detection; none for an unknown manager",
   [["dnf", "jpn_vert"], ["apt-get", "jpn_vert"], ["pacman", "chi_sim"], ["dnf", "osd"], ["apt-get", "osd"], ["pacman", "osd"], ["zypper", "jpn"], ["", "jpn"], ["dnf", "chi_sim_vert"], ["apt-get", "chi_tra_vert"], ["zypper", "jpn_vert"], ["zypper", "vie"], ["zypper", "osd"], ["zypper", "chi_sim"], ["zypper", "eng"]].map(([m, code]) => Cat.nameFor(m, Cat.langpack(code))),
   ["tesseract-langpack-jpn_vert", "tesseract-ocr-jpn-vert", "tesseract-data-chi_sim", "tesseract-osd", "tesseract-ocr-osd", "tesseract-data-osd", "tesseract-ocr-traineddata-jpn", null, "tesseract-langpack-chi_sim_vert", "tesseract-ocr-chi-tra-vert",
    "tesseract-ocr-traineddata-jpn_vert", "tesseract-ocr-traineddata-vie", "tesseract-ocr-traineddata-osd", "tesseract-ocr-traineddata-chi_sim", "tesseract-ocr-traineddata-eng"]);
eq("language packs install alone, in one run; a made-up pack name is no package", [Cat.installArgv("dnf", ["jpn", "jpn_vert"].map(Cat.langpack)), Cat.installArgv("apt-get", [Cat.langpack("vie")]), Cat.installArgv("dnf", ["tesseract-langpack-x; rm"]), Cat.installArgv("dnf", ["tesseract-langpack-"])],
   [["pkexec", "dnf", "install", "-y", "tesseract-langpack-jpn", "tesseract-langpack-jpn_vert"], ["pkexec", "apt-get", "install", "-y", "tesseract-ocr-vie"], null, null]);
eq("the user's languages: those set by hand; else the system's language and English, English alone where tesseract has none, Chinese as Taiwan writes it",
   [Cat.langs("jpn+vie", "fr_FR.UTF-8"), Cat.langs("", "fr_FR.UTF-8"), Cat.langs("", "en_US.UTF-8"), Cat.langs("", "vi"), Cat.langs("", "zh_TW.UTF-8"), Cat.langs("", "zh_CN"), Cat.langs("", "C"), Cat.langs("", ""), Cat.langs("x; rm", "de_DE"), Cat.langs(undefined, "nb_NO.UTF-8@euro")],
   ["jpn+vie", "fra+eng", "eng", "vie+eng", "chi_tra+eng", "chi_sim+eng", "eng", "eng", "deu+eng", "nor+eng"]);
eq("the languages Live Text reads every picture in: the system's and English, then those typed, each once; a language's name, the script detection or anything odd typed is none",
   [Cat.own("jpn+vie", "fr_FR.UTF-8"), Cat.own("", "fr_FR.UTF-8"), Cat.own("eng+chi_sim_vert", "en_US"), Cat.own("french+japanese+osd+x; rm", "de_DE"), Cat.own(undefined, "")],
   ["fra+eng+jpn+vie", "fra+eng", "eng+chi_sim_vert", "deu+eng", "eng"]);
eq("tesseract's codes: three letters, then one or two parts; never a language's name", ["eng", "jpn_vert", "chi_sim_vert", "srp_latn", "french", "japanese", "Latin", "jpn+", "e"].map(c => Cat.code.test(c)), [true, true, true, true, false, false, false, false, false]);
eq("mpv comes with its bridge in the same prompt, under the same names everywhere; the bridge alone as it is; lyrics need no package",
   [Cat.installArgv("dnf", ["mpv"]), Cat.installArgv("apt-get", ["mpv"]).slice(-2), Cat.installArgv("pacman", ["mpv"]).slice(-2), Cat.installArgv("zypper", ["mpv"]).slice(-2), Cat.installArgv("dnf", ["mpv-mpris"]), "curl" in Cat.pkgs],
   [["pkexec", "dnf", "install", "-y", "mpv", "mpv-mpris"], ["mpv", "mpv-mpris"], ["mpv", "mpv-mpris"], ["mpv", "mpv-mpris"], ["pkexec", "dnf", "install", "-y", "mpv-mpris"], false]);
eq("Install all names the bridge once", Cat.installArgv("dnf", ["mpv", "mpv-mpris", "qpdf"]).slice(4), ["mpv", "mpv-mpris", "qpdf"]);
eq("installArgv: null for no manager, one package without a name, an unknown one, or none at all",
   [Cat.installArgv("", ["qpdf"]), Cat.installArgv("apt-get", ["qpdf", "bat"]), Cat.installArgv("dnf", ["qpdf; rm"]), Cat.installArgv("dnf", [])], [null, null, null, null]);

done();
