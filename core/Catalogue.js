.pragma library

// The real actions behind the mockup's tiles (Actions.js tiles()): per kind of file, the
// tool each choice needs, its Fedora package, its command line, where its result goes and
// how its progress is read. Pure, so tests/catalogue.test.js checks every command line.
//
// A choice is { id, label, tool, pkg, parser, probe, out(input, outDir, opts), argv(input, outDir, opts) },
// and for a second step next(stdout), the commands tried in turn until one works, and undo(stdout).
// argv is always an array for Process, never a shell string. out is the result's path, always
// a new name inside outDir ("" when the result is the tool's stdout or nothing). The caller
// gives each job a fresh outDir, so a result never lands on a file the shelf already holds.
// parser names the Parse.js reader ("ffmpeg", "7z", "hash", "gs", "pdftoppm", "rclone"), null
// for an indeterminate bar; probe asks for Parse.ffprobeDuration on probe(input) first.

// Fedora package of each binary, for the install button; other managers rename it (renames)
const pkgs = {
    "ffmpeg": "ffmpeg-free", "ffprobe": "ffmpeg-free", "7z": "7zip", "python3": "python3",
    "tesseract": "tesseract", "gs": "ghostscript", "pdftoppm": "poppler-utils", "pdftotext": "poppler-utils",
    "pdfinfo": "poppler-utils",
    "qpdf": "qpdf", "exiftool": "perl-Image-ExifTool", "soffice": "libreoffice-writer", "pandoc": "pandoc-cli",
    "udisksctl": "udisks2", "gdbus": "glib2", "xdg-open": "xdg-utils", "rclone": "rclone",
    "kdeconnect-cli": "kde-connect", "bat": "bat", "lp": "cups-client",
    // The Space preview's (core/Peek.js needs): a font's sample, what an unknown file is
    "fc-scan": "fontconfig", "file": "file",
    // The QR codes in a picture, for Live Text (core/Ocr.js codes)
    "zbarimg": "zbar",
    // The music card (ui/peek/AudioPeek.qml): mpv plays, its mpv-mpris bridge shows it in DMS's
    // media widget and gives it the media keys (probed by its file, run/Tools.qml). dnf, apt,
    // pacman and zypper all name the two the same. LRCLIB's lyrics need nothing: DMS's dms dl asks
    "mpv": "mpv", "mpv-mpris": "mpv-mpris",
    // The file systems "Format…" offers on a USB drive (core/Format.js): UDisks runs these
    "mkfs.exfat": "exfatprogs", "mkfs.vfat": "dosfstools", "mkfs.ntfs": "ntfsprogs", "mkfs.ext4": "e2fsprogs", "mkfs.btrfs": "btrfs-progs"
};

// tesseract's code for the language of a locale ("fr_FR.UTF-8" is "fra"), by its two letters
const tongues = (() => {
    const out = {};
    ("af:afr am:amh ar:ara as:asm az:aze be:bel bg:bul bn:ben bo:bod br:bre bs:bos ca:cat cs:ces cy:cym da:dan de:deu el:ell en:eng eo:epo es:spa "
     + "et:est eu:eus fa:fas fi:fin fil:fil fr:fra ga:gle gd:gla gl:glg gu:guj he:heb hi:hin hr:hrv hu:hun hy:hye id:ind is:isl it:ita ja:jpn jv:jav "
     + "ka:kat kk:kaz km:khm kn:kan ko:kor ky:kir lb:ltz lo:lao lt:lit lv:lav mk:mkd ml:mal mn:mon mr:mar ms:msa mt:mlt my:mya nb:nor ne:nep nl:nld "
     + "nn:nor no:nor oc:oci or:ori pa:pan pl:pol ps:pus pt:por ro:ron ru:rus si:sin sk:slk sl:slv sq:sqi sr:srp sv:swe sw:swa ta:tam te:tel tg:tgk "
     + "th:tha tl:fil tr:tur tt:tat ug:uig uk:ukr ur:urd uz:uzb vi:vie yi:yid yo:yor zh:chi_sim").split(" ").forEach(p => out[p.split(":")[0]] = p.split(":")[1]);
    return out;
})();

