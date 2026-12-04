import QtQuick
import "../core/Lyrics.js" as Rules

// Finds a song's lyrics for the music card (ui/peek/AudioLyrics.qml), from the nearest source
// to the farthest: the words its own tag holds, a .lrc file of the same name beside it, then
// LRCLIB online. Only the title, artist, album and length are sent there, never the file or
// its name, and only when the "Online lyrics" setting is on and the song says its title and
// artist. An answer is kept under the cache's lyrics/ so a song is asked once; "not found" is
// kept too, a failed request is not. The last ten songs stay in memory. Lives in the daemon,
// so the card of the playing song and the one being looked at share it. Every process starts
// through tools.spawn, which tests fake.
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
            const ask = online && !mock && tools.has("curl") ? Rules.askArgv(track) : null;
            if (ask === null)
                return settle(none);
            const cached = dir + "/" + Rules.cacheName(track);
            const read = body => {
                const got = Rules.answer(body);
                return got ? Rules.found(got.text, track.duration, "lrclib", got.instrumental) : none;
            };
            run(["head", "-c", String(Rules.most.bytes), "--", cached], (code, body) => {
                if (code === 0)
                    return settle(read(body));
                let said = "";
                let body2 = "";
                tools.spawn(ask, {
                    "chunks": true,
                    "stdout": chunk => body2 += chunk,
                    "stderr": text => said += text,
                    "exit": code => {
                        // curl's 22 is any refusal of the server: only "not found" is an answer
                        // worth keeping; offline or a slow server is asked again next time
                        const missing = code === 22 && / 404\b/.test(said);
                        if (code === 0 || missing)
                            run(["sh", "-c", "umask 077; mkdir -p \"$1\" && cat >\"$2.part\" && mv \"$2.part\" \"$2\"", "sh", dir, cached], () => {}, missing ? "{}" : body2);
                        settle(code === 0 ? read(body2) : none);
                    }
                });
            });
        });
    }
}
