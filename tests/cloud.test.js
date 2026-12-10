// core/Cloud.js: rclone's remotes and features read from sample output, the upload and link
// commands, the safe name under Shelf/, the tile's choices, the link check and the failure
// sentences. rclone is never run: every output below is written by hand, the URLs made up.
// Run from the plugin root: gjs tests/cloud.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Cloud = load("Cloud.js");

// --- listremotes ------------------------------------------------------------------
eq("listing", Cloud.listing(), ["rclone", "listremotes"]);
eq("one remote per line", Cloud.remotes("gdrive:\nproton:\nmy box:\n"), ["gdrive", "proton", "my box"]);
eq("nothing set up", [Cloud.remotes(""), Cloud.remotes("\n")], [[], []]);
eq("a name rclone would refuse is no remote", Cloud.remotes("-x:\na:b:\nok:\n"), ["ok"]);

// --- backend features -------------------------------------------------------------
const gdrive = JSON.stringify({ "Name": "gdrive", "Root": "", "String": "Google drive root ''", "Precision": 1000000,
                                "Hashes": ["md5", "sha1", "sha256"], "Features": { "About": true, "Copy": true, "PublicLink": true, "Purge": true } }, null, "\t");
const proton = JSON.stringify({ "Name": "proton", "Root": "", "Features": { "About": true, "PublicLink": false } }, null, "\t");
eq("features command", Cloud.features("gdrive"), ["rclone", "backend", "features", "gdrive:"]);
eq("PublicLink true, false, absent", [Cloud.canLink(gdrive), Cloud.canLink(proton), Cloud.canLink('{"Name":"x"}')], [true, false, false]);
eq("no JSON, no link", [Cloud.canLink(""), Cloud.canLink("null"), Cloud.canLink("2026/11/29 ERROR : didn't find section in config file"),
                        Cloud.canLink('{"Features":{"PublicLink":"yes"}}')], [false, false, false, false]);

// --- names under Shelf/ -----------------------------------------------------------
eq("a path gives its last part", [Cloud.fileName("/c/job/photo.webp"), Cloud.fileName("a/b.txt")], ["photo.webp", "b.txt"]);
eq("no climbing out of Shelf/", [Cloud.fileName("../../etc/passwd"), Cloud.fileName(".."), Cloud.fileName("."), Cloud.fileName("a/..")],
   ["passwd", "file", "file", "file"]);
eq("no leading dash or space", [Cloud.fileName("-rf"), Cloud.fileName("--x.png"), Cloud.fileName(" - a.txt ")], ["rf", "x.png", "a.txt"]);
eq("nothing left is 'file'", [Cloud.fileName(""), Cloud.fileName(undefined), Cloud.fileName("/"), Cloud.fileName("---")], ["file", "file", "file", "file"]);
eq("a hidden name and inner dashes stay", [Cloud.fileName(".bashrc"), Cloud.fileName("my-file - copy.pdf")], [".bashrc", "my-file - copy.pdf"]);

// --- commands ---------------------------------------------------------------------
eq("upload into Shelf/ with JSON stats", Cloud.upload("/c/job/photo.webp", "gdrive", "photo.webp"),
   ["rclone", "copyto", "/c/job/photo.webp", "gdrive:Shelf/photo.webp", "--checksum", "--error-on-no-transfer", "--use-json-log", "--stats", "1s", "--stats-log-level", "NOTICE"]);
eq("the upload's names are made safe", [Cloud.upload("-x", "r", "../-x")[2], Cloud.upload("/h/a", "r", "a/..")[3]], ["./-x", "r:Shelf/file"]);
eq("link", [Cloud.link("gdrive", "photo.webp"), Cloud.link("gdrive", "/c/job/../.."), Cloud.link("gdrive", "-o")],
   [["rclone", "link", "gdrive:Shelf/photo.webp"], ["rclone", "link", "gdrive:Shelf/file"], ["rclone", "link", "gdrive:Shelf/o"]]);
eq("a folder chosen in the places takes Shelf/'s place, the root too", [Cloud.upload("/h/a.pdf", "Proton", "a.pdf", "Documents/Factures")[3], Cloud.upload("/h/a.pdf", "Proton", "../a.pdf", "")[3], Cloud.upload("/h/a.pdf", "Proton", "a.pdf", "Documents").slice(4, 6)], ["Proton:Documents/Factures/a.pdf", "Proton:a.pdf", ["--checksum", "--error-on-no-transfer"]]);
eq("every command is an array of strings", [Cloud.listing(), Cloud.features("a"), Cloud.upload("/a", "a", "a"), Cloud.link("a", "a"), Cloud.setup("foot")]
   .every(v => Array.isArray(v) && v.every(s => typeof s === "string")), true);

// --- the link ---------------------------------------------------------------------
eq("one URL is the link", [Cloud.linkOf("https://drive.example/file/d/abc/view?usp=sharing\n"), Cloud.linkOf("http://box.example/s/1")],
   ["https://drive.example/file/d/abc/view?usp=sharing", "http://box.example/s/1"]);
eq("anything else is none", [Cloud.linkOf(""), Cloud.linkOf("not a link"), Cloud.linkOf("https://a.example\nhttps://b.example"), Cloud.linkOf("file:///etc/passwd")],
   ["", "", "", ""]);