// One of tesseract's language codes: three letters, then one or two parts ("jpn_vert",
// "chi_sim_vert"). A language's name ("french", "japanese") is none, so it is never offered
// as a package that cannot exist
const code = /^[a-z]{3}(?:_[a-z]{3,4}){0,2}$/;

// The languages tesseract reads, as its -l takes them ("fra+eng"): set when it is codes joined
// by "+"; else the system's language (locale) and English, English alone where tesseract has
// no pack for it. Anything odd is left out the same way, so nothing odd ever reaches an argv or
// a package name.
function langs(set, locale) {
    const list = String(set ?? "").split("+");
    if (list.every(c => code.test(c)))
        return list.join("+");
    const [tongue, region] = String(locale ?? "").toLowerCase().split(/[.@]/)[0].split(/[_-]/);
    const own = tongue === "zh" && ["tw", "hk", "mo"].includes(region) ? "chi_tra" : tongues[tongue];
    return own && own !== "eng" ? own + "+eng" : "eng";
}

// The languages Live Text reads every picture in: the system's and English (langs), then the
// codes typed in the "Text languages" setting (typed), each once. Only the first ones make
// tesseract count as installed (run/Tools.qml has) and come with it; a typed one that is not
// there is left out of the read (core/Ocr.js pick) and offered in Settings, Tools. Live Text
// adds the language of each picture's script to these.
function own(typed, locale) {
    const list = langs("", locale).split("+").concat(String(typed ?? "").split("+").filter(c => code.test(c) && c !== "osd"));
    return list.filter((c, i) => list.indexOf(c) === i).join("+");
}

// The Fedora package of one of tesseract's language packs, by its code ("jpn"); the script
// detection's (osd) is a package of its own
function langpack(code) {
    return code === "osd" ? "tesseract-osd" : "tesseract-langpack-" + code;
}

// The package managers Install knows, in the order the probe looks for them
const managers = ["dnf", "zypper", "pacman", "apt-get"];

// Each manager's name for a package (keyed by its Fedora name above) where it is not the same;
// null: that manager has none Shelf can name, so its Install is not offered
const renames = {
    "dnf": {},
    "apt-get": {
        // Debian's bat installs batcat, which the probe would never find
        "ffmpeg-free": "ffmpeg", "7zip": "p7zip-full", "tesseract": "tesseract-ocr", "perl-Image-ExifTool": "libimage-exiftool-perl",
        "pandoc-cli": "pandoc", "glib2": "libglib2.0-bin", "kde-connect": "kdeconnect", "bat": null, "ntfsprogs": "ntfs-3g",
        // Debian keeps zbarimg out of its zbar library's package
        "zbar": "zbar-tools"
    },
    "pacman": {
        "ffmpeg-free": "ffmpeg", "python3": "python", "poppler-utils": "poppler", "perl-Image-ExifTool": "perl-image-exiftool",
        "libreoffice-writer": "libreoffice-fresh", "kde-connect": "kdeconnect", "ntfsprogs": "ntfs-3g"
    },
    "zypper": {
        "ffmpeg-free": "ffmpeg", "tesseract": "tesseract-ocr", "poppler-utils": "poppler-tools", "perl-Image-ExifTool": "exiftool",
        "pandoc-cli": "pandoc", "glib2": "glib2-tools", "kde-connect": "kdeconnect-kde", "btrfs-progs": "btrfsprogs"
    }
};

// The prefix of a tesseract language pack, before the code ("fra"), per manager; Debian's
// names have a dash where the code has an underscore (tesseract-ocr-jpn-vert), and Fedora names
// the script detection tesseract-osd. openSUSE's, as Tumbleweed and Leap 15.6 and 16.0 list them
const langpacks = { "dnf": "tesseract-langpack-", "apt-get": "tesseract-ocr-", "pacman": "tesseract-data-", "zypper": "tesseract-ocr-traineddata-" };

// The manager found: the first of managers has(name) says is there, "" for none
function manager(has) {
    return managers.find(name => has(name)) ?? "";
}

