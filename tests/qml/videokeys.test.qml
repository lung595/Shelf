import QtQuick
import QtTest
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/Peek.js" as Peek
import "core/peek/Media.js" as Media

// The wide video's keys (ui/peek/MediaPeek.qml through the face's one seam, core/peek/Media.js
// for the arithmetic), on real store rows, stat, ffprobe, mkdir and ffmpeg faked: F opens the
// wide preview of a video or a picture and closes any, K J L M ↑ ↓ , . < > 1-9 and Shift+← →
// act on Qt's player (cued paused before any Play), every other printable key is taken and does
// nothing, / and Ctrl+F still search. Narrow, on a text or on the Clipboard tab, the keys are
// what they were. The level and the mute stay from one video to the next, the speed does not.
// Every file is made up; Qt's player only says it cannot open it, later. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var runs: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            const run = {
                "argv": argv,
                "on": on
            };
            h.runs.push(run);
            return {
                "kill": () => {}
            };
        }
    }
    function take() {
        const out = h.runs;
        h.runs = [];
        return out;
    }
    function answer(run, out, code) {
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    // stat, ffprobe, mkdir and the poster, as they would answer for an 80 s video at 25 fps
    function probe() {
        answer(take()[0], "1700000000 1000");
        answer(take()[0], JSON.stringify({ "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 1920, "height": 1080, "avg_frame_rate": "25/1" }], "format": { "duration": "80" } }));
        answer(take()[0], "");
        answer(take()[0], "");
    }

    property var ids: ({})
    function add(name, src) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": src ?? "",
            "missing": false
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    // A key through the face, as the search field forwards it: whether the face took it
    function key(k, text, modifiers, held) {
        const e = {
            "key": k,
            "text": text ?? "",
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false,
            "isAutoRepeat": held ?? false
        };
        face.key(e);
        return e.accepted;
    }
    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        for (const kid of Array.from(node?.children ?? []).concat(Array.from(node?.data ?? []))) {
            if (seen.has(kid))
                continue;
            seen.add(kid);
            if (test(kid))
                out.push(kid);
            walk(kid, test, out, seen);
        }
        return out;
    }
    function media() {
        return walk(face, o => o.scrubbing !== undefined && o.made !== undefined && o.video, [])[0] ?? null;
    }
    // The foot's hints, by their keys
    function foot() {
        const hints = h.walk(face, o => o.itemAt !== undefined && o.model?.length > 0 && Array.from(o.model).some(x => x?.[0] === "F1"), [])[0] ?? null;
        return hints ? Array.from(hints.model).map(x => x[0]) : null;
    }
    function film() {
        return media()?.film ?? null;
    }
    // What the badge on the picture says: [icon, text, side] while it shows, null once gone
    function badge() {
        const b = walk(media(), o => o.objectName === "badge", [])[0] ?? null;
        return b && b.telling ? [b.icon, b.text, b.side] : null;
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }
    TestCase {
        id: qt

        name: "events"
        when: false
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.tools.present = {
                "dnf": true,
                "ffprobe": true,
                "ffmpeg": true
            };
            h.add("note.txt");
            h.add("photo.png", Qt.resolvedUrl("scripts/preview/mock/wallpaper.png").toString());
            h.add("two.mp4");
            h.add("clip.mkv");
            pick("clip.mkv");
        }, () => {
            h.probe();
            tally.check("narrow, K is no key of the video: it types, nothing plays", [h.key(Qt.Key_K, "k"), h.film()], [false, null]);
            tally.check("narrow, ↓ still moves to the next row", [h.key(Qt.Key_Down), face.it.id !== h.ids["clip.mkv"]], [true, true]);
            pick("clip.mkv");
        }, () => {
            tally.check("F on a video: the wide preview, nothing typed", [h.key(Qt.Key_F, "f"), face.previewing, face.search.text], [true, true, ""]);
            tally.check("before ffprobe answered the keys are not the video's, nor is the foot", [h.foot()?.includes("K"), h.key(Qt.Key_K, "k")], [false, false]);
            h.probe();
            tally.check("the foot names the video's keys", h.foot(), ["K", ["J", "L"], "↑↓", ["F", "Esc"], "F1"]);
            // The poster is drawn a tenth in: 8 s
            tally.check("L: 10 s on, the player cued paused there before any Play", [h.key(Qt.Key_L, "l"), h.film()?.position, h.film()?.playing], [true, 18, false]);
            tally.check("the badge says it on the right", h.badge(), ["fast_forward", "10 s", 1]);
            tally.check("J: 10 s back, said on the left", [h.key(Qt.Key_J, "j"), h.film().position, h.badge()], [true, 8, ["fast_rewind", "10 s", -1]]);
            tally.check("J at the start stays at 0, the presses back added up", [h.key(Qt.Key_J, "J", Qt.ShiftModifier), h.film().position, h.badge()], [true, 0, ["fast_rewind", "18 s", -1]]);
            h.walk(h.media(), o => o.objectName === "badge", [])[0].telling = false;
            tally.check("J at 0:00 on its own: back, 0 s, on the left", [h.key(Qt.Key_J, "j"), h.badge()], [true, ["fast_rewind", "0 s", -1]]);
            tally.check("Shift+→ 5 s on, Shift+← back", [h.key(Qt.Key_Right, "", Qt.ShiftModifier), h.film().position, h.key(Qt.Key_Left, "", Qt.ShiftModifier), h.film().position], [true, 5, true, 0]);
            h.key(Qt.Key_L, "l");
            tally.check("L twice in a row: the badge adds them up", [h.key(Qt.Key_L, "l"), h.badge()], [true, ["fast_forward", "20 s", 1]]);
            // A French keyboard gives 5 with Shift: what counts is the character
            tally.check("5: half way, the time said", [h.key(Qt.Key_5, "5", Qt.ShiftModifier), h.film().position, h.badge()], [true, 40, ["", "50 % · 0:40", 0]]);
            tally.check("9: 90 %", [h.key(Qt.Key_9, "9"), h.film().position], [true, 72]);
            h.key(Qt.Key_5, "5");
            tally.check(", : one frame back, paused, a step asked, its time to the hundredth", [h.key(Qt.Key_Comma, ","), h.film().position, h.film().stepping, h.badge()], [true, 39.961, true, ["chevron_left", "0:39.96", 0]]);
            // A French keyboard's . is Shift and ;
            tally.check(". : one frame on", [h.key(Qt.Key_Semicolon, ".", Qt.ShiftModifier), h.film().position], [true, 40.001]);
            const held = {
                "key": Qt.Key_Period,
                "text": ".",
                "modifiers": Qt.NoModifier,
                "accepted": false,
                "isAutoRepeat": true
            };
            face.key(held);
            tally.check("held, the next frame waits for the last one drawn", [held.accepted, h.film().position], [true, 40.001]);
            daemon.videoLevel = 60;
            tally.check("↑: 5 points louder, through mpv's curve", [h.key(Qt.Key_Up), daemon.videoLevel, Math.round(h.film().volume * 1000), h.badge()], [true, 65, Math.round(Media.gain(65) * 1000), ["volume_up", "65 %", 0]]);
            h.key(Qt.Key_Down);
            tally.check("↓ twice: 55, no row moved, still wide", [h.key(Qt.Key_Down), daemon.videoLevel, face.previewing], [true, 55, true]);
            tally.check("M mutes, said", [h.key(Qt.Key_M, "m"), daemon.videoMuted, h.film().muted, h.badge()], [true, true, true, ["volume_off", "Muted", 0]]);
            tally.check("↑ unmutes, 5 points louder", [h.key(Qt.Key_Up), daemon.videoMuted, h.film().muted, daemon.videoLevel], [true, false, false, 60]);
            tally.check("M again: muted, then not", [h.key(Qt.Key_M, "m"), h.key(Qt.Key_M, "m"), daemon.videoMuted], [true, true, false]);
            tally.check("M held: taken, the mute flips no more", [h.key(Qt.Key_M, "m", Qt.NoModifier, true), daemon.videoMuted], [true, false]);
            tally.check("> faster: 1.25×, its pitch kept", [h.key(Qt.Key_Greater, ">", Qt.ShiftModifier), h.film().rate, h.badge()], [true, 1.25, ["speed", "1.25×", 0]]);
            h.key(Qt.Key_Less, "<", Qt.ShiftModifier);
            // A French keyboard's < has its own key
            tally.check("< twice: 0.75×, said beside the time", [h.key(Qt.Key_Less, "<"), h.film().rate, h.walk(h.media(), o => o.text !== undefined && String(o.text).endsWith(" · 0.75×"), []).length], [true, 0.75, 1]);
            tally.check("any other printable key is taken and does nothing: still wide, nothing typed", [h.key(Qt.Key_X, "x"), h.key(Qt.Key_C, "c"), face.previewing, face.search.text], [true, true, true, ""]);
            tally.check("Ctrl+↓ still moves to the next row", [h.key(Qt.Key_Down, "", Qt.ControlModifier), face.it.id !== h.ids["clip.mkv"]], [true, true]);
            pick("clip.mkv");
        }, () => {
            h.probe();
            tally.check("back on it: the speed is the file's own again", [face.previewing, h.media().rate], [true, 1]);
            tally.check("K plays: the player made, the play sign on the picture", [h.key(Qt.Key_K, "k"), h.film() !== null, h.badge()], [true, true, ["play_arrow", "", 0]]);
            const playing = h.film().playing;
            tally.check("K held: taken, play and pause flip no more", [h.key(Qt.Key_K, "k", Qt.NoModifier, true), h.key(Qt.Key_K, "k", Qt.NoModifier, true), h.film().playing], [true, true, playing]);
            tally.check("/ opens the search, the preview stays", [h.key(Qt.Key_Slash, "/"), face.wantSearch, face.previewing], [true, true, true]);
            tally.check("then a letter is the search's: the face lets it go", h.key(Qt.Key_L, "l"), false);
            face.wantSearch = false;
            tally.check("Ctrl+F opens it too", [h.key(Qt.Key_F, "\x06", Qt.ControlModifier), face.wantSearch], [true, true]);
            face.wantSearch = false;
            tally.check("F closes the wide preview", [h.key(Qt.Key_F, "f"), face.previewing], [true, false]);
            h.key(Qt.Key_F, "f");
            tally.check("Shift+F closes it too, nothing typed", [h.key(Qt.Key_F, "F", Qt.ShiftModifier), face.previewing, face.search.text], [true, false, ""]);
            h.key(Qt.Key_F, "f");
            tally.check("F with Caps Lock closes it too", [h.key(Qt.Key_F, "F"), face.previewing, face.search.text], [true, false, ""]);
            h.key(Qt.Key_F, "f");
        }, () => {
            // Real key presses through the search field: their text decides
            face.search.forceActiveFocus();
            qt.keyClick("x");
            qt.keyClick("t");
        }, () => {
            tally.check("real keys: an unbound letter neither types nor closes the video", [face.previewing, face.search.text], [true, ""]);
            qt.keyClick(Qt.Key_Escape);
        }, () => {
            tally.check("Esc closes it", face.previewing, false);
            pick("two.mp4");
        }, () => {
            h.probe();
            h.key(Qt.Key_F, "f");
            h.key(Qt.Key_L, "l");
            tally.check("the next video: the level kept, its own speed", [daemon.videoLevel, Math.round(h.film().volume * 1000), h.film().muted, h.film().rate], [60, Math.round(Media.gain(60) * 1000), false, 1]);
            const loud = h.walk(h.media(), o => o.objectName === "videoVolume", [])[0];
            loud.clicked();
            tally.check("the volume button under the video mutes it, its icon says so", [daemon.videoMuted, h.film().muted, loud.iconName], [true, true, "volume_off"]);
            loud.clicked();
            tally.check("again: the sound back", [daemon.videoMuted, loud.iconName], [false, "volume_up"]);
            h.key(Qt.Key_Escape);
            pick("note.txt");
        }, () => {
            tally.check("a text: F types, nothing widens", [h.key(Qt.Key_F, "f"), face.previewing], [false, false]);
            face.previewing = true;
            tally.check("wide, F closes it too", [h.key(Qt.Key_F, "f"), face.previewing], [true, false]);
            pick("photo.png");
        }, () => {
            tally.check("a picture: F widens it", [h.key(Qt.Key_F, "f"), face.previewing], [true, true]);
            tally.check("wide, a picture takes no video key: K types", h.key(Qt.Key_K, "k"), false);
            tally.check("F closes it", [h.key(Qt.Key_F, "f"), face.previewing], [true, false]);
            daemon.tab = "clipboard";
        }, () => {
            tally.check("the Clipboard tab: F types", [h.key(Qt.Key_F, "f"), face.previewing], [false, false]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        // A step that throws says so (an engine line fails the run) and the next ones still run
        onTriggered: {
            if (step >= h.steps.length)
                return tally.finish();
            try {
                h.steps[step++]();
            } catch (e) {
                console.warn(e);
            }
            restart();
        }
    }
}
