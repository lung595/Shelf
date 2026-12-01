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

    // The Proton folders already listed "since the shell started": they show at once, read again behind
    function warm() {
        daemon.places.seen = {
            "proton:": true,
            "proton:Documents": true,
            "proton:Documents/Factures": true
        };
    }

    // The row of that name in the place's folder made the current one, as a click does
    function pick(name) {
        face.select(win.placed(name));
    }

    function mod(key, modifiers) {
        face.key({
            key,
            modifiers
        });
    }

    // proto(cloudfs) --------------------------------------------------------------------------
    // The second shelf row (a PDF) carried to the Cloud tile, the last of the action tiles, in
    // that look. hold: the drag rests there until the drive opens; else it is let go at once.
    function toCloud(look, hold) {
        const from = Qt.point(win.width * 0.3, win.height * 0.62);
        const tile = () => {
            const n = Actions.tiles(daemon.dragKind).length;
            return cell(n - 1, n, 0, Theme.buttonHeightM);
        };
        return [[0, () => {
                    win.known();
                    daemon.places.look = look;
                    daemon.grabbed = {
                        "model": daemon.shelfItems,
                        "id": daemon.shelfItems.get(1).id
                    };
                    daemon.dragKind = daemon.shelfItems.get(1).kind;
                }], [700, () => {
                    daemon.dragging = true;
                    face.dragAt(from.x, from.y);
                }], [1400, 2200, t => glide(from, tile())(t)]].concat(hold ? [] : [[2450, () => drop()]]);
    }

    function drop() {
        daemon.dragDrop({
            "accept": () => {}
        });
        daemon.grabbed = null;
    }

    // The middle of the list row of that name, in the face
    function rowAt(name) {
        const body = win.find(face, "body");
        const top = body.mapToItem(face, 0, 0);
        return Qt.point(top.x + body.width * 0.3, top.y + (win.placed(name) + 0.5) * Theme.listItemHeight);
    }

    // A glide from wherever the pointer is
    function reach(to) {
        let from = null;
        return t => {
            from = from ?? Qt.point(face.dragPos.x, face.dragPos.y);
            glide(from, to())(t);
        };
    }

    function type(at, word) {
        return word.split("").map((_, i) => [at + i * 220, () => face.search.text = word.slice(0, i + 1)]);
    }

    readonly property var fsCard: name => () => win.find(face, "fs").spot(name)

    readonly property var timelines: ({
            // A. Ressort: the drag rests on the Cloud tile, the drive takes the panel; it rests
            // on Documents, then on Factures, each opens under it; let go, the file is sent there
            "fs-ressort": toCloud("ressort", true).concat([[3500, 4100, reach(() => rowAt("Documents"))], [5300, 5900, reach(() => rowAt("Factures"))], [7100, 7700, reach(() => Qt.point(win.width * 0.7, win.height * 0.6))], [8300, () => drop()], [12600]]),
            // B. Colonnes: let go on the tile at once; the keys walk the columns, each row says
            // what it holds; Ctrl+Enter puts the file in the folder shown
            "fs-colonnes": toCloud("colonnes", false).concat([[4000, () => press(Qt.Key_Right)], [5200, () => press(Qt.Key_Down)], [6400, () => press(Qt.Key_Right)], [7400, () => press(Qt.Key_Down)], [8000, () => press(Qt.Key_Down)], [8600, () => press(Qt.Key_Down)], [10000, () => mod(Qt.Key_Return, Qt.ControlModifier)], [14200]]),
            // C. Palette: let go on the tile at once; the recent folders are there, "fact" finds
            // Factures among every folder, Enter sends it there
            "fs-palette": toCloud("palette", false).concat([[4200, () => press(Qt.Key_Down)], [4800, () => press(Qt.Key_Up)]], type(5600, "fact"), [[7600, () => press(Qt.Key_Down)], [8300, () => press(Qt.Key_Up)], [9200, () => press(Qt.Key_Return)], [13400]]),
            // D. Grille: as A, on large cards: each swells under the drag, then opens
            "fs-grille": toCloud("grille", true).concat([[3500, 4100, reach(fsCard("Documents"))], [5300, 5900, reach(fsCard("Factures"))], [7100, 7700, reach(() => Qt.point(win.width * 0.6, win.height * 0.7))], [8300, () => drop()], [12600]]),
            // The places from the keys: ↑ reaches the row of tiles, → to Proton, Enter opens it (its
            // tile hops to the header and is the breadcrumb's first pill, the folder's rows rise
            // into place, a thin line says it is read again), down two folders, a file, back up
            // with Backspace onto the folder just left, and Esc gives the shelf back
            "places": [[0, () => warm()], [500, () => press(Qt.Key_Up)], [900, () => press(Qt.Key_Right)], [1200, () => press(Qt.Key_Right)], [1500, () => press(Qt.Key_Right)], [2300, () => press(Qt.Key_Return)], [4300, () => press(Qt.Key_Return)], [5500, () => press(Qt.Key_Down)], [6000, () => press(Qt.Key_Return)], [7200, () => press(Qt.Key_Down)], [7500, () => press(Qt.Key_Down)], [7800, () => press(Qt.Key_Down)], [9200, () => press(Qt.Key_Backspace)], [10300, () => press(Qt.Key_Backspace)], [11400, () => press(Qt.Key_Escape)], [13000]],
            // Six places in the default panel: the tiles that kept only their badge open under the
            // keys and close behind them; the drive is opened, then ejected from the header
            "places-keys": [[0, () => win.plugged()], [600, () => press(Qt.Key_Up)], [1300, () => press(Qt.Key_Right)], [2000, () => press(Qt.Key_Right)], [2700, () => press(Qt.Key_Right)], [3400, () => press(Qt.Key_Right)], [4100, () => press(Qt.Key_Right)], [4900, () => press(Qt.Key_Left)], [5700, () => press(Qt.Key_Return)], [7400, () => press(Qt.Key_Down)], [7800, () => press(Qt.Key_Down)], [8200, () => press(Qt.Key_Down)], [9400, () => daemon.places.eject()], [9400, () => face.arrived(0)], [11000]],
            // Proton for the first time since the shell started: 3.9 s with nothing to list, as
            // measured, then its rows; a file that is on the drive only is asked for (Enter, or
            // the start of a drag): the ring on its row, then it is a file like any other
            "proton-cold": [[600, () => face.openPlace(3)], [5400, () => pick("Passeport.pdf")], [6200, () => press(Qt.Key_Return)], [9600, () => mod(Qt.Key_S, Qt.ControlModifier)], [11200]],
            // A shelf row carried to the Proton chip: the action tiles come down, the places step
            // under them as chips, the drop goes to the drive and its tile counts it in
            "places-drop": (() => {
                    const from = Qt.point(win.width * 0.3, win.height * 0.5);
                    // The chips' band, under the action tiles; Proton is the second of two
                    const chip = () => Qt.point(Theme.spacingM + win.tilesWidth * 0.75, win.tilesTop + Theme.buttonHeightM + Theme.spacingS + Theme.buttonHeightS / 2);
                    return [[0, () => {
                                daemon.grabbed = {
                                    "model": daemon.shelfItems,
                                    "id": daemon.shelfItems.get(1).id
                                };
                                daemon.dragKind = daemon.shelfItems.get(1).kind;
                            }], [700, () => {
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [1500, 2600, t => glide(from, chip())(t)], [3600, () => daemon.dragDrop({
                                    "accept": () => {}
                                })], [3600, () => daemon.grabbed = null], [7400]];
                })(),
            // A file dropped on the folder shown, its name already there: nothing is replaced, the
            // card offers Keep both, and it is sent as "facture-0412 (2).pdf". Then a file changed
            // on this computer: Send back to Proton asks before it replaces the online one.
            "proton-conflict": [[0, () => {
                        warm();
                        daemon.places.refreshMs = 0;
                        win.browse("proton", ["Documents", "Factures"]);
                    }], [900, () => daemon.places.receive("proton", ["facture-0412.pdf"])], [1000, () => face.select(0)], [3200, () => daemon.places.keepBoth(0)], [6600, () => press(Qt.Key_Backspace)], [7300, () => press(Qt.Key_Backspace)], [8200, () => pick("budget-2026.xlsx")], [9600, () => daemon.places.sendBack(win.placed("budget-2026.xlsx"))], [11600, () => press(Qt.Key_Return)], [15000]],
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