// The manager's name for one of pkgs' packages or a language pack (langpack); null for an
// unknown manager or package, or none there
function nameFor(mgr, pkg) {
    const pack = /^tesseract-(?:langpack-([a-z_]{3,12})|(osd))$/.exec(String(pkg));
    if (pack && langpacks[mgr])
        return mgr === "dnf" ? pkg : langpacks[mgr] + (pack[1] ?? pack[2]).replace(/_/g, mgr === "apt-get" ? "-" : "_");
    if (!renames[mgr] || !Object.values(pkgs).includes(pkg))
        return null;
    return pkg in renames[mgr] ? renames[mgr][pkg] : pkg;
}

// What a package needs beside itself: tesseract's own may bring no language pack, and mpv
// comes with its bridge, so one click and one password bring both. tesseract comes with the
// languages set and its script detection (osd), which tells Live Text a picture's language.
// mgr: dnf by default
function extras(pkg, set, mgr) {
    if (pkg === pkgs.mpv)
        return [nameFor(mgr ?? "dnf", pkgs["mpv-mpris"])].filter(name => name !== null);
    return pkg === pkgs.tesseract ? langs(set).split("+").concat(["osd"]).map(code => nameFor(mgr ?? "dnf", langpack(code))) : [];
}

// pkexec's argv installing pkgs' packages (by their Fedora names) and their extras with mgr,
// without a question; null when mgr or one of the packages has no name
function installArgv(mgr, names, set) {
    const head = { "dnf": ["dnf", "install", "-y"], "apt-get": ["apt-get", "install", "-y"], "pacman": ["pacman", "-S", "--needed", "--noconfirm"], "zypper": ["zypper", "--non-interactive", "install"] };
    const list = [];
    for (const pkg of names) {
        const name = nameFor(mgr, pkg);
        if (name === null)
            return null;
        list.push(name, ...extras(pkg, set, mgr));
    }
    // Each name once: mpv's bridge may be asked for beside mpv itself (Install all)
    return list.length > 0 ? ["pkexec"].concat(head[mgr], list.filter((name, i) => list.indexOf(name) === i)) : null;
}

// A relative path could read as an option ("-x"), a 7z list file ("@x") or an ffmpeg protocol ("pipe:x")
function safe(path) {
    return path.startsWith("/") ? path : "./" + path;
}

// "a/photo.png" is "photo" and "png"; a leading dot (".bashrc") is part of the name
function stem(path) {
    const name = path.slice(path.lastIndexOf("/") + 1);
    const dot = name.lastIndexOf(".");
    return dot > 0 ? name.slice(0, dot) : name;
}

function extOf(path) {
    const name = path.slice(path.lastIndexOf("/") + 1);
    const dot = name.lastIndexOf(".");
    return dot > 0 ? name.slice(dot + 1) : "";
}

// outDir/<stem>[-tag][.ext]; never the input itself, even when the input sits in outDir
function named(input, outDir, ext, tag) {
    const make = t => outDir + "/" + stem(input) + (t ? "-" + t : "") + (ext ? "." + ext : "");
    return make(tag) === input ? make((tag ? tag + "-" : "") + "shelf") : make(tag);
}

// One choice. out(input, outDir, opts) gives the result path; line(input, out, opts) the argv after the tool
function choice(id, label, tool, out, line, parser, probe) {
    return {
        "id": id, "label": label, "tool": tool, "pkg": pkgs[tool], "parser": parser || null, "probe": !!probe,
        "out": out,
        "argv": (input, outDir, opts) => [tool].concat(line(input, out(input, outDir, opts || {}), opts || {}))
    };
}

function action(id, icon, label, choices) {
    return { "id": id, "icon": icon, "label": label, "choices": choices };
}

const stdout = () => "";

// ffmpeg writing <stem>[-tag].ext; timed media read their progress, stills stay indeterminate.
// shortcut: a still named with "%d" reads as an image sequence, use -update 1 if it ever matters
function ff(id, label, ext, args, tag, timed) {
    return choice(id, label, "ffmpeg", (i, d) => named(i, d, ext, tag),
                  (i, out, o) => ["-nostdin", "-y", "-v", "error", "-progress", "pipe:1", "-nostats", "-i", safe(i)]
                                     .concat(typeof args === "function" ? args(o) : args, [safe(out)]),
                  timed ? "ffmpeg" : null, timed);
}

// The "Quality" setting (opts.quality): smaller, balanced or better, balanced when unset
function q(o, smaller, balanced, better) {
    return ({ "smaller": smaller, "better": better })[o && o.quality] ?? balanced;
}

