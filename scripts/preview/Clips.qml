import QtQuick
import qs.Common
import "../../core/Actions.js" as Actions

// The scripted timelines demo.sh films (face.qml's frames mode), on the daemon's made-up rows and
// face.qml's own stand-ins. A clip is a list of steps on the frame clock, in ms:
//   [at, fn]       fn() once, when the clock reaches at
//   [from, to, fn] fn(t) on every frame from `from` to `to`, t eased from 0 to 1 (always ends on 1)
//   [end]          the clip ends there
// The film starts at face.qml's `lead` (600 ms): a step at 0 is set up before the first picture.
// Pointer moves go through face.dragAt(), as the daemon's DropArea calls it.
QtObject {
    id: clips

    required property var win
    required property var face
    required property var daemon
    required property var usb

    // Where the middle of cell i of n sits in the band of tiles starting `top` under the first row
    function cell(i, n, top, height) {
        return Qt.point(Theme.spacingM + win.tilesWidth / n * (i + 0.5), win.tilesTop + top + height / 2);
    }

    // A pointer glide from a to b, eased in and out
    function glide(a, b) {
        return t => {
            const e = t * t * (3 - 2 * t);
            face.dragAt(a.x + (b.x - a.x) * e, a.y + (b.y - a.y) * e);
        };
    }

    function press(key) {
        face.key({
            key,
            "modifiers": Qt.NoModifier
        });
    }

    // dd's progress line for so many bytes, as the relay passes it on
    function dd(bytes) {
        return bytes + " bytes (" + (bytes / 1e6).toFixed(0) + " MB) copied, 1 s, 80 MB/s";
    }

    // The pointer over the shelf list, from the middle of row a to the middle of row b
    function hover(a, b) {
        return t => {
            const e = t * t * (3 - 2 * t);
            const y = (a + 0.5 + (b - a) * e) * Theme.listItemHeight;
            face.follow(y, win.clock);
            face.rest(Math.floor(y / Theme.listItemHeight));
        };
    }

    // proto(palette): a key with its modifiers, named in the film's corner
    function chord(name, key, modifiers) {
        return () => {
            win.say(name);
            win.chord(key, modifiers);
        };
    }

    // One more letter typed in the palette's field
    function type(text) {
        return () => {
            win.say(text.slice(-1).toUpperCase());
            face.kbar.field.text = text;
        };
    }

    // proto(dragux), PROTO=drag:...: the rows of `ticked` (the first shelf row when none) dragged
    // to family `id` of the drop map, which springs open, on to its choice `choice`, and dropped.
    // "corolle" first rests over the pane, where it opens.
    function toMap(ticked, id, choice) {
        const start = () => win.onRow(ticked?.[0] ?? 0);
        const pause = () => face.dragLook === "corolle" ? Qt.point(win.width * 0.56, win.height * 0.62) : win.mapSpot(id);
        // Not at 0: the face is laid out a moment later, and the pointer must find the map where it is
        return [[300, () => {
                    win.carry(ticked);
                    face.dragAt(start().x, start().y);
                }], [500, 1300, t => glide(start(), pause())(t)], [1900, 2300, t => glide(pause(), win.mapSpot(id))(t)], [3100, 3600, t => glide(win.mapSpot(id), win.mapSpot(id, choice))(t)], [4300, () => daemon.dragDrop({
                        "accept": () => {}
                    })], [9500]];
    }

    readonly property var timelines: ({
            // proto(dragux): the first row to Move to, then Documents; two ticked rows to Group,
            // then PDF; the first row rested on the second, which joins, then dropped on it
            "d-move": toMap(null, "move", 2),
            "d-group": toMap([0, 1], "group", 1),
            "d-join": [[300, () => win.carry()], [500, 1200, t => glide(win.onRow(0), win.onRow(1))(t)], [3200, () => daemon.dragDrop({
                            "accept": () => {}
                        })], [8500]],
            // proto(palette), PROTO picks each direction. Ctrl+C on the first row, then on the third
            "p-copy": [[800, chord("Ctrl+C", Qt.Key_C, Qt.ControlModifier)], [3000, () => press(Qt.Key_Down)], [3250, () => press(Qt.Key_Down)], [3900, chord("Ctrl+C", Qt.Key_C, Qt.ControlModifier)], [6000]],
            // Ctrl+X on the second row; later its file is pasted in Documents and the row follows it
            "p-cut": [[400, () => press(Qt.Key_Down)], [1100, chord("Ctrl+X", Qt.Key_X, Qt.ControlModifier)], [3600, () => {
                        win.say("Fichiers : Ctrl+V");
                        face.pasted("Documents");
                    }], [6000]],
            // Ctrl+K, "pro", Enter: the first row goes to Proton Drive, in the Outline look, and is there
            "p-palette": [[700, chord("Ctrl+K", Qt.Key_K, Qt.ControlModifier)], [1700, type("p")], [1950, type("pr")], [2200, type("pro")], [3300, chord("↵", Qt.Key_Return)], [9200]],
            // Ctrl+M: Move to alone, two rows down, Enter
            "p-move": [[700, chord("Ctrl+M", Qt.Key_M, Qt.ControlModifier)], [1700, chord("↓", Qt.Key_Down)], [2100, chord("↓", Qt.Key_Down)], [3000, chord("↵", Qt.Key_Return)], [8800]],
            // Alt held: a digit on each tile; Alt+1 opens Convert's choices, Alt+3 picks JPG
            "p-alt": [[700, chord("Alt", Qt.Key_Alt, Qt.AltModifier)], [2000, chord("Alt+1", Qt.Key_1, Qt.AltModifier)], [3200, chord("Alt+3", Qt.Key_3, Qt.AltModifier)], [7800]],
            // Alt held, the Move to tile's digit, then Proton Drive's
            // (on the second page when the tiles have pages)
            "p-alt-move": [[700, chord("Alt", Qt.Key_Alt, Qt.AltModifier)], [1700, () => win.tileKey("more_horiz")], [2700, () => win.tileKey("drive_file_move")], [3900, chord("Alt+1", Qt.Key_1, Qt.AltModifier)], [9800]],
            // A slow step, a fast sweep down, a fast way back up, one row: the tab springs and stretches
            "hover": [[100, 900, hover(0, 2)], [1700, 1950, hover(2, 5)], [2900, 3150, hover(5, 0)], [4100, 4500, hover(0, 1)], [5400]],
            // The first shelf row (a picture) carried over the tiles: Convert spreads its formats,
            // JPG is picked, the drop fills the wide tile, which turns into the result
            "drop": (() => {
                    const n = () => Actions.tiles(daemon.dragKind).length;
                    const from = Qt.point(win.width * 0.45, win.height * 0.8);
                    const tile = () => cell(0, n(), 0, Theme.buttonHeightM);
                    const choice = i => cell(i, Actions.tiles(daemon.dragKind)[0].choices.length, Theme.buttonHeightM + Theme.spacingXS, Theme.buttonHeightS);
                    return [[0, () => {
                                daemon.grabbed = {
                                    "model": daemon.shelfItems,
                                    "id": daemon.shelfItems.get(0).id
                                };
                                daemon.dragKind = daemon.shelfItems.get(0).kind;
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [900, 1900, t => glide(from, tile())(t)], [2700, 3100, t => glide(tile(), choice(0))(t)], [3300, 3900, t => glide(choice(0), choice(2))(t)], [4500, () => daemon.dragDrop({
                                    "accept": () => {}
                                })], [10000]];
                })(),
            // Three made-up actions started from the keys: each row's wavy ring, then its check
            "running": [[0, () => face.select(1)], [500, () => [1, 2, 4].forEach(i => daemon.run(daemon.shelfItems, i, Actions.quick[daemon.shelfItems.get(i).kind][i === 4 ? 2 : 0], ""))], [1200, () => face.select(2)], [6000]],
            // The pane follows the current row down the shelf, Tab to the clipboard and down again
            "tabs": [[700, () => press(Qt.Key_Down)], [1300, () => press(Qt.Key_Down)], [1900, () => press(Qt.Key_Down)], [2700, () => press(Qt.Key_Tab)], [3500, () => press(Qt.Key_Down)], [4100, () => press(Qt.Key_Down)], [4700, () => press(Qt.Key_Down)], [5300, () => press(Qt.Key_Down)], [6100, () => press(Qt.Key_Tab)], [7200]],
            // Live Text: the words are read, their lines glow once, then a selection runs over two lines
            "ocr": [[0, () => win.scanned(win.shot().tsv, true)], [2600, () => daemon.ocr.anchor = 4], [2600, 4200, t => daemon.ocr.head = 4 + Math.round(t * 8)], [6000]],
            // The shelf emptied: the Material shape turns into the next one every few seconds.
            // About 4 s, so it turns once (Empty.qml, every 2.6 s) and the clip loops without a lull
            "empty": [[900, () => daemon.shelfItems.clear()], [4800]],
            // An ISO written to the stick: dd's lines, then Verify reads it back and finds the same hash
            "flash": [[0, () => {
                        win.written();
                        Object.values(daemon.jobs.live)[0].first.at -= 10000;
                    }], [300, 4300, t => usb.held.stderr(dd(Math.round(4194304 + t * (2100000000 - 4194304))))], [4600, () => usb.held.exit(0)], [5400, () => daemon.flashVerify("f1")], [6200, () => {
                        usb.held.stdout("sha256 " + "5e".repeat(32));
                        usb.held.exit(0);
                    }], [6900, () => {
                        usb.held.stdout("sha256 " + "5e".repeat(32));
                        usb.held.exit(0);
                    }], [9000]],
            // Two texts ticked and compared, in the pane, then wide after Space. The last row is
            // current, so the list shows the two being ticked.
            "compare": [[0, () => {
                        win.compared(win.trip, win.trip2, true);
                        face.select(daemon.clipItems.count - 1);
                    }], [800, () => daemon.tick(daemon.clipItems.get(daemon.clipItems.count - 2).id)], [1400, () => daemon.tick(daemon.clipItems.get(daemon.clipItems.count - 1).id)], [2400, () => daemon.stack("compare")], [4600, () => press(Qt.Key_Space)], [7500]]
        })
}
