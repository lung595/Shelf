import QtQuick
import QtCore
import qs.Common
import "../core/Music.js" as Music
import "../core/Peek.js" as Peek

// Shelf's music player: one mpv without a window, started on the first Play and driven over
// its JSON socket (core/Music.js builds and reads every line). It lives in the daemon, so the
// music plays on when the face closes; mpv-mpris, when installed, shows it in DMS's media
// widget and gives it the media keys. Play queues the whole folder around the track, in the
// album's order. Nothing runs before the first Play, and an mpv left idle for ten minutes is
// let go. The socket sits in a folder of the user's alone: whoever can write to it can make
// mpv run programs. Every process starts through tools.spawn and the socket through `link`,
// which tests replace (scripts/preview/FakeMpv.qml).
QtObject {
    id: player

    required property var tools     // run/Tools.qml
    required property var store     // store/ShelfStore.qml: the cache folder
    // The "Music volume" setting: how loud mpv starts
    property real startVolume: 100
    // { open(path, on) -> { send(text), close() } }, on: { up(), line(text), down() }. null: a
    // Quickshell Socket, made anew for each try since one cannot dial twice
    property var link: null
    readonly property var sock: Music.sock(String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation)).replace(/^file:\/\//, ""), store.cacheRoot)

    // What mpv said so far (Music.next), replaced whole at each line so bindings follow it
    property var mpv: Music.fresh()
    // The socket once it answers, null before; mpv's process; mpv is being started
    property var line: null
    property var process: null
    property bool starting: false
    // "off" (no mpv), "starting", then "idle" (nothing loaded), "playing" or "paused"
    readonly property string state: line === null ? (starting ? "starting" : "off") : Music.phase(mpv)
    readonly property bool playing: state === "playing"
    // The file that plays or is paused, "" for none
    readonly property string path: line === null ? "" : mpv.path
    readonly property real duration: mpv.duration
    // The volume and mute asked before mpv answers (a song's keys): mpv starts with them
    property var kept: ({})
    readonly property real volume: line === null && kept.volume !== undefined ? kept.volume : mpv.volume
    readonly property bool muted: line === null && kept.muted !== undefined ? kept.muted : mpv.muted
    readonly property bool shuffle: mpv.shuffle
    readonly property string repeat: Music.repeat(mpv)
    readonly property int index: mpv.index
    readonly property int count: mpv.count
    // The bridge to DMS's media widget is loaded with mpv
    readonly property bool mpris: tools.mprisScript !== ""
    // What it could not do, said in the card
    property string fault: ""
    // The faces that show the card now: only then is mpv asked where the playhead is
    property int watchers: 0
    // The file Play asked for while mpv starts; the album asked for it, so a late answer is told apart
    property string wanted: ""
    property var ticket: null
    property int tries: 0
    // Kept for the cards, which come and go with the selection: the loudness of the last songs
    // (core/peek/Audio.js levels) by path, and each cover's glow colour by its file
    property var envelopes: Peek.lru(10)
    property var tones: ({})
    // path -> "title — artist" of the songs the cards read, for the "Now playing" line
    property var titles: ({})
    // The clock's ms; the pictures and films give their own, so a frame never depends on the hour
    property var now: () => Date.now()

    // Where the playhead is now, in seconds
    function clock() {
        return Music.clock(mpv.at, mpv.stamp, now(), playing, mpv.duration);
    }

    function send(text) {
        if (line !== null && text !== "")
            line.send(text);
    }

    // The file plays now, in place of whatever played, and its folder is queued around it.
    // False without mpv: the card offers its Install
    function play(path) {
        if (!tools.has("mpv") || !String(path).startsWith("/"))
            return false;
        fault = "";
        wanted = path;
        if (line !== null)
            begin();
        else if (!starting)
            start();
        return true;
    }

    // The private folder (made, then narrowed: an older one may be wider), no socket left
    // from a run that died, then mpv and the dial
    function start() {
        starting = true;
        const fail = () => {
            starting = false;
            fault = I18n.trFor("shelf", "The player stopped");
        };
        tools.spawn(["mkdir", "-p", "-m", "700", "--", sock.dir], {
            "exit": code => code !== 0 ? fail() : tools.spawn(["chmod", "700", "--", sock.dir], {
                "exit": code => code !== 0 ? fail() : tools.spawn(["rm", "-f", "--", sock.file], {
                    "exit": () => {
                        let me = null;
                        me = process = tools.spawn(Music.argv(sock.file, tools.mprisScript, kept.volume ?? startVolume, kept.muted ?? false), {
                            "exit": () => player.died(me)
                        });
                        tries = 0;
                        dial.restart();
                    }
                })
            })
        });
    }

    // One try at the socket, which mpv makes a moment after it starts: null once it answered,
    // else the try, for the dial to close before the next one
    function knock() {
        let me = null, up = false, early = false, closed = false;
        const rise = () => {
            if (up || closed || line !== null || !starting)
                return;
            up = true;
            dial.stop();
            dial.last = null;
            starting = false;
            mpv = Music.fresh();
            line = me;
            Music.observe().forEach(send);
            // Said again: a key may have come after the command line was made
            if (kept.volume !== undefined)
                send(Music.say(["set_property", "volume", kept.volume]));
            if (kept.muted !== undefined)
                send(Music.say(["set_property", "mute", kept.muted]));
            kept = {};
            begin();
        };
        me = (link ?? builtin).open(sock.file, {
            // A stand-in may answer before open() returns
            "up": () => me === null ? early = true : rise(),
            "line": text => {
                if (line === me)
                    player.heard(text);
            },
            "down": () => {
                if (line === me)
                    player.died(process);
            }
        });
        if (early)
            rise();
        return up ? null : {
            "close": () => {
                closed = true;
                me.close();
            }
        };
    }

    function begin() {
        const path = wanted;
        const mine = ticket = {};
        send(Music.file(path));
        send(Music.say(["set_property", "pause", false]));
        // The rest of its folder, once listed and its track numbers read: the sound starts first
        const cut = path.lastIndexOf("/");
        const dir = path.slice(0, cut) || "/";
        const full = name => (dir === "/" ? "" : dir) + "/" + name;
        let listed = "";
        tools.spawn(Music.listArgv(dir), {
            "chunks": true,
            "stdout": chunk => listed += chunk,
            "exit": code => {
                const names = Music.sounds(listed);
                if (code !== 0 || ticket !== mine || names.length < 2 || !names.includes(path.slice(cut + 1)))
                    return;
                const queue = tags => {
                    if (ticket !== mine)
                        return;
                    const album = Music.album(names, tags, path.slice(cut + 1));
                    Music.around(album.order.map(full), album.index).forEach(send);
                    // mpv's shuffle is only a flag: files appended after it stand in album
                    // order, so a queue made while it is on is shuffled here
                    if (mpv.shuffle)
                        send(Music.say(["playlist-shuffle"]));
                };
                if (!tools.has("ffprobe"))
                    return queue([]);
                let said = "";
                tools.spawn(Music.numbersArgv(names.map(full)), {
                    "stdout": text => said += text + "\n",
                    "exit": () => queue(Music.numbers(said))
                });
            }
        });
    }

    function heard(text) {
        const said = Music.heard(text);
        if (said.kind === "junk")
            return;
        mpv = Music.next(mpv, said, now());
        if (mpv.failed)
            fault = I18n.trFor("shelf", "This sound cannot be played");
        // mpv's own time after anything that moves the playhead
        if (said.kind === "event" && (said.name === "playback-restart" || said.name === "seek") || said.kind === "change" && said.name === "pause")
            ask();
    }

    function ask() {
        send(Music.say(["get_property", "time-pos"], Music.asked.time));
    }

    // mpv went by itself (me: its process, so an older one's end says nothing of the new one)
    function died(me) {
        if (me !== process)
            return;
        const was = state;
        drop();
        if (was === "playing" || was === "starting")
            fault = I18n.trFor("shelf", "The player stopped");
    }

    function drop() {
        dial.stop();
        dial.last?.close();
        dial.last = null;
        const old = line, run = process;
        line = null;
        process = null;
        starting = false;
        ticket = null;
        mpv = Music.fresh();
        old?.close();
        run?.kill();
    }

    // mpv is told to go, then let go: at the daemon's end, or after ten idle minutes
    function quit() {
        send(Music.say(["quit"]));
        drop();
    }

    function toggle() {
        send(Music.say(["cycle", "pause"]));
    }

    function pause() {
        send(Music.say(["set_property", "pause", true]));
    }

    function next() {
        send(Music.say(["playlist-next", "weak"]));
    }

    // The track before in its first seconds; later, this one from its start, as every player does
    function previous() {
        if (clock() > Music.again || index <= 0)
            return seek(0);
        send(Music.say(["playlist-prev", "weak"]));
    }

    // The playhead moves at once here; mpv's own time follows its seek
    function seek(t) {
        const to = Math.max(0, duration > 0 ? Math.min(duration, t) : t);
        mpv = Object.assign({}, mpv, {
            "at": to,
            "stamp": now()
        });
        send(Music.say(["seek", to, "absolute+exact"]));
    }

    // As mpv-mpris does it: the queue is shuffled or put back, then the property says so, which
    // DMS's widget reads
    function setShuffle(on) {
        send(Music.say([on ? "playlist-shuffle" : "playlist-unshuffle"]));
        send(Music.say(["set_property", "shuffle", on]));
    }

    function turnRepeat() {
        Music.loop(Music.turn(repeat)).forEach(send);
    }

    function setVolume(v) {
        if (line === null)
            kept = Object.assign({}, kept, {
                "volume": Music.loud(v)
            });
        send(Music.say(["set_property", "volume", Music.loud(v)]));
    }

    function setMute(on) {
        if (line === null)
            kept = Object.assign({}, kept, {
                "muted": on
            });
        send(Music.say(["set_property", "mute", on]));
    }

    // Asked a moment later: a face starts to watch from inside a change of this player's state
    function watch() {
        watchers++;
        Qt.callLater(ask);
    }

    function unwatch() {
        watchers = Math.max(0, watchers - 1);
    }

    readonly property var builtin: ({
            "open": (path, on) => {
                const s = Qt.createQmlObject("import Quickshell.Io\nSocket { parser: SplitParser {} }", player, "shelf-mpv");
                s.parser.read.connect(text => on.line(text));
                s.connectionStateChanged.connect(() => s.connected ? on.up() : on.down());
                s.path = path;
                s.connected = true;
                return {
                    "send": text => {
                        s.write(text);
                        s.flush();
                    },
                    "close": () => s.destroy()
                };
            }
        })

    // A fresh try every 100 ms until the socket answers; after five seconds mpv is given up
    readonly property Timer dial: Timer {
        property var last: null

        interval: 100
        repeat: true
        onTriggered: {
            last?.close();
            last = null;
            if (player.line !== null)
                return stop();
            if (++player.tries > 50)
                return player.died(player.process);
            last = player.knock();
        }
    }

    // While a face shows the card, mpv says once a second where it is; the card's own clock
    // runs between two answers. With no face open nothing is asked
    readonly property Timer beat: Timer {
        interval: 1000
        repeat: true
        running: player.playing && player.watchers > 0
        onTriggered: player.ask()
    }

    // Nothing loaded for ten minutes: mpv goes, and the next Play starts it again
    readonly property Timer rest: Timer {
        interval: 600000
        running: player.state === "idle"
        onTriggered: player.quit()
    }

    Component.onDestruction: quit()
}
