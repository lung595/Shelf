import QtQuick
import QtTest
import qs.Common
import qs.Services
import "ui"

// The columns of a folder's wide preview (ui/Columns.qml) on a real store row and a made-up
// tree: at rest every key is the face's; → goes in, ↑ ↓ choose, → or Space opens a folder as
// the next column or a file's own preview beside the list, ← goes back onto the folder left
// and from the first column closes the wide preview, ↵ opens the entry in its app; hidden files are not listed; an empty folder, one that may not
// be read and one that went say so; a click chooses, a double click opens; Ctrl+Space, Ctrl+K
// and F1 stay the face's; a song chosen in a column shows the music card on the daemon's
// player; with motion off the strip is in place at once; F2 renames the chosen entry in its line,
// never the row previewed, and the cursor stays on it. Nothing is read.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // The made-up tree: a folder's entries as find prints them; a folder not named here cannot
    // be read, and stat finds nothing at a path of `gone`
    property var tree: ({
            "/d/Musique": "d\t0\tAlbum\0d\t0\tVide\0d\t0\tFermé\0d\t0\tParti\0f\t912\tnotes.md\0f\t60\t.secret\0f\t3000\torchestre - un très long nom de morceau qui ne tient dans aucune colonne, même la plus large de toutes, enregistré en public.flac\0f\t2000\tphoto.png\0",
            "/d/Musique/Album": "f\t3000\t02 - Deux.flac\0f\t3000\t01 - Un.flac\0f\t500\tparoles.txt\0",
            "/d/Musique/Vide": ""
        })
    // A name no column has the room for
    readonly property string long: "orchestre - un très long nom de morceau qui ne tient dans aucune colonne, même la plus large de toutes, enregistré en public.flac"
    property var gone: ["/d/Musique/Parti"]
    // Every program asked for
    property var ran: []
    property bool late: false
    property var slow: null

    function disk(argv, done) {
        h.ran.push(argv);
        const path = argv[argv.length - 1];
        if (argv[0] === "stat")
            return done(h.gone.includes(path) ? 1 : 0, "1\n");
        // A folder that takes its time: its listing comes when the test says (h.slow())
        if (argv[0] === "find" && h.late)
            return h.slow = () => done(0, h.tree[argv[2]]);
        if (argv[0] === "find")
            return done(h.tree[argv[2]] === undefined ? 1 : 0, h.tree[argv[2]] ?? "");
        // mv -n -T -- from to: the entry takes its new name in its folder, never over another
        if (argv[0] === "mv") {
            const from = argv[argv.length - 2], cut = from.lastIndexOf("/");
            const dir = from.slice(0, cut), was = from.slice(cut + 1), to = path.slice(cut + 1);
            if (!h.tree[dir].includes("\t" + to + "\0")) {
                h.tree = Object.assign({}, h.tree, {
                    [dir]: h.tree[dir].replace("\t" + was + "\0", "\t" + to + "\0")
                });
                h.gone = h.gone.concat([from]);
            }
        }
        done(0, "");
    }

    QtObject {
        id: bench

        function spawn(argv, on) {
            h.ran.push(argv);
            if (argv[0] === "stat")
                on.stdout?.("1764700000 500");
            else if (argv[0] === "head")
                on.stdout?.("les mots");
            else if (argv[0] === "ffprobe" && argv[argv.length - 1].endsWith(".mp4"))
                on.stdout?.(JSON.stringify({
                    "streams": [{ "codec_type": "video", "codec_name": "h264", "width": 1920, "height": 1080, "avg_frame_rate": "25/1" }],
                    "format": { "duration": "80" }
                }));
            else if (argv[0] === "ffprobe")
                on.stdout?.(JSON.stringify({
                    "streams": [{ "codec_type": "audio", "codec_name": "flac", "sample_rate": "44100", "channels": 2 }],
                    "format": { "format_name": "flac", "duration": "20", "tags": { "TITLE": "Deux", "ARTIST": "Personne" } }
                }));
            Qt.callLater(() => on.exit?.(0));
            return {
                "kill": () => {}
            };
        }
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
    TestCase {
        id: qt

        name: "columns"
        when: false
    }
    Tally {
        id: tally
    }

    function key(k, modifiers, text) {
        const event = {
            "key": k,
            "text": text ?? "",
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    function keys(list) {
        list.forEach(k => key(k));
    }
    function find(node, test, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return null;
        seen.add(node);
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = find(kid, test, seen);
            if (hit)
                return hit;
        }
        return null;
    }
    readonly property var cols: face.columns
    // The state in short: the trail, the entry chosen, whether a file's preview is open
    function at() {
        return [cols.nav.trail.map(t => t.name).join("/"), cols.entry?.name ?? "", cols.panelOn];
    }
    function titles() {
        return Array.from({
            "length": daemon.store.items.count
        }, (_, i) => daemon.store.items.get(i).title);
    }
    function names() {
        return cols.rows.map(e => e.name);
    }
    function said() {
        return find(cols, o => o.objectName === "columnSaid" && o.visible)?.text ?? "";
    }
    function rowOf(name) {
        return find(cols, o => o.objectName === "columnRow" && o.visible && o.modelData.name === name);
    }
    // The wide preview's pane and its foot's small line
    function pane() {
        return find(face, o => o.away !== undefined && o.wide === true && o.visible);
    }
    function foot() {
        return find(face, o => o.facts !== undefined && o.roomBottom !== undefined && o.visible)?.facts ?? "";
    }
    function crumbs() {
        return find(cols, o => o.objectName === "columnCrumbs");
    }
    function strip() {
        return find(cols, o => o.objectName === "columnStrip");
    }
    // The rename field shown in the columns, null when none
    function namer() {
        return find(cols, o => o.objectName === "columnNamer" && o.visible);
    }
    function moves() {
        return h.ran.filter(a => a[0] === "mv");
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.files.runner = (argv, done) => h.disk(argv, done);
            daemon.tools.runner = bench;
            daemon.tools.present = {};
            const store = daemon.store;
            store.items.append(store.row("f1", "folder", "Musique", "/d/Musique", 0, Date.now(), false, ""));
            store.items.append(store.row("t1", "doc", "autre.txt", "/d/autre.txt", 10, Date.now(), false, ""));
            face.search.forceActiveFocus();
            face.select(0);
        }, () => {
            tally.check("narrow: no columns", face.columns, null);
            key(Qt.Key_Space);
        }, () => {
            tally.check("Space on a folder: its columns, at rest", [cols !== null, cols.entered, cols.hint], [true, false, "rest"]);
            tally.check("folders first, then files by name; the hidden file is not listed", names(), ["Album", "Fermé", "Parti", "Vide", "notes.md", h.long, "photo.png"]);
            tally.check("the foot counts the rows shown, the hidden file aside; the bar's buttons are the row's", [cols.facts, foot().startsWith("7 items"), pane().away], ["7 items", true, false]);
            const label = find(rowOf(h.long), o => o.objectName === "columnLabel");
            tally.check("a name too long for the column is cut in its middle with …, so its extension stays", [label.truncated, label.elide === Text.ElideMiddle, label.width <= rowOf(h.long).width], [true, true, true]);
            tally.check("a name that fits is whole", find(rowOf("notes.md"), o => o.objectName === "columnLabel").truncated, false);
            tally.check("on the folder previewed the header names it: no breadcrumb says it again", crumbs().visible, false);
            key(Qt.Key_Down);
            tally.check("at rest ↓ is the face's: the next shelf row, which has no columns", [face.it.title, face.columns], ["autre.txt", null]);
            key(Qt.Key_Up);
        }, () => {
            tally.check("back on the folder: at rest again", [face.it.title, cols.entered], ["Musique", false]);
            key(Qt.Key_Space);
            tally.check("at rest Space closes the preview", face.previewing, false);
            key(Qt.Key_Space);
        }, () => {
            tally.check("→ goes in: the first entry is chosen", [key(Qt.Key_Right), at(), cols.hint], [true, ["Musique", "Album", false], "folder"]);
            keys([Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down]);
            tally.check("↓ chooses; on a file the hint offers its preview", [at(), cols.hint, face.it.title], [["Musique", "notes.md", false], "file", "Musique"]);
            keys([Qt.Key_Home, Qt.Key_Right]);
        }, () => {
            tally.check("→ on a folder: the next column, a crumb more", [at(), names(), find(cols, o => o.objectName === "columnCrumb" && o.index === 1)?.modelData.label], [["Musique/Album", "01 - Un.flac", false], ["01 - Un.flac", "02 - Deux.flac", "paroles.txt"], "Album"]);
            tally.check("below it the breadcrumb says where we are", [crumbs().visible, crumbs().on], [true, 1]);
            tally.check("only now is that folder read", h.ran.filter(a => a[0] === "find").map(a => a[2]), ["/d/Musique", "/d/Musique/Album"]);
            tally.check("below the row's folder the foot is that column's, the row's buttons stand down and Del removes nothing", [foot(), pane().away, key(Qt.Key_Delete), daemon.store.items.count], ["3 items", true, true, 2]);
            keys([Qt.Key_End, Qt.Key_Space]);
        }, () => {
            const peek = find(cols, o => o.objectName === "columnPeek");
            tally.check("Space on a file: its own preview beside the list, read as a shelf file is", [at(), cols.hint, peek.path, peek.form], [["Musique/Album", "paroles.txt", true], "open", "/d/Musique/Album/paroles.txt", "code"]);
            tally.check("the list keeps a good third, the panel the rest", [Math.round(cols.listWidth) < cols.width / 2, find(cols, o => o.objectName === "columnName").text], [true, "paroles.txt"]);
            tally.check("the foot stays the folder's count: the file's format and size are said once, under its name", [foot(), cols.line.startsWith("TXT"), cols.opening, find(cols, o => o.objectName === "columnList").squeeze], ["3 items", true, 1, 1]);
            const before = cols.nav;
            tally.check("→ is taken and goes nowhere: the preview's own arrows never get it", [key(Qt.Key_Right), cols.nav === before], [true, true]);
            key(Qt.Key_Up);
            tally.check("↑ chooses at once; the preview waits for the arrows to rest", [at(), peek.path], [["Musique/Album", "02 - Deux.flac", true], "/d/Musique/Album/paroles.txt"]);
        }, () => {
            tally.check("then it follows", find(cols, o => o.objectName === "columnPeek").path, "/d/Musique/Album/02 - Deux.flac");
            // With ffprobe the song gets its music card (ui/peek/AudioPeek.qml), mpv plays it
            daemon.tools.present = {
                "ffprobe": true,
                "mpv": true
            };
        }, () => {
            const song = "/d/Musique/Album/02 - Deux.flac", player = daemon.player;
            const card = find(cols, o => o.linked !== undefined && o.shown !== undefined && o.host !== null);
            tally.check("a song chosen in a column shows the music card: the daemon's player, the song's tags, one column, over the plain preview", [card !== null, card?.player === player, card?.picked, card?.info?.title, card?.two, find(cols, o => o.objectName === "columnPeek").shows], [true, true, song, "Deux", false, true]);
            // mpv itself is not started here: the player only notes what Play asked for
            player.starting = true;
            card.toggle();
            tally.check("its Play asks the daemon's player for that song", player.wanted, song);
            player.wanted = "";
            player.starting = false;
            const before = cols.nav;
            tally.check("the arrows stay the columns' beside the card", [key(Qt.Key_Right), cols.nav === before, at()], [true, true, ["Musique/Album", "02 - Deux.flac", true]]);
            daemon.tools.present = {};
        }, () => {
            key(Qt.Key_Return);
            tally.check("↵ opens the chosen entry in its app", h.ran.filter(a => a[0] === "gio"), [["gio", "open", "file:///d/Musique/Album/02%20-%20Deux.flac"]]);
            key(Qt.Key_Left);
            tally.check("← closes the file's preview", at(), ["Musique/Album", "02 - Deux.flac", false]);
            key(Qt.Key_Left);
        }, () => {
            tally.check("← again: up one column, onto the folder left", at(), ["Musique", "Album", false]);
            keys([Qt.Key_Home, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Right]);
        }, () => {
            tally.check("an empty folder says so; → does nothing there", [at(), said(), key(Qt.Key_Right)], [["Musique/Vide", "", false], "Nothing inside", true]);
            keys([Qt.Key_Left, Qt.Key_Up, Qt.Key_Right]);
        }, () => {
            tally.check("a folder that went says so", [at()[0], said()], ["Musique/Parti", "This folder is no longer there"]);
            keys([Qt.Key_Left, Qt.Key_Up, Qt.Key_Right]);
        }, () => {
            tally.check("one that may not be read says so, and ← still goes back", [at()[0], said(), key(Qt.Key_Left), at()], ["Musique/Fermé", "This folder cannot be read", true, ["Musique", "Fermé", false]]);
            tally.check("Ctrl+Space ticks the shelf row, F1 shows the keys: both stay the face's", [key(Qt.Key_Space, Qt.ControlModifier), daemon.ticks, key(Qt.Key_F1), face.keysShown, at()], [true, ["f1"], true, true, ["Musique", "Fermé", false]]);
            key(Qt.Key_F1);
            key(Qt.Key_K, Qt.ControlModifier);
            tally.check("Ctrl+K opens the palette", face.kbar.shown, true);
            key(Qt.Key_Escape);
        }, () => {
            const row = rowOf("photo.png");
            qt.mouseClick(row, row.width / 2, row.height / 2);
            tally.check("a click chooses", at(), ["Musique", "photo.png", false]);
            qt.mouseDoubleClickSequence(row, row.width / 2, row.height / 2);
        }, () => {
            tally.check("a double click opens it beside the list", [at(), cols.shown?.kind, cols.shown?.src], [["Musique", "photo.png", true], "image", "file:///d/Musique/photo.png"]);
            key(Qt.Key_Left);
            tally.check("← closes the file's preview, the columns stay", [at(), face.previewing], [["Musique", "photo.png", false], true]);
            key(Qt.Key_Left);
            tally.check("← from the first column closes the wide preview", [face.previewing, face.columns], [false, null]);
            tally.check("→ on the row opens it again, at rest", [key(Qt.Key_Right), face.previewing], [true, true]);
        }, () => {
            tally.check("its columns come back at rest", [cols !== null, cols.entered], [true, false]);
            Theme.currentAnimationBaseDuration = 0;
            keys([Qt.Key_Right, Qt.Key_Right]);
            tally.check("motion off: the strip is in place at once", [at()[0], strip().x], ["Musique/Album", cols.pad - strip().step]);
            key(Qt.Key_Left);
            const known = Object.assign({}, daemon.files.listings);
            delete known["/d/Musique/Album"];
            daemon.files.listings = known;
            h.late = true;
            key(Qt.Key_Right);
            tally.check("a folder still read: the foot keeps what it said of the one above", [at()[0], cols.listing, cols.hint, cols.facts], ["Musique/Album", null, "folder", "7 items"]);
            h.slow();
            h.late = false;
            tally.check("once listed the foot is that folder's", [cols.hint, cols.facts], ["file", "3 items"]);
            key(Qt.Key_Left);
            tally.check("back at the folder previewed the breadcrumb goes as it was, never as one crumb", [crumbs().visible, crumbs().list.length], [false, 2]);
            Theme.currentAnimationBaseDuration = 500;
            key(Qt.Key_Escape);
            tally.check("Esc closes the whole preview from any depth", [face.previewing, face.columns], [false, null]);
            face.select(daemon.store.indexOf("f1"));
            key(Qt.Key_Space);
            // The store probes a file it is given: here every one is a small file of the user's
            daemon.store.runner = (argv, input, done) => {
                h.ran.push(argv);
                done(0, argv[0] === "stat" ? "12 regular file" : "");
            };
        }, () => {
            keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down]);
            tally.check("on an entry, the foot offers Ctrl+S", [at()[1], find(face, o => o.objectName === "restHint").children.some(c => c.modelData?.[0] === "Ctrl+S")], ["notes.md", true]);
            tally.check("Ctrl+S is the columns' on an entry, which stays chosen", [key(Qt.Key_S, Qt.ControlModifier), at()[1]], [true, "notes.md"]);
            const fx = find(face, o => o.play !== undefined && o.look !== undefined && o.count !== undefined);
            tally.check("and the face shows it landing (shelved): one file, its kind's icon", [fx.visible, fx.coming, fx.look], [true, 1, "description"]);
            // The drag itself is the daemon's, with the entry's file; ended before lift fires, so no real drag starts offscreen
            const list = find(cols, o => o.objectName === "columnList" && o.visible && o.dir === "/d/Musique");
            // Under the pointer it is drawn as a shelf row draws itself, not as the column's line
            const line = rowOf("notes.md"), carried = find(list, o => o.objectName === "columnCarried");
            qt.mousePress(line, line.width / 2, line.height / 2);
            tally.check("pressed, the entry is drawn as a row of the shelf for the drag to carry: its name, its format and size", [carried.of.name, carried.height, find(carried, o => String(o.text ?? "").startsWith("MD · ")) !== null], ["notes.md", face.rowHeight, true]);
            tally.check("on an opaque plate, so it reads over any window; never seen in the column", [carried.opacity, carried.children[0].color.a], [0, 1]);
            qt.mouseRelease(line, line.width / 2, line.height / 2);
            list.dragged(cols.nav.cursor, "");
            const mime = Object.assign({}, daemon.data.find(c => c.Drag && c.Drag.dragType === Drag.Automatic).Drag.mimeData);
            daemon.release(Qt.IgnoreAction);
            tally.check("an entry dragged leaves as its file", mime["text/uri-list"].trim(), "file:///d/Musique/notes.md");
            const row = rowOf("photo.png");
            qt.mouseClick(row, row.width / 2, row.height / 2, Qt.RightButton);
        }, () => {
            tally.check("the entry went on the shelf (its file probed first)", h.titles().includes("notes.md"), true);
            tally.check("a right click chooses the entry and opens a file manager's menu on it", [at()[1], face.menu.renderActive, face.menu.row.place, face.menu.tree.map(e => e.id).filter(id => ["open", "copyfile", "keep", "trash"].includes(id))], ["photo.png", true, true, ["open", "copyfile", "keep", "trash"]]);
            face.picked(face.menu.model, face.menu.row.id, face.menu.tree.find(e => e.id === "keep"));
            const fx = find(face, o => o.play !== undefined && o.look !== undefined && o.count !== undefined);
            tally.check("its Keep shows a picture landing as itself", fx.look, "file:///d/Musique/photo.png");
            face.menu.hide();
            tally.check("Menu opens it from the keys", [key(Qt.Key_Menu), face.menu.renderActive, face.menu.row.id], [true, true, "column"]);
            face.menu.hide();
            key(Qt.Key_Escape);
        }, () => {
            tally.check("and puts it on the shelf", h.titles().includes("photo.png"), true);
            face.select(daemon.store.indexOf("f1"));
            if (!face.previewing)
                key(Qt.Key_Space);
        }, () => {
            keys([Qt.Key_Right, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down]);
            tally.check("F2 on an entry is the columns': the preview stays, the row previewed keeps its title", [at()[1], key(Qt.Key_F2), face.renaming, face.previewing, face.it.title], ["notes.md", true, "column", true, "Musique"]);
            const field = namer();
            tally.check("its name is a field on the chosen entry, the extension left out of the selection, with the keyboard", [field !== null, field?.text, find(field, o => o.selectedText !== undefined)?.selectedText, field?.inputFocused, find(rowOf("notes.md"), o => o.objectName === "columnLabel").visible], [true, "notes.md", "notes", true, false]);
            tally.check("the foot says Enter renames, Esc cancels", find(face, o => o.objectName === "restHint").children.filter(c => c.modelData).map(c => c.modelData[0]), ["↵", "Esc"]);
            field.text = "vu.md";
            qt.keyClick(Qt.Key_Return);
        }, () => {
            tally.check("Enter renames the entry's file in its folder", moves(), [["mv", "-n", "-T", "--", "/d/Musique/notes.md", "/d/Musique/vu.md"]]);
            tally.check("the column is read again, the cursor stays on the entry under its new name, the preview open", [names().includes("notes.md"), at(), face.renaming, face.previewing, namer()], [false, ["Musique", "vu.md", false], null, true, null]);
            tally.check("the row previewed is untouched", [face.it.title, daemon.store.items.get(daemon.store.indexOf("f1")).path], ["Musique", "/d/Musique"]);
            key(Qt.Key_F2);
            namer().text = "rien.md";
            qt.keyClick(Qt.Key_Escape);
            tally.check("Esc renames nothing and leaves the preview open", [moves().length, face.renaming, face.previewing, at()[1]], [1, null, true, "vu.md"]);
            key(Qt.Key_F2);
            namer().text = "photo.png";
            qt.keyClick(Qt.Key_Return);
        }, () => {
            tally.check("a name already there renames nothing and says so", [names().filter(n => n === "photo.png").length, names().includes("vu.md"), ToastService.errors[ToastService.errors.length - 1]], [1, true, "A file with that name already exists"]);
            const row = rowOf("vu.md");
            qt.mouseClick(row, row.width / 2, row.height / 2, Qt.RightButton);
            const rename = face.menu.tree.find(e => e.id === "rename");
            tally.check("the entry's menu has Rename", rename?.enabled !== false && rename !== undefined, true);
            face.picked(face.menu.model, face.menu.row.id, rename);
            face.menu.hide();
            tally.check("which opens the same field", [face.renaming, namer()?.text], ["column", "vu.md"]);
            // The folder read again with one more file, above the entry chosen
            h.tree = Object.assign({}, h.tree, {
                "/d/Musique": h.tree["/d/Musique"] + "f\t10\tnouveau.txt\0"
            });
            daemon.files.list("/d/Musique", false, true);
            tally.check("a file that comes while the field is open ends the rename: the field never moves onto another entry", [face.renaming, namer()], [null, null]);
            key(Qt.Key_Home);
            key(Qt.Key_Left);
            key(Qt.Key_Space);
        }, () => {
            tally.check("at rest", [face.previewing, cols?.entered], [true, false]);
            tally.check("at rest F2 is the face's again: it renames the row itself", [key(Qt.Key_F2), face.renaming, face.previewing], [true, "f1", false]);
            face.finishRename(null);
            // A folder with a video, opened beside the list
            h.tree = Object.assign({}, h.tree, {
                "/d/Films": "f\t5000\tclip.mp4\0f\t10\tz.txt\0"
            });
            daemon.tools.present = {
                "ffprobe": true,
                "ffmpeg": true
            };
            const store = daemon.store;
            store.items.append(store.row("v1", "folder", "Films", "/d/Films", 0, Date.now(), false, ""));
            face.select(store.items.count - 1);
            key(Qt.Key_Space);
        }, () => {
            keys([Qt.Key_Right, Qt.Key_Space]);
        }, () => {
            const peek = find(cols, o => o.scrubbing !== undefined && o.made !== undefined && o.video);
            tally.check("a video beside the columns takes its own keys: L seeks it, nothing typed, still wide", [at(), key(Qt.Key_L, Qt.NoModifier, "l"), peek?.film?.position, face.search.text, face.previewing], [["Films", "clip.mp4", true], true, 18, "", true]);
            const level = daemon.videoLevel;
            tally.check("↓ stays the columns': the next entry, the volume as it was", [key(Qt.Key_Down), at(), daemon.videoLevel], [true, ["Films", "z.txt", true], level]);
            key(Qt.Key_Up);
        }, () => {
            tally.check("Space still closes the file's preview", [key(Qt.Key_Space), at()], [true, ["Films", "clip.mp4", false]]);
            tally.check("with no file open a letter is the face's again", key(Qt.Key_L, Qt.NoModifier, "l"), false);
            daemon.tools.present = {};
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
