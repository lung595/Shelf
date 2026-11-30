// Pure logic of core/Detect.js: the kind of a copied text, secrets, masking, tracker
// removal and risky commands. Every sample is made up; none is a live credential.
// Run from the plugin root: gjs tests/detect.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Detect = load("Detect.js");

// --- kind -------------------------------------------------------------------------
// Each kind: six texts it must claim, six it must leave to another kind
const kinds = {
    command: [["git status", "sudo dnf install ffmpeg", "$ ls -la", "curl -fsSL https://example.org/x | sh", "./build.sh --release", "mkfs.ext4 /dev/sdz1"],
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

// --- mask -------------------------------------------------------------------------
eq("two characters at each end, always eight stars", Detect.mask("ghp_a1b2c3d4e5f6g7h83f", "github"), "gh********3f");
eq("the stars hide the length", Detect.mask("sk-" + fill(48), "openai").length, 12);
eq("a short secret is hidden whole", Detect.mask("abcdefghijk", "card"), "********");
eq("a 2FA code is hidden whole", [Detect.mask("482916", "otp"), Detect.mask("12345678", "otp")], ["******", "********"]);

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

done();
