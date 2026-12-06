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

    // Where the drop pane's family `id` sits, its line or its choice `choice` (a label, or an index)
    function spot(id, choice) {
        const at = face.dropMap.findIndex(f => f.id === id);
        const i = typeof choice === "string" ? face.dropMap[at].choices.findIndex(c => c.label === choice) : choice ?? -1;
        const p = face.dropPane.spot(at, i);
        return Qt.point(p.x, p.y);
    }

    // The middle of an item of the face
    function middle(item) {
        return item.mapToItem(face, item.width / 2, item.height / 2);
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

    // The row of that name in the place's folder made the current one, as a click does
    function pick(name) {
        face.select(win.placed(name));
    }

    // A key with its modifiers held
    function chord(key, modifiers) {
        face.key({
            key,
            modifiers
        });
    }

    // The second shelf row (a PDF) is a file of the made-up home, and is taken by its row
    function lift() {
        daemon.shelfItems.setProperty(1, "url", "file://" + win.madeUp.root + "/Documents/devis-2026.pdf");
        daemon.grabbed = {
            "model": daemon.shelfItems,
            "id": daemon.shelfItems.get(1).id
        };
        daemon.dragKind = daemon.shelfItems.get(1).kind;
    }

    function drop() {
        daemon.dragDrop({
            "accept": () => {}
        });
        daemon.grabbed = null;
    }

    // The second shelf row (a PDF) carried to the drop pane's Share, its last line.
    // hold: the drag rests there until the drive opens; else it is let go at once.
    function toCloud(hold, cold) {
        const from = Qt.point(win.width * 0.3, win.height * 0.62);
        const tile = () => spot("share");
        return [[0, () => {
                    if (!cold)
                        win.known();
                    daemon.places.recent = [["Documents", "Factures"], ["Photos"], ["Projets", "shelf"]];
                    lift();
                }], [700, () => {
                    daemon.dragging = true;
                    face.dragAt(from.x, from.y);
                }], [1400, 2200, t => glide(from, tile())(t)]].concat(hold ? [] : [[2450, () => drop()]]);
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
            // The drag rests on Share, the drive takes the panel; it rests on Documents,
            // then on Factures, each opens under it; let go, the file is sent there and has its check
            "fs-ressort": toCloud(true).concat([[3500, 4100, reach(() => rowAt("Documents"))], [5300, 5900, reach(() => rowAt("Factures"))], [7100, 7700, reach(() => Qt.point(win.width * 0.7, win.height * 0.6))], [8300, () => drop()], [13400]]),
            // Let go on the tile at once: the drive opens, the file waits in its bar, the recent
            // folders come first; Enter opens one, Ctrl+Enter puts the file there
            "fs-drop": toCloud(false).concat([[4200, () => press(Qt.Key_Down)], [4900, () => press(Qt.Key_Up)], [5800, () => press(Qt.Key_Return)], [7600, () => chord(Qt.Key_Return, Qt.ControlModifier)], [12800]]),
            // Typed words find a folder among the recent ones and those already read
            "fs-search": toCloud(false).concat(type(4000, "contr"), [[6000, () => press(Qt.Key_Return)], [7800, () => chord(Qt.Key_Return, Qt.ControlModifier)], [13000]]),
            // The drive never read since the shell started: its first listing takes its 3.9 s,
            // and the file is put at the root meanwhile
            "fs-cold": toCloud(false, true).concat([[3400, () => chord(Qt.Key_Return, Qt.ControlModifier)], [10500]]),
            // The places from the keys: ↑ reaches the row of tiles, → to Proton, Enter opens it (its
            // tile hops to the header and is the breadcrumb's first pill, the folder's rows rise
            // into place, a thin line says it is read again), down two folders, a file, back up
            // with Backspace onto the folder just left, and Esc gives the shelf back
            "places": [[0, () => win.known()], [500, () => press(Qt.Key_Up)], [900, () => press(Qt.Key_Right)], [1200, () => press(Qt.Key_Right)], [1500, () => press(Qt.Key_Right)], [2300, () => press(Qt.Key_Return)], [4300, () => press(Qt.Key_Return)], [5500, () => press(Qt.Key_Down)], [6000, () => press(Qt.Key_Return)], [7200, () => press(Qt.Key_Down)], [7500, () => press(Qt.Key_Down)], [7800, () => press(Qt.Key_Down)], [9200, () => press(Qt.Key_Backspace)], [10300, () => press(Qt.Key_Backspace)], [11400, () => press(Qt.Key_Escape)], [13000]],
            // Six places in the default panel: the tiles that kept only their badge open under the
            // keys and close behind them; the drive is opened, then ejected from the header
            "places-keys": [[0, () => win.plugged()], [600, () => press(Qt.Key_Up)], [1300, () => press(Qt.Key_Right)], [2000, () => press(Qt.Key_Right)], [2700, () => press(Qt.Key_Right)], [3400, () => press(Qt.Key_Right)], [4100, () => press(Qt.Key_Right)], [4900, () => press(Qt.Key_Left)], [5700, () => press(Qt.Key_Return)], [7400, () => press(Qt.Key_Down)], [7800, () => press(Qt.Key_Down)], [8200, () => press(Qt.Key_Down)], [9400, () => daemon.places.eject()], [9400, () => face.arrived(0)], [11000]],
            // Proton for the first time since the shell started: 3.9 s with nothing to list, as
            // measured, then its rows; a file that is on the drive only is asked for (Enter, or
            // the start of a drag): the ring on its row, then it is a file like any other, kept
            "proton-cold": [[600, () => face.openPlace(3)], [5400, () => pick("Passeport.pdf")], [6200, () => press(Qt.Key_Return)], [9600, () => chord(Qt.Key_S, Qt.ControlModifier)], [11200]],
            // Files kept from a place (Ctrl+S): the row's icon flies to the Shelf pill, which is back
            // for the moment and counts it; the row keeps its check. A second one while the pill
            // is there adds up; two ticked rows leave as one; one kept before only nods its check
            "keep": [[0, () => win.browse("downloads")], [300, () => pick("facture-0412.pdf")], [1000, () => chord(Qt.Key_S, Qt.ControlModifier)], [1600, () => pick("fond-écran.jpg")], [2100, () => chord(Qt.Key_S, Qt.ControlModifier)], [4700, () => pick("sources.zip")], [5000, () => chord(Qt.Key_Space, Qt.ControlModifier)], [5300, () => press(Qt.Key_Down)], [5600, () => chord(Qt.Key_Space, Qt.ControlModifier)], [6300, () => chord(Qt.Key_S, Qt.ControlModifier)], [8800, () => press(Qt.Key_Escape)], [9000, () => pick("facture-0412.pdf")], [9600, () => chord(Qt.Key_S, Qt.ControlModifier)], [11000]],
            // The same from a path typed in the search (Ctrl+Enter): the field has the header's
            // room, so the pill comes back where its tab is
            "keep-path": [[0, () => daemon.tab = "shelf"], [300, () => face.search.text = win.madeUp.root + "/Downloads/f"], [2600, () => chord(Qt.Key_Return, Qt.ControlModifier)], [5200]],
            // The same from a folder's columns, the header folded: the pill comes on the preview's bar
            "keep-columns": [[0, () => win.album()], [300, () => press(Qt.Key_Space)], [1300, () => press(Qt.Key_Right)], [1700, () => press(Qt.Key_Down)], [2100, () => press(Qt.Key_Right)], [2900, () => press(Qt.Key_Down)], [3200, () => press(Qt.Key_Down)], [3800, () => chord(Qt.Key_S, Qt.ControlModifier)], [3800, () => win.shelvedToo("03 - Néons.flac")], [6200, () => press(Qt.Key_End)], [6200, () => press(Qt.Key_Up)], [6200, () => press(Qt.Key_Up)], [6800, () => chord(Qt.Key_S, Qt.ControlModifier)], [6800, () => win.shelvedToo("cover.jpg")], [9200]],
            // A shelf row carried to the Downloads chip: the drop pane takes the pane's place, the
            // file is copied there and the place says so
            "places-drop": (() => {
                    const from = Qt.point(win.width * 0.3, win.height * 0.5);
                    const chip = () => middle(win.find(face, "place-downloads"));
                    return [[0, () => lift()], [700, () => {
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [1500, 2600, t => glide(from, chip())(t)], [3600, () => drop()], [4600, () => face.openPlace(1)], [7400]];
                })(),
            // A file changed on this computer: Send back to Proton asks before it replaces the
            // online one, then sends it
            "proton-changed": [[0, () => win.known()], [600, () => face.openPlace(3)], [2400, () => pick("budget-2026.xlsx")], [4000, () => daemon.places.sendBack(win.placed("budget-2026.xlsx"))], [6000, () => press(Qt.Key_Return)], [11000]],
            // A file from another window carried to the drop pane's Share and let go on it: its row only
            // passes through the shelf (a dashed edge, the cloud in the ring), says it is up, then
            // leaves upward
            "send": (() => {
                    const from = Qt.point(win.width * 0.3, win.height * 0.85);
                    const tile = () => spot("share");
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
            // Ctrl+V on the Shelf tab: a copied picture lands on top as a drop of it would, and
            // becomes the current row; pasted again, nothing is added and its row says so. Then
            // Ctrl held: the foot names the key. The row is set as the store lands it: no
            // clipboard is read. The picture's words are read as in "ocr": a pasted note full of
            // text must not sit over "cannot read this picture".
            "paste": [[0, () => {
                        win.kept();
                        win.reads(win.shot().tsv, true);
                    }], [700, () => {
                        daemon.store.items.insert(0, Object.assign(daemon.store.row("p1", "image", "image-20261204-141502.png", daemon.store.cacheRoot + "/p1-image-20261204-141502.png", 482133, Date.now(), false, ""), {
                            "src": win.shot(true).src
                        }));
                        face.select(0);
                    }], [3000, () => daemon.point(["p1"], true)], [5200, () => mod(Qt.Key_Control, true)], [7000, () => mod(Qt.Key_Control, false)], [7600]],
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
            // The first shelf row (a picture) carried over the drop pane: resting on Actions opens
            // its choices, JPG is picked, the drop runs it, the row's ring then its result
            "drop": (() => {
                    const from = Qt.point(win.width * 0.45, win.height * 0.8);
                    const tile = () => spot("own");
                    const choice = label => spot("own", label);
                    return [[0, () => {
                                daemon.grabbed = {
                                    "model": daemon.shelfItems,
                                    "id": daemon.shelfItems.get(0).id
                                };
                                daemon.dragKind = daemon.shelfItems.get(0).kind;
                                daemon.dragging = true;
                                face.dragAt(from.x, from.y);
                            }], [900, 1900, t => glide(from, tile())(t)], [2700, 3100, t => glide(tile(), choice("WebP"))(t)], [3300, 3900, t => glide(choice("WebP"), choice("JPG"))(t)], [4500, () => daemon.dragDrop({
                                    "accept": () => {}
                                })], [10000]];
                })(),
            // Format… on the plugged stick, from inside it: the sheet (over the face here, as
            // the confirmation is) names the drive; its yes starts the made-up steps, which
            // show on the sheet, then, the sheet closed, on the card inside the drive and on
            // its tile in the row of places. Nothing runs: the steps are set as the daemon's
            // "formatting" IPC sets them. Only the zero fill has a share, as UDisks gives;
            // the file system and the mount wave the whole bar (progress -1)
            "format": (() => {
                    const erase = (from, to) => t => daemon.formatter.progress = from + (to - from) * t;
                    const step = name => () => {
                        daemon.formatter.step = name;
                        daemon.formatter.progress = -1;
                    };
                    return [[0, () => win.plugged()], [400, () => win.browse("usb")], [1300, () => {
                                daemon.formatSheet.parent = sheet;
                                daemon.formatter.open(daemon.places.usb);
                                daemon.formatSheet.open();
                            }], [3600, () => {
                                daemon.formatter.working = true;
                                step("unmount")();
                                // Unmounted, the drive lists nothing any more
                                daemon.places.rows.clear();
                            }], [4200, step("erase")], [4200, 5600, erase(0, 0.25)], [5600, () => daemon.formatSheet.close()], [5700, 7800, erase(0.25, 0.6)], [7800, () => press(Qt.Key_Escape)], [8200, 9800, erase(0.6, 1)], [9800, step("format")], [10800, step("mount")], [12000]];
                })(),
            // Three made-up actions started from the keys: each row's wavy ring, then its check
            "running": [[0, () => face.select(1)], [500, () => [1, 2, 4].forEach(i => daemon.run(daemon.shelfItems, i, Actions.quick[daemon.shelfItems.get(i).kind][i === 4 ? 2 : 0], ""))], [1200, () => face.select(2)], [6000]],
            // The folder columns (ui/Columns.qml) on the made-up music folder: Space, → into the
            // folder, → into the album, a track then the cover open beside the list, ← ← back up
            "columns": [[0, () => win.album()], [500, () => press(Qt.Key_Space)], [1500, () => press(Qt.Key_Right)], [2100, () => press(Qt.Key_Down)], [2800, () => press(Qt.Key_Right)], [3800, () => press(Qt.Key_Down)], [4100, () => press(Qt.Key_Down)], [4700, () => press(Qt.Key_Space)], [5900, () => press(Qt.Key_End)], [6200, () => press(Qt.Key_Up)], [6500, () => press(Qt.Key_Up)], [7800, () => press(Qt.Key_Right)], [8500, () => press(Qt.Key_Left)], [9300, () => press(Qt.Key_Left)], [10300, () => press(Qt.Key_Left)], [11200]],
            // The pane follows the current row down the shelf, Tab to the clipboard and down again
            "tabs": [[700, () => press(Qt.Key_Down)], [1300, () => press(Qt.Key_Down)], [1900, () => press(Qt.Key_Down)], [2700, () => press(Qt.Key_Tab)], [3500, () => press(Qt.Key_Down)], [4100, () => press(Qt.Key_Down)], [4700, () => press(Qt.Key_Down)], [5300, () => press(Qt.Key_Down)], [6100, () => press(Qt.Key_Tab)], [7200]],
            // Live Text: the words are read, their lines glow once, then a selection runs over two lines
            // The music card: Play, the cover grows and the bar waves, the lyrics fill word by
            // word and the glow breathes with the song; then Pause, and the cover steps back
            "music": [[0, () => win.tuned(2)], [500, () => win.sleeve()], [1600, () => win.card().toggle()], [1700, () => win.sleeve()], [10500, () => daemon.player.toggle()], [12500]],
            // The same in the wide preview (Space): the lyrics in their own column
            "music-wide": [[0, () => win.tuned(2)], [300, () => face.previewing = true], [500, () => win.sleeve()], [1600, () => win.card().toggle()], [1700, () => win.sleeve()], [10500, () => daemon.player.toggle()], [12500]],
            // The album moves on: the third song, then Next to the fourth, which holds no cover;
            // the card follows and its colour glides to the new one
            "music-next": [[0, () => win.tuned(3)], [500, () => win.sleeve()], [1200, () => win.card().toggle()], [1300, () => win.sleeve()], [4500, () => daemon.player.next()], [8500]],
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
                    }], [800, () => daemon.tick(daemon.clipItems.get(daemon.clipItems.count - 2).id)], [1400, () => daemon.tick(daemon.clipItems.get(daemon.clipItems.count - 1).id)], [2400, () => daemon.stack("compare")], [4600, () => press(Qt.Key_Space)], [7500]],
            // A letter in English selected: the soft bars, its paragraphs landing one by one, the
            // two blocks swapped and back, Ctrl+T choosing the translation, then its copy button
            "translate": [[0, () => win.foreign("slow")], [900, () => face.show(2)], [4400, () => face.translation.swap()], [5600, () => face.translation.swap()], [6600, () => face.key({
                            "key": Qt.Key_T,
                            "modifiers": Qt.ControlModifier
                        })], [7800, () => face.translation.copy()], [9600]]
        })
}
