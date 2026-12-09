// Pure logic of core/Lyrics.js: LRC and enhanced LRC read into timed lines, the .lrc beside a
// song, LRCLIB's question and answer, the cache's file name. Every song is made up.
// Run from the plugin root: gjs tests/lyrics.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Lyrics = load("Lyrics.js");
const times = text => Lyrics.read(text, 0).lines.map(l => l.t);

// --- LRC ------------------------------------------------------------------------------------
eq("every stamp form", times("[00:01]a\n[00:02.5]b\n[00:03.25]c\n[00:04.125]d\n[1:00:05]e\n[12:34.56]f"), [1, 2.5, 3.25, 4.125, 754.56, 3605].sort((a, b) => a - b));
const two = Lyrics.read("[ar:Nobody]\n[ti:Made Up]\n[length:03:00]\n[00:20.00]Second line\n[00:10.00] First line \n[00:30.00]\n", 180);
eq("id tags dropped, lines in time order, each ending where the next starts", two.lines.map(l => [l.t, l.e, l.x]), [[10, 20, "First line"], [20, 30, "Second line"]]);
eq("a stamp with no words only ends the line before it; the plain words follow", [two.synced, two.plain], [true, ["First line", "Second line"]]);
eq("the last line ends with the song, or a few seconds later when its length is unknown", [Lyrics.read("[00:10]a", 60).lines[0].e, Lyrics.read("[00:10]a", 0).lines[0].e], [60, 15]);
eq("several stamps on a line make several lines", Lyrics.read("[00:05][00:25]Chorus\n[00:15]Verse", 40).lines.map(l => [l.t, l.x]), [[5, "Chorus"], [15, "Verse"], [25, "Chorus"]]);
eq("a positive offset brings the words sooner, never before 0", [times("[offset:500]\n[00:10]a"), times("[offset: -1500]\n[00:10]a"), times("[offset:20000]\n[00:10]a")], [[9.5], [11.5], [0]]);
eq("a stamp far past the end is dropped", times.call(null, "[00:10]a") && Lyrics.read("[00:10]a\n[09:00]b", 100).lines.length, 1);
eq("how long a line takes to move in: a share of its length, bounded", Lyrics.read("[00:00]a\n[00:01]b\n[00:03]c\n[00:13]d", 20).lines.map(l => l.move), [0.4, 0.6, 1, 1]);
const part = two.lines[0].parts[0];
eq("a line is one part, with no word cue of its own", [two.lines[0].parts.length, part.x, part.t, part.e, part.w, part.background], [1, "First line", 10, 20, [], false]);

// --- enhanced LRC ---------------------------------------------------------------------------
const word = Lyrics.read("[00:10.00]<00:10.00>Word <00:10.50>by <00:11.20>word<00:12.00>\n[00:14.00]Lead <00:14.80>in", 20);
eq("word stamps: each word with its spaces, ending where the next starts, the last at the closing stamp",
   word.lines[0].parts[0].w, [{ "x": "Word ", "t": 10, "e": 10.5 }, { "x": "by ", "t": 10.5, "e": 11.2 }, { "x": "word", "t": 11.2, "e": 12 }]);
eq("the words joined are the line", [word.lines[0].x, word.plain], ["Word by word", ["Word by word", "Lead in"]]);
eq("words before the first stamp start with the line; a last word with no closing stamp lasts as long as the longest before it", word.lines[1].parts[0].w.map(c => [c.x, c.t, Math.round(c.e * 10) / 10]), [["Lead ", 14, 14.8], ["in", 14.8, 15.6]]);
eq("never past the line's end; alone, it ends with the line", [Lyrics.read("[00:10]a <00:13>b\n[00:14]c", 20).lines[0].parts[0].w[1].e, Lyrics.read("[00:10]<00:11>a", 20).lines[0].parts[0].w[0].e], [14, 20]);

// --- plain text and bounds ------------------------------------------------------------------
const plain = Lyrics.read("\n\nFirst verse\nits second line\n\n\n\nChorus\n[by:someone]\n\n", 0);
eq("no stamp: plain lines, one blank between verses, none at the ends", [plain.synced, plain.lines, plain.plain], [false, [], ["First verse", "its second line", "", "Chorus"]]);
eq("an empty text", [Lyrics.read("", 10), Lyrics.read(undefined, 10).plain], [{ "synced": false, "lines": [], "plain": [] }, []]);
eq("a text past the bounds is cut, never refused", [Lyrics.read(Array.from({ "length": 3000 }, (x, i) => "[00:01]l" + i).join("\n"), 0).lines.length, Lyrics.read("[00:01]" + "x".repeat(900), 0).lines[0].x.length], [2000, 393]);
eq("what the card gets", [Lyrics.found("[00:01]a", 5, "file").state, Lyrics.found("[00:01]a", 5, "file").source, Lyrics.found("", 5, "tag").state, Lyrics.found("", 5, "lrclib", true).state, Lyrics.found("words", 5, "tag").synced],
   ["ready", "file", "none", "ready", false]);

