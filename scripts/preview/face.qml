import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import qs.Common
import "../.."
import "../../ui"
import "../../core/Actions.js" as Actions
import "../../core/Batch.js" as Batch
import "../../core/Diff.js" as Diff
import "../../core/Queue.js" as Queue

// Offscreen picture of the face with the daemon's made-up rows, no shell involved.
// The real ShelfDaemon runs on the stand-ins of imports/ (no Island, no IPC) and
// this window hosts its ShelfFace, staged through the same hooks the IPC calls use.
// Usage: qml -I imports face.qml -- <width> <height> <state> <out.png> [light] [still]
// States: shelf-rest, clip-rest, clip-clear and shelf-clear (the sweep armed), drag (the drop
// pane of a picture, the pointer still on the rows), choices (its Actions open, the pointer on
// their second choice), running (the first
// action of the first row pinned at 50 %), cloud (Share's made-up accounts open, the pointer on
// the third), pane-alt (Alt held on the first shelf row: the drop pane with its digits),
// pane-group (two ticked rows dragged: Group in Image's place), pane-join (a row dragged over
// another, which joined it), listing (a made-up folder row and its entries in the pane),
// listing-wide (the same after Space), rename (F2 on the second row), menu (the Menu key on
// the first shelf row, a made-up phone reachable), menu-sub and menu-with (its Convert ›, or its
// Open with › and made-up apps, opened with Right), copyto (two favourite folders: the first row
// dragged, Copy to's folders open), qr (the made-up link's QR code in the pane), clip-made
// (Upper case on the first made-up text: its result on top, current, with its check),
// missing (only 7z, python3 and rclone found: the first row dragged over its Actions, open,
// the pointer on the second; the pane's buttons greyed under it), missing-menu
// (the same probe, the Menu key on the first shelf row: greyed actions and their Install entries),
// gone (the first shelf row's file went missing: the row and the pane's buttons greyed),
// code (a copied Python snippet in the pane's terminal view, coloured by a stand-in for bat),
// terminal and terminal-edit (the made-up command's card with its Copy button, then edited in place),
// terminal-lines and terminal-lines-edit (the same with a command of two indented lines),
// batch (five made-up shelf files, four ticked, F2 and "trip 08" typed in the field at the foot),
// named (two made-up clipboard rows given a name, as F2 gives a pinned entry).
// converted (a made-up picture just converted: the pane's result card),
// video, video-wide and video-fault (a made-up screen recording on the real shelf: its poster
// under the play button, the same after Space, and one ffmpeg cannot draw; video-playing with
// video=FILE among the arguments plays that file: the button gone, the wave bar),
// contact and contact-plain (a copied e-mail address's card: an alias service's, any other's),
// secret (a held token: its mask, its last three characters, the app it came from).
// ocr-rest (a made-up screenshot on the real shelf, its words read by a stand-in for tesseract:
// the clean picture and its Text button), ocr-reading (the sheen midway, the button's ring),
// ocr-glint (the paragraphs lit as the words arrive, held at their peak), ocr-hover (the
// pointer on a paragraph), ocr-on (the Text button on), ocr and ocr-select (a selection over
// two lines, its handles and its bubble), ocr-dark (the same on a dark screenshot), ocr-entity
// and ocr-date (an e-mail address and a date selected: what the bubble offers), ocr-translate
// (a stand-in translator's answer in the bubble; ocr-translate-wide after Space, ocr-translate-failed when it has none), ocr-wide (the selection after Space),
// ocr-zoom, ocr-loupe, ocr-none (a picture without text: no button), ocr-missing (no tesseract:
// the greyed Text button), then the pictures ocr-pictures.sh draws, read with the
// fixtures a real tesseract gave for them (tests/fixtures/ocr): ocr-desk-rest, ocr-desk-on and
// ocr-desk-select (a desktop with blurred text behind a note), ocr-ui-on and ocr-ui-wide (a
// real window's small labels, read a second time three times larger), ocr-doc-on (a photographed
// page; ocr-doc-select a selection over three of its turned lines, ocr-doc-wide after Space), ocr-qr (a poster with a QR code, text mode on),
// ocr-vert-on and ocr-vert-select (a Japanese note in columns, read once more as one block of
// them: its columns shown, then a selection from one column to the next), shelf-empty, clip-empty and search-empty (no row: how to
// fill the tab, or a search that found nothing), keys (the F1 sheet), undo (Delete on the first
// shelf row: the hint offers Ctrl+Z), expiry (store rows in their last 2 hours say when they go),
// flash-drives (Flash to USB… on a store ISO: the drives a stand-in lsblk lists, a large one
// warned, a read-only one greyed with why), flash-confirm (the same, Flash… pressed: DMS's
// confirmation), flash-running (confirmed, dd at 40 %: the drive, speed, time left, Cancel),
// flash-verified (written, then Verify found the same hash), flash-written (written, Verify
// offered), flash-verifying (the stick read back, 70 %), flash-mismatch (Verify found another
// hash: Flash again), flash-failed (dd stopped with an error) and flash-cancelled (Cancel
// pressed), iso-rest (the ISO with no action yet: its figures alone), flash-drag (an ISO dragged from
// its row with a favourite folder, its Actions open, the pointer on Flash to USB…).
// private (private mode on: the header's minutes left, the hint at the foot), diff and diff-wide
// (two made-up texts ticked and compared, in the pane then after Space), identical (two texts
// that differ only by their line endings).
// passing (a file dropped straight on Share, 42 % sent: a dashed edge, the cloud in the
// ring), sent and sent-words (files of the user's on the real shelf, four with a copy on a cloud
// account: the cloud on their corner, the account under their name, the pane's chip as the
// cloud alone beside the ISO's buttons or, in a panel wide enough for them all, in words), trash-card,
// trash-card-shift and trash-card-keys (the Menu key on the ISO: the file's card at the foot of
// its menu, at rest, with Shift held, and reached with the keys), ask-trash and ask-forever (its
// two confirmations), here (two files dropped again: their rows say so), hold-shift, hold-ctrl and
// hold-ctrl-alt (that modifier held alone on a PDF of the user's: the foot says what its keys do),
// hold-clip (Shift held on the Clipboard tab).
// "fr" among the arguments shows the plugin's French (translations/fr.json, read with
// QML_XHR_ALLOW_FILE_READ=1; face.sh and demo.sh pass both for SHELF_LANG=fr).
// batch-running (eight made-up pictures on the real shelf in one Convert batch: one done, one
// failed, two running, the card's "3 of 8", its bar, Cancel and Details open on the failed name),
// ready-share (a made-up picture on the real shelf, exiftool and rclone missing: the Menu key,
// then More ›, with Ready to share greyed and its two Install entries).
// The places (ui/Places.qml and store/PlaceStore.qml on FakePlaces.qml's made-up files;
// shelf-rest and shelf-empty show their row at rest): places-all, places-hover, places-keys,
// drag-places, proton-reconnect, proton-sent, proton-cold, proton-refresh, proton-folder,
// proton-deep, proton-filter, proton-download, proton-columns-pull, proton-large, proton-offline,
// proton-offline-unread, proton-changed, proton-confirm, downloads, folder-empty, denied,
// recents, screenshots, usb, menu-place (the Menu key on a row of Downloads), kept (three rows of Downloads kept on the shelf: their checks),
// columns-kept (the same on an entry of a folder's columns), columns-rename (F2 on an entry of
// a folder's columns: its name a field), and a file put in a folder of the drive: fs-ressort, fs-recents,
// fs-search, fs-cold, fs-offline, fs-sending, fs-tile, fs-held; each is described where `steps` sets it up.
// The music card (ui/peek/AudioPeek.qml) on music.sh's made-up album, mpv played by FakeMpv.qml:
// music-playing, music-words (word by word), music-paused, music-nocover, music-nolyrics,
// music-nompv, music-nobridge (no mpv-mpris), music-other (another song selected while one
// plays), music-other-long (the same, the playing song's name far longer than the card), music-sheet, music-wide, music-wide-sheet, music-narrow (a Finder column).
// "scrolled" among the arguments scrolls every view that overflows mid-way before the picture.
// "light" and "still" are read by the stub Theme.
// Frames mode (demo.sh): with "frames" among the arguments, <state> is a clip of Clips.qml and
// <out.png> a folder: the clip plays on the animation clock and is grabbed 30 times a second of
// that clock as 0000.png, 0001.png..., from `lead` ms on (the face has settled by then). QSG_FIXED_ANIMATION_STEP makes the clock step one frame at
// a time however long a grab takes, so every animation and Timer moves the same in every film.
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[2] ?? ""
    readonly property string out: args[3] ?? ""
    readonly property bool frames: args.indexOf("frames") >= 0
    // The made-up programs of the places (FakePlaces.qml), for Clips.qml
    readonly property alias madeUp: fake
    // The animation clock in ms (frames mode): it moves with the frames, not the wall clock
    property real clock: 0
    property int shots: 0
    property int saving: 0
    readonly property int lead: 600
    // Time between two steps: every Behavior settles, and the drop pane's hold timer (550 ms,
    // real time even with motion off) opens the choices. Offscreen animations lag behind
    // the clock, so "running" waits one more step for its 160 ms glide to reach 50 %.
    readonly property int settle: Theme.currentAnimationBaseDuration > 0 ? 1200 : 600

    // drop-SUBJECT-HOW-FAMILY[-wide]: the drop pane under the pane's header, a family open or none.
    // SUBJECT: picture (the made-up PNG), pdf, app (an AppImage on the real shelf), code (a copied
    // Python snippet in Source), place (a PDF of Downloads), recent (a file of Recents: Send to
    // Downloads or Proton), archive, iso, video (files of the real shelf); HOW: drag (the current
    // row dragged) or alt (Alt held); FAMILY: own (Actions), kind (the kind's own family), send,
    // none; -wide: after Space. Null for any other name; a family the subject has not (Alt in a
    // place has none) ends the run with an error that names it
    function dropScene(name) {
        const m = /^drop-(picture|pdf|app|code|place|recent|archive|iso|video)-(drag|alt)-(own|kind|send|none)(-wide)?$/.exec(name);
        if (!m)
            return null;
        const at = () => m[3] === "kind" ? face.dropMap.findIndex(f => !["own", "send", "group"].includes(f.id)) : face.dropMap.findIndex(f => f.id === m[3]);
        const subject = {
            "picture": [() => daemon.tab = "shelf", () => face.select(0)],
            "pdf": [() => daemon.tab = "shelf", () => face.select(1)],
            "app": [() => widened("file", "Cura-5.9.AppImage")],
            "code": steps["code"].slice(0, 2),
            "place": [() => browse("downloads"), () => face.select(placed("facture-0412.pdf"))],
            "recent": [() => browse("recents"), () => face.select(0)],
            "archive": [() => kept(), () => face.select(4)],
            "iso": [() => kept(), () => face.select(2)],
            "video": [() => kept(), () => face.select(5)]
        }[m[1]];
        const known = () => {
            if (m[3] !== "none" && at() < 0) {
                console.error("no " + m[3] + " family for " + m[1] + " under " + m[2] + " (" + face.dropMap.map(f => f.id).join(", ") + "): " + name);
                Qt.exit(2);
            }
        };
        const wide = m[4] ? [() => face.previewing = true] : [];
        const how = m[2] === "alt" ? [() => face.holding = {
                    "mods": ["alt"],
                    "spent": false
                }] : [() => {
                    const row = face.it;
                    daemon.grabbed = {
                        "model": face.items,
                        "id": row.id
                    };
                    daemon.dragKind = row.kind;
                    daemon.dragging = true;
                }, () => m[3] === "none" ? onto(find(face, "body")) : at() < 0 ? known() : over(face.dropMap[at()].id)];
        const open = m[3] === "none" ? [] : [known, () => face.mapOpen = face.dropMap[at()]?.choices.length > 1 ? at() : -1, () => m[2] === "drag" && at() >= 0 && over(face.dropMap[at()].id, 0)];
        return subject.concat(wide, how, open, [() => {}]);
    }

    // The first tile offered for the first shelf row: a function, the rows arrive after the bindings
    function tile() {
        return Actions.tiles(daemon.shelfItems.get(0).kind)[0];
    }

    // The header's sweep by its objectName: it sits inside the face, out of reach of an id
    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const hit = find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }

    // The first item under `item` that passes the test
    function finder(item, test) {
        if (test(item))
            return item;
        for (const child of item.children) {
            const hit = finder(child, test);
            if (hit)
                return hit;
        }
        return null;
    }

    // x, y in the face of the middle of cell i of n in a band starting at top
    // The open menu's submenu of that key, selected with the keys then opened with Right
    function sub(key) {
        face.menu.selectedMenuIndex = face.menu.usable.findIndex(e => e.key === key);
        face.key({
            "key": Qt.Key_Right,
            "modifiers": Qt.NoModifier
        });
    }
    // The pointer on the drop pane's family `id`, on its line or on its choice `choice` (a
    // label, or an index)
    function over(id, choice) {
        const at = face.dropMap.findIndex(f => f.id === id);
        const i = typeof choice === "string" ? face.dropMap[at].choices.findIndex(c => c.label === choice) : choice ?? -1;
        const p = face.dropPane.spot(at, i);
        face.dragAt(p.x, p.y);
    }
    // The pointer on the middle of an item of the face
    function onto(item) {
        const p = item.mapToItem(face, item.width / 2, item.height / 2);
        face.dragAt(p.x, p.y);
    }
    function picture() {
        daemon.dragKind = daemon.shelfItems.get(0).kind;
        daemon.dragging = true;
    }

    // A made-up folder on top of the shelf, its entries already read: the stub Process runs nothing
    function folder() {
        const entries = [["Factures", 0, true], ["devis-2026.pdf", 348160], ["photo-été.jpg", 2202009], ["notes.md", 912], ["sources.zip", 12582912], [".git", 0, true]];
        daemon.files.listings = {
            "/home/u/Projets": {
                "stamp": "1",
                "total": 24,
                "entries": entries.map(e => ({
                            "name": e[0],
                            "size": e[1],
                            "folder": e[2] ?? false
                        }))
            }
        };
        daemon.shelfItems.insert(0, daemon.item({
            "kind": "folder",
            "title": "Projets",
            "url": "file:///home/u/Projets"
        }));
        // The insert pushed the current row down: back up to the folder
        face.select(0);
    }

    // A stand-in for bat: the stub Process runs nothing, so keywords and strings get bat's
    // ANSI colours here, enough to picture the terminal view's palette
    QtObject {
        id: painter

        function spawn(argv, on) {
            const out = argv[0] !== "bat" ? "" : on.input.replace(/\b(import|from|def|if|not|return|with|as|for|in)\b/g, "\x1b[35m$1\x1b[0m").replace(/("[^"\n]*")/g, "\x1b[32m$1\x1b[0m");
            on.stdout?.(out);
            on.exit?.(0);
            return {
                "kill": () => {}
            };
        }
    }

    // A stand-in for scripts/translate.py: the stub Process runs nothing, so the status, the
    // worker's answers (a French written here for the made-up texts, paragraph by paragraph) and
    // an install's progress lines are played. engine and pairs say what is "installed"; say is
    // how much the worker answers: "all", "some" (the first paragraphs, then it waits), "none",
    // "fail" (it ends), "slow" (a paragraph every 400 ms, for a film)
    QtObject {
        id: speaker

        property bool engine: true
        property var pairs: [["en", "fr"]]
        property string say: "all"
        // The install or download that runs, for a state or a clip to feed its lines
        property var fetch: null
        readonly property var french: ({
                "Hi Camille,": "Bonjour Camille,",
                "Thanks for sending the draft so quickly. I read it on the train this morning and I think the second part is much clearer than before.": "Merci d'avoir envoyé le brouillon si vite. Je l'ai lu dans le train ce matin et je trouve la deuxième partie bien plus claire qu'avant.",
                "Could you add a short summary at the top before we share it with the others? Friday would be perfect.": "Pourrais-tu ajouter un court résumé en haut avant de le partager avec les autres ? Vendredi serait parfait.",
                "Please restart the service before you apply the update, otherwise the changes will not take effect.": "Veuillez redémarrer le service avant d'appliquer la mise à jour, sinon les modifications ne prendront pas effet.",
                "Bitte starten Sie den Dienst neu, bevor Sie das Update anwenden.": "Veuillez redémarrer le service avant d'appliquer la mise à jour.",
                "# Meeting notes": "# Notes de réunion",
                "The new release ships on Monday. Everyone tests the installer on a spare machine first.": "La nouvelle version sort lundi. Chacun teste d'abord l'installeur sur une machine de secours."
            })
        readonly property Timer pace: Timer {
            property var todo: []
            interval: 400
            repeat: true
            onTriggered: todo.length > 0 ? todo.shift()() : stop()
        }

        function spawn(argv, on) {
            const command = argv.find(a => ["status", "serve", "install", "model"].includes(a)) ?? argv[0];
            const handle = {
                "kill": () => {},
                "write": () => {}
            };
            if (command === "status") {
                if (engine)
                    on.stdout?.(JSON.stringify({
                        "engine": true,
                        "pairs": pairs
                    }));
                on.exit?.(engine ? 0 : -1);
            } else if (command === "install" || command === "model") {
                fetch = on;
            } else if (command === "serve") {
                handle.write = line => {
                    const ask = JSON.parse(line);
                    const parts = ask.text.split("\n").map(p => p.trim() === "" ? "" : french[p] ?? p);
                    const sends = parts.map(part => () => on.stdout(JSON.stringify({
                                "id": ask.id,
                                "part": part
                            })));
                    const end = () => on.stdout(JSON.stringify({
                            "id": ask.id,
                            "ok": true,
                            "text": parts.join("\n")
                        }));
                    if (say === "fail")
                        on.exit(1);
                    else if (say === "slow") {
                        // An empty line goes with the paragraph after it, as the real worker's does at once
                        const turns = [];
                        let held = [];
                        sends.forEach((send, i) => {
                            held.push(send);
                            if (parts[i] !== "") {
                                const lot = held;
                                turns.push(() => lot.forEach(one => one()));
                                held = [];
                            }
                        });
                        pace.todo = turns.concat([end]);
                        pace.restart();
                    } else if (say !== "none") {
                        sends.slice(0, say === "some" ? 3 : sends.length).forEach(send => send());
                        if (say === "all")
                            end();
                    }
                };
            } else {
                on.exit?.(command === "unshare" ? 0 : 1);
            }
            return handle;
        }
    }
    readonly property string letter: "Hi Camille,\n\nThanks for sending the draft so quickly. I read it on the train this morning and I think the second part is much clearer than before.\n\nCould you add a short summary at the top before we share it with the others? Friday would be perfect."

    // The Clipboard tab with a made-up letter in English on top of the history (under the two
    // held secrets), French as the user's language, translate.py played by `speaker`
    function foreign(say, engine, pairs) {
        speaker.say = say ?? "all";
        speaker.engine = engine ?? true;
        speaker.pairs = pairs ?? [["en", "fr"]];
        daemon.tab = "clipboard";
        daemon.settings = Object.assign({}, daemon.settings, {
            "myLanguage": "fr"
        });
        daemon.tools.present = Object.assign({}, daemon.tools.present, {
            "python3": true
        });
        daemon.tools.runner = speaker;
        daemon.translator.probe();
        daemon.clipItems.insert(2, daemon.item({
            "title": letter,
            "sub": daemon.mockLine("text", 0),
            "lang": "en"
        }));
    }

    // Two made-up texts ticked and compared: python3 played by `differ`
    function compared(a, b, loose) {
        daemon.tab = "clipboard";
        daemon.tools.present = Object.assign({}, daemon.tools.present, {
            "python3": true
        });
        daemon.tools.runner = differ;
        // Older than the made-up rows above them, so the list stays newest first
        [a, b].forEach(text => daemon.clipItems.append(daemon.item({
                "title": text,
                "sub": daemon.mockLine("text", 90)
            })));
        // Left unticked: a clip ticks them itself
        if (loose)
            return;
        [2, 1].forEach(k => daemon.tick(daemon.clipItems.get(daemon.clipItems.count - k).id));
        daemon.stack("compare");
    }
    readonly property string trip: "[voyage]\ndestination = \"Lisbonne\"\ndépart = 2026-12-18\nretour = 2026-12-23\nbudget = 900\n\n[bagages]\nvalise = 1\nsac à dos = 1\n\n[à faire]\nréserver l'hôtel\nacheter les billets\n"
    readonly property string trip2: "[voyage]\ndestination = \"Porto\"\ndépart = 2026-12-18\nretour = 2026-12-27\nbudget = 1200\n\n[bagages]\nsac à dos = 1\n\n[à faire]\nréserver l'hôtel près de la gare\nacheter les billets\nchanger des euros\n"

    // A stand-in for the compare script: the stub Process runs nothing, so its answer for the
    // two trips (printed once by the real script) is written here; equal lines match whole
    QtObject {
        id: differ

        function spawn(argv, on) {
            const d = JSON.parse(on.input);
            const n = Diff.lines(d.a).length;
            const same = Diff.lines(d.a).join("\n") === Diff.lines(d.b).join("\n");
            on.stdout?.(JSON.stringify(same ? {
                "ops": [["e", 0, n, 0, n]],
                "marks": []
            } : {
                "ops": [["e", 0, 1, 0, 1], ["r", 1, 2, 1, 2], ["e", 2, 3, 2, 3], ["r", 3, 5, 3, 5], ["e", 5, 7, 5, 7], ["d", 7, 8, 7, 7], ["e", 8, 11, 7, 10], ["r", 11, 12, 10, 11], ["e", 12, 13, 11, 12], ["i", 13, 13, 12, 13]],
                "marks": [[1, 1, [[15, 23]], [[15, 20]]], [3, 3, [[17, 19]], [[17, 19]]], [4, 4, [[9, 12]], [[9, 13]]], [11, 10, [], [[16, 32]]]]
            }));
            on.exit?.(0);
            return {
                "kill": () => {}
            };
        }
    }

    // Its fills are picture content for the offscreen preview, not UI colours.
    // A made-up screenshot, drawn as an SVG, and the TSV tesseract would print for it: each
    // word's box is worked out from the same numbers that place it (monospace, 0.6 em a letter)
    function shot(dark) {
        const lines = [[60, 50, 44, "Réunion d'équipe"], [60, 130, 26, "Jeudi 3 décembre à 14 h 30"], [60, 172, 26, "Salle Horizon, 2e étage"], [60, 250, 26, "Ordre du jour : budget 2027,"], [60, 292, 26, "recrutements et planning."], [60, 380, 22, "Contact : accueil@example.org"]];
        let svg = "<svg xmlns='http://www.w3.org/2000/svg' width='800' height='480'><rect width='800' height='480' fill='" + (dark ? "#1d1f23" : "#f7f5f2") + "'/><rect width='800' height='16' fill='#3b6ea5'/>";
        let tsv = "level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext\n1\t1\t0\t0\t0\t0\t0\t0\t800\t480\t-1\t\n";
        lines.forEach(([x, y, size, text], n) => {
            const block = n === 0 ? 1 : n < 3 ? 2 : n < 5 ? 3 : 4;
            text.split(" ").forEach((word, k) => {
                svg += "<text x='" + x + "' y='" + (y + size * 0.8) + "' font-family='monospace' font-size='" + size + "' fill='" + (dark ? "#e8eaed" : "#202124") + "'>" + word.replace(/&/g, "&amp;") + "</text>";
                tsv += [5, 1, block, 1, n + 1, k + 1, Math.round(x), y, Math.round(word.length * size * 0.6), size, 93, word].join("\t") + "\n";
                x += (word.length + 1) * size * 0.6;
            });
        });
        return {
            "src": "data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg + "</svg>"),
            "tsv": tsv
        };
    }

    // The picture on the real shelf (made-up rows are never read), tesseract played by `reader`
    // tesseract is there, or not, and reads these words on any picture
    function reads(tsv, found) {
        daemon.tools.runner = reader;
        daemon.tools.present = found ? {
            "tesseract": true
        } : {
            "dnf": true
        };
        reader.tsv = tsv;
    }

    function scanned(tsv, found, dark) {
        daemon.mock = false;
        daemon.tab = "shelf";
        reads(tsv, found);
        daemon.store.items.insert(0, Object.assign(daemon.store.row("i1", "image", "note-reunion.png", "/made/up/note-reunion.png", 48211, Date.now(), false, ""), {
            "src": shot(dark).src
        }));
        face.select(0);
    }
    // A file of the plugin, read whole
    function fixture(path) {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../../" + path), false);
        xhr.send();
        return xhr.responseText;
    }
    // One of the pictures ocr-pictures.sh drew in the made-up home, on the real shelf, read
    // with what a real tesseract (and zbarimg, for the poster) said of it
    function pictured(name) {
        daemon.mock = false;
        daemon.tab = "shelf";
        daemon.tools.runner = reader;
        daemon.tools.present = {
            "tesseract": true,
            "zbarimg": true,
            "ffmpeg": true
        };
        reader.tsv = fixture("tests/fixtures/ocr/" + name + ".tsv");
        reader.big = name === "ui" ? fixture("tests/fixtures/ocr/ui-big.tsv") : "";
        reader.xml = name === "qr" ? fixture("tests/fixtures/ocr/qr.xml") : "";
        // Text in columns: tesseract with its script detection and the Japanese packs
        if (name === "kana-vert") {
            reader.up = fixture("tests/fixtures/ocr/kana-vert-up.tsv");
            daemon.tools.present = Object.assign({}, daemon.tools.present, {
                "lang:eng": true,
                "lang:fra": true,
                "lang:osd": true,
                "lang:jpn": true,
                "lang:jpn_vert": true
            });
        }
        daemon.store.items.insert(0, Object.assign(daemon.store.row("i1", "image", "capture-" + name + ".png", fake.root + "/ocr/" + name + ".png", 204510, Date.now(), false, ""), {
            "src": "file://" + fake.root + "/ocr/" + name + ".png"
        }));
        face.select(0);
    }
    // The glint is over: the picture at rest
    function calm() {
        const text = find(face, "liveText");
        finder(text, o => o.property === "beat")?.stop();
        text.beat = 0;
    }
    // The selection of the first entity of that kind
    function entity(kind) {
        const e = daemon.ocr.entities.find(o => o.kind === kind);
        daemon.ocr.take(e.from, e.to);
    }

    // The wide preview (Space) of a file of the real shelf, or of a place's (place: its name in
    // Downloads), its own preview read by `paper`; a PDF's page is the made-up home's page.svg
    function widened(kind, name, place) {
        daemon.mock = false;
        daemon.tools.runner = paper;
        daemon.tools.present = {
            "pdftoppm": true,
            "pdfinfo": true
        };
        if (place) {
            browse("downloads");
            return face.select(placed(name));
        }
        daemon.tab = "shelf";
        daemon.store.items.insert(0, daemon.store.row("w1", kind, name, fake.root + "/Documents/" + name, 55296, Date.now() - 7200000, false, ""));
        face.select(0);
    }
    // A made-up music folder on the real shelf for the folder columns (ui/Columns.qml): an
    // album (pictures.sh draws its cover), an empty folder, one that may not be read, one that
    // went, a note. `paper` answers for the programs the previews run
    function album() {
        daemon.mock = false;
        daemon.tools.runner = paper;
        daemon.tools.present = {
            "pdftoppm": true,
            "pdfinfo": true,
            "ffprobe": true,
            "ffmpeg": true
        };
        const music = fake.root + "/Musique";
        const tracks = ["01 - Aube", "02 - Les quais", "03 - Néons", "04 - Dernier métro", "05 - Insomnie", "06 - Toits", "07 - Petit matin", "08 - Minuit"];
        fake.local = Object.assign({}, fake.local, {
            [music]: [["Nuit Blanche (2024)", -1, 0], ["Lives", -1, 0], ["Privé", -1, 0], ["Vieux mixes", -1, 0], ["notes.md", 912, 0], [".directory", 60, 0]],
            [music + "/Nuit Blanche (2024)"]: tracks.map((t, i) => [t + ".flac", 31457280 + i * 2202009, 0]).concat([["cover.jpg", 482304, 0], ["livret.pdf", 1258291, 0], ["paroles.txt", 2140, 0], [".directory", 60, 0]]),
            [music + "/Lives"]: []
        });
        fake.vanished = [music + "/Vieux mixes"];
        daemon.tab = "shelf";
        daemon.store.items.insert(0, daemon.store.row("m1", "folder", "Musique", music, 0, Date.now() - 7200000, false, ""));
        face.select(0);
    }
    // A file of the album on the real shelf, as Ctrl+S on its entry puts it there (the store's own
    // stat of a made-up file never answers here)
    function shelvedToo(name) {
        const path = fake.root + "/Musique/Nuit Blanche (2024)/" + name;
        daemon.store.append("k" + daemon.store.items.count, Actions.kindOf(name), name, path, 0, "");
    }
    // The keys one after the other, as the keyboard sends them
    function keys(list) {
        list.forEach(key => face.key({
                    "key": key,
                    "modifiers": Qt.NoModifier
                }));
    }

    // The stand-in pdftoppm never ends: the page it would have drawn is the made-up home's
    function paged() {
        const peek = finder(face, i => i.visible && i.done !== undefined && i.place !== undefined && i.form === "pdf");
        if (peek)
            peek.done = {
                "path": peek.path,
                "form": "pdf",
                "key": "made-up",
                "png": "file://" + fake.root + "/page.svg",
                "file": "",
                "page": 1,
                "pages": 3
            };
    }
    // The size the window host would grow to (ui/ShelfWindow.qml) on a 1920 x 1080 screen
    function grow() {
        win.width = Math.max(win.width, Math.min(face.wantWidth, 860));
        win.height = Math.max(win.height, Math.min(face.wantHeight, Math.round(1080 * 0.92)));
    }

    // A made-up screen recording on the real shelf (ui/peek/MediaPeek.qml): stat, ffprobe and
    // mkdir answer, ffmpeg draws nothing: its poster is a picture of the made-up home, or none
    // (drawn false: ffmpeg fails, the stage says so)
    function filmed(drawn) {
        daemon.mock = false;
        daemon.tab = "shelf";
        camera.drawn = drawn;
        daemon.tools.runner = camera;
        daemon.tools.present = {
            "ffprobe": true,
            "ffmpeg": true
        };
        // "video=FILE": a real video in the made-up one's place, so video-playing has a picture
        const real = args.find(a => a.startsWith("video="))?.slice(6) ?? "/made/up/browserGlass-format-bug.mp4";
        daemon.store.items.insert(0, daemon.store.row("v1", "video", "browserGlass-format-bug.mp4", real, 20971520, Date.now(), false, ""));
        face.select(0);
    }
    function poster() {
        const view = finder(face, o => o.scrubbing !== undefined && o.made !== undefined);
        if (!camera.drawn)
            return;
        view.fault = "";
        view.made[view.step] = view.shot = "file://" + fake.root + "/ocr/desk.png";
    }
    QtObject {
        id: camera

        property bool drawn: true

        function spawn(argv, on) {
            if (argv[0] === "stat")
                on.stdout?.("1764700000 20971520");
            else if (argv[0] === "ffprobe")
                on.stdout?.(JSON.stringify({
                    "streams": [{
                            "codec_type": "video",
                            "codec_name": "h264",
                            "width": 2880,
                            "height": 1920,
                            "avg_frame_rate": "11949/100"
                        }],
                    "format": {
                        "duration": "33"
                    }
                }));
            on.exit?.(argv[0] === "ffmpeg" ? 1 : 0);
            return {
                "kill": () => {}
            };
        }
    }

    // stat, pdfinfo and head for the wide preview's files (widened): the stub Process runs nothing
    QtObject {
        id: paper

        function spawn(argv, on) {
            if (argv[0] === "ffprobe")
                on.stdout?.(JSON.stringify({
                    "streams": [{
                            "codec_type": "audio",
                            "codec_name": "flac",
                            "sample_rate": "44100",
                            "channels": 2,
                            "channel_layout": "stereo"
                        }],
                    "format": {
                        "duration": "214",
                        "bit_rate": "1411000",
                        "tags": {
                            "TITLE": "Néons",
                            "ARTIST": "Les Veilleurs",
                            "ALBUM": "Nuit Blanche",
                            "DATE": "2024",
                            "track": "3/8"
                        }
                    }
                }));
            else if (argv[0] === "stat")
                on.stdout?.("1764700000 55296");
            else if (argv[0] === "pdfinfo")
                on.stdout?.("Pages:          3");
            else if (argv[0] === "pdftoppm")
                return {
                    "kill": () => {}
                };
            else if (argv[0] === "head")
                on.stdout?.("# Notes de réunion\n\nJeudi 3 décembre, salle Horizon.\n\n## Ordre du jour\n\n- Budget 2027\n- Recrutements\n- Planning du premier trimestre\n\n## Décisions\n\n1. Le budget est validé en l'état.\n2. Deux postes ouverts en janvier.\n3. Point d'étape le 15.\n\n> Prochaine réunion : jeudi 10, même salle.\n");
            on.exit?.(0);
            return {
                "kill": () => {}
            };
        }
    }

    // A stand-in for the daemon's translator (run/Translate.qml), for the Live Text bubble: it answers at once
    QtObject {
        id: tongue

        property int revision: 0
        property var results: ({})
        // How it answers: "done", or "translating" and "failed" for the states on the way
        property string reply: "done"

        function ask(key, text) {
            results[key] = {
                "state": reply,
                "from": "fr",
                "to": "en",
                "text": "Agenda: 2027 budget, recruitment and planning."
            };
            revision++;
        }
    }

    // The music card's stand-ins. mpv's socket is FakeMpv.qml; `dj` plays the programs around
    // it with what the real ones said of the made-up album (music.sh wrote it beside each
    // song): ffprobe's JSON, the loudness ffmpeg heard, the .lrc that head reads, the folder
    // find lists. No cover is drawn: `tuned` shows the album's own picture. Nothing online.
    FakeMpv {
        id: mpvFake

        length: 20
    }

    // The music's clock in ms: the pictures move it by hand, a film gives its own
    property real tune: 0
    readonly property string albumDir: fake.root + "/Music/Made Up Album"
    readonly property var songs: ["01 - First Light.flac", "02 - Second Wind.flac", "03 - Third Shore.flac", "04 - Fourth Wall.flac"]

    function slurp(path) {
        const ask = new XMLHttpRequest();
        ask.open("GET", "file://" + path.split("/").map(encodeURIComponent).join("/"), false);
        ask.send();
        return ask.responseText;
    }

    QtObject {
        id: dj

        function spawn(argv, on) {
            const last = argv[argv.length - 1];
            let out = "", code = 0;
            if (argv[0] === "ffprobe")
                out = win.slurp(last + ".probe.json");
            else if (argv[0] === "nice")
                out = win.slurp(argv[argv.indexOf("-i") + 1] + ".env.txt");
            else if (argv[0] === "head")
                out = win.slurp(last);
            else if (argv[0] === "find")
                out = win.songs.join("\0") + "\0";
            else if (argv[0] === "mpv")
                // It runs until the film ends
                return {
                    "kill": () => {}
                };
            else if (argv[0] === "ffmpeg" || argv[0] === "dms")
                code = 1;
            if (argv[0] === "head" && out === "")
                code = 1;
            if (out !== "")
                on.stdout?.(out);
            on.exit?.(code);
            return {
                "kill": () => {}
            };
        }
    }

    // The music card on screen
    function card() {
        return finder(face, i => i.visible && i.linked !== undefined && i.shown !== undefined && i.host !== null);
    }

    // Song n of the made-up album on the real shelf, selected; `lacks`: programs not installed
    function tuned(n, lacks) {
        daemon.mock = false;
        daemon.tab = "shelf";
        daemon.tools.runner = dj;
        const present = {
            "ffprobe": true,
            "ffmpeg": true,
            "mpv": true,
            "dnf": true,
            "mpv-mpris": true,
            "mpris:/usr/lib64/mpv/mpris.so": true
        };
        (lacks ?? []).forEach(name => delete present[name]);
        daemon.tools.present = present;
        daemon.player.link = mpvFake;
        daemon.player.now = () => win.frames ? win.clock : win.tune;
        // A film: the stand-in's playhead runs on the film's clock
        mpvFake.now = win.frames ? () => win.clock : null;
        const name = songs[n - 1];
        daemon.store.items.insert(0, daemon.store.row("m" + n, "audio", name, albumDir + "/" + name, 912384, Date.now() - 3600000, false, ""));
        face.select(0);
    }

    // ffmpeg's stand-in draws nothing: the songs that hold a cover show the album's own
    function sleeve() {
        const c = card();
        if (c && c.info?.picture)
            c.cover = "file://" + albumDir + "/album-cover.png";
    }

    // The studio's pictures at the sheet's foot, drawn by music.sh: ffmpeg does not run here
    function studio() {
        const c = card();
        c.wave = "file://" + albumDir + "/studio-wave.png";
        c.spectrum = "file://" + albumDir + "/studio-spectrum.png";
    }

    // Play pressed, then so many seconds of the song
    function spin(seconds) {
        card().toggle();
        sleeve();
        mpvFake.time = seconds;
        daemon.player.ask();
        win.tune += 1;
    }

    // The same card alone in a narrow column, as a Finder column holds it: a host of its own
    // stands in for ui/FilePreview.qml
    property bool narrow: false
    QtObject {
        id: slim

        readonly property string path: win.albumDir + "/" + win.songs[0]
        readonly property var it: ({ "id": "m1", "name": win.songs[0] })
        readonly property var face: ({ "previewing": false, "moving": Theme.currentAnimationBaseDuration > 0, "busy": false })
        readonly property var tools: win.shelf.tools
        readonly property var store: win.shelf.store
        readonly property var daemon: win.shelf
    }
    // The daemon by another name: inside `slim` its own `daemon` property hides the id
    readonly property var shelf: daemon

    // A stand-in for tesseract: the stub Process runs nothing, so its answer is written here
    QtObject {
        id: reader

        property string tsv: ""
        // What it says of the larger copy of a picture whose text is small (run/Ocr.qml
        // larger: that copy is drawn in the cache folder; ffmpeg, like any other program
        // here, just ends well)
        property string big: ""
        // What zbarimg says, and whether tesseract never ends (the picture is being read)
        property string xml: ""
        property bool slow: false
        // What it reads as one block of vertical text (--psm 5); its script detection (--psm 0)
        // says Japanese
        property string up: ""

        function spawn(argv, on) {
            if (argv[0] === "tesseract" && slow)
                return {
                    "kill": () => {}
                };
            const psm = argv.includes("--psm") ? argv[argv.indexOf("--psm") + 1] : "";
            if (argv[0] === "tesseract")
                on.stdout?.(psm === "0" ? "Script: Japanese\n" : psm === "5" ? up : argv[1].startsWith(daemon.store.cacheRoot + "/") ? big : tsv);
            if (argv[0] === "zbarimg")
                on.stdout?.(xml);
            on.exit?.(0);
            return {
                "kill": () => {}
            };
        }
    }

    // Stand-ins for what Flash to USB runs (the stub Process runs nothing): realpath, stat,
    // findmnt and lsblk answer at once; the relay (dd) and hash.py wait for the scene to speak
    QtObject {
        id: usbFake

        property var held: null

        function spawn(argv, on) {
            const answer = {
                "realpath": "/home/u/Téléchargements/Fedora-Workstation-Live-x86_64-41.iso",
                "stat": "2100000000 regular file",
                "findmnt": "/dev/nvme0n1p3",
                "lsblk": JSON.stringify(drives())
            }[argv[0]];
            if (argv[0] === "python3")
                held = on;
            else {
                if (answer !== undefined)
                    on.stdout?.(answer);
                on.exit?.(0);
            }
            return {
                "kill": () => {}
            };
        }
    }

    // lsblk -J -b: the laptop's NVMe (the system and the image), a stick, a 1 TB USB SSD, a
    // stick with its write-protect switch on
    function drives() {
        const n = (name, size, more) => Object.assign({
                name,
                "path": "/dev/" + name,
                size,
                "model": null,
                "vendor": null,
                "tran": null,
                "rm": false,
                "hotplug": false,
                "type": "disk",
                "mountpoints": [null],
                "pkname": null,
                "ro": false,
                "serial": null,
                "id-link": null
            }, more);
        const usb = {
            "tran": "usb",
            "rm": true,
            "hotplug": true
        };
        return {
            "blockdevices": [n("nvme0n1", 512e9, {
                    "model": "KINGSTON SNV2S512G",
                    "tran": "nvme",
                    "children": [n("nvme0n1p1", 1e9, {
                            "type": "part",
                            "mountpoints": ["/boot/efi"],
                            "pkname": "nvme0n1"
                        }), n("nvme0n1p3", 511e9, {
                            "type": "part",
                            "mountpoints": ["/", "/home"],
                            "pkname": "nvme0n1"
                        })]
                }), n("sda", 30.8e9, Object.assign({
                    "model": "Ultra",
                    "vendor": "SanDisk",
                    "serial": "4C530001",
                    "id-link": "usb-SanDisk_Ultra_4C530001-0:0"
                }, usb)), n("sdb", 1000.2e9, {
                    "model": "PSSD T7",
                    "vendor": "Samsung",
                    "serial": "S5SXNS0R",
                    "id-link": "usb-Samsung_PSSD_T7_S5SXNS0R-0:0",
                    "tran": "usb",
                    "hotplug": true
                }), n("sdf", 15.6e9, Object.assign({
                    "model": "Flash Disk",
                    "vendor": "USB",
                    "serial": "AA00000000",
                    "id-link": "usb-USB_Flash_Disk_AA00000000-0:0",
                    "ro": true
                }, usb))]
        };
    }

    // A store ISO (made-up rows have no file), its drive list open in the pane
    function flashing() {
        daemon.mock = false;
        daemon.tab = "shelf";
        daemon.tools.present = {
            "udisksctl": true,
            "python3": true
        };
        daemon.tools.runner = usbFake;
        daemon.store.items.insert(0, daemon.store.row("f1", "iso", "Fedora-Workstation-Live-x86_64-41.iso", "/home/u/Téléchargements/Fedora-Workstation-Live-x86_64-41.iso", 2100000000, Date.now(), false, ""));
        face.select(0);
        daemon.flashPick(0);
    }

    // Confirmed on the stick: the write waits in usbFake.held
    function written() {
        flashing();
        daemon.flashStart("f1", daemon.usb.found.drives[0], daemon.usb.found.image);
        usbFake.held.stderr("4194304 bytes (4.2 MB, 4.0 MiB) copied, 1 s, 4.2 MB/s");
    }

    // Made-up pictures on the real shelf (made-up rows have no Catalogue actions), the first current
    function pictures(names) {
        daemon.mock = false;
        daemon.tab = "shelf";
        // Each one drawn as a small SVG sky over a sea, its hue turned a little per picture (Qt's
        // SVG reader takes no hsl(), so Qt.hsla() gives the hex). Picture content, not UI colours
        const hue = (h, s, l) => Qt.hsla((h % 360) / 360, s, l, 1).toString();
        const svg = i => "data:image/svg+xml;charset=utf-8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='320' height='200'><defs><linearGradient id='s' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='" + hue(200 + i * 18, 0.7, 0.62) + "'/><stop offset='1' stop-color='" + hue(30 + i * 9, 0.85, 0.7) + "'/></linearGradient></defs><rect width='320' height='200' fill='url(#s)'/><circle cx='230' cy='118' r='26' fill='#fff6d5'/><rect y='130' width='320' height='70' fill='" + hue(205 + i * 6, 0.55, 0.38) + "'/></svg>");
        names.forEach((n, i) => daemon.store.items.append(Object.assign(daemon.store.row("p" + i, "image", n, "/made/up/" + n, 2400000 + i * 91000, Date.now() - i * 60000, false, ""), {
                "src": svg(i)
            })));
        face.select(0);
    }

    // A place opened as a click on its tile opens it, then the folders of `path` entered one by one
    function browse(id, path) {
        face.openPlace(daemon.places.tiles.findIndex(t => t.id === id));
        (path ?? []).forEach(name => face.openRow(placed(name)));
    }

    // The row of that name in the folder shown
    function placed(name) {
        for (let i = 0; i < daemon.places.rows.count; i++)
            if (daemon.places.rows.get(i).title === name)
                return i;
        return -1;
    }

    // A drive and a phone are there: the row of places holds its six tiles
    function plugged() {
        fake.stick = fake.phone = true;
        daemon.places.glance(true);
    }

    // The Proton folders "read since the shell started": they show at once, and a file can be
    // put in them without asking the drive (Sauvegardes is not among them)
    function known() {
        // Read at once, in a film too: they were read before it starts
        const was = [fake.instant, fake.coldMs];
        fake.instant = true;
        fake.coldMs = 0;
        [[], ["Documents"], ["Documents", "Factures"], ["Photos"], ["Projets"]].forEach(path => daemon.places.readCloud(path, list => daemon.places.remember(daemon.places.keyOf("proton", path), list)));
        fake.instant = was[0];
        fake.coldMs = was[1];
    }

    // A file dropped on Share waits for its folder, the drive at `path`
    function carried(path) {
        daemon.places.recent = [["Documents", "Factures"], ["Photos"], ["Projets", "shelf"]];
        daemon.places.receive("cloud", [{
                "path": fake.root + "/Documents/devis-2026.pdf",
                "name": "devis-2026.pdf"
            }]);
        if ((path ?? []).length > 0)
            daemon.places.goto(path);
    }

    // Files of the user's on the real shelf (made-up rows have no file of their own), in a folder
    // of the home folder; none is read
    function kept() {
        daemon.mock = false;
        daemon.tab = "shelf";
        [["image", "capture-island.png", 2202009], ["pdf", "devis-2026.pdf", 348160], ["iso", "Fedora-Workstation-45.iso", 2576980378], ["doc", "notes-reunion.md", 3072], ["archive", "sources.zip", 12582912], ["video", "demo.mp4", 50331648]].forEach((f, i) => daemon.store.items.append(Object.assign(daemon.store.row("k" + i, f[0], f[1], daemon.store.home + "/Téléchargements/" + f[1], f[2], Date.now() - i * 60000, false, ""), {
                "src": ""
            })));
        face.select(0);
    }

    // A file dropped straight on Share: its row on top, the send under way
    function passing(more) {
        daemon.shelfItems.insert(0, daemon.item(Object.assign({
            "kind": "video",
            "title": "rush-lisbonne-4k.mp4",
            "sub": Actions.fileLine("video", "rush-lisbonne-4k.mp4", 1932735283),
            "op": I18n.trFor("shelf", "Send to %1").arg("Proton Drive"),
            "next": I18n.trFor("shelf", "Sent to %1").arg("Proton Drive"),
            "nextOk": true
        }, more)));
        daemon.passing = [daemon.shelfItems.get(0).id];
    }

    // Four of the user's files have a copy on a cloud account; row `current` is in the pane
    function clouded(current) {
        return [() => kept(), () => {
                [[0, "Proton Drive"], [2, "Proton Drive"], [3, "Google Drive"], [5, "Proton Drive"]].forEach(c => daemon.store.items.setProperty(c[0], "cloud", c[1]));
                face.select(current);
            }, () => {}];
    }

    // The Menu key on the ISO; no row selected, unless `keys` goes up to the file's card
    function menued(shift, keys) {
        return [() => kept(), () => face.select(2), () => {
                face.key({
                    "key": Qt.Key_Menu,
                    "modifiers": Qt.NoModifier
                });
                face.menu.keyboardNavigation = false;
            }, () => {
                if (keys)
                    face.key({
                        "key": Qt.Key_Up,
                        "modifiers": Qt.NoModifier
                    });
                face.menu.shift = shift;
            }, () => {}];
    }

    // The confirmation of the ISO's Trash, or of its delete for good
    function asked(forever) {
        return [() => kept(), () => face.select(2), () => {
                daemon.confirm.parent = sheet;
                daemon.discard(daemon.store.items, 2, forever);
            }, () => {}];
    }

    // Modifiers pressed and kept down, as the keyboard sends them
    function hold(keys) {
        let modifiers = Qt.NoModifier;
        for (const k of keys) {
            modifiers |= k === Qt.Key_Shift ? Qt.ShiftModifier : k === Qt.Key_Control ? Qt.ControlModifier : Qt.AltModifier;
            face.key({
                "key": k,
                modifiers
            });
        }
    }

    Component.onCompleted: {
        // "pics=DIR": the made-up home of the places, where pictures.sh drew the screenshots
        const pics = args.find(a => a.startsWith("pics="));
        if (pics)
            fake.root = pics.slice(5);
        // Share's own accounts (the state "cloud", the film "send"): no drive in the places
        fake.linked = !["cloud", "send"].includes(scene);
        fake.wire(daemon);
        daemon.places.glance(true);
        if (args.indexOf("fr") < 0)
            return;
        const xhr = new XMLHttpRequest();
        xhr.open("GET", Qt.resolvedUrl("../../translations/fr.json"), false);
        xhr.send();
        I18n.table = JSON.parse(xhr.responseText);
    }

    readonly property var steps: ({
            // A file dropped on Share, the drive in the whole panel (ui/Stow.qml's bar).
            // fs-ressort: in a folder, the file waiting; fs-recents: at the root, the recent
            // destinations first; fs-search: typed words find folders already read; fs-cold: the
            // root never read, "Put here" usable all the same; fs-offline; fs-sending: put in
            // the folder shown, on its way; fs-held: the drag still held over a folder.
            "fs-ressort": [() => known(), () => carried(["Documents"]), () => face.select(placed("Factures"))],
            "fs-recents": [() => known(), () => carried([])],
            "fs-search": [() => known(), () => carried([]), () => face.search.text = "fact"],
            "fs-cold": [() => fake.coldMs = 600000, () => carried([])],
            "fs-offline": [() => known(), () => fake.net = "offline", () => daemon.places.refresh(), () => carried([])],
            "fs-sending": [() => known(), () => carried(["Documents"]), () => daemon.places.put(["Documents"])],
            // fs-tile: a file dragged over the drop pane's Share, the drive
            "fs-tile": [() => plugged(), () => {
                    daemon.dragKind = "pdf";
                    daemon.dragging = true;
                }, () => over("share")],
            "fs-held": [() => known(), () => {
                    daemon.dragKind = "pdf";
                    daemon.dragging = true;
                    face.spring();
                }, () => {
                    const top = find(face, "body").mapToItem(face, 0, 0);
                    face.dragAt(top.x + 120, top.y + (placed("Documents") + 0.5) * Theme.listItemHeight);
                }],
            // The places (store/PlaceStore.qml on FakePlaces.qml's made-up files). places-all: a
            // drive and a phone too; places-keys: the keys on the row of tiles, a reduced tile
            // opened; drag-places: a drag over the Downloads chip
            "places-all": [() => plugged()],
            // The pointer on a tile that kept only its badge: it opens, as under the keys
            "places-hover": [() => plugged(), () => find(face, "place-proton").parent.hovered = 1],
            "places-keys": [() => plugged(), () => face.key({
                        "key": Qt.Key_Up,
                        "modifiers": Qt.NoModifier
                    }), () => [0, 1].forEach(() => face.key({
                            "key": Qt.Key_Right,
                            "modifiers": Qt.NoModifier
                        }))],
            "drag-places": [() => {
                    plugged();
                    daemon.dragKind = daemon.shelfItems.get(0).kind;
                    daemon.dragging = true;
                }, () => onto(find(face, "place-downloads"))],
            // proton-reconnect: the session ended, the tile says so; proton-sent: files on their
            // way to the drive while the shelf is shown
            "proton-reconnect": [() => fake.net = "expired", () => daemon.places.refresh()],
            "proton-sent": [() => daemon.places.sending = {
                        "proton": 0.4
                    }],
            // Proton: the first listing on its way; a folder read before, read again behind;
            // a folder under its breadcrumb, folders first; a path too long for the header
            "proton-cold": [() => fake.coldMs = 600000, () => browse("proton")],
            "proton-refresh": [() => known(), () => fake.warmMs = 600000, () => browse("proton", ["Documents"]), () => face.select(placed("CV-2026.pdf"))],
            "proton-folder": [() => browse("proton", ["Documents", "Factures"]), () => face.select(placed("facture-0412.pdf"))],
            "proton-deep": [() => browse("proton", ["Documents", "Factures", "2025"]), () => face.select(1)],
            "proton-filter": [() => browse("proton", ["Documents", "Factures"]), () => face.search.text = "nov"],
            // A cloud file coming down before it opens or leaves: the ring on its row
            "proton-download": [() => browse("proton", ["Documents"]), () => {
                    const at = placed("relevé-novembre.pdf");
                    face.select(at);
                    daemon.places.fetch(at);
                }],
            // A drive-only entry of a folder's columns dragged: the ring on its glyph, held still
            "proton-columns-pull": [() => fake.frozen = true, () => browse("proton"), () => face.select(placed("Documents")), () => keys([Qt.Key_Space]), () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down]), () => face.columns.pull(face.columns.entry)],
            // Space on a file of the drive too large to come down for a preview
            "proton-large": [() => browse("proton"), () => face.select(placed("film-vacances.mp4")), () => face.key({
                        "key": Qt.Key_Space,
                        "modifiers": Qt.NoModifier
                    })],
            // Offline: the last list greyed, but for what was downloaded; a folder never read
            "proton-offline": [() => known(), () => fake.net = "offline", () => browse("proton"), () => face.select(placed("Passeport.pdf"))],
            "proton-offline-unread": [() => known(), () => fake.net = "offline", () => browse("proton", ["Sauvegardes"])],
            // Opened, then changed here: Send back to Proton, and its second yes
            "proton-changed": [() => browse("proton"), () => face.select(placed("budget-2026.xlsx"))],
            "proton-confirm": [() => browse("proton"), () => face.select(placed("budget-2026.xlsx")), () => daemon.places.sendBack(placed("budget-2026.xlsx"))],
            // Downloads: a download still on its way; an empty folder; one that may not be read
            "downloads": [() => browse("downloads"), () => face.select(0)],
            "menu-place": [() => browse("downloads"), () => face.select(placed("facture-0412.pdf")), () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    }), () => daemon.devices = [{
                            "id": "a1",
                            "name": "Pixel 8"
                        }]],
            "kept": [() => browse("downloads"), () => ["facture-0412.pdf", "fond-écran.jpg", "Nouveau dossier"].forEach(name => face.keepRows([placed(name)])), () => face.select(placed("billets-train.pdf")), () => {}],
            "folder-empty": [() => browse("downloads", ["Nouveau dossier"])],
            "denied": [() => browse("downloads"), () => face.select(placed("partage-root"))],
            "recents": [() => browse("recents")],
            "screenshots": [() => browse("screenshots"), () => face.select(1)],
            "usb": [() => plugged(), () => browse("usb"), () => face.select(placed("présentation.pptx"))],
            "passing": [() => daemon.tab = "shelf", () => {
                    passing({
                        "progress": 0.42
                    });
                    // The daemon's tick would send it to its end before the picture
                    daemon.working = false;
                    face.select(1);
                }, () => {}],
            // The ISO has five buttons (the cloud alone), the Markdown file fewer (in words)
            "sent": clouded(2),
            "sent-words": clouded(3),
            "trash-card": menued(false, false),
            "trash-card-shift": menued(true, false),
            "trash-card-keys": menued(false, true),
            "ask-trash": asked(false),
            "ask-forever": asked(true),
            "hold-shift": [() => kept(), () => face.select(1), () => hold([Qt.Key_Shift]), () => {}],
            "hold-ctrl": [() => kept(), () => face.select(1), () => hold([Qt.Key_Control]), () => {}],
            "hold-ctrl-alt": [() => kept(), () => face.select(1), () => hold([Qt.Key_Control, Qt.Key_Alt]), () => {}],
            "hold-clip": [() => daemon.tab = "clipboard", () => hold([Qt.Key_Shift]), () => {}],
            "here": [() => kept(), () => {
                    face.select(1);
                    daemon.here = ["k1", "k3"];
                }, () => {}],
            // The batch is set by hand: its jobs would need real tools
            "batch-running": [() => {
                    const names = ["vacances-01.jpg", "vacances-02.jpg", "vacances-03.jpg", "vacances-04.jpg", "plage-coucher-de-soleil-panorama.jpg", "vacances-06.jpg", "vacances-07.jpg", "vacances-08.jpg"];
                    pictures(names);
                    let b = Batch.make(names.map((n, i) => ({
                                "id": "p" + i,
                                "name": n
                            })), 2);
                    b = Batch.ended(Batch.started(b, "p0"), "p0", true);
                    b = Batch.ended(Batch.started(b, "p1"), "p1", false);
                    b = Batch.moved(Batch.started(b, "p2"), "p2", 0.6);
                    b = Batch.moved(Batch.started(b, "p3"), "p3", 0.25);
                    [2, 3].forEach(i => daemon.store.items.set(i, {
                            "op": "Convert · WebP",
                            "progress": i === 2 ? 0.6 : 0.25
                        }));
                    daemon.batch = Object.assign(b, {
                        "label": "Convert · WebP",
                        "said": "",
                        "ok": true,
                        "started": 1
                    });
                    face.select(2);
                }, () => find(face, "batchCard").open = true, () => {}],
            "ready-share": [() => {
                    daemon.tools.present = {
                        "ffmpeg": true,
                        "python3": true,
                        "7z": true
                    };
                    pictures(["capture-ecran.png"]);
                }, () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    }), () => sub("more"), () => {}],
            "ocr": [() => scanned(shot().tsv, true), () => {
                    daemon.ocr.anchor = 4;
                    daemon.ocr.head = 12;
                }, () => {}],
            "ocr-select": [() => scanned(shot().tsv, true), () => daemon.ocr.take(4, 12), () => {}],
            "ocr-rest": [() => scanned(shot().tsv, true), () => calm(), () => {}],
            "ocr-reading": [() => {
                    reader.slow = true;
                    scanned(shot().tsv, true);
                }, () => {}, () => {
                    const sheen = find(face, "liveSheen");
                    // The animation is one of the band's resources, not a child
                    Array.from(sheen.resources).find(o => o.loops !== undefined)?.stop();
                    sheen.pos = 0.5;
                }, () => {}],
            "ocr-glint": [() => scanned(shot().tsv, true), () => {
                    calm();
                    find(face, "liveText").beat = 0.42;
                }],
            "ocr-hover": [() => scanned(shot().tsv, true), () => {
                    calm();
                    const text = find(face, "liveText");
                    text.move(text.width * 0.3, text.height * 0.34, false);
                }, () => {}],
            "ocr-on": [() => scanned(shot().tsv, true), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-entity": [() => scanned(shot().tsv, true), () => entity("email"), () => {}],
            "ocr-date": [() => scanned(shot().tsv, true), () => entity("date"), () => {}],
            "ocr-translate": [() => scanned(shot().tsv, true), () => {
                    daemon.ocr.take(13, 21);
                    const bubble = find(face, "liveBubble");
                    bubble.translator = tongue;
                    bubble.translate();
                }, () => {}, () => {}],
            "ocr-translate-failed": [() => scanned(shot().tsv, true), () => {
                    daemon.ocr.take(13, 21);
                    const bubble = find(face, "liveBubble");
                    tongue.reply = "failed";
                    bubble.translator = tongue;
                    bubble.translate();
                }, () => {}, () => {}],
            "ocr-translate-wide": [() => scanned(shot().tsv, true), () => {
                    face.previewing = true;
                    daemon.ocr.take(13, 21);
                    const bubble = find(face, "liveBubble");
                    bubble.translator = tongue;
                    bubble.translate();
                }, () => {}, () => {}],
            "ocr-desk-rest": [() => pictured("desk"), () => calm(), () => {}],
            "ocr-desk-on": [() => pictured("desk"), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-desk-select": [() => pictured("desk"), () => {
                    calm();
                    daemon.ocr.take(15, 32);
                }, () => {}],
            "ocr-desk-wide": [() => pictured("desk"), () => {
                    calm();
                    face.previewing = true;
                    daemon.ocr.toggle();
                }, () => {}, () => {}],
            "ocr-ui-on": [() => pictured("ui"), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-ui-wide": [() => pictured("ui"), () => {
                    calm();
                    face.previewing = true;
                    daemon.ocr.toggle();
                }, () => {}, () => {}],
            "ocr-doc-on": [() => pictured("doc"), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-doc-select": [() => pictured("doc"), () => {
                    calm();
                    daemon.ocr.take(4, 28);
                }, () => {}],
            "ocr-doc-wide": [() => pictured("doc"), () => {
                    calm();
                    face.previewing = true;
                    daemon.ocr.toggle();
                }, () => {}, () => {}],
            "ocr-qr": [() => pictured("qr"), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-vert-on": [() => pictured("kana-vert"), () => {
                    calm();
                    daemon.ocr.toggle();
                }, () => {}],
            "ocr-vert-select": [() => pictured("kana-vert"), () => {
                    calm();
                    daemon.ocr.take(8, 26);
                }, () => {}],
            "ocr-dark": [() => scanned(shot().tsv, true, true), () => {
                    daemon.ocr.anchor = 4;
                    daemon.ocr.head = 12;
                }, () => {}],
            // The wide preview, then the size the window grows to: a portrait PDF page of the
            // shelf, the same in Downloads, a landscape picture of Downloads, a Markdown file
            "wide-pdf": [() => widened("pdf", "facture-mars.pdf"), () => face.previewing = true, () => paged(), () => {}],
            "wide-pdf-grow": [() => widened("pdf", "facture-mars.pdf"), () => face.previewing = true, () => paged(), () => {}, () => grow(), () => {}],
            "wide-pdf-place": [() => widened("pdf", "facture-0412.pdf", true), () => face.previewing = true, () => paged(), () => {}],
            "wide-pdf-place-grow": [() => widened("pdf", "facture-0412.pdf", true), () => face.previewing = true, () => paged(), () => {}, () => grow(), () => {}],
            "wide-image": [() => widened("image", "fond-écran.jpg", true), () => face.previewing = true, () => {}],
            "wide-image-grow": [() => widened("image", "fond-écran.jpg", true), () => face.previewing = true, () => {}, () => grow(), () => {}],
            "wide-text": [() => widened("doc", "notes-reunion.md"), () => face.previewing = true, () => {}],
            "wide-text-grow": [() => widened("doc", "notes-reunion.md"), () => face.previewing = true, () => {}, () => grow(), () => {}],
            // A text file in the terminal card: it grows as tall as its lines
            "wide-code": [() => widened("doc", "notes-reunion.txt"), () => face.previewing = true, () => {}],
            "wide-code-grow": [() => widened("doc", "notes-reunion.txt"), () => face.previewing = true, () => {}, () => grow(), () => {}],
            // The clipboard's terminal card and an ISO of the shelf, wide
            "terminal-wide": [() => daemon.tab = "clipboard", () => face.show(2), () => face.previewing = true, () => {}],
            "iso-wide": [() => flashing(), () => daemon.usb.close(), () => face.previewing = true, () => {}],
            "ocr-wide": [() => scanned(shot().tsv, true), () => {
                    face.previewing = true;
                    daemon.ocr.anchor = 4;
                    daemon.ocr.head = 12;
                }],
            // Zoomed in about a word with the wheel; the loupe on its slowed pointer
            "ocr-zoom": [() => scanned(shot().tsv, true), () => {}, () => find(face, "stage").zoomBy(3, 90, 60)],
            "ocr-loupe": [() => scanned(shot().tsv, true), () => {}, () => find(face, "stage").hover(150, 120, Qt.AltModifier)],
            "ocr-none": [() => scanned("", true), () => {}],
            "ocr-missing": [() => scanned("", false), () => {}],
            "shelf-rest": [() => daemon.tab = "shelf"],
            // The Ctrl+K palette on the first row, then Ctrl+M's "Move to" alone
            "palette": [() => daemon.tab = "shelf", () => face.key({
                        "key": Qt.Key_K,
                        "modifiers": Qt.ControlModifier
                    }), () => {}],
            "palette-move": [() => daemon.tab = "shelf", () => face.key({
                        "key": Qt.Key_M,
                        "modifiers": Qt.ControlModifier
                    }), () => {}],
            // A "Move to" on its way to an account (the second row, dashed), then Ctrl+C's sheen
            // on the first row, which says Copied in place of a toast
            "carry": [() => daemon.tab = "shelf", () => {
                    daemon.mark([daemon.shelfItems.get(1).id], {
                        "name": "Proton",
                        "icon": "cloud",
                        "cloud": true
                    }, false);
                    daemon.shelfItems.setProperty(1, "progress", 0.4);
                }, () => {}],
            "copied": [() => daemon.tab = "shelf", () => daemon.copied = {
                    "ids": [daemon.shelfItems.get(0).id],
                    "n": 1
                }],
            "clip-rest": [() => daemon.tab = "clipboard"],
            // The daemon selects the new entry through its face, unhooked here (see below): done by hand
            "clip-made": [() => daemon.tab = "clipboard", () => {
                    let at = 0;
                    while (daemon.clipItems.get(at).kind !== "text")
                        at++;
                    daemon.run(daemon.clipItems, at, Actions.actions("text", true).find(a => a.key === "case"), "ABC");
                    for (let i = 0; i < daemon.clipItems.count; i++)
                        if (daemon.clipItems.get(i).done !== "")
                            return face.select(i);
                }, () => {}],
            // The made-up command's terminal card, its Copy button on the dots' line; then edited
            // in place (made-up rows are never editable: the pane's flag is forced here)
            "terminal": [() => daemon.tab = "clipboard", () => face.show(2)],
            "terminal-edit": [() => daemon.tab = "clipboard", () => face.show(2), () => {
                    finder(face, o => o.editable !== undefined && o.objectName !== "ghost").editable = true;
                    finder(face, o => o.was !== undefined && o.begin !== undefined).begin();
                }],
            "terminal-lines": [() => daemon.tab = "clipboard", () => daemon.clipItems.setProperty(2, "title", "sudo dnf install fprintd \\\n    fprintd-pam  --assumeyes\n"), () => face.show(2)],
            "terminal-lines-edit": [() => daemon.tab = "clipboard", () => daemon.clipItems.setProperty(2, "title", "sudo dnf install fprintd \\\n    fprintd-pam  --assumeyes\n"), () => face.show(2), () => {
                    finder(face, o => o.editable !== undefined && o.objectName !== "ghost").editable = true;
                    finder(face, o => o.was !== undefined && o.begin !== undefined).begin();
                }],
            // A made-up picture just converted: the pane's result card (ui/ActionCard.qml), whose
            // corners are the row's and the pane's own
            "converted": [() => pictures(["capture-island.jpg", "notes.png"]), () => {
                    daemon.store.items.set(0, {
                        "done": "Converted to JPG",
                        "ok": true
                    });
                    daemon.details = {
                        "p0": {
                            "id": "j1",
                            "label": "Convert",
                            "action": "convert",
                            "choiceId": "jpg",
                            "choice": "JPG",
                            "kind": "image",
                            "tool": "ffmpeg",
                            "commands": [["ffmpeg", "-i", "/made/up/capture-island.png", "/made/up/capture-island.jpg"]],
                            "started": 0,
                            "ended": 4200,
                            "log": [],
                            "ok": true,
                            "error": "",
                            "hash": "",
                            "algo": "",
                            "verdict": "",
                            "count": -1,
                            "before": {
                                "name": "capture-island.png",
                                "size": 2202009
                            },
                            "after": {
                                "name": "capture-island.jpg",
                                "size": 419430
                            },
                            "iso": null
                        }
                    };
                }, () => {}],
            // A video on the shelf: its poster with the play button and the bar, the same wide,
            // and one ffmpeg cannot draw (the chip on its stage)
            "video": [() => filmed(true), () => poster(), () => {}],
            "video-wide": [() => filmed(true), () => poster(), () => face.previewing = true, () => {}],
            "video-fault": [() => filmed(false), () => {}],
            // Played by Qt's own player: pass video=FILE, the made-up file cannot play
            "video-playing": [() => filmed(true), () => poster(), () => finder(face, o => o.scrubbing !== undefined && o.made !== undefined).play(), () => {}, () => {}, () => {}],
            // A copied e-mail address's contact card: an alias service's, then any other's
            "contact": [() => daemon.tab = "clipboard", () => daemon.clipItems.set(6, {
                        "kind": "email",
                        "title": "immich.atlantic843@passmail.com",
                        "sub": daemon.mockLine("email", 4)
                    }), () => face.show(6)],
            "contact-plain": [() => daemon.tab = "clipboard", () => daemon.clipItems.set(6, {
                        "kind": "email",
                        "title": "marie.dupont@example.org",
                        "sub": daemon.mockLine("email", 4)
                    }), () => face.show(6)],
            // A held secret: dots, its last three characters, the app it was copied in
            "secret": [() => daemon.tab = "clipboard", () => face.show(1)],
            "clip-clear": [() => daemon.tab = "clipboard", () => find(face, "sweep").armed = true],
            "shelf-clear": [() => daemon.tab = "shelf", () => find(face, "sweep").armed = true],
            "drag": [() => picture(), () => onto(find(face, "body"))],
            "choices": [() => picture(), () => over("own"), () => over("own", 1)],
            "cloud": [() => picture(), () => over("share"), () => {}, () => over("share", 2)],
            "pane-alt": [() => daemon.tab = "shelf", () => face.holding = {
                        "mods": ["alt"],
                        "spent": false
                    }],
            "pane-group": [() => {
                    [0, 1].forEach(i => daemon.shelfItems.setProperty(i, "path", "/d/made-up-" + i));
                    daemon.grabbed = {
                        "model": daemon.shelfItems,
                        "id": null,
                        "stack": [0, 1].map(i => daemon.shelfItems.get(i).id)
                    };
                    [0, 1].forEach(i => daemon.tick(daemon.shelfItems.get(i).id));
                    picture();
                }, () => over("group")],
            "pane-join": [() => {
                    [0, 1].forEach(i => daemon.shelfItems.setProperty(i, "path", "/d/made-up-" + i));
                    daemon.grabbed = {
                        "model": daemon.shelfItems,
                        "id": daemon.shelfItems.get(0).id
                    };
                    picture();
                }, () => {
                    const p = face.dropPane.parent.mapToItem(face, Theme.spacingM * 4, 1.5 * face.rowHeight);
                    face.dragAt(p.x, p.y);
                }, () => {}],
            "missing": [() => {
                    daemon.tools.present = {
                        "7z": true,
                        "python3": true,
                        "rclone": true
                    };
                    picture();
                }, () => over("own"), () => over("own", 1)],
            "missing-menu": [() => daemon.tools.present = {
                        "7z": true,
                        "python3": true,
                        "rclone": true
                    }, () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    })],
            "gone": [() => daemon.tab = "shelf", () => daemon.shelfItems.setProperty(0, "missing", true)],
            "shelf-empty": [() => daemon.tab = "shelf", () => daemon.shelfItems.clear()],
            "clip-empty": [() => daemon.tab = "clipboard", () => daemon.clipItems.clear()],
            "search-empty": [() => daemon.tab = "shelf", () => face.search.text = "invoice 2025"],
            "keys": [() => daemon.tab = "shelf", () => face.keysShown = true],
            "undo": [() => daemon.tab = "shelf", () => daemon.remove(daemon.shelfItems, 0)],
            "running": [() => {
                    daemon.run(daemon.shelfItems, 0, tile(), tile().choices[0] ?? "", true);
                    daemon.shelfItems.setProperty(0, "progress", 0.5);
                    daemon.actedProgress = 0.5;
                    // The daemon's 50 ms tick would run it to its end before the picture
                    daemon.working = false;
                }, () => {}],
            // Also: stack (three clipboard rows ticked, the stack's bar at the foot), queue (the
            // paste queue on, its second of three entries next)
            "stack": [() => daemon.tab = "clipboard", () => [2, 3, 6].forEach(i => daemon.tick(daemon.clipItems.get(i).id))],
            // stack-open: the same with the pointer on "Drag 3" (its hand open); stack-files: five
            // shelf files ticked, pictures among them; stack-drag: what the pointer then carries,
            // shown over the bar's left end
            "stack-open": [() => daemon.tab = "clipboard", () => [2, 3, 6].forEach(i => daemon.tick(daemon.clipItems.get(i).id)), () => find(face, "dragFan").open = 1],
            "stack-files": [() => daemon.tab = "shelf", () => [0, 1, 2, 3, 4].forEach(i => daemon.tick(daemon.shelfItems.get(i).id))],
            "stack-drag": [() => daemon.tab = "shelf", () => [0, 1, 2, 3, 4].forEach(i => daemon.tick(daemon.shelfItems.get(i).id)), () => {
                    const carried = find(face, "dragStack");
                    carried.opacity = 1;
                    carried.y = -carried.height;
                }],
            "queue": [() => daemon.tab = "clipboard", () => daemon.queue = Queue.next(Queue.start([3, 5, 6].map(i => daemon.clipItems.get(i)))).queue],
            // The translation card (ui/TranslateCard.qml) on a made-up letter in English: translate
            // (done), translate-loading (the soft bars), translate-partial (two paragraphs there, the
            // bars under them), translate-swapped (the translation first, the original's line at the
            // foot), translate-chosen (Ctrl+T: Enter pastes it), translate-banner (no engine: the
            // plain preview and the line that offers the translation), translate-engine (asked
            // there: the install offer), translate-installing (its model's download at 41 %),
            // translate-model (a German row asked, its model missing), translate-failed (the worker
            // stopped), translate-dismissed (the card sent away: the plain preview),
            // translate-wide (after Space), translate-wide-whole (then "Show all"), translate-file (the menu's Translate on a made-up
            // Markdown file), clip-chips (the list at rest: the language chips on the rows that
            // are not in French)
            "translate": [() => foreign(), () => face.show(2), () => {}],
            "translate-loading": [() => foreign("none"), () => face.show(2), () => {}],
            "translate-partial": [() => foreign("some"), () => face.show(2), () => {}],
            "translate-swapped": [() => foreign(), () => face.show(2), () => face.translation.swap(), () => {}],
            "translate-chosen": [() => foreign(), () => face.show(2), () => face.key({
                        "key": Qt.Key_T,
                        "modifiers": Qt.ControlModifier
                    }), () => {}],
            "translate-banner": [() => foreign("all", false), () => face.show(2), () => {}],
            "translate-engine": [() => foreign("all", false), () => face.show(2), () => face.translateRow(face.it.id), () => {}],
            "translate-installing": [() => foreign("all", false), () => face.show(2), () => face.translateRow(face.it.id), () => {
                    daemon.translator.install("en");
                    speaker.fetch.stdout("P model 27000000 65000000");
                }, () => {}],
            "translate-model": [() => foreign(), () => face.show(daemon.clipItems.count - 1), () => face.translateRow(face.it.id), () => {}],
            "translate-failed": [() => foreign("fail"), () => face.show(2), () => {}],
            "translate-dismissed": [() => foreign(), () => face.show(2), () => face.closeTranslation(), () => {}],
            "translate-wide": [() => foreign(), () => face.show(2), () => face.previewing = true, () => {}],
            "translate-wide-whole": [() => foreign(), () => face.show(2), () => face.previewing = true, () => {}, () => face.translation.whole = true, () => {}],
            "translate-file": [() => {
                    foreign();
                    daemon.tab = "shelf";
                    daemon.shelfItems.insert(0, daemon.item({
                        "kind": "doc",
                        "title": "meeting-notes.md",
                        "sub": Actions.fileLine("doc", "meeting-notes.md", 912)
                    }));
                }, () => face.show(0), () => face.translating = {
                    "id": daemon.shelfItems.get(0).id,
                    "text": "# Meeting notes\n\nThe new release ships on Monday. Everyone tests the installer on a spare machine first."
                }, () => {}],
            "clip-chips": [() => foreign(), () => face.show(4), () => {}],
            "code": [() => {
                    daemon.tools.present = Object.assign({}, daemon.tools.present, {
                        "bat": true
                    });
                    daemon.tools.runner = painter;
                    daemon.tab = "clipboard";
                    // The newest copy: under the two held secrets, which the real feed keeps on top.
                    // A text, as Detect makes copied code: the pane's Code pill and Source say the rest
                    daemon.clipItems.insert(2, daemon.item({
                        "title": ["import json", "from pathlib import Path", "", "", "def load(path: Path) -> dict:", "    \"\"\"Read a settings file, empty when missing.\"\"\"", "    if not path.exists():", "        return {}", "    with path.open() as f:", "        return json.load(f)", "", "", "for key, value in load(Path(\"shelf.json\")).items():", "    print(f\"{key} = {value!r}\")"].join("\n"),
                        "sub": daemon.mockLine("text", 0)
                    }));
                }, () => face.show(2), () => {}],
            "flash-drives": [() => flashing(), () => {}],
            "flash-confirm": [() => flashing(), () => {
                    daemon.confirm.parent = sheet;
                    daemon.flashAsk("f1", daemon.usb.found.drives[0]);
                }],
            // Two of dd's lines a step apart: 40 %, and the speed and time left between them
            // dd's first line is aged 10 s, so the speed is a stick's, not the scene's pace
            "flash-running": [() => written(), () => {
                    Object.values(daemon.jobs.live)[0].first.at -= 10000;
                    usbFake.held.stderr("840000000 bytes (840 MB, 801 MiB) copied, 10 s, 84 MB/s");
                    // The daemon's tick, unhooked here, would copy the job's share onto its row
                    daemon.store.items.setProperty(0, "progress", 0.4);
                }, () => {}],
            "iso-rest": [() => flashing(), () => daemon.usb.close(), () => {}],
            "flash-written": [() => written(), () => usbFake.held.exit(0), () => {}],
            "flash-verifying": [() => written(), () => usbFake.held.exit(0), () => {
                    daemon.flashVerify("f1");
                    daemon.store.items.setProperty(0, "progress", 0.7);
                }, () => {}],
            "flash-mismatch": [() => written(), () => usbFake.held.exit(0), () => {
                    daemon.flashVerify("f1");
                    usbFake.held.stdout("sha256 " + "5e".repeat(32));
                    usbFake.held.exit(0);
                    usbFake.held.stdout("sha256 " + "a1".repeat(32));
                    usbFake.held.exit(0);
                }, () => {}],
            "flash-failed": [() => written(), () => {
                    usbFake.held.stderr("dd: error writing '/dev/sda': Input/output error");
                    usbFake.held.exit(1);
                }, () => {}],
            "flash-cancelled": [() => written(), () => {
                    daemon.flashCancel("f1");
                    usbFake.held.exit(143);
                }, () => {}],
            "flash-verified": [() => written(), () => usbFake.held.exit(0), () => {
                    daemon.flashVerify("f1");
                    usbFake.held.stdout("sha256 " + "5e".repeat(32));
                    usbFake.held.exit(0);
                    usbFake.held.stdout("sha256 " + "5e".repeat(32));
                    usbFake.held.exit(0);
                }, () => {}],
            // The made-up ISO dragged from its row with a favourite folder: its Actions open,
            // the pointer on Flash to USB…
            "flash-drag": [() => {
                    daemon.settings = Object.assign({}, daemon.settings, {
                        "favourites": ["/home/u/ISOs"]
                    });
                    daemon.grabbed = {
                        "model": daemon.shelfItems,
                        "id": daemon.shelfItems.get(2).id
                    };
                    daemon.dragKind = "iso";
                    daemon.dragging = true;
                }, () => over("own"), () => over("own", "Flash to USB…")],
            // The folder columns (ui/Columns.qml) on the made-up music folder: at rest after
            // Space; entered, on the album; two levels down, the cover open beside the list; a
            // track open; an empty folder, one that may not be read, one that went
            "columns": [() => album(), () => face.previewing = true],
            "columns-in": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down])],
            "columns-deep": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_End, Qt.Key_Up, Qt.Key_Up, Qt.Key_Space])],
            "columns-audio": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_Down, Qt.Key_Down, Qt.Key_Space])],
            "columns-text": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_End, Qt.Key_Space])],
            "columns-empty": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Right])],
            "columns-denied": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Down, Qt.Key_Right])],
            "columns-gone": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_End, Qt.Key_Up, Qt.Key_Right])],
            // The same columns in a place: a folder of the drive two levels down, a file that is
            // on the drive only open beside the list; an empty folder of Downloads
            "columns-cloud": [() => browse("proton"), () => face.select(placed("Documents")), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_Down, Qt.Key_Space])],
            "columns-place": [() => browse("downloads"), () => face.select(placed("Nouveau dossier")), () => face.previewing = true],
            "columns-rename": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_Down, Qt.Key_F2])],
            "columns-kept": [() => album(), () => face.previewing = true, () => keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Right]), () => keys([Qt.Key_Down]), () => ["03 - Néons.flac", "cover.jpg"].forEach(shelvedToo), () => {}],
            "listing": [() => folder()],
            "listing-wide": [() => folder(), () => face.previewing = true],
            "menu": [() => daemon.tab = "shelf", () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    }), () => daemon.devices = [{
                            "id": "a1",
                            "name": "Pixel 8"
                        }]],
            // A submenu of the first shelf row's menu opened from the keys: Convert's formats, or
            // Open with's made-up apps
            "menu-sub": [() => daemon.tab = "shelf", () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    }), () => sub("act:transform:Convert")],
            "menu-with": [() => daemon.tab = "shelf", () => face.key({
                        "key": Qt.Key_Menu,
                        "modifiers": Qt.NoModifier
                    }), () => sub("with")],
            // Two favourite folders: the first shelf row dragged from its row, resting on Copy to,
            // its folders open, the pointer on the first of them
            "copyto": [() => {
                    daemon.settings = Object.assign({}, daemon.settings, {
                        "favourites": ["/home/u/Documents", "/home/u/Images"]
                    });
                    daemon.grabbed = {
                        "model": daemon.shelfItems,
                        "id": daemon.shelfItems.get(0).id
                    };
                    daemon.dragKind = daemon.shelfItems.get(0).kind;
                    daemon.dragging = true;
                }, () => over("copyto"), () => over("copyto", "Documents")],
            "qr": [() => daemon.tab = "clipboard", () => face.show(3), () => face.picked(daemon.clipItems, daemon.clipItems.get(3).id, {
                        "id": "qr"
                    })],
            // The store's own rows, not the made-up ones: only they have a path. No picture among
            // them: the stub loads no file
            "batch": [() => {
                    daemon.mock = false;
                    daemon.tab = "shelf";
                    [["folder", "Photos Lisbonne"], ["pdf", "scan-0012.pdf"], ["archive", "export.tar.gz"], ["doc", "notes réunion.docx"], ["pdf", "facture mars.pdf"]].forEach((f, i) => daemon.store.items.append(daemon.store.row("p" + i, f[0], f[1], "/home/u/Documents/" + f[1], 348160 * (i + 1), Date.now(), false, "")));
                }, () => {
                    face.select(1);
                    [1, 2, 3, 4].forEach(i => daemon.tick("p" + i));
                }, () => face.key({
                        "key": Qt.Key_F2,
                        "modifiers": Qt.NoModifier
                    }), () => {
                    const field = finder(face, n => n.fieldHeight !== undefined && n.parent.plan !== undefined);
                    field.text = "trip 08";
                }],
            // Store rows again: two unpinned ones in their last 2 hours, one fresh
            "expiry": [() => {
                    daemon.mock = false;
                    daemon.tab = "shelf";
                    [["pdf", "facture mars.pdf", 23.6], ["doc", "notes réunion.docx", 22.5], ["archive", "export.tar.gz", 1]].forEach((f, i) => daemon.store.items.append(daemon.store.row("e" + i, f[0], f[1], "/home/u/Documents/" + f[1], 348160, Date.now() - f[2] * 3600000, false, "")));
                }, () => face.select(2)],
            "named": [() => daemon.tab = "clipboard", () => {
                    daemon.clipItems.setProperty(6, "label", "rendez-vous");
                    daemon.clipItems.setProperty(3, "label", "dépôt");
                }],
            "private": [() => daemon.tab = "clipboard", () => daemon.privateStart(), () => {}],
            "diff": [() => compared(trip, trip2), () => {}],
            "diff-wide": [() => compared(trip, trip2), () => face.previewing = true, () => {}],
            "identical": [() => compared(trip, trip.replace(/\n/g, "\r\n")), () => {}],
            // The music card (ui/peek/AudioPeek.qml) on the made-up album: playing in the middle
            // of a sung line, paused, a song with no cover, one with no lyrics, mpv not
            // installed, another file selected while the first plays, the technical sheet,
            // the wide preview (Space), and the card alone in a narrow column
            "music-playing": [() => tuned(1), () => spin(9.6), () => {}],
            "music-words": [() => tuned(2), () => spin(6.8), () => {}],
            "music-paused": [() => tuned(1), () => spin(9.6), () => daemon.player.toggle(), () => {}],
            "music-nocover": [() => tuned(4), () => spin(4), () => {}],
            "music-nolyrics": [() => tuned(3), () => spin(4), () => {}],
            "music-nompv": [() => tuned(1, ["mpv", "mpv-mpris", "mpris:/usr/lib64/mpv/mpris.so"]), () => sleeve(), () => {}],
            "music-nobridge": [() => tuned(1, ["mpv-mpris", "mpris:/usr/lib64/mpv/mpris.so"]), () => spin(9.6), () => {}],
            "music-other": [() => tuned(1), () => spin(9.6), () => tuned(3), () => sleeve(), () => {}],
            "music-other-long": [() => tuned(1), () => spin(9.6), () => {
                    daemon.player.titles[albumDir + "/" + songs[0]] = "The Harbour Sleeps Beneath the Paling Sky (Live at the Old Lighthouse, Remastered) — The Stand-Ins and the Made-Up Chamber Orchestra";
                    tuned(3);
                }, () => sleeve(), () => {}],
            "music-sheet": [() => tuned(1), () => spin(9.6), () => finder(face, i => i.objectName === "sheetChip").clicked(null), () => {}],
            "music-wide": [() => tuned(2), () => spin(6.8), () => face.previewing = true, () => {}, () => {}],
            "music-wide-sheet": [() => tuned(1), () => spin(9.6), () => face.previewing = true, () => finder(face, i => i.objectName === "sheetChip").clicked(null), () => studio(), () => {}],
            "music-narrow": [() => {
                    tuned(1);
                    win.narrow = true;
                }, () => {
                    const c = finder(lone, i => i.linked !== undefined && i.shown !== undefined);
                    c.toggle();
                    c.cover = "file://" + albumDir + "/album-cover.png";
                    mpvFake.time = 9.6;
                    daemon.player.ask();
                    win.tune += 1;
                }, () => {}],
            "rename": [() => face.key({
                        "key": Qt.Key_Down,
                        "modifiers": Qt.NoModifier
                    }), () => face.key({
                        "key": Qt.Key_F2,
                        "modifiers": Qt.NoModifier
                    })]
        })
    property int step: 0

    width: Number(args[0] || 650)
    height: Number(args[1] || 550)
    visible: true
    color: Theme.surface

    ShelfDaemon {
        id: daemon
    }

    // The places read made-up files: FakePlaces.qml plays every program they start. In a picture
    // its transfers stand still and its answers come at once; a film keeps the waits.
    FakePlaces {
        id: fake

        instant: !win.frames
        frozen: !win.frames
        coldMs: win.frames ? 3900 : 0
        warmMs: win.frames ? 1400 : 0
    }

    // The daemon's 50 ms tick runs while it holds a face and would move progress and
    // countdowns between two runs: unhooked, the picture is the same every time. A film keeps it:
    // its clock is fixed, and a drop asks the daemon's face for the tile under the pointer.
    Connections {
        target: daemon
        enabled: !win.frames

        function onFaceChanged() {
            if (daemon.face)
                daemon.face = null;
        }
    }

    // The sheet the Island draws behind its face, so the picture is not see-through
    Rectangle {
        id: sheet

        anchors.fill: parent
        color: Theme.surface

        ShelfFace {
            id: face

            anchors.fill: parent
            daemon: daemon
        }

        // The music card alone in a narrow column, over the face (music-narrow)
        Rectangle {
            anchors.fill: parent
            visible: win.narrow
            color: Theme.surface

            Loader {
                id: lone

                anchors.fill: parent
                active: win.narrow
                source: "../../ui/peek/AudioPeek.qml"
                onLoaded: item.host = slim
            }
        }

        // Frames mode: the pointer of a drag, which no grab shows, so a film reads without one
        Shape {
            visible: win.frames && daemon.dragging
            x: face.dragPos.x
            y: face.dragPos.y

            ShapePath {
                fillColor: Theme.surfaceText
                strokeColor: Theme.surface
                strokeWidth: 1.5

                PathPolyline {
                    path: [Qt.point(0, 0), Qt.point(0, 18), Qt.point(5, 14), Qt.point(9, 22), Qt.point(12, 21), Qt.point(8, 13), Qt.point(14, 13), Qt.point(0, 0)]
                }
            }
        }
    }

    Clips {
        id: clips

        win: win
        face: face
        daemon: daemon
        usb: usbFake
    }

    NumberAnimation on clock {
        running: win.frames
        from: 0
        to: 3600000
        duration: 3600000
    }

    // Frames mode: plays the clip's steps due by now, then grabs when the next 1/30 s is reached
    FrameAnimation {
        property int done: 0

        running: win.frames
        onTriggered: {
            const list = clips.timelines[win.scene];
            if (!list) {
                console.error("unknown clip: " + win.scene);
                return Qt.exit(2);
            }
            const now = win.clock;
            const end = list.find(s => s.length === 1)[0];
            for (let i = 0; i < list.length; i++) {
                const s = list[i];
                if (s.length === 2 && !(done & 1 << i) && now >= s[0]) {
                    done |= 1 << i;
                    s[1]();
                } else if (s.length === 3 && now >= s[0] && !(done & 1 << i)) {
                    const t = Math.min(1, (now - s[0]) / (s[1] - s[0]));
                    s[2](t);
                    if (t >= 1)
                        done |= 1 << i;
                }
            }
            if (now >= end) {
                stop();
                win.quitWhenSaved();
            } else if (now >= win.lead + win.shots * 1000 / 30) {
                const name = win.out + "/" + String(win.shots++).padStart(4, "0") + ".png";
                win.saving++;
                sheet.grabToImage(result => {
                    if (!result.saveToFile(name))
                        Qt.exit(1);
                    win.saving--;
                    win.quitWhenSaved();
                });
            }
        }
    }

    // "scrolled" among the arguments: every view with more than it shows goes mid-way before the
    // picture, so its scroll edges (ui/EdgeFade.qml) are in it
    property bool scrolled: false

    function scrollAll(item) {
        if (item.flick !== undefined && item.contentHeight > item.height + 1)
            item.contentY = item.originY + Math.round((item.contentHeight - item.height) / 2);
        for (const child of item.children)
            scrollAll(child);
    }

    // The last grabs may still be on their way when the clip ends
    function quitWhenSaved() {
        if (saving === 0 && clock >= clips.timelines[scene].find(s => s.length === 1)[0])
            Qt.exit(0);
    }

    Timer {
        interval: win.settle
        running: !win.frames
        repeat: true
        onTriggered: {
            const list = win.steps[win.scene] ?? win.dropScene(win.scene);
            if (!list) {
                console.error("unknown state: " + win.scene);
                Qt.exit(2);
            } else if (win.step < list.length) {
                list[win.step++]();
            } else if (win.args.indexOf("scrolled") >= 0 && !win.scrolled) {
                win.scrolled = true;
                win.scrollAll(sheet);
            } else {
                stop();
                sheet.grabToImage(result => Qt.exit(result.saveToFile(win.out) ? 0 : 1));
            }
        }
    }
}
