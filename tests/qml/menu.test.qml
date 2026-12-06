import QtQuick
import QtTest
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
// The QR code's own menu: a right click on it, Menu or Shift+F10, the palette; never on a secret's
// code; its picture drawn into the cache, then copied, saved, put on the shelf; its text copied
// or sent.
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
    // The first made-up clipboard text, not pinned
    function firstText() {
        for (let i = 0; i < daemon.clipItems.count; i++)
            if (daemon.clipItems.get(i).kind === "text" && daemon.clipItems.get(i).pinned !== true)
                return i;
        return -1;
    }
    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = kid !== node && find(kid, test);
            if (hit)
                return hit;
        }
        return null;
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
    TestEvent {
        id: ev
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
            face.key(h.ev(Qt.Key_Menu));
            // The made-up link has no scheme: a text to Detect, so no Open link (tests/menu.test.js has one)
            tally.check("Menu on the QR code opens its own menu, first entry selected", [face.menu.renderActive, face.menu.row.id, face.menu.selectedMenuIndex, h.texts()], [true, "qr", 0, ["Copy image", "Save as PNG…", "Copy text", "Put on the shelf"]]);
            face.key(h.ev(Qt.Key_Escape));
            const area = h.find(face, o => o.objectName === "qrArea");
            face.qrMenu(10, 10, false);
            tally.check("over the code, the right button alone opens it (a click: nothing selected)", [area.visible, area.acceptedButtons, face.menu.renderActive, face.menu.selectedMenuIndex], [true, Qt.RightButton, true, -1]);
            face.menu.hide();
            tally.check("the palette lists its entries under QR code", face.commands().filter(c => c.id === "qr").map(c => c.entry.id), ["qrimage", "qrsave", "qrtext", "qrshelf"]);
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc lets the QR code go first", face.qr, null);
            // A real right click in the middle of the preview, through whatever lies over the pane
            const back = h.find(face, o => o.objectName === "paneBack");
            ev.mouseClick(back, back.width / 2, back.height / 2, Qt.RightButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a right click on the preview opens the current row's menu there", [face.menu.renderActive, face.menu.row?.id === face.it?.id, face.menu.selectedMenuIndex], [true, true, -1]);
            face.menu.hide();
            face.menuAt(1, 40, 40, false);
            tally.check("a secret gets the QR code from its own menu, never Mark sensitive", [h.texts().includes("QR code"), h.texts().includes("Mark sensitive")], [true, false]);
            face.menu.activate(h.entry("QR code"));
            face.key(h.ev(Qt.Key_Menu));
            tally.check("a secret's QR code has no menu of its own: Menu opens the row's, the palette lists none", [face.qr?.id === face.it.id, face.menu.row.id, face.commands().some(c => c.id === "qr")], [true, face.it.id, false]);
            face.menu.hide();
            face.qr = null;
            // A transform on a made-up text: a made-up entry on top of the unpinned ones, the
            // current row with its check, the panel open, the row it came from as it was
            const text = h.firstText();
            const was = [daemon.clipItems.count, daemon.clipItems.get(text).title, PopoutService.closed];
            daemon.run(daemon.clipItems, text, Actions.actions("text", true).find(a => a.key === "case"), "ABC");
            tally.check("a transform keeps the panel open: its result is a new entry, current, with its check", [daemon.clipItems.count, face.it.title, face.it.done, face.it.ok, daemon.clipItems.get(text + 1).title, PopoutService.closed], [was[0] + 1, was[1].toUpperCase(), "Copied", true, was[1], was[2]]);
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
            // Show in folder: the file manager that speaks FileManager1 selects it; with none, the folder opens
            let manager = 0;
            d.files.runner = (argv, done) => {
                h.ran.push(argv);
                done(argv[0] === "gdbus" ? manager : 0, "");
            };
            h.ran = [];
            d.reveal("/d/my files/a.pdf");
            tally.check("Show in folder asks the file manager to select the file, nothing else", [h.ran.length, h.ran[0][0], h.ran[0].slice(-2)[0]], [1, "gdbus", "['file:///d/my%20files/a.pdf']"]);
            manager = 1;
            h.ran = [];
            d.reveal("/d/my files/a.pdf");
            tally.check("no file manager answers: the folder opens in the default app", h.ran.slice(1), [["gio", "open", "file:///d/my%20files"]]);
            d.files.runner = (argv, done) => {
                h.ran.push(argv);
                done(argv[0] === "test" ? 1 : 0, "");
            };
            let held = -1;
            d.textOf(d.feed.rows, {
                "id": -1,
                "kind": "secret"
            }, t => held = t.length);
            tally.check("a held secret's text is read from memory", held, h.text.length);
            tally.check("three toasts: two sends and the copy", ToastService.shown, toasts + 3);

            // The QR code's menu: its text as it is, its picture a PNG written into the cache
            const code = {
                "rows": [[true, false], [false, true]],
                "text": "https://example.org/made-up"
            };
            h.asked = [];
            d.qrDo({
                "id": "qrtext"
            }, code);
            tally.check("Copy text puts the code's text on the clipboard", h.asked.map(a => [a[0], a[1].text]), [["clipboard.copy", "https://example.org/made-up"]]);
            d.qrDo({
                "id": "send",
                "device": device
            }, code);
            tally.check("Send to sends its text", h.spawned[h.spawned.length - 1], ["kdeconnect-cli", "--device=abc123", "--share-text=https://example.org/made-up"]);
            const wrote = [];
            // realpath answers each path as it is, so the cache's erase goes on to rm
            d.store.runner = (argv, input, done) => {
                wrote.push([argv, input]);
                done(0, argv[0] === "stat" ? "1000 regular file" : argv[0] === "realpath" ? argv.slice(-2).join("\n") : "");
            };
            h.asked = [];
            d.qrDo({
                "id": "qrimage"
            }, code);
            const png = h.asked[0]?.[1].filePath ?? "";
            tally.check("Copy image: a folder of its own in the cache, the PNG written there by cache.sh from base64, copied as image/png", [wrote[0][0].slice(0, 4), wrote[0][0][6].startsWith(d.store.cacheRoot + "/"), wrote[1][0][0], wrote[1][0].slice(-3, -2)[0] + "/" + wrote[1][0].slice(-2, -1)[0] === png, /\/qr-\d{8}-\d{6}\.png$/.test(png), wrote[1][0].slice(-1)[0], wrote[1][1].startsWith("iVBORw0KGgo"), h.asked[0][0], h.asked[0][1].mimeType], [["install", "-d", "-m", "700"], true, "sh", true, true, "base64", true, "clipboard.copyFileContents", "image/png"]);
            const folder = png.slice(0, png.lastIndexOf("/"));
            tally.check("DMS has its data: the picture's folder leaves the cache", wrote.slice(2).map(w => w[0]), [["realpath", "-e", "--", d.store.cacheRoot, folder], ["rm", "-rf", "--", folder]]);
            wrote.length = 0;
            // A Move to "another folder…" whose picker was cancelled: the picture's folder is not for it
            d.bound = {
                "model": d.shelfItems,
                "ids": [],
                "move": true
            };
            d.qrDo({
                "id": "qrsave"
            }, code);
            tally.check("Save as PNG… asks for a folder for that picture, and for nothing else", [d.saver.opens, d.saving.endsWith(".png"), d.saving.startsWith(d.store.cacheRoot + "/"), d.bound], [2, true, true, null]);
            const saved = d.saving.slice(0, d.saving.lastIndexOf("/"));
            wrote.length = 0;
            d.saver.accepted(["file:///home/u/Docs"]);
            // Only the erase: the closed panel's state may be written meanwhile
            const erased = wrote.map(w => w[0]).filter(a => a[0] === "realpath" || a[0] === "rm");
            tally.check("saved: its folder leaves the cache after the copy", [h.ran[h.ran.length - 1][0], erased.map(a => a[0]), erased[1]?.slice(-1)[0]], ["cp", ["realpath", "rm"], saved]);
            d.destroy();
            // A daemon of its own: the made-up rows above have ids of another type than the store's
            const q = served.createObject(h);
            const put = [];
            q.store.runner = (argv, input, done) => {
                put.push(argv);
                done(0, argv[0] === "stat" ? "1000 regular file" : "");
            };
            q.qrDo({
                "id": "qrshelf"
            }, code);
            tally.check("Put on the shelf: the picture lands as a row of its own", [q.store.items.count, q.store.items.get(0).name.startsWith("qr-"), q.store.items.get(0).kind], [1, true, "image"]);
            tally.check("written straight into the row's file, no folder of its own left behind", put.filter(a => a[0] === "sh").map(a => [a[2] === q.store.cacheRoot, a[4]]), [[true, "base64"]]);
            q.destroy();
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
