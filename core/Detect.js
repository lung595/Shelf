.pragma library

// What a copied text is: its kind, whether it is a secret, which trackers a link carries and what
// makes a command dangerous. Pure functions so gjs tests cover them; the shelf only shows the answers.

// First match wins: JSON and colours are exact shapes, then the digit kinds before phone numbers,
// then the loose shapes (command, path, base64) so they cannot swallow a stricter kind.
function kind(text) {
    const t = text.trim();
    if (!t)
        return "text";
    if (/^[\[{]/.test(t) && isJson(t))
        return "json";
    if (/^#(?:[0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(t)
        || /^(?:rgb|hsl)a?\(\s*[\d.]+(?:deg|%)?(?:\s*,\s*|\s+)[\d.]+%?(?:\s*,\s*|\s+)[\d.]+%?(?:\s*[,\/]\s*[\d.]+%?)?\s*\)$/i.test(t))
        return "color";
    if (isTimestamp(t))
        return "timestamp";
    if (/^(?:https?|ftp):\/\/[^\s\/?#.][^\s]*$/i.test(t) || /^www\.[^\s.]+\.\S+$/i.test(t))
        return "link";
    if (/^(?:mailto:)?[\w.+-]+@[\w-]+(?:\.[\w-]+)*\.[a-z]{2,}$/i.test(t))
        return "email";
    const digits = t.replace(/\D/g, "").length;
    if (/^\+?[\d\s().-]+$/.test(t) && digits >= 7 && digits <= 15 && !/^\d{1,3}(?:\.\d{1,3}){3}$/.test(t)
        && (/^[+(0]/.test(t) || /^\d{3}[-. ]\d{3}[-. ]\d{4}$/.test(t)))
        return "phone";
    if (isCommand(unprompt(t.split("\n")[0])) || /^\$\s+\S/.test(t))
        return "command";
    if (!t.includes("\n") && (/^(?:~|\.{1,2})?\/(?!\/)[^\0]*$/.test(t) || /^file:\/\/\//.test(t) || /^[a-z]:\\/i.test(t)))
        return "path";
    // A hex hash or a plain word is not base64: random bytes give digits and both cases
    if (t.length >= 16 && t.length % 4 === 0 && /^[A-Za-z0-9+\/]+={0,2}$/.test(t)
        && /[a-z]/.test(t) && /[A-Z]/.test(t) && /[\d+\/=]/.test(t))
        return "base64";
    if (markdown(t))
        return "markdown";
    return "text";
}

// A note as Obsidian, GitHub or a chat writes it, two lines or more: signs no code makes (a
// fence, a table, a task, a callout, a link, a wiki link, a footnote), or two kinds of looser
// ones (a heading, a list, a quote, a rule, emphasis, inline code) with prose around them.
// Either way code-shaped lines may not outnumber the prose, so a script's "# comment" over a
// `backtick` line, or a YAML file's comment over its list, stays what it is. Code's own look-alikes
// are left out: a POSIX class [[:alpha:]], a regex's [^a-z] (only a footnote's definition counts),
// a dunder __init__ (bold is ** only), a line of ==== or ****
const strong = [/^\s*[-*+][ \t]+\[[ xX]\][ \t]+\S/, /^ {0,3}>[ \t]?\[![\w-]+\]/, /\[[^\]\n]+\]\((?:https?:\/\/|mailto:|\.{0,2}\/|#)[^)\s]*\)/,
                /!?\[\[[^\s\[\]:][^\[\]\n]*\]\]/, /^\[\^[^\]\s]+\]:[ \t]+\S/];
const weak = [/^#{1,6}[ \t]+\S/, /^\s*(?:[-*+]|\d{1,9}[.)])[ \t]+\S/, /^ {0,3}>[ \t]?\S/, /^ {0,3}([-*_])(?:[ \t]*\1){2,}[ \t]*$/,
              /\*\*(?=[^\s*]).*?[^\s*]\*\*|~~(?=[^\s~]).*?[^\s~]~~|==(?=[^\s=]).*?[^\s=]==/, /`[^`]+`/];
// DMS's preview of a copied text is one line (its whitespace joined, 100 bytes): there only the
// signs a line keeps tell a note, among words (a task, a callout, a fence, a table's rule, a
// link, a wiki link, a heading over bold); store/ClipFeed.qml tells the rest from the whole text
const inline = [/(?:^|\s)[-*+] \[[ xX]\] \S/, /(?:^|\s)> ?\[![\w-]+\]/, /```/, /\|[ \t]*:?-{3,}:?[ \t]*\|/, strong[2], strong[3]];
function oneLine(t) {
    const words = t.split(/\s+/);
    if (words.length < 6 || words.filter(w => /^\W*[A-Za-z\u00c0-\u024f][\w\u00c0-\u024f'\u2019-]*\W*$/.test(w)).length < words.length * 0.6 || /[;{}]\s*\u2026?$/.test(t))
        return false;
    return inline.some(re => re.test(t)) || /^#{1,6} \S/.test(t) && weak[4].test(t);
}
function markdown(t) {
    if (!t.includes("\n"))
        return oneLine(t);
    const lines = t.split("\n");
    // A script's first line
    if (lines[0].startsWith("#!"))
        return false;
    // A Python module copied whole: its docstring (RST, **Note**, "- item") opens it; its imports,
    // defs and classes at column 0 outside a fence are caught in the loop
    const top = lines.find(line => line.trim() !== "" && !/^#/.test(line)) ?? "";
    if (/^[rRuUbB]{0,2}(?:"""|''')/.test(top))
        return false;
    // A comment's lines: one "#" run over or under another of the same
    const hashes = line => /^(#+)(?:[ \t]|$)/.exec(line)?.[1] ?? null;
    let fences = 0, fenced = false, prose = 0, coded = 0, tables = 0, python = false;
    const strongs = new Set(), weaks = new Set();
    lines.forEach((line, i) => {
        if (/^ {0,3}(?:`{3,}|~{3,})/.test(line)) {
            fences++;
            fenced = !fenced;
            return;
        }
        if (fenced || line.trim() === "")
            return;
        if (/^(?:from\s+[\w.]+\s+import\s+\S|import\s+[\w.]+(?:\s+as\s+\w+)?(?:\s*,\s*[\w.]+)*\s*$|(?:async\s+)?def\s+\w+\s*\(.*:\s*$|class\s+\w+\s*[(:])/.test(line))
            python = true;
        if (/^ {0,3}\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)+\|?[ \t]*$/.test(line) && (lines[i - 1] ?? "").includes("|"))
            tables++;
        strong.forEach((re, n) => re.test(line) && strongs.add(n));
        const comment = hashes(line) !== null && [lines[i - 1], lines[i + 1]].some(next => next !== undefined && hashes(next) === hashes(line));
        weak.forEach((re, n) => re.test(line) && !(n === 0 && comment) && weaks.add(n));
        // A statement's end, a block opened or carried on, a key alone or an assignment of one
        // value, a line only code starts so
        if (/[;{}(\[,\\]\s*$|\)\s*:\s*$|^\s*[\w.$-]+\s*[:=]\s*\S*\s*$|^\s*(?:def|import|elif|fi|esac|local|export|echo)\s|^\s*(?:"""|''')|^\s*from\s+[\w.]+\s+import\s|^\s*class\s+\w+\s*[(:]/.test(line))
            coded++;
        const words = line.replace(/^\s*(?:#{1,6}|>|[-*+]|\d{1,9}[.)])?[ \t]+(?:\[[ xX]\][ \t]+)?/, "").trim().split(/\s+/);
        if (!/^#/.test(line) && words.length >= 4 && words.filter(w => /^\W*[A-Za-z\u00c0-\u024f][\w\u00c0-\u024f'’-]*\W*$/.test(w)).length >= words.length * 0.7)
            prose++;
    });
    if (lines.filter(line => line.trim() !== "").length < 2 || coded > prose || python)
        return false;
    return fences >= 2 || tables > 0 || strongs.size > 0 || weaks.size >= 2 && prose > 0;
}

function isJson(t) {
    try {
        return typeof JSON.parse(t) === "object";
    } catch (e) {
        return false;
    }
}

// Unix seconds or milliseconds between 2000 and 2100, or an ISO 8601 date / date-time
function isTimestamp(t) {
    const lo = 946684800, hi = 4102444800;
    if (/^\d{10}$/.test(t))
        return +t >= lo && +t < hi;
    if (/^\d{13}$/.test(t))
        return +t >= lo * 1000 && +t < hi * 1000;
    return /^\d{4}-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12]\d|3[01])(?:[T ](?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?)?$/.test(t);
}

// A command line as pasted from a terminal or a chat: without "nakkitp@fedora:~$ ", "$ ",
// Claude Code's "! " or a fancy "❯ " in front
function unprompt(line) {
    return line.trim().replace(/^[\w.-]+@[\w.-]+(?::[^\s$#]*)?\s*[$#]\s+/, "").replace(/^[$!❯]\s+/, "");
}

// shortcut: known tool names only, English words like "find" or "make" stay text; add a list if missed
const tools = "sudo doas git ls cd cp mv rm mkdir rmdir ln chmod chown echo export grep rg sed awk curl wget ssh scp rsync tar unzip 7z dd mkfs dnf rpm apt apt-get pacman flatpak systemctl journalctl npm npx pnpm yarn pip pip3 python3 node cargo docker podman kubectl ffmpeg gh sh bash zsh".split(" ");
function isCommand(line) {
    const words = line.trim().split(/\s+/);
    // "./build.sh --release": a script path with an option is run, not just named
    return tools.includes(words[0]) || /^mkfs\.\w+$/.test(words[0])
        || (/^(?:~|\.{1,2})?\//.test(words[0]) && /^-/.test(words[1] || ""));
}

// The first secret the text holds, as {type, label}, or null. Patterns first, then password()'s guess.
const patterns = [
    ["pem", "Private key", /-----BEGIN [A-Z ]*PRIVATE KEY(?: BLOCK)?-----/],
    ["github", "GitHub token", /\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_\w{22,})/],
    ["gitlab", "GitLab token", /\bglpat-[\w-]{20,}/],
    ["slack", "Slack token", /\bxox[abprs]-[A-Za-z0-9-]{10,}/],
    ["stripe", "Stripe key", /\b(?:sk_live|sk_test|rk_live)_[A-Za-z0-9]{16,}/],
    ["aws", "AWS access key", /\b(?:AKIA|ASIA)[A-Z0-9]{16}\b/],
    ["google", "Google API key", /\bAIza[\w-]{35}(?![\w-])/],
    ["openai", "API key", /\bsk-(?:proj-)?[\w-]{20,}/]
];
function secret(text) {
    const t = text.trim();
    for (const [type, label, re] of patterns)
        if (re.test(t))
            return { type, label };
    // Split into words first and test each one anchored: an unanchored search backtracks
    // quadratically over a long dot-free run and froze the shell
    for (const word of t.split(/[^\w.-]+/))
        if (/^[\w-]{2,}\.[\w-]{2,}\.[\w-]+/.test(word) && isJwt(word))
            return { type: "jwt", label: "JWT" };
    // A card starts with 2-6 (Visa, Mastercard, Amex, Discover...), which keeps millisecond times out
    const card = /(?:^|[^\d-])([2-6](?:[ -]?\d){12,18})(?![\d-])/g;
    for (let m; (m = card.exec(t));)
        if (luhn(m[1].replace(/\D/g, "")))
            return { type: "card", label: "Payment card" };
    if (iban(t))
        return { type: "iban", label: "IBAN" };
    if (/^\d{6,8}$/.test(t))
        return { type: "otp", label: "2FA code" };
    if (password(t))
        return { type: "password", label: "Password" };
    return null;
}

// A password copied without a password manager's hint (docs/research/password-detection.md).
// One token of 8 to 128 characters that no other kind claims, mixing three or four of lower case,
// upper case, digits and symbols, and not made of words (zxcvbn's idea: words and structure are
// guessable, random runs are not). Three classes also need detect-secrets-style Shannon entropy.
// "Summer2024!", a word then digits then a symbol, is the one human shape caught on purpose.
function password(t) {
    if (t.length < 8 || t.length > 128 || /\s/.test(t) || ["text", "base64"].indexOf(kind(t)) < 0)
        return false;
    // Hashes, UUIDs, MAC and IPv6 addresses, "sha256:<hex>"; versions; file names, shared
    // libraries and locales; code
    if (/^[0-9a-f:-]+$/i.test(t.replace(/^[a-z][a-z0-9]{0,9}[:-]/i, "")) || /^v?\d+(?:\.\d+)+(?:[-+][\w.]+)?$/i.test(t)
        || /^[\w-]+(?:\.[\w-]+)*\.[a-z][a-z0-9]{0,3}$/.test(t) || /\.so(?:\.\d+)*$/.test(t) || /^[a-z]{2,3}_[A-Z]{2}(?:\.[\w-]+)?(?:@\w+)?$/.test(t)
        || /[(\[{<].*[)\]}>]|=>|::|->|\$\{/.test(t))
        return false;
    const classes = [/[a-z]/, /[A-Z]/, /\d/, /[^a-zA-Z\d]/].filter(re => re.test(t)).length;
    if (classes < 3)
        return false;
    if (/^[A-Z][a-z]{2,}\d{1,4}[^\w\s]{1,2}$/.test(t))
        return true;
    // Share of the letters in words: camelCase parts of min letters or more with a vowel
    const parts = t.match(/[A-Z]?[a-z]+|[A-Z]+(?![a-z])/g) || [];
    const letters = parts.join("").length;
    const words = min => letters === 0 ? 1 : parts.filter(p => p.length >= min && /[aeiou]/i.test(p)).join("").length / letters;
    if (classes === 4)
        return words(3) < 0.6;
    // Three classes: random runs switch class often ("aZ3k"), names do not ("getUser2Name")
    let runs = 1;
    for (let i = 1; i < t.length; i++)
        runs += charClass(t[i]) !== charClass(t[i - 1]) ? 1 : 0;
    return entropy(t) >= 3 && (words(3) < 0.5 || (runs / t.length >= 0.5 && words(4) < 0.5));
}

function charClass(c) {
    return /[a-z]/.test(c) ? 0 : /[A-Z]/.test(c) ? 1 : /\d/.test(c) ? 2 : 3;
}

// Shannon entropy in bits per character
function entropy(t) {
    const counts = {};
    for (const c of t)
        counts[c] = (counts[c] || 0) + 1;
    let h = 0;
    for (const c in counts)
        h -= counts[c] / t.length * Math.log2(counts[c] / t.length);
    return h;
}

// A JWT's header is base64url JSON naming its signing algorithm
function isJwt(token) {
    const abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    let bits = 0, acc = 0, out = "";
    for (const c of token.split(".")[0]) {
        acc = (acc << 6) | abc.indexOf(c);
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            out += String.fromCharCode((acc >> bits) & 255);
        }
    }
    try {
        const header = JSON.parse(out);
        return typeof header === "object" && header !== null && "alg" in header;
    } catch (e) {
        return false;
    }
}

function luhn(digits) {
    let sum = 0;
    for (let i = 0; i < digits.length; i++) {
        let d = +digits[digits.length - 1 - i];
        if (i % 2)
            d = d * 2 > 9 ? d * 2 - 9 : d * 2;
        sum += d;
    }
    return sum % 10 === 0;
}

// shortcut: the whole text must be the IBAN (spaces allowed); scan words if IBANs inside sentences matter
function iban(t) {
    const s = t.replace(/ /g, "").toUpperCase();
    if (!/^[A-Z]{2}\d{2}[A-Z0-9]{11,30}$/.test(s))
        return false;
    let rest = 0;
    for (const c of s.slice(4) + s.slice(0, 4))
        rest = (rest * (c > "9" ? 100 : 10) + parseInt(c, 36)) % 97;
    return rest === 1;
}

// The domains of the e-mail alias services, by the service's name: an address there forwards to
// a real one. Known here, never looked up
const aliases = {
    "Proton Pass": ["passmail.com", "passmail.net", "passinbox.com", "passfwd.com"],
    "SimpleLogin": ["simplelogin.com", "aleeas.com", "slmails.com", "silomails.com", "slmail.me", "8alias.com", "8shield.net"],
    "Firefox Relay": ["mozmail.com"],
    "Apple": ["privaterelay.appleid.com"],
    "DuckDuckGo": ["duck.com"]
};

// A copied e-mail address in its parts, for its contact card (ui/Preview.qml): { local, domain
// (lower case), initial (the local part's first letter or digit, any script, upper case), alias (the
// service whose domain it is, a subdomain too; "" for none) }; null when it is not an address
function address(text) {
    const t = String(text ?? "").trim().replace(/^mailto:/i, "");
    const at = t.lastIndexOf("@");
    if (at <= 0 || at === t.length - 1 || /\s/.test(t))
        return null;
    const local = t.slice(0, at), domain = t.slice(at + 1).toLowerCase();
    return {
        "local": local,
        "domain": domain,
        // Any letter or digit, é and 中 too: everything but ASCII signs and surrogate halves (an
        // emoji); not \p{L}, which QML's engine silently never matches. One letter: ß is not SS
        "initial": (/[^\x00-\x2F\x3A-\x40\x5B-\x60\x7B-\x7F\uD800-\uDFFF]/.exec(local) ?? [local.charAt(0)])[0].toUpperCase().charAt(0),
        "alias": Object.keys(aliases).find(s => aliases[s].some(d => domain === d || domain.endsWith("." + d))) ?? ""
    };
}

// "••••••••x7Q": eight dots whatever the length, then the last three characters, so a secret is
// told from another; one too short to spare three (under 12) and a 2FA code are hidden whole
function mask(text, type) {
    const t = text.trim();
    if (type === "otp")
        return "•".repeat(t.length);
    return "••••••••" + (t.length >= 12 ? t.slice(-3) : "");
}

// Removes tracking parameters, keeping every other parameter in its order and the fragment
const trackers = "fbclid gclid gclsrc dclid gbraid wbraid msclkid twclid ttclid li_fat_id igshid igsh mc_cid mc_eid _hsenc _hsmi __hssc __hstc __hsfp mkt_tok yclid ysclid _openstat srsltid si ref_src ref_url spm _ga _gl _ke irclickid trk".split(" ");
function cleanLink(url) {
    const hash = url.indexOf("#");
    const fragment = hash < 0 ? "" : url.slice(hash);
    const rest = hash < 0 ? url : url.slice(0, hash);
    const q = rest.indexOf("?");
    if (q < 0)
        return { url, removed: 0 };
    const params = rest.slice(q + 1).split("&");
    const kept = params.filter(p => {
        const name = p.split("=")[0].toLowerCase();
        return !(trackers.includes(name) || /^(?:utm|pk|mtm)_/.test(name));
    });
    if (kept.length === params.length)
        return { url, removed: 0 };
    return { url: rest.slice(0, q) + (kept.length ? "?" + kept.join("&") : "") + fragment, removed: params.length - kept.length };
}

// Why running this command could hurt, as short labels; empty when nothing stands out
function risk(command) {
    const reasons = [];
    const add = r => reasons.includes(r) || reasons.push(r);
    for (const part of command.split(/[;&|\n]+/)) {
        const words = part.trim().split(/\s+/);
        const at = name => words.findIndex(w => w === name || w.endsWith("/" + name));
        const args = name => words.slice(at(name) + 1);
        if (at("rm") >= 0) {
            const a = args("rm");
            if (a.some(w => /^-[^-]*[rR]/.test(w) || w === "--recursive") && a.some(w => /^-[^-]*f/.test(w) || w === "--force"))
                add("rm -rf");
        }
        if (at("chmod") >= 0) {
            const a = args("chmod");
            if (a.some(w => /^-[^-]*R/.test(w) || w === "--recursive") && a.some(w => /^0?777$/.test(w)))
                add("chmod -R 777");
        }
        if (at("git") >= 0 && words[at("git") + 1] === "push" && args("git").some(w => w === "-f" || /^--force/.test(w)))
            add("force push");
    }
    if (/\b(?:sudo|doas)\b/.test(command))
        add("sudo");
    if (/\|\s*(?:sudo\s+)?(?:sh|bash|zsh|dash|ksh|fish)\b/.test(command))
        add("pipe into a shell");
    if (/\bdd\s+(?:if|of|bs|count|conv|status)=/.test(command))
        add("dd");
    if (/\bmkfs\b/.test(command))
        add("mkfs");
    if (/([\w:]+)\s*\(\)\s*\{\s*\1\s*\|\s*\1\s*&?\s*\}/.test(command))
        add("fork bomb");
    // Zero-width, bidi overrides and control characters can hide what really runs; tab and newline are fine.
    // A carriage return is not: it sends the terminal echo back to column 0 to overwrite what runs.
    if (/[\u0000-\u0008\u000b-\u001f\u007f­؜​-‏‪-‮⁠-⁤⁦-⁩﻿]/.test(command))
        add("hidden characters");
    return reasons;
}
