import QtQuick

// Stands in for mpv's socket (run/Player.qml's link) in the QML tests and the pictures: it
// takes the lines Shelf sends, keeps them in `sent`, and answers as mpv does for the few
// commands the player uses, so the player's state moves as it would with the real one.
// Nothing is played and no file is opened.
QtObject {
    id: fake

    // Every command received, as its words; the tries refused before the socket answers
    property var sent: []
    property int refuse: 0
    property int dials: 0
    // The length mpv would find for any file, and where its playhead is when asked
    property real length: 200
    property real time: 0
    // A film's clock in ms (a function): given one, the playhead runs with it while a file
    // plays; without one it stands where `time` puts it
    property var now: null
    property real stamp: 0
    // mpv's own state: the queue, the entry played, what was set
    property var list: []
    property int pos: -1
    property var props: ({ "pause": false, "volume": 100, "mute": false, "shuffle": false, "loop-file": false, "loop-playlist": false })
    property var on: null

    function take() {
        const out = sent;
        sent = [];
        return out;
    }

    function open(path, on) {
        dials++;
        if (dials <= refuse)
            return { "send": text => {}, "close": () => {} };
        fake.on = on;
        on.up();
        return {
            "send": text => text.split("\n").filter(l => l !== "").forEach(l => fake.got(JSON.parse(l))),
            "close": () => fake.on = null
        };
    }

    function say(obj) {
        on?.line(JSON.stringify(obj));
    }

    // Where the playhead is: `time`, plus what the film's clock ran since, unless paused
    function head() {
        return now === null || props.pause ? time : Math.min(length, time + (now() - stamp) / 1000);
    }

    // A property's change, as mpv tells it; also what a test calls to play MPRIS or mpv itself
    function change(name, data) {
        if (name === "pause" && now !== null) {
            time = head();
            stamp = now();
        }
        if (name in props)
            props[name] = data;
        say({ "event": "property-change", "name": name, "data": data });
    }

    // The entry played now, with what mpv says around a new file
    function go(to) {
        pos = to;
        const there = to >= 0 && to < list.length;
        change("playlist-pos", there ? to : -1);
        change("idle-active", !there);
        change("path", there ? list[to] : null);
        if (there) {
            if (now !== null) {
                time = 0;
                stamp = now();
            }
            change("duration", length);
            say({ "event": "playback-restart" });
        }
    }

    // mpv going by itself
    function die() {
        const was = on;
        on = null;
        was?.down();
    }

    function got(msg) {
        const c = msg.command;
        sent = sent.concat([c]);
        if (c[0] === "observe_property")
            return change(c[2], c[2] in props ? props[c[2]] : c[2] === "idle-active" ? true : c[2] === "playlist-count" ? 0 : null);
        if (c[0] === "loadfile") {
            list = c[2] === "replace" ? [c[1]] : list.concat([c[1]]);
            change("playlist-count", list.length);
            if (c[2] === "replace")
                go(0);
        } else if (c[0] === "playlist-move") {
            const l = list.slice(), moved = l[c[1]];
            l.splice(c[2], 0, moved);
            l.splice(c[1] < c[2] ? c[1] : c[1] + 1, 1);
            list = l;
            pos = l.indexOf(moved);
            change("playlist-pos", pos);
        } else if (c[0] === "playlist-next" || c[0] === "playlist-prev") {
            const to = pos + (c[0] === "playlist-next" ? 1 : -1);
            if (to >= 0 && to < list.length)
                go(to);
        } else if (c[0] === "set_property")
            change(c[1], c[2]);
        else if (c[0] === "cycle")
            change(c[1], !props[c[1]]);
        else if (c[0] === "seek") {
            time = c[1];
            stamp = now === null ? 0 : now();
            say({ "event": "seek" });
        } else if (c[0] === "get_property")
            say({ "data": head(), "request_id": msg.request_id, "error": "success" });
        else if (c[0] === "quit")
            die();
    }
}