// The helper prints all three hashes in one read: the choice only says which one to show
const checksum = action("checksum", "fingerprint", "Checksum", [["sha256", "SHA-256"], ["sha1", "SHA-1"], ["md5", "MD5"]].map(([id, label]) =>
    choice(id, label, "python3", stdout, (i, out, o) => [o.script, safe(i)], "hash")));

const zip = action("zip", "folder_zip", "ZIP", [
    // A folder's dot is part of its name ("photos.2024"), as the rename field keeps it (Files.stem)
    choice("zip", "ZIP", "7z", (i, d, o) => o.kind === "folder" ? d + "/" + i.slice(i.lastIndexOf("/") + 1) + ".zip" : named(i, d, "zip"),(i, out) => ["a", "-bsp1", "-bso0", "-tzip", "-spd", safe(out), safe(i)], "7z")]);

const ocr = action("ocr", "document_scanner", "Text", [
    choice("ocr", "Text", "tesseract", stdout, (i, out, o) => [safe(i), "stdout", "-l", langs(o.langs)])]);

const open = action("open", "open_in_new", "Open", [choice("open", "Open", "xdg-open", stdout, i => [safe(i)])]);

// The loop device loop-setup's line names, "" for none
function loopOf(out) {
    const m = out.match(/\/dev\/loop\d+/);
    return m ? m[0] : "";
}

// The file manager selects the file; the URI is quoted for the GVariant string array
function reveal(path) {
    return "['file://" + path.split("/").map(encodeURIComponent).join("/").replace(/'/g, "%27") + "']";
}

const audioCodecs = {
    "mp3": o => ["-c:a", "libmp3lame", "-q:a", q(o, "5", "2", "0")],
    "flac": () => ["-c:a", "flac"],
    "ogg": o => ["-c:a", "libvorbis", "-q:a", q(o, "3", "5", "7")],
    "wav": () => [],
    "m4a": o => ["-c:a", "aac", "-b:a", q(o, "128k", "192k", "256k")],
    "opus": o => ["-c:a", "libopus", "-b:a", q(o, "64k", "96k", "160k")]
};

// Video Shrink's three sizes, each a Quality setting value: the setting picks the one a plain
// click runs (Keys.firstChoice), the menu any other
const shrinks = [["smaller", "Smaller files"], ["balanced", "Balanced"], ["better", "Better quality"]];

