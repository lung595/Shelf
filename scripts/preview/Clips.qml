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

    // A modifier goes down, or up
    function mod(key, down) {
        const event = {
            key,
            "modifiers": down ? (key === Qt.Key_Shift ? Qt.ShiftModifier : key === Qt.Key_Control ? Qt.ControlModifier : Qt.AltModifier) : Qt.NoModifier
        };
        down ? face.key(event) : face.keyUp(event);
    }
    function shift(down) {
        mod(Qt.Key_Shift, down);
    }

    readonly property var timelines: ({
            // A file from another window carried to the Cloud tile and let go on it: its row only
            // passes through the shelf (a dashed edge, the cloud in the ring), says it is up, then
            // leaves upward
            "send": (() => {
                    const tiles = () => Actions.tiles("video", false, daemon.clouds);
                    const from = Qt.point(win.width * 0.3, win.height * 0.85);
                    const tile = () => cell(tiles().findIndex(t => t.icon === "cloud_upload"), tiles().length, 0, Theme.buttonHeightM);
                    return [[0, () => {
                                daemon.dragKind = "video";
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [700, 1600, t => glide(from, tile())(t)], [2900, () => {
                                face.land();
                                daemon.dragging = false;
                                win.passing({});
                                daemon.working = true;
                            }],
                        // The made-up send takes 3 s (the daemon's tick); the row stays up a moment, as daemon.pass() keeps it
                        [5900 + daemon.passBeat, () => daemon.shelfItems.remove(0)], [8200]];
                })(),
            // The row menu on a file of the user's: Shift pressed, let go, pressed again; the
            // file's card fills and the menu keeps its width
            "card": [[0, () => {
                        win.kept();
                        face.select(2);
                    }], [300, () => {
                        press(Qt.Key_Menu);
                        face.menu.keyboardNavigation = false;
                    }], [1800, () => shift(true)], [3400, () => shift(false)], [4800, () => shift(true)], [6400]],
            // A modifier held alone on a file of the user's: after 280 ms the foot says what its keys
            // do, and Shift tints the row Del would move to the Trash. Shift, let go; Ctrl, joined by Alt
            "hold": [[0, () => {
                        win.kept();
                        face.select(1);
                    }], [700, () => shift(true)], [2500, () => shift(false)], [3300, () => mod(Qt.Key_Control, true)], [5100, () => mod(Qt.Key_Alt, true)], [6500, () => mod(Qt.Key_Alt, false)], [7300, () => mod(Qt.Key_Control, false)], [8200]],
            // The same on the Clipboard tab: Shift, then Ctrl
            "hold-clip": [[0, () => daemon.tab = "clipboard"], [700, () => shift(true)], [2500, () => shift(false)], [3300, () => mod(Qt.Key_Control, true)], [5100, () => mod(Qt.Key_Control, false)], [6000]],
            // Two files dropped again: no second row, the list goes to the first and both say so for 1.5 s
            "here": (() => {
                    const from = Qt.point(win.width * 0.75, win.height * 0.9);
                    const to = Qt.point(win.width * 0.22, win.height * 0.45);
                    return [[0, () => {
                                win.kept();
                                daemon.dragKind = "pdf";
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [700, 1500, t => glide(from, to)(t)], [2000, () => {
                                daemon.dragging = false;
                                daemon.point(["k3", "k1"], true);
                            }], [5400]];
                })(),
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
