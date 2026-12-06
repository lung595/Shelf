import QtQuick
import QtTest
import qs.Common
import "ui"

// The columns' motion (ui/Columns.qml) lays nothing out frame by frame: a file's preview
// opening or closing beside the list, and the breadcrumb unfolding or folding as a folder is
// gone into or left, move the list's window, the panel's place and the strip's drawing only.
// The rows and the panel take their size once per motion; at rest everything is where it was.
// A made-up tree, motion on, nothing read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // The made-up tree: a folder's entries as find prints them; a folder not named here cannot
    // be read, and stat finds nothing at a path of `gone`
    readonly property var tree: ({
            "/d/Musique": "d\t0\tAlbum\0d\t0\tVide\0d\t0\tFermé\0d\t0\tParti\0f\t912\tnotes.md\0f\t60\t.secret\0f\t3000\torchestre - un très long nom de morceau qui ne tient dans aucune colonne, même la plus large de toutes, enregistré en public.flac\0f\t2000\tphoto.png\0",
            "/d/Musique/Album": "f\t3000\t02 - Deux.flac\0f\t3000\t01 - Un.flac\0f\t500\tparoles.txt\0",
            "/d/Musique/Vide": ""
        })
    // A name no column has the room for
    readonly property string long: "orchestre - un très long nom de morceau qui ne tient dans aucune colonne, même la plus large de toutes, enregistré en public.flac"
    readonly property var gone: ["/d/Musique/Parti"]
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

        name: "columns-motion"
        when: false
    }
    Tally {
        id: tally
    }

    function key(k, modifiers) {
        const event = {
            "key": k,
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

    // Every size change under `roots`, by frame (0: the frame the key came in)
    property var sizes: ({})
    property int frames: 0
    property bool counting: false
    property int armed: 0
    // What moved on the way: the list's window, the panel's place, the strip's drawing
    property var windows: []
    property var panels: []
    property var rises: []

    function walk(item, out) {
        out.push(item);
        for (const child of item.children)
            walk(child, out);
        return out;
    }
    function list() {
        return find(cols, o => o.objectName === "columnList" && o.visible && o.parent.parent.last);
    }
    function panel() {
        return find(cols, o => o.objectName === "columnPanel");
    }
    // Starts counting the size changes of the rows built, of the list and of the panel, then presses the key
    function watch(go) {
        const gen = ++armed;
        const rows = walk(list(), []).filter(o => o.objectName === "columnRow").reduce((all, row) => walk(row, all), []);
        for (const item of rows.concat([list(), strip()], walk(panel(), []))) {
            const bump = () => {
                if (h.counting && h.armed === gen)
                    h.sizes[h.frames] = (h.sizes[h.frames] ?? 0) + 1;
            };
            item.widthChanged.connect(bump);
            item.heightChanged.connect(bump);
        }
        sizes = {};
        frames = 0;
        windows = [];
        panels = [];
        rises = [];
        counting = true;
        go();
    }
    // The frames in which something changed size
    function laidOut() {
        return Object.keys(sizes).length;
    }
    function label(name) {
        return find(rowOf(name), o => o.objectName === "columnLabel");
    }

    FrameAnimation {
        running: h.counting
        onTriggered: {
            h.frames++;
            h.windows.push(Math.round(cols.listWidth));
            h.panels.push(Math.round(h.panel().x));
            h.rises.push(Math.round(h.strip().rise));
        }
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.files.runner = (argv, done) => h.disk(argv, done);
            daemon.tools.runner = bench;
            daemon.tools.present = {};
            const store = daemon.store;
            store.items.append(store.row("f1", "folder", "Musique", "/d/Musique", 0, Date.now(), false, ""));
            face.search.forceActiveFocus();
            face.select(0);
        }, () => {
            key(Qt.Key_Space);
        }, () => {
            keys([Qt.Key_Right, Qt.Key_End, Qt.Key_Up]);
            tally.check("motion is on, a file with a long name is chosen, the list as wide as the card's room", [face.moving, at(), list().width, strip().y], [true, ["Musique", h.long, false], cols.room, cols.pad]);
            h.wide = [label(h.long).width, label("notes.md").width];
            h.watch(() => key(Qt.Key_Space));
        }, () => {
            h.counting = false;
            tally.check("a file's preview opens: the list's window narrows and the panel comes in over many frames", [new Set(h.windows).size > 3, new Set(h.panels).size > 3, cols.opening], [true, true, 1]);
            tally.check("…the rows, the list and the panel are laid out as it starts and where it ends, never on the way", h.laidOut() <= 2, true);
            tally.check("at rest the list is as narrow as its window, the sizes folded away, the long name cut with …", [list().width, list().parent.clip, label(h.long).truncated, label("notes.md").width > h.wide[1] / 3], [cols.listWidth, false, true, true]);
            h.watch(() => key(Qt.Key_Left));
        }, () => {
            h.counting = false;
            tally.check("it closes: the window widens over many frames, the list laid out wide in the first", [at()[2], new Set(h.windows).size > 3, Object.keys(h.sizes).every(f => Number(f) === 0), list().width], [false, true, true, cols.room]);
            tally.check("at rest the names have the room they had", [label(h.long).width, label("notes.md").width, list().parent.clip], h.wide.concat([false]));
            keys([Qt.Key_Home]);
            h.watch(() => key(Qt.Key_Right));
        }, () => {
            h.counting = false;
            tally.check("into a folder: the breadcrumb unfolds and the columns are drawn lower over many frames", [at()[0], new Set(h.rises).size > 3, strip().rise], ["Musique/Album", true, 0]);
            tally.check("…the strip and the column left take their height in the first frame", Object.keys(h.sizes).every(f => Number(f) === 0), true);
            tally.check("at rest the columns start under the breadcrumb", strip().y, crumbs().y + crumbs().height);
            h.watch(() => key(Qt.Key_Left));
        }, () => {
            h.counting = false;
            tally.check("back out: drawn higher over many frames, laid out once", [at()[0], new Set(h.rises).size > 3, h.laidOut() <= 1, strip().rise], ["Musique", true, true, 0]);
            tally.check("at rest the list keeps the card's own margin above it", strip().y, cols.pad);
            Theme.currentAnimationBaseDuration = 0;
            keys([Qt.Key_End, Qt.Key_Up, Qt.Key_Space]);
            tally.check("motion off: the preview is open at once, the list narrow, nothing cut by a window", [cols.opening, list().width, list().parent.clip, strip().rise], [1, cols.listWidth, false, 0]);
            Theme.currentAnimationBaseDuration = 500;
        }]
    property var wide: []

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
