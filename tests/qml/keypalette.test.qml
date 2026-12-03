import QtQuick
import QtTest
import qs.Common
import "ui"
import "core/Palette.js" as Palette

// ui/KeyPalette.qml on a made-up face: Ctrl+M pressed again on "Move to" runs the selected place
// as Enter does (Ctrl+Shift+M on "Copy to"), never on the other family; the picked folder's line
// starts with a capital when scoped, in French too; a clipboard search offers "Clear N matching",
// which holds the found entries as one removal. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var ran: []
    property var held: []
    property bool shelf: true
    property var found: []

    Item {
        id: face

        readonly property bool onShelf: h.shelf
        readonly property real paneEdge: 300
        readonly property color accent: "red"
        readonly property var it: null
        readonly property var items: null
        readonly property QtObject daemon: QtObject {
            readonly property var picked: []
            readonly property QtObject cloud: QtObject {
                readonly property bool loaded: true
            }
            readonly property QtObject feed: QtObject {
                readonly property var rows: "rows"
                function matching() {
                    return h.found;
                }
            }
            function commit() {
                h.held.push("commit");
            }
            function hold(tab, rows) {
                h.held.push([tab, rows.map(r => [r.model, r.row.id])]);
            }
        }
        function acting() {
            return {
                "count": 1,
                "kind": h.shelf ? "image" : "text",
                "title": "a.png",
                "ids": [1],
                "file": h.shelf
            };
        }
        function commands() {
            return Palette.commands({
                "shelf": h.shelf,
                "file": h.shelf,
                "many": false,
                "kind": h.shelf ? "image" : "text",
                "places": h.shelf ? [{
                        "key": "downloads",
                        "name": "Downloads",
                        "icon": "download"
                    }, {
                        "key": "music",
                        "name": "Music",
                        "icon": "music_note"
                    }] : [],
                "menu": [],
                "link": "",
                "usb": "",
                "priv": false,
                "queue": false
            });
        }
        function focusFace() {
        }
        function command(c) {
            h.ran.push(c.id + ":" + (c.place?.name ?? c.what ?? (c.pick ? "pick" : c.label)));
        }
    }

    KeyPalette {
        id: kp
        anchors.fill: parent
        face: face
    }
    Tally {
        id: tally
    }
    TestEvent {
        id: ev
    }

    function press(k, modifiers) {
        return kp.key({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier
        });
    }

    Component.onCompleted: {
        const ctrl = Qt.ControlModifier, shift = Qt.ShiftModifier;
        kp.open("move");
        tally.check("Move to: the places, then another folder with a capital", kp.results.map(kp.label), ["Downloads", "Music", "Another folder…"]);
        I18n.table = {
            "another folder…": {
                "another folder…": "un autre dossier…"
            }
        };
        tally.check("in French too", kp.label(kp.results[2]), "Un autre dossier…");
        I18n.table = {};
        press(Qt.Key_Down);
        tally.check("Ctrl+M again runs the selected place, as Enter", [press(Qt.Key_M, ctrl), kp.shown, h.ran], [true, false, ["move:Music"]]);
        kp.open("move");
        tally.check("Ctrl+Shift+M on Move to does not run it", [press(Qt.Key_M, ctrl | shift), kp.shown, h.ran.length], [false, true, 1]);
        kp.open("copyto");
        tally.check("Ctrl+Shift+M again on Copy to runs it", [press(Qt.Key_M, ctrl | shift), kp.shown, h.ran[1]], [true, false, "copyto:Downloads"]);
        kp.open("copyto");
        press(Qt.Key_M, ctrl);
        kp.open("");
        tally.check("Ctrl+M runs nothing on Copy to nor unscoped", [press(Qt.Key_M, ctrl), h.ran.length], [false, 2]);
        tally.check("unscoped with nothing typed: one Move to… and one Copy to…, no place", kp.results.filter(c => ["scope", "move", "copyto"].includes(c.id)).map(kp.label), ["Move to…", "Copy to…"]);
        kp.field.text = "another";
        tally.check("unscoped, another folder stays mid-sentence", kp.label(kp.results.find(c => c.pick)), "Move to another folder…");
        kp.field.text = "";
        kp.at = kp.results.findIndex(c => c.label === "Copy to…");
        press(Qt.Key_Return);
        tally.check("Enter on Copy to… opens Copy to's places, runs nothing", [kp.shown, kp.scope, kp.results.map(c => c.id).every(id => id === "copyto"), h.ran.length], [true, "copyto", true, 2]);
        kp.close();
        kp.open("move");
        tally.check("← with nothing typed goes back to the rows", [press(Qt.Key_Left), kp.shown], [true, false]);

        h.shelf = false;
        kp.open("");
        tally.check("the clipboard with no search: the full clear only, after the panel's own", kp.results.filter(c => c.id === "do").map(c => c.what), ["private", "queue", "settings", "clear"]);
        tally.check("sections in order: the entry's, the panel's, then Danger", kp.results.map(c => Palette.section(c)).filter((s, i, a) => s !== a[i - 1]), ["item", "panel", "danger"]);
        kp.close();
        h.found = [12, 121, 122];
        kp.open("");
        const at = kp.results.findIndex(c => c.what === "clearMatching");
        tally.check("a search found 3: Clear 3 matching, before the full clear", [kp.label(kp.results[at]), kp.results[at + 1].what], ["Clear 3 matching", "clear"]);
        for (let n = 0; n < at; n++)
            press(Qt.Key_Down);
        press(Qt.Key_Return);
        tally.check("it holds the 3 entries as one removal, no full clear", [kp.shown, h.held, h.ran.length], [false, ["commit", ["clipboard", [["rows", 12], ["rows", 121], ["rows", 122]]]], 2]);
        h.found = [];
        h.shelf = true;
        kp.open("");
        kp.field.text = "rename";
        tally.check("a search keeps the sections it found something in", kp.results.map(c => Palette.section(c)).filter((s, i, a) => s !== a[i - 1]), ["item"]);
        kp.field.text = "";
        clicks.start();
    }

    // Every row's pointer area, in the list's order
    function rows(item, out) {
        if (item.objectName === "paletteRow")
            out.push(item);
        for (const child of item.children)
            rows(child, out);
        return out;
    }

    // The pointer area a click at (x, y) of item lands on: the topmost visible, enabled one there
    function hitAt(item, x, y) {
        const kids = Array.from(item.children).reverse();
        for (const child of kids) {
            if (!child.visible || !child.enabled)
                continue;
            const p = item.mapToItem(child, x, y);
            if (p.x < 0 || p.y < 0 || p.x >= child.width || p.y >= child.height)
                continue;
            const hit = hitAt(child, p.x, p.y) ?? (child.pressAndHoldInterval !== undefined ? child : null);
            if (hit)
                return hit;
        }
        return null;
    }

    // The list's rows exist once it has laid them out
    Timer {
        id: clicks

        interval: 300
        onTriggered: {
            const all = h.rows(kp, []);
            const expand = all.find(r => r.parent.parent.modelData.label === "Expand");
            const at = expand.mapToItem(kp, expand.width / 2, expand.height / 2);
            tally.check("nothing covers a row: a click there reaches its pointer area", h.hitAt(kp, at.x, at.y) === expand, true);
            tally.check("the rows the list shows follow the keys' order", all.map(r => r.parent.parent.spot), all.map((r, i) => i));
            // A real press and release at that spot, through the window and the list
            const p = expand.mapToItem(h, expand.width / 2, expand.height / 2);
            ev.mouseMove(h, p.x, p.y, 0, Qt.NoButton, Qt.NoModifier);
            tally.check("the row under the pointer lights up", expand.containsMouse, true);
            ev.mouseClick(h, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("a click on a row runs it and closes the palette", [kp.shown, h.ran[h.ran.length - 1]], [false, "key:Expand"]);
            kp.open("");
            danger.start();
        }
    }

    // Danger sits under the list, outside what scrolls, and takes a click as well
    Timer {
        id: danger

        interval: 300
        onTriggered: {
            const all = h.rows(kp, []);
            const last = all[all.length - 1];
            tally.check("Danger's rows are the last ones, under the list, not inside it", [last.parent.parent.danger, last.parent.parent.spot, last.parent.parent.ListView.view], [true, kp.results.length - 1, null]);
            const p = last.mapToItem(h, last.width / 2, last.height / 2);
            const what = kp.results[kp.results.length - 1];
            ev.mouseClick(h, p.x, p.y, Qt.LeftButton, Qt.NoModifier, 0);
            tally.check("a click on a Danger row runs that one", [kp.shown, h.ran[h.ran.length - 1]], [false, what.id + ":" + (what.what ?? what.label)]);
            tally.finish();
        }
    }
}
