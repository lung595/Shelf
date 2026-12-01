import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// The row menu (lot 6, its submenus menu11). On the made-up rows: Menu and Shift+F10 open it on the current row
// with its first entry selected, it takes every key while open, Enter does the selected
// entry, Esc closes it, a shelf file and a clipboard text get their own entries, Rename and
// the QR code are the face's, Esc lets the QR code go. On a real daemon with fake services:
// the devices kdeconnect-cli lists, a file and a text sent to one, a copy saved into the
// picked folder, a history entry marked sensitive, a Catalogue action refused on a made-up row.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // Every request the fake DMS got, [method, params]; getEntry answers with `text`
    property var asked: []
    property string text: "made-up words for the test"
    property var spawned: []
    property var ran: []

    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    function texts() {
        return face.menu.menuItems.filter(i => i.type === "item").map(i => i.text);
    }
    function entry(text) {
        return face.menu.menuItems.find(i => i.text === text);
    }

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Component {
        id: served

        ShelfDaemon {
            mock: false
            dms: QtObject {
                signal clipboardStateUpdate(var data)
                function sendRequest(method, params, callback) {
                    h.asked.push([method, params]);
                    callback(method === "clipboard.getEntry" ? {
                        "result": {
                            "data": Actions.toBase64(h.text),
                            "isImage": false
                        }
                    } : {
                        "result": "ok"
                    });
                }
            }
        }
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            const id = face.it.id;
            face.key(h.ev(Qt.Key_Menu));
            tally.check("Menu opens the menu on the current row, first entry selected", [face.menu.renderActive, face.menu.row.id, face.menu.selectedMenuIndex], [true, id, 0]);
            tally.check("a shelf picture: pin, save, rename, reveal, Open with and Copy as, its actions (one line each, a submenu for their choices), More past the panel's room, remove", h.texts(), ["Pin", "Save a copy…", "Rename", "Show in folder", "Open with", "Copy as", "Convert", "Text", "Shrink", "Cloud", "More", "Remove from the shelf"]);
            tally.check("Convert and Cloud are submenus, Text one line", ["Convert", "Cloud", "Text"].map(t => h.entry(t).trailingIcon), ["chevron_right", "chevron_right", ""]);
            const typed = h.ev(Qt.Key_A);
            face.key(typed);
            tally.check("an open menu takes every key, the search gets none", [typed.accepted, face.search.text], [true, ""]);
            face.key(h.ev(Qt.Key_Down));
            face.key(h.ev(Qt.Key_Down));
            face.key(h.ev(Qt.Key_Return));
            tally.check("Down twice and Enter: Rename, the menu closed", [face.renaming, face.menu.renderActive], [id, false]);
            face.finishRename(null);
            face.key(h.ev(Qt.Key_F10, Qt.ShiftModifier));
            face.key(h.ev(Qt.Key_Up));
            tally.check("Shift+F10 opens it too; Up wraps to the last entry", [face.menu.renderActive, face.menu.selectedMenuIndex], [true, 11]);
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc closes the menu only", [face.menu.renderActive, daemon.shelfItems.count], [false, 6]);
            face.menuAt(1, 40, 40, false);
            tally.check("a click opens it on that row, nothing selected", [face.it.id, face.menu.selectedMenuIndex], [daemon.shelfItems.get(1).id, -1]);
            face.menu.activate(h.entry("Rename"));
            tally.check("Rename turns the row into its field", face.renaming, daemon.shelfItems.get(1).id);
            face.finishRename(null);
            face.menuAt(0, 40, 40, false);
            face.menu.activate(h.entry("Convert"));
            tally.check("a click on Convert opens its formats after its back row", h.texts(), ["Convert", "WebP", "PNG", "JPG", "AVIF"]);
            face.menu.activate(h.entry("Convert"));
            face.menu.activate(h.entry("More"));
            tally.check("More holds the last actions", h.texts(), ["More", "Clean metadata", "Resize", "Ready to share", "Print"]);
            const before = ToastService.shown;
            face.menu.activate(h.entry("Clean metadata"));
            tally.check("a menu-only action on a made-up row: not available", [ToastService.shown, ToastService.said[ToastService.said.length - 1].trim()], [before + 1, "Not available yet"]);
            daemon.tab = "clipboard";
        }, () => {
            const at = 3; // the made-up link
            face.menuAt(at, 40, 40, false);
            tally.check("a clipboard link: pin, mark sensitive, its actions, the QR code, delete", h.texts(), ["Pin", "Mark sensitive", "Open", "Clean", "QR code", "Delete"]);
            face.menu.activate(h.entry("QR code"));
            tally.check("the QR code of its text shows in the pane", [face.qr?.id, face.qr?.rows.length], [daemon.clipItems.get(at).id, 29]);
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc lets the QR code go first", face.qr, null);
            face.menuAt(1, 40, 40, false);
            tally.check("a secret gets the QR code from its own menu, never Mark sensitive", [h.texts().includes("QR code"), h.texts().includes("Mark sensitive")], [true, false]);
            face.menu.hide();
            daemon.tab = "shelf";

            // --- a real daemon, fake services ---
            const d = served.createObject(h);
            d.store.runner = (argv, input, done) => done(0, "");
            d.tools.present = {
                "kdeconnect-cli": true
            };
            d.tools.runner = {
                "spawn": (argv, on) => {
                    h.spawned.push(argv);
                    if (argv[1] === "-a")
                        on.stdout?.("abc123 Pixel 8");
                    on.exit?.(0);
                }
            };
            d.listDevices();
            tally.check("kdeconnect-cli lists the reachable devices", [h.spawned[0], d.devices], [["kdeconnect-cli", "-a", "--id-name-only"], [{
                            "id": "abc123",
                            "name": "Pixel 8"
                        }]]);
            const device = d.devices[0];
            d.store.items.append(d.item({
                "kind": "pdf",
                "title": "a.pdf",
                "url": "file:///d/a.pdf",
                "path": "/d/a.pdf"
            }));
            const pdf = d.store.items.get(0).id;
            const toasts = ToastService.shown;
            d.menuDo(d.store.items, pdf, {
                "id": "send",
                "device": device
            });
            tally.check("a file goes to the device as itself, the toast names the device", [h.spawned[1], ToastService.said[ToastService.said.length - 1].trim()], [["kdeconnect-cli", "--device=abc123", "--share=/d/a.pdf"], "Sent to Pixel 8"]);
            d.feed.rows.append(d.item({
                "id": 21,
                "kind": "text",
                "title": "made-up"
            }));
            d.menuDo(d.feed.rows, 21, {
                "id": "send",
                "device": device
            });
            tally.check("a history text goes as its whole text", [h.asked.some(a => a[0] === "clipboard.getEntry" && a[1].id === 21), h.spawned[2].slice(0, 2), h.spawned[2][2] === "--share-text=" + h.text], [true, ["kdeconnect-cli", "--device=abc123"], true]);

            // Mark sensitive: the entry's whole text read on its own request (the send's was its
            // own too, never the pane's), then the entry leaves the history and is held as a secret
            h.asked = [];
            d.menuDo(d.feed.rows, 21, {
                "id": "sensitive"
            });
            tally.check("the entry is deleted by id and held", [h.asked.map(a => a[0]), h.asked[1]?.[1], d.secrets.items.count], [["clipboard.getEntry", "clipboard.deleteEntry"], {
                    "id": 21
                }, 1]);

            // Save a copy: the folder from the file browser, never over a file; the shelf opens again
            d.files.runner = (argv, done) => {
                h.ran.push(argv);
                done(argv[0] === "test" ? 1 : 0, "");
            };
            d.menuDo(d.store.items, pdf, {
                "id": "save"
            });
            tally.check("Save a copy asks for a folder", [d.saver.opens, d.saver.folderMode, d.saving], [1, true, "/d/a.pdf"]);
            d.saver.accepted(["file:///home/u/Docs"]);
            tally.check("the copy goes into it under its own name", [h.ran[1], ToastService.said[ToastService.said.length - 1].trim(), d.saving], [["cp", "-n", "-T", "--", "/d/a.pdf", "/home/u/Docs/a.pdf"], "Copy saved", ""]);
            let held = -1;
            d.textOf(d.feed.rows, {
                "id": -1,
                "kind": "secret"
            }, t => held = t.length);
            tally.check("a held secret's text is read from memory", held, h.text.length);
            tally.check("three toasts: two sends and the copy", ToastService.shown, toasts + 3);
            d.destroy();
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
