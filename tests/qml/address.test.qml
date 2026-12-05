import QtQuick
import qs.Common
import "ui"
import "scripts/preview"

// A path typed in the Shelf tab's search, read as an address bar (ui/ShelfFace.qml address,
// store/PlaceStore.qml address, core/Path.js): the folder it names is listed once the typing
// rests there, its entries that match the last name typed the best first; typing on in the same
// folder reads nothing again; Tab completes, Enter goes into a folder or widens a file's
// preview, Ctrl+Enter puts the entry on the shelf; Enter after a "/" opens the folder typed, read
// once; the best match's folder is not read before ↑ ↓ choose it; a path typed in a folder
// browsed, then erased, gives that folder back; a folder that is not there says so; Esc, or
// words that are no path, give the shelf back; the Clipboard tab keeps its own search. Every
// folder is made up (scripts/preview/FakePlaces.qml): nothing of this computer is read.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function press(k, modifiers) {
        const event = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    function titles() {
        const out = [];
        for (let i = 0; i < places.rows.count; i++)
            out.push(places.rows.get(i).title);
        return out;
    }
    // The folders the place listed (Drive.folder; the pane's own listing of a folder row chosen,
    // run/Files.qml, is a shelf preview's, as in any place)
    function finds() {
        return fake.calls.filter(argv => argv[0] === "find" && argv[1] === "-H" && argv.includes("-readable")).map(argv => argv[2]);
    }
    // The titles the list draws (ui/Row.qml), in its order: a row the search hides has no height
    function drawn() {
        const rows = [];
        h.walk(face, o => o.placed !== undefined && o.entry !== undefined && o.visible && o.height > 0, rows);
        return rows.sort((a, b) => a.at - b.at).map(r => r.entry.title);
    }
    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            h.walk(kid, test, out, seen);
        return out;
    }
    function said() {
        return find(face, o => o.wrapMode === Text.WordWrap && o.visible && String(o.text).startsWith("No folder"))?.text ?? "";
    }
    function find(node, test, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return null;
        seen.add(node);
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const got = find(kid, test, seen);
            if (got)
                return got;
        }
        return null;
    }

    readonly property var places: daemon.places
    property int before: 0

    FakePlaces {
        id: fake
    }
    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }
    Component.onCompleted: fake.wire(daemon)

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            fake.calls = [];
            face.search.text = "/d/Downloads/fa";
            tally.check("a path typed: the folder it names is browsed, nothing read before the typing rests", [face.browsing, places.at, places.path, h.finds()], [true, "folder", ["d", "Downloads"], []]);
        }, () => {
            tally.check("then that folder alone, once", h.finds(), ["/d/Downloads"]);
            tally.check("its entries that match, the best first; the hidden one left out", h.titles(), ["facture-0412.pdf", "Fedora-Workstation-45.iso.part", "fond-écran.jpg"]);
            tally.check("every row the folder gives is shown, the first chosen, the words stay", [face.found, face.it?.title, face.search.text], [3, "facture-0412.pdf", "/d/Downloads/fa"]);
            tally.check("and drawn, though no title holds the words typed", h.drawn(), ["facture-0412.pdf", "Fedora-Workstation-45.iso.part", "fond-écran.jpg"]);
            face.search.text = "/d/Downloads/fac";
            tally.check("typing on in the same folder sorts what was read, reads nothing", [h.titles(), h.finds().length], [["facture-0412.pdf"], 1]);
            face.search.text = "/d/Documents/";
            face.search.text = "/d/Downloads/Nouv";
        }, () => {
            tally.check("a folder only passed through is never read", h.finds(), ["/d/Downloads", "/d/Downloads"]);
            tally.check("the best match is only a guess: its folder is not listed for the pane", [face.it?.title, face.guessing, face.listPath], ["Nouveau dossier", true, ""]);
            h.press(Qt.Key_Down);
            tally.check("↓ chooses it, and it is", [face.guessing, face.listPath], [false, "/d/Downloads/Nouveau dossier"]);
            tally.check("Tab is taken, the tab stays", [h.press(Qt.Key_Tab), daemon.tab], [true, "shelf"]);
            tally.check("Tab completes a folder's name with its /", face.search.text, "/d/Downloads/Nouveau dossier/");
        }, () => {
            tally.check("and the typing goes on inside it", [places.path, h.finds().slice(-1)], [["d", "Downloads", "Nouveau dossier"], ["/d/Downloads/Nouveau dossier"]]);
            face.search.text = "/d/nope/x";
        }, () => {
            tally.check("a folder that is not there says so", [face.found, places.fault, h.said()], [0, true, "No folder “/d/nope”"]);
            face.search.text = "/d/Downloads/billets";
        }, () => {
            tally.check("Enter on a file widens its preview, the words stay", [h.press(Qt.Key_Return), face.previewing, face.browsing, face.search.text], [true, true, true, "/d/Downloads/billets"]);
            tally.check("← narrows it again", [h.press(Qt.Key_Left), face.previewing], [true, false]);
            h.before = daemon.shelfItems.count;
            face.search.text = "/d/Downloads/Nouveau";
        }, () => {
            tally.check("Ctrl+Enter puts the entry on the shelf, a folder too", [h.press(Qt.Key_Return, Qt.ControlModifier), daemon.shelfItems.count - h.before, daemon.shelfItems.get(0).title, face.browsing], [true, 1, "Nouveau dossier", true]);
            tally.check("Enter on a folder goes into it as in any place; the words go", [h.press(Qt.Key_Return), places.path, face.search.text, face.browsing], [true, ["d", "Downloads", "Nouveau dossier"], "", true]);
            face.search.text = "/d/";
            tally.check("a path typed there browses the folder it names", places.path, ["d"]);
            face.search.text = "";
            tally.check("erased, the folder browsed before is back", [places.at, places.path, face.browsing], ["folder", ["d", "Downloads", "Nouveau dossier"], true]);
            tally.check("← at its root is the place's: up one folder", [h.press(Qt.Key_Left), places.path, face.browsing], [true, ["d", "Downloads"], true]);
            h.press(Qt.Key_Escape);
            tally.check("Esc: back to the shelf, though no tile names that place", [face.browsing, places.at], [false, ""]);
            face.search.text = "/d/Downloads/";
        }, () => {
            tally.check("a / at the end: every entry but the hidden one, folders first", h.titles().slice(0, 2), ["Nouveau dossier", "partage-root"]);
            h.press(Qt.Key_Escape);
            tally.check("Esc clears the words, and the shelf is back", [face.search.text, face.browsing, places.at], ["", false, ""]);
            face.search.text = "/d/Downloads/";
        }, () => {
            face.search.text = "notes";
            tally.check("words that are no path give the shelf back, and stay", [face.browsing, places.at, face.search.text], [false, "", "notes"]);
            h.before = h.finds().length;
            face.search.text = "/d/Downloads/";
            tally.check("Enter after a / opens the folder typed, not its first entry; the words go", [h.press(Qt.Key_Return), places.at, places.path, face.search.text, face.typedPlace], [true, "folder", ["d", "Downloads"], "", false]);
        }, () => {
            tally.check("read once, the typing's own read called off", h.finds().slice(h.before), ["/d/Downloads"]);
            h.press(Qt.Key_Escape);
            face.search.text = "~/x";
            tally.check("~ is the home folder", [places.at, places.path.join("/")], ["folder", daemon.store.home.slice(1)]);
            face.search.text = "";
            daemon.tab = "clipboard";
        }, () => {
            face.search.text = "/d/Downloads/";
            tally.check("the Clipboard tab searches its history, it browses nothing", [face.browsing, places.at, face.address], [false, "", null]);
            face.search.text = "";
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
