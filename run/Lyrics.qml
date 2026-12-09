import QtQuick
import Quickshell.Io
import "../core/Lyrics.js" as Rules

// Finds a song's lyrics for the music card (ui/peek/AudioLyrics.qml), from the nearest source
// to the farthest: the words its own tag holds, a .lrc file of the same name beside it, then
// LRCLIB online. Only the title, artist, album and length are sent there, never the file or
// its name, and only when the "Online lyrics" setting is on and the song says its title and
// artist. An answer is kept under the cache's lyrics/ so a song is asked once; "not found" is
// kept too, a failed request is not. The last ten songs stay in memory. Lives in the daemon,
// so the card of the playing song and the one being looked at share it. Every process starts
// through tools.spawn, which tests fake; the cache is read and written with FileView.
QtObject {
    id: lyrics

    required property var tools     // run/Tools.qml
    required property var store     // store/ShelfStore.qml: the cache folder
    // The "Online lyrics" setting; mock: the made-up daemon asks nothing online
    property bool online: true
    property bool mock: false
    // path -> { state: "loading" | "ready" | "none", synced, lines, plain, source, instrumental }
    // (Rules.found); replaced whole at each answer so bindings follow it
    property var found: ({})
    readonly property string dir: store.cacheRoot + "/lyrics"
    // One FileView a read or a write of the cache, let go when it ends
    property Component viewer: Component {
        FileView {
            atomicWrites: true
            printErrors: false
            watchChanges: false
        }
    }

    // The setting changed: what was not found may be found now, and the other way round
    onOnlineChanged: found = ({})

    function keep(key, value) {
        const next = Object.assign({}, found);
        delete next[key];
        next[key] = value;
        const keys = Object.keys(next);
        while (keys.length > 10)
            delete next[keys.shift()];
        found = next;
    }

    // A program's whole output, then done(code, out)
    function run(argv, done, input) {
        let out = "";
        const on = {
            "chunks": true,
            "stdout": chunk => out += chunk,
            "exit": code => done(code, out)
        };
        if (input !== undefined)
            on.input = input;
        tools.spawn(argv, on);
    }

    // track: { path, title, artist, album, duration, lyrics (its tag's words) }. The answer
    // lands in found[track.path]; a song already asked for is not asked again
    function want(track) {
        const key = track.path;
        if (found[key] !== undefined)
            return;
        const none = { "state": "none", "synced": false, "lines": [], "plain": [], "source": "", "instrumental": false };
        const settle = got => {
            // Dropped meanwhile (the setting changed): the card asks again
            if (found[key]?.state === "loading")
                keep(key, got);
        };
        keep(key, Object.assign({}, none, { "state": "loading" }));
        const tag = Rules.found(track.lyrics, track.duration, "tag");
        if (tag.state === "ready")
            return settle(tag);
        run(Rules.fileArgv(key), (code, text) => {
            const file = code === 0 ? Rules.found(text, track.duration, "file") : none;
            if (file.state === "ready")
                return settle(file);
            const url = online && !mock ? Rules.askUrl(track) : null;
            if (url === null)
                return settle(none);
            const cached = dir + "/" + Rules.cacheName(track);
            const read = body => {
                const got = Rules.answer(body);
                return got ? Rules.found(got.text, track.duration, "lrclib", got.instrumental) : none;
            };
            slurp(cached, body => {
                if (body !== null)
                    return settle(read(body));
                let said = "", out = "";
                tools.spawn(Rules.askArgv(url), {
                    "chunks": true,
                    "stdout": chunk => out += chunk,
                    "stderr": text => said += text,
                    "exit": code => {
                        // dms dl fails with "HTTP <code>" on any refusal of the server: only
                        // "not found" is an answer worth keeping; offline, a slow server or an
                        // answer too big is asked again next time
                        const ok = code === 0 && out.length <= Rules.answerBytes;
                        const missing = code !== 0 && /\bHTTP 404\b/.test(said);
                        if (ok || missing)
                            keepFile(cached, missing ? "{}" : out);
                        settle(ok ? read(out) : none);
                    }
                });
            });
        });
    }

    // A file's whole text, then done(text), null when it cannot be read
    function slurp(path, done) {
        const view = viewer.createObject(lyrics);
        const end = text => {
            view.destroy();
            done(text);
        };
        view.loaded.connect(() => end(view.text()));
        view.loadFailed.connect(() => end(null));
        view.path = path;
    }

    // An answer into the cache, written whole then renamed (atomicWrites). FileView would make a
    // missing folder readable by all: the cache's own folders are made first, private
    function keepFile(path, body) {
        run(["install", "-d", "-m", "700", "--", store.cacheRoot, dir], code => {
            if (code !== 0)
                return;
            const view = viewer.createObject(lyrics);
            view.saved.connect(() => view.destroy());
            view.saveFailed.connect(() => view.destroy());
            view.path = path;
            view.setText(body);
        });
    }
}
