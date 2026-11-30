// Pure logic of core/Drag.js: the file URL and the mime map of a row dragged out
// of the shelf. Made-up paths only.
// Run from the plugin root: gjs tests/island-drag.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Drag = load("Drag.js");

// --- pathOf -----------------------------------------------------------------------
eq("a path is its own path", Drag.pathOf("/tmp/a b.png"), "/tmp/a b.png");
eq("a file URL as QML prints it decodes once", Drag.pathOf("file:///tmp/a b%25.png"), "/tmp/a b%.png");
eq("an encoded file URL decodes", Drag.pathOf("file:///tmp/caf%C3%A9.txt"), "/tmp/café.txt");
eq("a lone percent is kept as it is", Drag.pathOf("file:///tmp/100%.png"), "/tmp/100%.png");
eq("a web link has no path", Drag.pathOf("https://example.org/a"), "");
// One helper for the whole plugin: Drag's and Store's gave different paths for the same URL
const Store = load("Store.js");
const urls = ["file://localhost/home/a b.txt", " file:///home/x", "file:///home/100%.txt", "/tmp/a", "https://example.org/a"];
eq("Drag and Store read a URL the same way", urls.map(Drag.pathOf), urls.map(Store.pathOf));
eq("... localhost dropped, spaces trimmed, a lone % kept", urls.map(Store.pathOf), ["/home/a b.txt", "/home/x", "/home/100%.txt", "/tmp/a", ""]);

// --- uri --------------------------------------------------------------------------
eq("each segment is encoded, the slashes stay", Drag.uri("/tmp/a b#1?.png"), "file:///tmp/a%20b%231%3F.png");
eq("accents are encoded", Drag.uri("/tmp/café.txt"), "file:///tmp/caf%C3%A9.txt");
eq("a half-decoded file URL comes out encoded", Drag.uri("file:///tmp/a b%25.png"), "file:///tmp/a%20b%25.png");
eq("an encoded file URL stays the same", Drag.uri("file:///tmp/a%20b.png"), "file:///tmp/a%20b.png");
eq("a web link passes as it is", Drag.uri("https://example.org/a b"), "https://example.org/a b");

// --- mime -------------------------------------------------------------------------
eq("files: CRLF uri-list and the GNOME list, no portal key yet", Drag.mime(["file:///tmp/a", "file:///tmp/b"], ""), {
    "text/uri-list": "file:///tmp/a\r\nfile:///tmp/b\r\n",
    "x-special/gnome-copied-files": "copy\nfile:///tmp/a\nfile:///tmp/b"
});
eq("the portal key rides along when there is one", Drag.mime(["file:///tmp/a"], "k42")["application/vnd.portal.filetransfer"], "k42");
eq("a web link gets no GNOME file list", Object.keys(Drag.mime(["https://example.org/"], "")), ["text/uri-list"]);

// --- text -------------------------------------------------------------------------
eq("a text leaves as its words only", Drag.text("two\nlines", false), { "text/plain": "two\nlines" });
eq("a link also leaves as itself, for an app that opens links", Drag.text(" https://example.org/a\n", true), {
    "text/plain": " https://example.org/a\n",
    "text/uri-list": "https://example.org/a\r\n"
});

// --- picture ----------------------------------------------------------------------
const shot = Drag.picture("data:image/png;base64,iVBORw0KGgo=");
eq("a copied picture leaves as its bytes under its own type", Object.keys(shot ?? {}), ["image/png"]);
eq("every byte, decoded", Array.from(new Uint8Array(shot?.["image/png"] ?? new ArrayBuffer(0))), [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
eq("a thumbnail not read yet gives nothing", Drag.picture(""), null);
eq("a file picture is not a data URL", Drag.picture("file:///tmp/a.png"), null);
eq("only a picture's data", Drag.picture("data:text/plain;base64,aGk="), null);

done();
