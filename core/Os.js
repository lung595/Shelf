.pragma library

// Which system an image holds, and the logo that says so. Pure, so tests/os.test.js pins every
// rule on made-up labels: the words of a volume label, of the image's own .disk/info or
// os-release and of the file's name lead to an id as /etc/os-release writes one (fedora, ubuntu,
// proxmox…); an id leads to the icon names a theme may draw it under; an icon's pixels lead to
// the one-colour mark the face tints. run/Os.qml runs the commands, ui/OsLogo.qml draws.

// Each system and the words that name it, a system before the one it is made from ("Linux Mint"
// is not Ubuntu, "Manjaro" is not Arch). Read on lower-case text whose punctuation became spaces.
const known = [
    ["proxmox", /\b(proxmox|pve|pbs|pmg)\b/],
    ["truenas", /\btruenas\b/],
    ["linuxmint", /\b(linux ?mint|lmde)\b|\bmint\b/],
    ["pop", /\bpop ?os\b/],
    ["zorin", /\bzorin\b/],
    ["elementary", /\belementary\b/],
    ["kali", /\bkali\b/],
    ["parrot", /\bparrot\b/],
    ["tails", /\btails\b/],
    ["raspbian", /\b(raspbian|raspios|raspberry)\b/],
    ["manjaro", /\bmanjaro\b/],
    ["endeavouros", /\bendeavou?r ?os\b/],
    ["cachyos", /\bcachy ?os\b/],
    ["garuda", /\bgaruda\b/],
    ["nobara", /\bnobara\b/],
    ["bazzite", /\bbazzite\b/],
    ["rocky", /\brocky\b/],
    ["almalinux", /\balma ?linux\b/],
    ["centos", /\bcentos\b/],
    ["rhel", /\b(rhel|red ?hat)\b/],
    ["opensuse", /\b(open ?suse|suse|tumbleweed|leap)\b/],
    ["nixos", /\bnixos\b/],
    ["gentoo", /\bgentoo\b/],
    ["void", /\bvoid ?linux\b|\bvoid live\b/],
    ["alpine", /\balpine\b/],
    ["slackware", /\bslackware\b/],
    ["freebsd", /\bfreebsd\b/],
    ["debian", /\bdebian\b/],
    ["fedora", /\bfedora\b/],
    ["ubuntu", /\b[klx]?ubuntu\b/],
    ["arch", /\barch ?linux\b|\barch\b/],
    // Microsoft's own labels (CCCOMA_X64FRE_EN-US_DV9, J_CCSA_X64FRE…) and the usual file names
    ["windows", /\bwin(dows)? ?(\d|xp|vista|server|pe)|\bwindows\b|\b(x64|x86|arm64)fre\b|\bmicrosoft\b/]
];

// The ids os-release writes that the table knows under another name
const same = { "archlinux": "arch", "mint": "linuxmint", "pop-os": "pop", "popos": "pop", "opensuse-tumbleweed": "opensuse", "opensuse-leap": "opensuse", "sles": "opensuse", "redhat": "rhel", "pve": "proxmox" };

// The names an icon theme draws a system under, beside distributor-logo-<id> and <id>-logo
const drawn = {
    "arch": ["archlinux"], "linuxmint": ["mint", "linux-mint"], "pop": ["pop-os", "popos"],
    "opensuse": ["Tumbleweed", "suse"], "rhel": ["redhat"], "endeavouros": ["endeavour"],
    "almalinux": ["alma"], "raspbian": ["raspberry-pi"], "void": ["voidlinux"]
};

