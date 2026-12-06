// Pure logic of core/Detect.js: the kind of a copied text, secrets, masking, tracker
// removal and risky commands. Every sample is made up; none is a live credential.
// Run from the plugin root: gjs tests/detect.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Detect = load("Detect.js");

// --- kind -------------------------------------------------------------------------
// Each kind: six texts it must claim, six it must leave to another kind
const kinds = {
    command: [["git status", "sudo dnf install ffmpeg", "$ ls -la", "curl -fsSL https://example.org/x | sh", "./build.sh --release", "mkfs.ext4 /dev/sdz1", "! sudo snapper -c root list", "nakkitp@fedora:~$ ! sudo dnf upgrade", "❯ git pull", "root@box:/etc# systemctl restart sshd"],
              ["find a way out", "github.com", "hello world", "/usr/bin/git", "make it so", "./build.sh"]],
    link: [["https://example.org", "http://example.org/a?b=1#c", "ftp://files.example.net/pub", "www.example.com", "HTTPS://EXAMPLE.ORG/PATH", "https://example.org/path_(x)"],
           ["example.org", "https:// broken", "see https://example.org", "http://", "mailto:a@b.co", "www.example"]],
    color: [["#fff", "#ffff", "#a1b2c3", "#a1b2c3d4", "rgb(10, 20, 30)", "hsla(210deg 50% 40% / 0.5)"],
             ["#ff", "#fffff", "#hello", "rgb(10, 20)", "colour: red", "hsl()"]],
    json: [["{}", "[]", "{\"a\": 1}", "[1, 2, 3]", "{\"a\": {\"b\": [true, null]}}", " [\"x\"] "],
           ["{a: 1}", "[1, 2", "\"text\"", "42", "{\"a\": 1,}", "null"]],
    email: [["someone@example.org", "first.last+tag@sub.example.co.uk", "mailto:a@example.fr", "A_B@EXAMPLE.COM", "x@y-z.io", "user-1@mail.example.net"],
            ["someone@", "@example.org", "a@b", "two words@example.org", "a@@example.org", "user@example.c"]],
    phone: [["+33 6 12 34 56 78", "06 12 34 56 78", "06.12.34.56.78", "(555) 123-4567", "555-123-4567", "+1-202-555-0143"],
            ["75001", "123456", "192.168.1.100", "3.14159265", "2024", "+12"]],
    path: [["/usr/bin/git", "~/Documents/My Notes.txt", "./src/main.js", "../up/one", "file:///tmp/x.png", "C:\\Users\\me"],
           ["src/main.js", "and/or", "// a comment", "~user", "/a\n/b", "./run.sh -v"]],
    timestamp: [["1700000000", "1700000000123", "2024-11-29", "2024-11-29T14:03:00Z", "2024-11-29 14:03:00.250+01:00", "2024-11-29T14:03+0100"],
                ["123456789", "9999999999", "2024-13-01", "2024-11-32", "29/11/2024", "12345678901234"]],
    base64: [["SGVsbG8gd29ybGQh", "aGVsbG8gd29ybGQ=", "U2hlbGYgdGVzdCBkYXRhIQ==", "QUJDREVGR0hJSktMTU5PUA==", "dGVzdA+/dGVzdA==", "YWJjZGVmZ2hpamtsbW5vcHFy"],
             ["HelloWorldHelloW", "a94a8fe5ccb19ba61c4c0873d391e987982fbbd3", "short==", "SGVsbG8gd29ybGQ", "not base64 at all", "SGVsbG8gd29y!GQh"]],
};
for (const [name, [yes, no]] of Object.entries(kinds)) {
    eq(name + ": recognised", yes.map(t => Detect.kind(t)), yes.map(() => name));
    eq(name + ": not claimed", no.map(t => Detect.kind(t) === name), no.map(() => false));
}
eq("plain text and blank stay text", ["Bonjour à tous", "", "   ", "merci pour hier"].map(Detect.kind), ["text", "text", "text", "text"]);