// The three tile actions of each kind, in the mockup's order; tiles() adds Cloud
const quick = {
    image: [action("convert", "transform", "Convert", [
                ff("webp", "WebP", "webp", o => ["-c:v", "libwebp", "-quality", q(o, "60", "80", "92")]),
                ff("png", "PNG", "png", []),
                ff("jpg", "JPG", "jpg", o => ["-q:v", q(o, "6", "3", "2")]),
                ff("avif", "AVIF", "avif", o => ["-c:v", "libaom-av1", "-still-picture", "1", "-crf", q(o, "40", "30", "22")])]),
            ocr,
            // Never upscales: a picture narrower than 1920 px keeps its width
            action("shrink", "compress", "Shrink", [ff("shrink", "Shrink", "jpg", o => ["-vf", "scale='min(1920,iw)':-2", "-q:v", q(o, "6", "3", "2")], "small")])],
    // gs reads "%d" in -sOutputFile as a page number, hence the "%%"
    pdf: [action("shrink", "compress", "Shrink", [
              choice("shrink", "Shrink", "gs", (i, d) => named(i, d, "pdf", "small"),
                     (i, out, o) => ["-sDEVICE=pdfwrite", "-dPDFSETTINGS=" + q(o, "/screen", "/ebook", "/printer"), "-dNOPAUSE", "-dBATCH", "-sOutputFile=" + out.replace(/%/g, "%%"), safe(i)], "gs")]),
          // pdftoppm writes <prefix>-1.png, <prefix>-2.png...: out is the prefix
          action("pages", "image", "To images", [["png", "PNG", "-png"], ["jpg", "JPG", "-jpeg"]].map(([id, label, flag]) =>
              choice(id, label, "pdftoppm", (i, d) => named(i, d, "", "page"), (i, out) => [flag, "-r", "150", "-progress", safe(i), safe(out)], "pdftoppm"))),
          action("text", "document_scanner", "Text", [choice("text", "Text", "pdftotext", stdout, i => ["-layout", safe(i), "-"])])],
    // soffice picks the name itself: <stem>.pdf in --outdir
    doc: [action("pdf", "picture_as_pdf", "To PDF", [
              choice("pdf", "To PDF", "soffice", (i, d) => d + "/" + stem(i) + ".pdf", (i, out) => ["--headless", "--convert-to", "pdf", "--outdir", safe(out.slice(0, out.lastIndexOf("/"))), safe(i)])]),
          zip, checksum],
    iso: [checksum,
          // Read-only loop device; next() turns loop-setup's "Mapped file X as /dev/loopN." into the
          // mounts to try in turn: the whole device, then its first partition, where a hybrid image
          // (Fedora's, with a partition table at sector 0) keeps its filesystem. undo() lets the
          // device go when neither mounts.
          action("mount", "hard_drive", "Mount", [Object.assign(
              choice("mount", "Mount", "udisksctl", stdout, i => ["loop-setup", "-r", "-f", safe(i), "--no-user-interaction"]),
              { "next": out => { const d = loopOf(out); return d ? [d, d + "p1"].map(b => ["udisksctl", "mount", "-b", b, "--no-user-interaction"]) : null; },
                "undo": out => { const d = loopOf(out); return d ? ["udisksctl", "loop-delete", "-b", d, "--no-user-interaction"] : null; } })]),
          action("reveal", "folder_open", "Folder", [
              choice("reveal", "Folder", "gdbus", stdout, i => ["call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path",
                     "/org/freedesktop/FileManager1", "--method", "org.freedesktop.FileManager1.ShowItems", reveal(i), ""])]),
          // No command line here: the daemon opens the drive picker, run/Flash.qml runs the steps
          // core/Flash.js builds. Its tool greys it, and offers udisks2, as Mount does.
          Object.assign(action("flash", "usb", "Flash to USB…", []), { "tool": "udisksctl" })],
    archive: [action("extract", "unarchive", "Extract", [
                  // -bso1: its summary ("Files: 12") says how many came out
                  choice("extract", "Extract", "7z", (i, d) => named(i, d, ""), (i, out) => ["x", "-bsp1", "-bso1", "-y", "-o" + out, safe(i)], "7z")]),
              action("list", "list", "Contents", [choice("list", "Contents", "7z", stdout, i => ["l", "-slt", "-ba", safe(i)])]),
              checksum],
    // The GIF's width; 480 px first, as it always was
    video: [action("gif", "gif_box", "To GIF", [["gif", 480], ["gif320", 320], ["gif720", 720]].map(([id, w]) =>
                ff(id, w + " px", "gif", ["-vf", "fps=12,scale=" + w + ":-2:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse"], "", true))),
            action("shrink", "compress", "Shrink", shrinks.map(([id, label]) =>
                ff(id, label, "mp4", ["-c:v", "libx264", "-crf", q({ "quality": id }, "32", "28", "23"), "-preset", "medium", "-c:a", "aac", "-b:a", q({ "quality": id }, "96k", "128k", "192k"), "-movflags", "+faststart"], "small", true))),
            // MP3 first, as it always was
            action("audio", "music_note", "Audio", [["mp3", "MP3"], ["flac", "FLAC"], ["ogg", "OGG"], ["wav", "WAV"], ["m4a", "M4A"], ["opus", "Opus"]].map(([ext, label]) =>
                ff(ext, label, ext, o => ["-vn"].concat(audioCodecs[ext](o)), "", true)))],
    audio: [action("convert", "transform", "Convert", ["mp3", "flac", "ogg", "wav"].map(ext =>
                ff(ext, ext.toUpperCase(), ext, o => ["-vn"].concat(audioCodecs[ext](o)), "", true))),
            zip, checksum],
    file: [checksum, zip, open],
    // The face shows a folder's Open with the folder icon; xdg-open and 7z take a folder as they take a file
    folder: [action("open", "folder_open", "Open", open.choices), zip]
};

// Print: the file to the default printer, as CUPS's lp sends it; nothing written here
const print = action("print", "print", "Print", [choice("print", "Print", "lp", stdout, i => ["--", safe(i)])]);