function words(text) {
    return String(text ?? "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
}

// An id as the table knows it: "Pop-OS" and "popos" are pop, an unknown one stays itself when
// it is a plain name, else ""
function id(raw) {
    const s = String(raw ?? "").trim().toLowerCase();
    return same[s] ?? (/^[a-z0-9][a-z0-9._-]*$/.test(s) ? s : "");
}

// The system a text names, "" for none
function named(text) {
    const w = words(text);
    const hit = w === "" ? undefined : known.find(k => k[1].test(w));
    return hit ? hit[0] : "";
}

// os-release's text: { id, like, logo }, each "" when the file does not say
function release(text) {
    const out = { "id": "", "like": [], "logo": "" };
    for (const line of String(text ?? "").split("\n")) {
        const m = /^\s*(ID|ID_LIKE|LOGO)\s*=\s*(.*?)\s*$/.exec(line);
        if (!m)
            continue;
        const v = m[2].replace(/^(["'])(.*)\1$/, "$2");
        if (m[1] === "ID")
            out.id = id(v);
        else if (m[1] === "ID_LIKE")
            out.like = v.split(/\s+/).map(id).filter(x => x !== "");
        else if (/^[\w.+-]+$/.test(v))
            out.logo = v;
    }
    return out;
}

// The system an image holds, from what could be read of it: a file inside it (.disk/info,
// os-release: an ID= line wins over its words), then its volume label, then its file's name
function detect(found) {
    const inside = String(found?.inside ?? "");
    const said = release(inside).id;
    return (said !== "" && known.some(k => k[0] === said) ? said : "") || named(inside) || named(found?.label) || named(base(found?.name));
}

// A path's last name without its extension: "Downloads" in a path must not name the system
function base(path) {
    const s = String(path ?? "");
    return s.slice(s.lastIndexOf("/") + 1).replace(/\.(iso|img)$/i, "");
}

// The icon names to look a system up under, the likeliest first; logo is os-release's LOGO= and
// like its ID_LIKE, both known for the running system only
function icons(os, logo, like) {
    const out = logo ? [logo] : [];
    for (const one of [id(os)].concat(like || []).filter(x => x !== ""))
        for (const n of [one].concat(drawn[one] || []))
            out.push("distributor-logo-" + n, n + "-logo", n + "-logo-icon", n);
    return out.filter((n, i) => out.indexOf(n) === i);
}

// --- the commands ---------------------------------------------------------------------------

// When the file last changed: its results are kept under its path and this
function stamp(path) {
    return ["stat", "-L", "-c", "%Y", "--", path];
}

function key(path, stdout) {
    const t = String(stdout ?? "").trim();
    return /^\d+$/.test(t) ? path + "\n" + t : "";
}

// The volume label, by whichever of these is installed (tried in turn); the image is never mounted
function labels(path) {
    return [["blkid", "-o", "value", "-s", "LABEL", "--", path], ["/usr/sbin/blkid", "-o", "value", "-s", "LABEL", "--", path], ["isoinfo", "-d", "-i", path], ["file", "-b", "--", path]];
}

// What each of them prints, down to the label: blkid the label alone, isoinfo a "Volume id:"
// line, file the label between quotes
function label(tool, stdout) {
    const s = String(stdout ?? "");
    const m = tool === "isoinfo" ? /^Volume id:\s*(.*)$/m.exec(s) : tool === "file" ? /ISO 9660[^']*'([^']*)'/.exec(s) : /^(.*)$/m.exec(s);
    return m ? m[1].trim() : "";
}

// The files of an image that name its system, printed to stdout by whichever tool is installed
const telling = [".disk/info", "etc/os-release", ".pve-cd-id.txt", "arch/version"];

function insides(path) {
    return [["7z", "e", "-so", "-bd", "-bso0", "-bsp0", "--", path].concat(telling), ["bsdtar", "-xOf", path].concat(telling), ["isoinfo", "-R", "-x", "/.disk/info", "-i", path]];
}

// --- the mark ---------------------------------------------------------------------------------

// A logo's pixels (RGBA bytes, w wide) as a one-colour mark: the alpha of each pixel, 0..255.
// A flat logo keeps its own alpha. A glyph on a plate (the round or square ground most themes
// draw under a logo) loses the plate, since the face gives it a shape of its own; a logo with
// white or black details has them cut out of it; any other second tone stays, as a second strength.
function mark(px, w) {
    const n = Math.floor(px.length / 4), h = n / w, lum = new Array(n), out = new Array(n);
    let lo = 1, hi = 0, mass = 0, x0 = w, x1 = -1, y0 = h, y1 = -1;
    for (let i = 0; i < n; i++) {
        const a = px[i * 4 + 3];
        const l = lum[i] = (0.2126 * px[i * 4] + 0.7152 * px[i * 4 + 1] + 0.0722 * px[i * 4 + 2]) / 255;
        // An edge pixel's colour is a blend, a glow is no part of the logo: only solid ones are counted
        if (a < 128)
            continue;
        const x = i % w, y = (i - x) / w;
        mass += a;
        lo = Math.min(lo, l);
        hi = Math.max(hi, l);
        x0 = Math.min(x0, x);
        x1 = Math.max(x1, x);
        y0 = Math.min(y0, y);
        y1 = Math.max(y1, y);
    }
    const range = hi - lo;
    if (range < 0.25) {
        for (let i = 0; i < n; i++)
            out[i] = px[i * 4 + 3];
        return out;
    }
    // dark: how much of the logo is its dark tone; rim: the same for its outermost pixels
    let dark = 0, rim = 0, rims = 0;
    for (let i = 0; i < n; i++) {
        let t = Math.min(1, Math.max(0, ((hi - lum[i]) / range - 0.2) / 0.6));
        t = t * t * (3 - 2 * t);
        out[i] = t;
        if (px[i * 4 + 3] < 128)
            continue;
        dark += px[i * 4 + 3] * t;
        const x = i % w, y = (i - x) / w;
        if (x === x0 || x === x1 || y === y0 || y === y1) {
            rim += t;
            rims++;
        }
    }
    // A logo that fills its box as a disc or a square does stands on a plate, whose tone is the
    // one at its rim: the other tone is the logo. With no plate, the main tone is the logo.
    const plate = mass / 255 >= 0.6 * (x1 - x0 + 1) * (y1 - y0 + 1);
    const light = plate ? rim >= rims / 2 : dark < mass - dark;
    // Cut clean out when it is a plate or plain white or black, else kept as a second strength
    const least = plate || (light ? lo < 0.15 : hi > 0.85) ? 0 : 0.4;
    for (let i = 0; i < n; i++)
        out[i] = Math.round(px[i * 4 + 3] * (least + (1 - least) * (light ? 1 - out[i] : out[i])));
    return out;
}