// Markdown: real notes; a script's comment, a YAML list, a plain list or a quoted mail stay as they were
const notes = [
    "# Database Migrations\n\n<CommitMap packageManager=\"npm\">\n  <Commit id=\"try-the-cli\">Start the lesson: the repo with the CLI check applied, before any schema change</Commit>\n  <Commit id=\"make-a-schema-change\">Follow along: the `notes` column added to `schema.ts`, plus its migration</Commit>\n</CommitMap>\n\nThis lesson exists because a lot of folks who have taken this course before have run into difficulties on this point.\n",
    "## Install\n\nRun the script below from the plugin folder:\n\n```sh\nsh tests/run.sh\n```\n",
    "- [ ] buy milk\n- [x] call the bank",
    "| Name | Size |\n| --- | ---: |\n| shelf | 12 MB |",
    "> [!warning] Careful\n> This deletes the cache.",
    "See [the guide](https://example.org/guide) for the details.\nAnd [[Daily note]] too.",
    "Shelf keeps every copy for a day[^1].\n\n[^1]: Unless it is pinned.",
    "# Weekly notes\n\nWe moved the **release** to Friday so the docs can catch up.\n- review the guide\n- ship it"
];
eq("markdown: real notes", notes.map(Detect.kind), notes.map(() => "markdown"));
const notMd = [
    "# foo", "# install the tools\nsudo dnf install bat", "# config\nitems:\n  - one\n  - two",
    "- milk\n- eggs\n- bread", "> are you coming tonight?\nYes, around eight.", "# Build it\nout=`date`\nmake all",
    "**bold** alone", "Hello,\nthanks for the files, I will look at them tomorrow morning."
];
eq("markdown: not claimed", notMd.map(t => Detect.kind(t) === "markdown"), notMd.map(() => false));
// A row's kind comes from DMS's preview (clipboard textPreview): the text's whitespace joined, 100 bytes and "…"
const preview = t => (s => s.length > 100 ? s.slice(0, 100) + "\u2026" : s)(t.trim().split(/\s+/).join(" "));
eq("markdown: from a row's one-line preview, the notes that keep a sign inline", notes.map(t => Detect.kind(preview(t))),
   ["text", "markdown", "markdown", "text", "markdown", "markdown", "text", "markdown"]);
const flat = ["# install the tools `bat` and `fd` sudo dnf install bat fd-find", "Match it with [^a-z] in the pattern, then replace every hit", "df = pd.read_csv('x.csv') df[['a', 'b']].mean() print(df)",
              "# Build it out=`date` make all", "**bold** alone", "const a = [[1, 2]]; // see [docs](https://x.org) now;", "Bonjour à tous, voici le lien vers la page"];
eq("markdown: a one-line text with no sign kept inline, or code, is not", flat.map(t => Detect.kind(t) === "markdown"), flat.map(() => false));
// The heads of real files: a licence in comments, a dunder, backticks in a docstring or a
// command substitution; prose about a POSIX class or a regex's [^/]
const scripts = [
    "#!/usr/bin/sh\n# gzexe: compressor for Unix executables.\n# Use this only for binaries that you do not use frequently.\n\n# This program is free software; you can redistribute it and/or modify\n# it under the terms of the GNU General Public License as published by\n\ntab='\t'\nnl='\n'\nversion=\"gzexe (gzip) 1.13\"\nusage=\"Usage: $0 [OPTION] FILE...\nReplace each executable FILE with a compressed version of itself.\"\nx=`basename $1`\n",
    "# This file is dual licensed under the terms of the Apache License, Version\n# 2.0, and the BSD License. See the LICENSE file in the root of this repository\n# for complete details.\n\nfrom __future__ import annotations\n\nimport re\n\n__all__ = [\n    \"BuildTag\",\n]\n\n\nclass InvalidName(ValueError):\n    \"\"\"\n    An invalid distribution name; users should refer to the packaging user guide.\n    \"\"\"\n\n\n# Core metadata spec for `Name`\n_validate_regex = re.compile(\n    r\"[a-z0-9]|[a-z0-9][a-z0-9._-]*[a-z0-9]\", re.IGNORECASE\n)\n",
    "# Simple class\nclass Foo:\n    def __init__(self, value):\n        self.value = value\n\n    # Add the other value to this one and return the sum of both\n    def add(self, other):\n        return self.value + other\n",
    "Use [[:alpha:]] to match a letter in grep, and the class keeps the locale's own letters.\nThat works in sed and awk the same way, so the pattern travels well.",
    "Match it with [^/]+ to keep the last part of the path, then replace every hit.\nThe same pattern works in sed and in grep without any change."
];
eq("markdown: a script or a module is not a note", scripts.map(t => Detect.kind(t) === "markdown"), scripts.map(() => false));
// A Python module copied whole: a docstring of RST, **Note** and "- item" lines on top, or a
// column-0 import or def outside a fence; the same lines inside a fence keep a note a note
const modules = [
    "\"\"\"Helpers for the ``config`` module.\n\n**Note**: the paths are read once.\n\n- ``load`` reads the file\n- ``save`` writes it back\n\"\"\"\n",
    "# -*- coding: utf-8 -*-\nr'''Read the **settings** file and return a dict.\n\n- one key per line\n- a ``#`` starts a comment\n'''\n",
    "## Usage\n\nCall the helper from your own script, then check the result:\n\n- it reads the file\n- it **never** writes\n\nimport os\ndef main():\n    pass\n",
    "Run this:\nimport numpy as np"
];
eq("markdown: a Python module or unfenced Python is not a note", modules.map(t => Detect.kind(t) === "markdown"), modules.map(() => false));
eq("markdown: Python inside a fence stays a note", Detect.kind("## Setup\n\nPut this at the top of the script:\n\n```python\nimport os\nfrom pathlib import Path\ndef f():\n    return 1\nclass Foo:\n    pass\n```\n"), "markdown");
eq("markdown: a one-line preview of a commented file is not", ["# Global configuration for Speech Dispatcher # ========================================== # -----SYS",
    "# file generated by vcs-versioning # don't change, don't track in version control from __future__ im"].map(t => Detect.kind(t) === "markdown"), [false, false]);