// --- the .lrc beside the song ---------------------------------------------------------------
eq("the same name, its extension changed", ["/m/Al.bum/01 - a.b.flac", "/m/song", "/m/.hidden"].map(Lyrics.lrcPath), ["/m/Al.bum/01 - a.b.lrc", "/m/song.lrc", "/m/.hidden.lrc"]);
eq("read up to 256 KiB, the path after --", Lyrics.fileArgv("/m/-x.mp3"), ["head", "-c", "262144", "--", "/m/-x.lrc"]);

// --- LRCLIB ---------------------------------------------------------------------------------
const track = { "title": "-Made @Up", "artist": "No & Body", "album": "Record", "duration": 201.6, "path": "/secret/place/01.flac" };
const url = Lyrics.askUrl(track);
eq("https to LRCLIB only, each tag encoded so none adds a field or changes the host", url,
   "https://lrclib.net/api/get?track_name=-Made%20%40Up&artist_name=No%20%26%20Body&album_name=Record&duration=202");
eq("a tag that looks like a URL or a field stays a value", Lyrics.askUrl({ "title": "a&artist_name=x#y", "artist": "https://e.org/?q=1" }),
   "https://lrclib.net/api/get?track_name=a%26artist_name%3Dx%23y&artist_name=https%3A%2F%2Fe.org%2F%3Fq%3D1");
eq("the file and its name are never part of it", url.includes("secret") || url.includes("01.flac"), false);
eq("no album, no length: no field for them", Lyrics.askUrl({ "title": "T", "artist": "A", "album": "", "duration": 0 }), "https://lrclib.net/api/get?track_name=T&artist_name=A");
eq("no title or no artist: nothing is asked", [Lyrics.askUrl({ "title": "", "artist": "A" }), Lyrics.askUrl({ "title": "T", "artist": "" }), Lyrics.askUrl(null)], [null, null, null]);
eq("dms dl: 8 s at most, Shelf's User-Agent, into the private file", Lyrics.askArgv(url, "/c/lyrics/.ask.x"),
   ["dms", "dl", "--timeout", "8", "--user-agent", "Shelf (DMS plugin)", "-o", "/c/lyrics/.ask.x", url]);
eq("the private file: made under the cache's lyrics folder, by umask 077", Lyrics.partArgv("/c/lyrics"), ["sh", "-c", "umask 077; mkdir -p \"$1\" && mktemp \"$1/.ask.XXXXXX\"", "sh", "/c/lyrics"]);
const takeArgv = Lyrics.takeArgv("/c/lyrics/.ask.x");
eq("read back only up to 512 KiB, then removed", [takeArgv.slice(3), takeArgv[2].includes("-le 524288 ]"), takeArgv[2].includes("rm -f")], [["sh", "/c/lyrics/.ask.x"], true, true]);
eq("the timed words first, then the plain ones, then instrumental; else none",
   [Lyrics.answer("{\"syncedLyrics\":\"[00:01]a\",\"plainLyrics\":\"a\"}"), Lyrics.answer("{\"syncedLyrics\":null,\"plainLyrics\":\"a\"}"), Lyrics.answer("{\"instrumental\":true,\"syncedLyrics\":\"\"}"),
    Lyrics.answer("{\"code\":404,\"name\":\"TrackNotFound\"}"), Lyrics.answer("{}"), Lyrics.answer("<html>"), Lyrics.answer("null")],
   [{ "text": "[00:01]a", "instrumental": false }, { "text": "a", "instrumental": false }, { "text": "", "instrumental": true }, null, null, null, null]);
eq("the cache's name: by the tags, the same for the same song, never the path",
   [/^[0-9a-f]{16}\.json$/.test(Lyrics.cacheName(track)), Lyrics.cacheName(track) === Lyrics.cacheName(Object.assign({}, track, { "path": "/other", "duration": 202.3 })), Lyrics.cacheName(track) === Lyrics.cacheName(Object.assign({}, track, { "title": "Other" }))], [true, true, false]);

done();