// Actions only the overflow menu offers
const extra = {
    // -o writes a cleaned copy: exiftool never rewrites the original
    image: [action("clean", "cleaning_services", "Clean metadata", [
                choice("clean", "Clean metadata", "exiftool", (i, d) => named(i, d, extOf(i), "clean"), (i, out) => ["-all=", "-o", safe(out), safe(i)])]),
            action("resize", "photo_size_select_large", "Resize", [
                ff("resize", "Resize", "png", o => ["-vf", "scale=" + (o.width || 1280) + ":-2"], "resized")]),
            // "Ready to share", one fixed recipe: Shrink, then exiftool cleans the result Shelf just
            // wrote in the job's folder (never the original), then the daemon sends it with the
            // Cloud default (send). tools: what it needs besides ffmpeg, so a missing one greys it.
            action("share", "ios_share", "Ready to share", [Object.assign(
                ff("share", "Ready to share", "jpg", o => ["-vf", "scale='min(1920,iw)':-2", "-q:v", q(o, "6", "3", "2")], "share"),
                { "tools": ["exiftool", "rclone"], "send": true,
                  "after": (i, out) => [["exiftool", "-all=", "-overwrite_original", safe(out)]] })]),
            print],
    pdf: [action("clean", "cleaning_services", "Clean metadata", [
              choice("clean", "Clean metadata", "exiftool", (i, d) => named(i, d, "pdf", "clean"), (i, out) => ["-all=", "-o", safe(out), safe(i)])]),
          // The dropped PDF first, then opts.with in order
          action("merge", "merge", "Merge", [
              choice("merge", "Merge", "qpdf", (i, d) => named(i, d, "pdf", "merged"), (i, out, o) => ["--empty", "--pages", safe(i)].concat((o.with || []).map(safe), ["--", safe(out)]))]),
          // Some of its pages as a new PDF beside it, in qpdf's page ranges ("z" is the last)
          action("pages", "auto_stories", "Extract pages", [["first", "First page", "1"], ["last", "Last page", "z"], ["odd", "Odd pages", "1-z:odd"], ["even", "Even pages", "1-z:even"]].map(([id, label, range]) =>
              choice(id, label, "qpdf", (i, d) => named(i, d, "pdf", id), (i, out) => ["--empty", "--pages", safe(i), range, "--", safe(out)]))),
          print],
    // --sandbox: a downloaded document must not pull local files or URLs into the result
    doc: [action("pandoc", "description", "Pandoc", ["md", "html", "docx"].map(ext =>
              choice(ext, ext.toUpperCase(), "pandoc", (i, d) => named(i, d, ext), (i, out) => ["--sandbox", safe(i), "-o", safe(out)]))), print]
};

// Its choices are the user's remotes (remotes()); upload() and link() build the commands
const cloud = { "id": "cloud", "icon": "cloud_upload", "label": "Cloud", "tool": "rclone", "pkg": pkgs.rclone, "parser": "rclone", "choices": [] };

function tiles(kind) {
    return quick[kind] ? quick[kind].concat([cloud]) : [];
}

function menu(kind) {
    return extra[kind] || [];
}

// The action of a kind behind the face's (Actions.js) or a menu-only one: the same icon and label
function find(kind, action) {
    return tiles(kind).concat(menu(kind)).find(a => a.icon === action.icon && a.label === action.label);
}

// The choice an action runs: the one named by its label, else the one used last, else the
// setting's first (both choice ids); undefined when it has none of them, the caller then decides
function pick(choices, label, last, first) {
    return choices.find(c => c.label === label) ?? choices.find(c => c.id === last) ?? choices.find(c => c.id === first);
}

// What an action (the face's from Actions.js, or one of these, found by icon and label) still
// needs on a kind: { tools, pkg }, the tools has(tool) says are missing and the Fedora package to
// install first; null when nothing is missing or the action runs no tool. choice is a choice's
// label; "" or one it does not know (a cloud account) means any of the action's choices.
function lacks(kind, action, choice, has) {
    const found = find(kind, action);
    if (!found)
        return null;
    const named = found.choices.filter(c => c.label === choice);
    const steps = named.length > 0 ? named : found.choices.length > 0 ? found.choices : [found];
    const tools = [];
    for (const tool of steps.reduce((all, c) => all.concat([c.tool], c.tools ?? [], c.probe ? ["ffprobe"] : []), []))
        if (!tools.includes(tool) && !has(tool))
            tools.push(tool);
    return tools.length > 0 ? { tools, "pkg": pkgs[tools[0]] } : null;
}