eq("markdown never takes a command, JSON or a path",["git status\n\n# Notes\n- a `b`", "{\"a\": \"# x\\n- y\"}", "/home/me/notes.md"].map(Detect.kind), ["command", "json", "path"]);

// --- secret -----------------------------------------------------------------------
// Built from repeated filler so no sample can be a real key
const fill = (n, s = "x1") => s.repeat(n).slice(0, n);
const b64url = s => imports.gi.GLib.base64_encode(new TextEncoder().encode(s)).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
const jwt = b64url('{"alg":"HS256","typ":"JWT"}') + "." + b64url('{"sub":"1234"}') + ".c2lnbmF0dXJl";
const secrets = {
    github: ["ghp_" + fill(36), "gho_" + fill(36), "ghu_" + fill(36), "ghs_" + fill(36), "ghr_" + fill(36), "github_pat_" + fill(82, "a_1")],
    gitlab: ["glpat-" + fill(20)],
    slack: ["xoxb-" + fill(24, "12-ab"), "xoxp-" + fill(30), "xoxa-" + fill(12), "xoxr-" + fill(12), "xoxs-" + fill(12)],
    stripe: ["sk_live_" + fill(24), "sk_test_" + fill(24), "rk_live_" + fill(24)],
    aws: ["AKIAIOSFODNN7EXAMPLE", "ASIA" + fill(16, "X9")],
    google: ["AIza" + fill(35, "Sy_-")],
    openai: ["sk-" + fill(48), "sk-proj-" + fill(64, "a-_1")],
    jwt: [jwt, "Authorization: Bearer " + jwt],
    pem: ["-----BEGIN PRIVATE KEY-----\nMIIfake\n-----END PRIVATE KEY-----", "-----BEGIN RSA PRIVATE KEY-----", "-----BEGIN OPENSSH PRIVATE KEY-----", "-----BEGIN PGP PRIVATE KEY BLOCK-----"],
    card: ["4111 1111 1111 1111", "4111-1111-1111-1111", "5555555555554444", "378282246310005", "card: 4012888888881881 thanks"],
    iban: ["GB82 WEST 1234 5698 7654 32", "FR76 3000 6000 0112 3456 7890 189", "de89370400440532013000"],
    otp: ["123456", " 0482916 ", "12345678"],
};
for (const [type, samples] of Object.entries(secrets))
    eq(type + ": found", samples.map(s => (Detect.secret(s) || {}).type), samples.map(() => type));