// --- the tile's choices -----------------------------------------------------------
eq("send for every remote, send and share only with PublicLink", Cloud.choices(["gdrive", "proton"], { "gdrive": true }), [
    { "id": "gdrive:send", "remote": "gdrive", "share": false, "label": "Send to %1" },
    { "id": "gdrive:share", "remote": "gdrive", "share": true, "label": "Send to %1 and share" },
    { "id": "proton:send", "remote": "proton", "share": false, "label": "Send to %1" }]);
eq("no remote, no choice", Cloud.choices([], {}), []);
eq("share by default puts each remote's share first", Cloud.choices(["gdrive", "proton"], { "gdrive": true }, true).map(c => c.id), ["gdrive:share", "gdrive:send", "proton:send"]);

// --- failures ---------------------------------------------------------------------
eq("rclone that cannot start is no rclone, whatever the step", ["remote", "upload", "link"].map(s => [Cloud.failure(s, 127), Cloud.failure(s, -1)]),
   [[Cloud.errors.rclone, Cloud.errors.rclone], [Cloud.errors.rclone, Cloud.errors.rclone], [Cloud.errors.rclone, Cloud.errors.rclone]]);
eq("other codes name the step", [Cloud.failure("remote", 0), Cloud.failure("upload", 1), Cloud.failure("link", 0)],
   [Cloud.errors.remote, Cloud.errors.upload, Cloud.errors.link]);
eq("an upload that sent nothing found the same file there already", [Cloud.already(9), Cloud.already(0), Cloud.already(1)], [true, false, false]);
eq("an rcd job done with no transfer found it there too; one that failed or sent did not", [Cloud.already(0, { "transfers": 0 }), Cloud.already(0, { "transfers": 1 }), Cloud.already(1, { "transfers": 0 }), Cloud.already(0, null)], [true, false, false, false]);
eq("a send to Proton as an rcd job: checked by checksum, into Shelf/ or the folder chosen", [Cloud.uploadAsk("/c/job/a b.pdf", "Proton", "a b.pdf"), Cloud.uploadAsk("/h/a.pdf", "Proton", "../-a.pdf", "Documents")[1].dstRemote, Cloud.uploadAsk("/h/a.pdf", "Proton", "a.pdf", "")[1].dstRemote],
   [["operations/copyfile", { "srcFs": "/c/job", "srcRemote": "a b.pdf", "dstFs": "Proton:", "dstRemote": "Shelf/a b.pdf", "_config": { "CheckSum": true } }, 30], "Documents/a.pdf", "a.pdf"]);
eq("a folder goes whole, its name made safe", [Cloud.upload("/h/GSI", "Proton", "../-GSI", "CPNV", true).slice(1, 5), Cloud.uploadAsk("/h/GSI", "Proton", "GSI", undefined, true)[1].dstFs], [["copy", "/h/GSI", "Proton:CPNV/GSI", "--create-empty-src-dirs"], "Proton:Shelf/GSI"]);
eq("there or not: lsjson --stat, operations/stat, or cannot tell", [Cloud.found(0, "{\"Path\":\"GSI\",\"IsDir\":true}"), Cloud.found(3, ""), Cloud.found(4, ""), Cloud.found(0, "{\"item\":null}"), Cloud.found(0, "{\"item\":{\"IsDir\":true}}"), Cloud.found(1, ""), Cloud.found(0, "nope")], [true, false, false, false, true, null, null]);
eq("rclone's own words: the last ERROR of the JSON log", Cloud.reason(["{\"level\":\"notice\",\"msg\":\"Transferred\"}", "{\"level\":\"error\",\"msg\":\"first\"}", "{\"level\":\"error\",\"msg\":\"Failed to copy: 422 Unprocessable\"}"].join("\n")), "Failed to copy: 422 Unprocessable");
eq("a plain ERROR line, an rcd job's error, nothing to say", [Cloud.reason("2026/12/10 ERROR : GSI: directory not found"), Cloud.reason("object not found\n", true), Cloud.reason("not an error"), Cloud.reason("")], ["GSI: directory not found", "object not found", "", ""]);
eq("tokens never reach the tooltip", [Cloud.reason("{\"level\":\"error\",\"msg\":\"refresh failed: access_token=abc.def refresh_token: \\\"xyz\\\" Bearer eyJhbGciOi\"}"), Cloud.reason("ERROR : session aGVsbG8gd29ybGQgdGhpcyBpcyBhIHNlY3JldCB0b2tlbg expired")], ["refresh failed: access_token=… refresh_token: \"…\" Bearer …", "session … expired"]);
eq("rclone's fatal failures are CRITICAL: kept too, their tokens cut", [Cloud.reason("{\"level\":\"critical\",\"msg\":\"Source doesn't exist or is a directory and destination is a file\"}\n"), Cloud.reason("2026/12/10 03:42:11 CRITICAL: Failed to create file system for \"x:\": token=abc expired")], ["Source doesn't exist or is a directory and destination is a file", "Failed to create file system for \"x:\": token=… expired"]);
eq("no job for a source that is not an absolute path", [Cloud.uploadAsk("rel/a", "Proton", "a"), Cloud.uploadAsk("/h/", "Proton", "a")], [null, null]);
eq("each failure is one plain sentence", Object.values(Cloud.errors).filter(s => !/^[\w][^\n]*\.$/.test(s)), []);

// --- setting up -------------------------------------------------------------------
eq("rclone config in the user's terminal, xterm when none", [Cloud.setup("alacritty"), Cloud.setup("")],
   [["alacritty", "-e", "rclone", "config"], ["xterm", "-e", "rclone", "config"]]);

done();