// What the card shows of a picture, a video or a sound before and after: its size, pixels and length
function measure(path) {
    return ["ffprobe", "-v", "error", "-show_entries", "stream=width,height:format=size,duration", "-of", "json", safe(path)];
}

function probe(input) {
    return ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", safe(input)];
}

// "rclone listremotes" prints one "name:" per line
function remotes(stdout) {
    return stdout.split("\n").map(l => l.trim()).filter(l => l.endsWith(":")).map(l => l.slice(0, -1));
}

// A "/" in the name would make sub-folders under Shelf/. A file of that name already there with
// the same size and checksum is skipped (nothing sent: rclone exits with 9, the send counts as
// done); a different one is replaced (Proton Drive and Google Drive keep the old one as a revision).
// dir: a folder of the remote chosen in the places ("a/b", "" for its root) instead of Shelf/.
// folder: the source is a folder, sent whole by rclone copy, its empty folders made too (an
// empty folder sends nothing yet is done: no exit 9 then)
function upload(src, remote, name, dir, folder) {
    const to = landed(remote, name, dir), log = ["--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"];
    return folder ? ["rclone", "copy", safe(src), to, "--create-empty-src-dirs", "--checksum"].concat(log) : ["rclone", "copyto", safe(src), to, "--checksum", "--error-on-no-transfer"].concat(log);
}

// upload() as an rclone rcd job (run/Rclone.qml), for the Proton drive rcd holds: the same copy
// checked by checksum; the same file there already ends with no transfer. null for a source
// rc cannot name (not an absolute path): plain rclone then. A folder goes whole as sync/copy
function uploadAsk(src, remote, name, dir, folder) {
    const cut = src.lastIndexOf("/");
    if (!src.startsWith("/") || cut === src.length - 1)
        return null;
    if (folder)
        return ["sync/copy", { "srcFs": src, "dstFs": landed(remote, name, dir), "createEmptySrcDirs": true, "_config": { "CheckSum": true } }, 30];
    return ["operations/copyfile", { "srcFs": src.slice(0, Math.max(cut, 1)), "srcRemote": src.slice(cut + 1), "dstFs": remote + ":", "dstRemote": landed(remote, name, dir).slice(remote.length + 1), "_config": { "CheckSum": true } }, 30];
}

// Where upload() puts a file on the remote: "remote:Shelf/name", or under dir
function landed(remote, name, dir) {
    return remote + ":" + (dir === undefined ? "Shelf/" : dir === "" ? "" : dir + "/") + name.replace(/\//g, "_");
}

// Ctrl+Z on a move to the cloud: the copy upload() made goes, that one file only, or the folder
// it made (run/Cloud.qml's made: the caller never asks for one that was there before)
function unsend(remote, name, dir, folder) {
    return ["rclone", folder ? "purge" : "deletefile", landed(remote, name, dir)];
}

// Whether that name is on the remote already: rclone lsjson --stat (Cloud.found reads it), or
// operations/stat through rcd
function stat(remote, name, dir) {
    return ["rclone", "lsjson", "--stat", landed(remote, name, dir)];
}

function statAsk(remote, name, dir) {
    return ["operations/stat", { "fs": remote + ":", "remote": landed(remote, name, dir).slice(remote.length + 1) }, 30];
}

// The folder a send makes first: rclone copies an empty folder's nothing and makes no folder
function mkdir(remote, name, dir) {
    return ["rclone", "mkdir", landed(remote, name, dir)];
}

function mkdirAsk(remote, name, dir) {
    return ["operations/mkdir", { "fs": remote + ":", "remote": landed(remote, name, dir).slice(remote.length + 1) }, 60];
}

function link(remote, name) {
    return ["rclone", "link", remote + ":Shelf/" + name.replace(/\//g, "_")];
}

// Its JSON lists "PublicLink": true when link() can work on this remote
function features(remote) {
    return ["rclone", "backend", "features", remote + ":"];
}