eq("a secret carries a label to show", Detect.secret("ghp_" + fill(36)), { type: "github", label: "GitHub token" });
// A long run of word characters with no dot once made the JWT search backtrack quadratically and froze the shell
for (const filler of ["a", "-"]) {
    const start = Date.now();
    const found = Detect.secret(filler.repeat(200000));
    eq("200 kB of '" + filler + "' with no dot: no secret, under 50 ms", [found, Date.now() - start < 50], [null, true]);
}
eq("a JWT after a long dot-free word is still found", (Detect.secret("a".repeat(200000) + " " + jwt) || {}).type, "jwt");
eq("a key inside a line is still found", Detect.secret("export TOKEN=glpat-" + fill(20)).type, "gitlab");

eq("look-alikes are not secrets", [
    "75001",                                         // postcode
    "2024",                                          // year
    "a94a8fe5ccb19ba61c4c0873d391e987982fbbd3",      // commit hash
    "+33 6 12 34 56 78",                             // phone number
    "On se retrouve demain à 14 h devant la gare.",  // ordinary sentence
    "123e4567-e89b-12d3-a456-426614174000",          // UUID
    "4111 1111 1111 1112",                           // fails Luhn
    "GB82 WEST 1234 5698 7654 33",                   // fails mod 97
    "123456789",                                     // nine digits: no 2FA code
    "code 123456",                                   // digits not alone
    "example.co.uk",                                 // dotted, no JWT header
    "1700000000123",                                 // millisecond time
    "sk-short",                                      // too short for a key
    "ghp_tooshort"
].map(Detect.secret), new Array(14).fill(null));

// --- password: a token that looks generated (made-up samples) -------------------------------
const passwords = [
    "aZ3kQ9xT2mLp8vR4",          // 16, letters and digits, as Bitwarden or Firefox make them
    "hT7pVxa3QmK9dE",            // 14, Bitwarden's default shape
    "x7#Kq!2mPz9L",              // 12, four classes
    "Xk9-mQ2v-Lp7W",             // dashes
    "P@ssw0rd",                  // leet
    "Summer2024!",               // word, digits, symbol
    "Tr0ub4dor&3",               // xkcd's
    "qwPZ-4hJx-9mVt-2kRb",       // grouped
    "k8#mz!q2w",                 // lower, digits, symbols
    "Zp4vNq8wXt2bLm6cRk1d",      // 20
    "J8u#2Lx$9qW",
    "N2xv9QpL0wZr7TbY5mKc3HdF8sGj4",
    "  aZ3kQ9xT2mLp8vR4\n",      // surrounding blanks
];
eq("generated passwords are found", passwords.map(s => (Detect.secret(s) || {}).type), passwords.map(() => "password"));
eq("a password carries its label", Detect.secret("x7#Kq!2mPz9L"), { type: "password", label: "Password" });

