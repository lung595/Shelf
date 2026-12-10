import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Menu.js" as Menu

// The row menu's submenus (menu11) on a real daemon with fake services: Right or Enter opens
// "Copy as ›", Left or Esc goes back, a click opens one and its back row returns; "Open with ›"
// lists DMS's apps for the file's type, the default first, each with its icon, and launches the
// picked one on the file; "Copy as" copies the path, the name, a text file's first 64 KiB or a
// picture's data (the whole file when DMS cannot take the data); Ctrl+Alt+C copies the path;
// "Copy to ›" and the drag's tile copy into a favourite folder with cp -n, and are gone
// without favourites; on a short panel the level puts its end into "More ›" and Remove stays.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // Every request the fake DMS got, [method, params]
    property var asked: []
    // Every argv the fake files runner got
    property var ran: []
    property var launched: []
    // The fake DMS has no clipboard.copyFileContents (an older DMS)
    property bool old: false
    property string body: "# Notes\nline two\n"
    property int size: 18

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function at(name) {
        return daemon.store.indexOf(h.ids[name]);
    }
    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }
    function key(k, modifiers) {
        face.key(h.ev(k, modifiers));
    }
    // Every entry's words, the file's card among them (a row the menu draws itself)
    function texts() {
        return face.menu.menuItems.filter(i => i.type !== "separator").map(i => i.text ?? i.says);
    }
    function entry(text) {
        return face.menu.menuItems.find(i => i.text === text);
    }
    // Down until the entry of that submenu key is selected
    function aim(sub) {
        const to = face.menu.usable.findIndex(e => e.key === sub);
        for (let n = 0; n < 40 && face.menu.selectedMenuIndex !== to; n++)
            h.key(Qt.Key_Down);
    }
    function last(method) {
        return h.asked.filter(a => a[0] === method).pop()?.[1] ?? null;
    }
    function toast() {
        return ToastService.said[ToastService.said.length - 1].trim();
    }
    function walk(node, test, out) {
        for (const kid of Array.from(node?.children ?? [])) {
            if (test(kid))
                out.push(kid);
            walk(kid, test, out);
        }
        return out;
    }
    function favour(list) {
        daemon.settings = Object.assign({}, daemon.settings, {
            "favourites": list
        });
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            function sendRequest(method, params, callback) {
                h.asked.push([method, params]);
                if (method === "mime.getDefault")
                    return callback({
                        "result": {
                            "mimeType": "application/pdf",
                            "desktopId": "org.gnome.Papers.desktop"
                        }
                    });
                if (method === "mime.handlersForMime")
                    return callback({
                        "result": {
                            "mimeType": params.mimeType,
                            "apps": [{
                                    "id": "firefox.desktop",
                                    "name": "Firefox"
                                }, {
                                    "id": "org.gnome.Papers.desktop",
                                    "name": "Papers",
                                    "icon": "org.gnome.Papers"
                                }]
                        }
                    });
                if (method === "clipboard.copyFileContents" && h.old)
                    return callback({
                        "error": "unknown method"
                    });
                callback({
                    "result": "ok"
                });
            }
        }
        session: QtObject {
            function resolveDesktopId(id) {
                return id === "org.gnome.Papers.desktop" ? {
                    "id": id
                } : null;
            }
            function launchDesktopEntry(entry, terminal, args) {
                h.launched.push([entry.id, terminal, args]);
            }
        }
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tools.runner = {
                "spawn": () => ({
                        "kill": () => {}
                    })
            };
            daemon.store.runner = () => {};
            daemon.files.runner = (argv, done) => {
                h.ran.push(argv);
                done(argv[0] === "test" ? 1 : 0, argv[0] === "stat" ? "1700000000 " + h.size : argv[0] === "head" ? h.body : "");
            };
            h.add("notes.md");
            h.add("photo.png");
            h.add("report.pdf");
            daemon.tab = "shelf";
        }, () => {
            face.select(h.at("report.pdf"));
            h.key(Qt.Key_Menu);
            tally.check("the menu asks DMS for the file's type, then its apps", [h.last("mime.getDefault"), h.last("mime.handlersForMime")], [{
                    "path": "/made/up/report.pdf"
                }, {
                    "mimeType": "application/pdf"
                }]);
            const root = h.texts();
            tally.check("a shelf file: Open with and Copy as are submenus, no Copy to without favourites, Remove last", [root.includes("Open with"), h.entry("Open with").trailingIcon, h.entry("Copy as").trailingIcon, root.includes("Copy to"), root.slice(-2)], [true, "chevron_right", "chevron_right", false, ["Remove from the shelf", "Move file to Trash…"]]);
            const copy = face.menu.usable.findIndex(e => e.key === "copy");
            h.aim("copy");
            h.key(Qt.Key_Right);
            tally.check("Right opens Copy as: its back row, then its entries, the first selected", [h.texts(), face.menu.selectedMenuIndex, face.menu.renderActive], [["Copy as", "Copy path", "Copy name"], 1, true]);
            h.key(Qt.Key_Left);
            tally.check("Left goes back, Copy as selected", [face.menu.trail, face.menu.selectedMenuIndex, face.menu.renderActive], [[], copy, true]);
            h.key(Qt.Key_Return);
            tally.check("Enter opens it too", [face.menu.trail, face.menu.selectedMenuIndex, face.menu.renderActive], [["copy"], 1, true]);
            h.key(Qt.Key_Escape);
            tally.check("Esc goes back a level first", [face.menu.trail, face.menu.renderActive], [[], true]);
            h.key(Qt.Key_Escape);
            tally.check("then Esc closes it", face.menu.renderActive, false);
            h.key(Qt.Key_Menu);
            h.aim("copy");
            h.key(Qt.Key_Right);
            h.key(Qt.Key_Return);
            tally.check("Copy path: the path as text, the menu closed", [h.last("clipboard.copy"), h.toast(), face.menu.renderActive], [{
                    "text": "/made/up/report.pdf"
                }, "Copied", false]);
        }, () => {
            // A click: the submenu row opens it, its back row returns, the menu stays open
            face.menuAt(h.at("report.pdf"), 40, 40, false);
            face.menu.activate(h.entry("Copy as"));
            tally.check("a click opens Copy as and the menu stays", [face.menu.trail, face.menu.renderActive, face.menu.selectedMenuIndex], [["copy"], true, -1]);
            face.menu.activate(face.menu.menuItems[0]);
            tally.check("its back row returns to the first level", [face.menu.trail, face.menu.renderActive], [[], true]);
            face.menu.activate(h.entry("Copy as"));
            face.menu.activate(h.entry("Copy name"));
            tally.check("Copy name: the file's name as text", h.last("clipboard.copy"), {
                "text": "report.pdf"
            });

            // Open with: DMS's apps, the default first, each with its own icon, drawn by the menu
            face.menuAt(h.at("report.pdf"), 40, 40, false);
            face.menu.activate(h.entry("Open with"));
            tally.check("Open with lists the apps, the default first", [h.texts(), face.menu.customContentItem !== null], [["Open with", "Papers", "Firefox"], true]);
            const icons = h.walk(face.menu.customContentItem, c => c.iconValue !== undefined && c.visible, []).map(c => c.iconValue);
            tally.check("each app with its icon, a material one when it has none", icons, ["org.gnome.Papers", "material:apps"]);
            const area = h.walk(face.menu.customContentItem, c => c.hoverEnabled === true && c.cursorShape === Qt.PointingHandCursor, [])[2];
            area.entered();
            tally.check("hovering an app selects it, as the menu's own rows do", [face.menu.selectedMenuIndex, face.menu.keyboardNavigation], [2, false]);
            const closed = PopoutService.closed;
            face.menu.activate(h.entry("Papers"));
            tally.check("an app opens the file, the panel closes", [h.launched, PopoutService.closed, face.menu.renderActive], [[["org.gnome.Papers.desktop", false, ["/made/up/report.pdf"]]], closed + 1, false]);
            daemon.menuDo(daemon.store.items, h.ids["report.pdf"], {
                "id": "with",
                "app": {
                    "id": "firefox.desktop",
                    "name": "Firefox"
                }
            });
            tally.check("an app DMS does not know: an error, nothing launched", [h.toast(), h.launched.length], ["Could not open it with Firefox", 1]);
        }, () => {
            // A text file: its first 64 KiB, as the code view reads it
            face.menuAt(h.at("notes.md"), 40, 40, false);
            face.menu.activate(h.entry("Copy as"));
            tally.check("a text file's Copy as has its contents", h.texts(), ["Copy as", "Copy path", "Copy name", "Copy contents"]);
            h.ran = [];
            face.menu.activate(h.entry("Copy contents"));
            tally.check("Copy contents: stat, then head, then its text", [h.ran, h.last("clipboard.copy")?.text === h.body, h.toast()], [[["stat", "-L", "-c", "%Y %s", "--", "/made/up/notes.md"], ["head", "-c", "65536", "--", "/made/up/notes.md"]], true, "Copied"]);
            h.size = 100000;
            h.body = "a\n".repeat(40000);
            daemon.copyAs(daemon.store.items, h.at("notes.md"), "contents");
            tally.check("a longer file: its first 64 KiB, cut at a line, and the toast says so", [h.last("clipboard.copy").text.length, h.toast()], [65536, "Copied the first 64 KiB"]);

            // A picture: its data, so a page takes the paste; an older DMS copies the file
            face.menuAt(h.at("photo.png"), 40, 40, false);
            face.menu.activate(h.entry("Copy as"));
            tally.check("a picture's Copy as has its image, no contents", h.texts(), ["Copy as", "Copy path", "Copy name", "Copy image"]);
            face.menu.activate(h.entry("Copy image"));
            tally.check("Copy image: the picture's data with its type", [h.last("clipboard.copyFileContents"), h.last("clipboard.copyFile"), h.toast()], [{
                    "filePath": "/made/up/photo.png",
                    "mimeType": "image/png"
                }, null, "Copied"]);
            h.old = true;
            daemon.copyAs(daemon.store.items, h.at("photo.png"), "image");
            tally.check("without copyFileContents: the file itself through the copy helper, which offers its picture", [h.ran.slice(-1)[0].slice(0, 2), h.last("clipboard.copyFile"), h.toast()], [["python3", "-I"], null, "Copied"]);

            // Ctrl+Alt+C: the path as text, never the file Ctrl+C copies
            face.select(h.at("report.pdf"));
            h.asked = [];
            h.key(Qt.Key_C, Qt.ControlModifier | Qt.AltModifier);
            tally.check("Ctrl+Alt+C copies the path as text", [h.asked.map(a => a[0]), h.last("clipboard.copy")], [["clipboard.copy"], {
                    "text": "/made/up/report.pdf"
                }]);
        }, () => {
            // Copy to: the favourite folders, a copy that never writes over a file
            h.favour(["/home/u/Documents", "/home/u/Music/"]);
            face.menuAt(h.at("report.pdf"), 40, 40, false);
            face.menu.activate(h.entry("Copy to"));
            tally.check("Copy to lists the favourite folders by name", h.texts(), ["Copy to", "Documents", "Music"]);
            h.ran = [];
            face.menu.activate(h.entry("Documents"));
            tally.check("a folder gets a copy under the file's name, the toast names it", [h.ran, h.toast()], [[["test", "-e", "/home/u/Documents/report.pdf"], ["cp", "-n", "-T", "--", "/made/up/report.pdf", "/home/u/Documents/report.pdf"]], "Copied to Documents"]);
            // Tall enough that Send to shows every place under the pane's header
            h.width = 860;
            h.height = 860;
            daemon.grabbed = {
                "model": daemon.store.items,
                "id": h.ids["report.pdf"]
            };
            daemon.dragKind = "pdf";
            daemon.dragging = true;
        }, () => {
            const send = face.dropMap.find(f => f.id === "send");
            const music = send.choices.find(c => c.label === "Music");
            tally.check("a dragged shelf file gets Send to, the folders among its choices", [send.label, send.choices.map(c => c.label).filter(l => l === "Documents" || l === "Music")], ["Send to", ["Documents", "Music"]]);
            h.ran = [];
            daemon.dropDo(daemon.store.items, [h.ids["report.pdf"]], face.famOf(send, music), music);
            tally.check("a drop on its Music choice copies there", [h.ran[1], h.toast()], [["cp", "-n", "-T", "--", "/made/up/report.pdf", "/home/u/Music/report.pdf"], "Copied to Music"]);
            face.sendMove = true;
            daemon.dropDo(daemon.store.items, [h.ids["report.pdf"]], face.famOf(send, music), music);
            face.sendMove = false;
            const moving = daemon.carried[h.ids["report.pdf"]]?.name;
            daemon.restore();
            tally.check("a drop on Music with the switch on Move moves it there, Ctrl+Z brings it back", [moving, daemon.carried[h.ids["report.pdf"]]], ["Music", undefined]);
            const held = daemon.grabbed;
            daemon.grabbed = null;
            daemon.dragKind = "folder";
            tally.check("a folder from outside gets no place to copy to: no Copy | Move", face.dropMap.find(f => f.id === "send")?.verbs, undefined);
            daemon.dragKind = "pdf";
            daemon.grabbed = held;
            h.favour([]);
            tally.check("without favourites: no favourite among its choices", face.dropMap.find(f => f.id === "send").choices.some(c => c.label === "Music"), false);
            daemon.dragging = false;
            daemon.grabbed = null;
            h.width = 650;
            h.height = 550;
            face.menuAt(h.at("report.pdf"), 40, 40, false);
            tally.check("and no Copy to in the menu", h.texts().includes("Copy to"), false);
            face.menu.hide();
            // Opened by the dots at the panel's right edge: the menu moves left to end inside it
            face.menuAt(h.at("report.pdf"), h.width - 20, 40, false);
            tally.check("near the right edge the level ends inside the panel", [face.menu.anchorX + face.menu.naturalMenuWidth <= h.width - Theme.spacingM, face.menu.anchorX >= Theme.spacingM], [true, true]);
            face.menu.hide();
            h.height = 320;
        }, () => {
            // A short panel: the level ends inside it, its end in More, Remove still there
            face.select(h.at("photo.png"));
            h.key(Qt.Key_Menu);
            const shown = face.menu.shown.items;
            tally.check("on a short panel the level fits, More holds the rest, Remove stays last", [Menu.height(shown, face.menu.size) <= h.height - face.menu.menuMargin * 2, h.texts().includes("More"), h.texts().slice(-2)], [true, true, ["Remove from the shelf", "Move file to Trash…"]]);
            // Shift held while the menu is open: the file's entry deletes it for good, until Shift is let go
            const wide = face.menu.naturalMenuWidth;
            h.key(Qt.Key_Shift, Qt.ShiftModifier);
            const held = [h.texts().slice(-1)[0], face.menu.naturalMenuWidth === wide];
            face.keyUp(h.ev(Qt.Key_Shift, 0));
            tally.check("Shift swaps Move to Trash for Delete permanently, live, and the menu keeps its width", [held, h.texts().slice(-1)[0], face.menu.naturalMenuWidth === wide, wide >= face.menu.cardWidth], [["Delete file permanently…", true], "Move file to Trash…", true, true]);
            // The file's entry is a card the menu draws: DMS's menu never selects it, the keys still reach it
            const menu = face.menu;
            const rows = menu.usable.length;
            tally.check("the card is no row of DMS's, and says the folder the file sits in", [menu.menuItems[menu.menuItems.length - 1].type, menu.usable.some(e => e.span === "card"), menu.row.where, h.walk(face, c => c.objectName === "trashCard", []).length], ["component", false, "/made/up", 1]);
            h.key(Qt.Key_Up);
            const up = [menu.onCard, menu.selectedMenuIndex, menu.keyboardNavigation];
            h.key(Qt.Key_Down);
            const wrapped = [menu.onCard, menu.selectedMenuIndex];
            h.key(Qt.Key_Up);
            h.key(Qt.Key_Up);
            const above = [menu.onCard, menu.usable[menu.selectedMenuIndex].label];
            h.key(Qt.Key_Down);
            tally.check("Up from the first row reaches the card, Down wraps to the first, Down from Remove reaches it again", [up, wrapped, above, menu.onCard, menu.selectedMenuIndex, rows > 2], [[true, -1, true], [false, 0], [false, "Remove from the shelf"], true, -1, true]);
            h.key(Qt.Key_Return);
            const asks = daemon.confirm;
            tally.check("Enter on the card asks, the file in the title, its folder under it, no danger style for the Trash", [menu.renderActive, asks.shouldBeVisible, asks.confirmTitle, asks.confirmMessage.split("\n")[0], asks.confirmButtonText, asks.danger], [false, true, "Move “photo.png” to the Trash?", "In /made/up", "Move to the Trash", false]);
            asks._activate(0);
            // Shift pressed once the menu is open, then Enter on the card: for good, in the danger style
            h.key(Qt.Key_Menu);
            h.key(Qt.Key_Up);
            h.key(Qt.Key_Shift, Qt.ShiftModifier);
            const kept = menu.onCard;
            h.key(Qt.Key_Return, Qt.ShiftModifier);
            face.keyUp(h.ev(Qt.Key_Shift, 0));
            tally.check("Shift keeps the keys on the card; Enter then asks to delete for good, in the danger style", [kept, asks.shouldBeVisible, asks.confirmTitle, asks.confirmMessage.includes("This cannot be undone."), asks.confirmButtonText, asks.danger], [true, true, "Delete “photo.png” permanently?", true, "Delete permanently", true]);
            asks._activate(0);
            tally.check("Cancel leaves the file and its row alone", [h.ran.some(a => a[0] === "rm" || a[0] === "gio"), h.at("photo.png") >= 0], [false, true]);
            // A folder of the user's: its own words in both confirmations
            const store = daemon.store;
            store.items.insert(0, store.row("dir", "folder", "Projets", "/made/up/Projets", 0, Date.now(), false, ""));
            daemon.discard(store.items, 0, false);
            const soft = [asks.confirmTitle, asks.confirmMessage, asks.confirmButtonText, asks.danger];
            asks._activate(0);
            daemon.discard(store.items, 0, true);
            tally.check("a folder: the Trash gives it back, the delete for good takes everything in it", [soft, asks.confirmTitle, asks.confirmMessage, asks.confirmButtonText, asks.danger], [["Move “Projets” to the Trash?", "In /made/up\n\nThe folder leaves the shelf too. You can restore it from the Trash.", "Move to the Trash", false], "Delete “Projets” permanently?", "In /made/up\n\nThe folder and everything in it are erased from the disk, not moved to the Trash. This cannot be undone.", "Delete permanently", true]);
            asks._activate(0);
            store.items.remove(0);
            h.key(Qt.Key_Menu);
            h.aim("more");
            h.key(Qt.Key_Right);
            tally.check("More opens with its back row", [face.menu.trail, h.texts()[0]], [["more"], "More"]);
            face.menu.hide();
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