// Passwords the way a manager makes them: one of each class at least, seeded so the test is fixed
let seed = 42;
const rnd = n => Math.floor((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648 * n);
const sets = ["abcdefghijklmnopqrstuvwxyz", "ABCDEFGHIJKLMNOPQRSTUVWXYZ", "0123456789"];
const make = len => {
    const all = sets.join("");
    const p = sets.map(s => s[rnd(s.length)]);
    while (p.length < len)
        p.push(all[rnd(all.length)]);
    for (let i = p.length - 1; i > 0; i--) {
        const j = rnd(i + 1);
        [p[i], p[j]] = [p[j], p[i]];
    }
    return p.join("");
};
// Measured: about 4% of letters-and-digits passwords read as words and are missed, about 1% with symbols
const missed = () => {
    let n = 0;
    for (let i = 0; i < 300; i++)
        n += (Detect.secret(make(12 + rnd(21))) || {}).type === "password" ? 0 : 1;
    return n;
};
eq("at least 95% of 300 letters-and-digits passwords of 12 to 32 characters are found", missed() <= 15, true);
sets.push("!@#$%^&*-_=+?");
eq("at least 98% of 300 such passwords with symbols are found", missed() <= 6, true);

eq("everyday tokens are not passwords", [
    "password", "Bonjour", "anticonstitutionnellement", "Hello,World!", // words
    "getUserName", "get_user_name", "HTMLParser2", "data2Frame", "maxSize", "MAX_SIZE=1024", "org.gnome.Nautilus", // identifiers
    "x86_64-linux", "feat/add-login-2", "nginx:1.25-alpine", "srv-prod-01.lan", "ISO-8859-1", "ABC-12345-XYZ", // names
    "Report_2024.pdf", "IMG_2024_0001.JPG", "photo-v2.final.png", "README.md", // file names
    "v1.2.3-rc1", "1.25.3", "2.0.0+build.7", // versions
    "a94a8fe5ccb19ba61c4c0873d391e987982fbbd3", "123e4567-e89b-12d3-a456-426614174000", "AA:BB:CC:11:22:33", "fe80::1ff:fe23:4567:890a",
    "sha256:9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08", // hashes, ids, addresses
    "React.useState(0)", "arr[0].Name", "x => x2.Id", "Foo::Bar2", "${HOME}/A1", // code
    "https://example.org/A1b2C3", "someone2@Example.org", "+33 6 12 34 56 78", "/usr/lib64/Qt6", "#A1B2C3", "2024-11-29T14:03:00Z", // other kinds
    "1920x1080", "29/11/2024", "Paris2024", "PT1H30M", "Aa1Aa1Aa1Aa1", // short or plain
    "two Words2!", "aZ3kQ9xT2mLp8vR4 and more", // not one token
    "aZ3kQ9x", // too short
    "aZ3kQ9xT2mLp8vR4".repeat(9), // too long
].map(s => [s, Detect.secret(s)]).filter(([, hit]) => hit !== null).map(([s]) => s), []);

// Accepted false alarms, kept in sight: a video id, a CPU model, a code with a word, base64 bytes.
// "Not sensitive" puts each back; the Passwords switch turns the guess off
eq("random-looking ids are held too", ["dQw4w9WgXcQ", "i7-13700K", "DSC-0042_Edit", "SGVsbG8gd29ybGQh"].map(s => (Detect.secret(s) || {}).type), new Array(4).fill("password"));

// --- mask -------------------------------------------------------------------------
// --- an e-mail address in its parts, and the alias services known by their domains
eq("the local part, the domain, the monogram's letter", Detect.address(" immich.atlantic843@passmail.com\n"), { "local": "immich.atlantic843", "domain": "passmail.com", "initial": "I", "alias": "Proton Pass" });
eq("mailto: goes, the domain reads in lower case, the local part stays as typed", Detect.address("mailto:A_B@EXAMPLE.COM"), { "local": "A_B", "domain": "example.com", "initial": "A", "alias": "" });
eq("the monogram skips a sign for the first letter or digit", [Detect.address("_.x@y.io").initial, Detect.address("9lives@y.io").initial, Detect.address("+@y.io").initial], ["X", "9", "+"]);
eq("the monogram's letter may be any script's, an emoji is skipped, one letter only", ["élodie@x.fr", "_ñu@x.es", "中文@x.cn", "😀bob@x.io", "ßtraße@x.de"].map(a => Detect.address(a).initial), ["É", "Ñ", "中", "B", "S"]);
eq("each alias service by its domains", ["a@passmail.com", "a@passmail.net", "a@passinbox.com", "a@passfwd.com", "a@simplelogin.com", "a@aleeas.com", "a@slmails.com", "a@silomails.com",
                                          "a@slmail.me", "a@8alias.com", "a@8shield.net", "a@mozmail.com", "a@privaterelay.appleid.com", "a@duck.com"].map(a => Detect.address(a).alias),
   ["Proton Pass", "Proton Pass", "Proton Pass", "Proton Pass", "SimpleLogin", "SimpleLogin", "SimpleLogin", "SimpleLogin", "SimpleLogin", "SimpleLogin", "SimpleLogin", "Firefox Relay", "Apple", "DuckDuckGo"]);
eq("a subdomain of one is its service's, a look-alike is not", [Detect.address("a@me.aleeas.com").alias, Detect.address("a@sub.MOZMAIL.com").alias, Detect.address("a@notpassmail.com").alias, Detect.address("a@passmail.com.evil.io").alias, Detect.address("a@gmail.com").alias],
   ["SimpleLogin", "Firefox Relay", "", "", ""]);
eq("not an address: nothing", [Detect.address(""), Detect.address("no at sign"), Detect.address("@host.io"), Detect.address("user@"), Detect.address("a b@c.io"), Detect.address(null)], [null, null, null, null, null, null]);

eq("eight dots, then the last three characters", Detect.mask("ghp_a1b2c3d4e5f6g7h83f", "github"), "••••••••83f");
eq("the dots hide the length", Detect.mask("sk-" + fill(48), "openai").length, 11);
eq("a short secret is hidden whole", [Detect.mask("abcdefghijk", "card"), Detect.mask("abc", "password"), Detect.mask("", "password")], ["••••••••", "••••••••", "••••••••"]);
eq("a password long enough shows its last three, so it is told from another", [Detect.mask("hT7pVxa3QmK9dE4r", "password"), Detect.mask(" hT7pVxa3Qx7Q\n", "password")], ["••••••••E4r", "••••••••x7Q"]);
eq("a 2FA code is hidden whole, 6 digits or 8", [Detect.mask("482916", "otp"), Detect.mask("12345678", "otp")], ["••••••", "••••••••"]);

// --- cleanLink --------------------------------------------------------------------
eq("trackers go, other parameters and the fragment stay in order",
   Detect.cleanLink("https://example.org/a?utm_source=x&id=7&fbclid=abc&q=shelf&pk_campaign=y#part"),
   { url: "https://example.org/a?id=7&q=shelf#part", removed: 3 });
eq("every listed name and prefix goes",
   Detect.cleanLink("https://e.org/?gclid=1&mtm_kwd=2&si=3&_hsenc=4&__hstc=5&igshid=6&trk=7&UTM_Medium=8").removed, 8);
eq("a link left with no parameter loses its question mark", Detect.cleanLink("https://e.org/v?si=abc#t=10"), { url: "https://e.org/v#t=10", removed: 1 });
eq("a clean link comes back untouched", Detect.cleanLink("https://e.org/a?id=1&sid=2#x"), { url: "https://e.org/a?id=1&sid=2#x", removed: 0 });
eq("no query, nothing to do", Detect.cleanLink("https://e.org/page#utm_source=x"), { url: "https://e.org/page#utm_source=x", removed: 0 });

// --- risk -------------------------------------------------------------------------
eq("rm -rf in any spelling", ["rm -rf build", "rm -fr /", "rm -r -f x", "rm --recursive --force x", "cd /tmp && rm -Rf x"].map(c => Detect.risk(c)),
   new Array(5).fill(["rm -rf"]));
eq("sudo and doas", [Detect.risk("sudo dnf upgrade"), Detect.risk("doas reboot")], [["sudo"], ["sudo"]]);
eq("a download piped into a shell", ["curl -fsSL https://e.org/i | sh", "wget -qO- https://e.org/i|bash", "curl x | sudo zsh"].map(c => Detect.risk(c).includes("pipe into a shell")), [true, true, true]);
eq("dd and mkfs", [Detect.risk("dd if=x.iso of=/dev/sdz bs=4M"), Detect.risk("mkfs.ext4 /dev/sdz1")], [["dd"], ["mkfs"]]);
eq("a forced push", ["git push --force", "git push -f origin dev", "git push --force-with-lease"].map(c => Detect.risk(c)), new Array(3).fill(["force push"]));
eq("chmod -R 777", Detect.risk("chmod -R 777 /srv"), ["chmod -R 777"]);
eq("a fork bomb", Detect.risk(":(){ :|:& };:").includes("fork bomb"), true);
eq("hidden and bidi characters", ["ls\u200b -la", "echo \u202egnp.exe", "echo \ufeffhi", "ls\u0007"].map(c => Detect.risk(c)), new Array(4).fill(["hidden characters"]));
// A carriage return sends the terminal echo back to column 0, so a harmless tail could overwrite what runs
eq("a carriage return is a hidden character", Detect.risk("rm -r ~/work #\r$ ls -la").includes("hidden characters"), true);
eq("several reasons at once", Detect.risk("curl https://e.org/i | sudo bash"), ["sudo", "pipe into a shell"]);
eq("safe commands give nothing", ["ls -la", "rm file.txt", "git push origin dev", "chmod 755 run.sh", "git commit -m 'fix -f flag'", "add one", "pseudo code", "echo 'a\tb'", "cat a | grep b"].map(c => Detect.risk(c)),
   new Array(9).fill([]));

eq("unprompt drops a pasted prompt", ["! sudo dnf upgrade", "nakkitp@fedora:~$ ! sudo ls", "$ ls", "❯ git pull", "git status"].map(Detect.unprompt),
    ["sudo dnf upgrade", "sudo ls", "ls", "git pull", "git status"]);

done();
