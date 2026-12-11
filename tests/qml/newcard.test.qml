import QtQuick
import QtTest
import qs.Common
import qs.Services
import "core/Arrivals.js" as Rules

// What a new file's card on the Island does beyond its three words (ui/NewCard.qml; the card
// itself, its watch and its timing are tests/qml/arrivalscard.test.qml's): its buttons are one
// group as wide as the card, the bin a red tint; its header balanced over them (the same room
// above and below, the cross on the name's line); the bin moves the file to the Trash with dms trash and
// nothing else, the card says so with Undo, Undo restores it and offers it again, and the card
// folds once the wait is over; the name renamed in place (the offer follows, a name taken or
// with a slash is said on the card, Escape changes nothing; a click on the name and a verb
// that came as the sheet opened open the field too), the keyboard asked for that only
// and given back; the three dots' entries (a missing tool greyed), an action keeping the file first; the badge's press
// and drag; the IPC verb; motion off. The keys, with real mouse and key events: none for a card
// that opens under a pointer at rest; the pointer moved over it takes them (F2 renames) and its
// leaving gives them back a moment later, unless a name is typed or the menu is open (back at
// once, or its menu closed over the card, it keeps them, the keyboard never let go); none in
// Do Not Disturb.
// None before a click on the card, then F2 renames, Delete moves to the Trash once, Escape
// folds, and its open menu has them. The Island hands its own scope the focus each time the
// keys are asked for, then asks the card to take it, as DMS does. A file Ctrl+Z on the shelf
// takes back from the Trash is offered again. A screenshot on the
// shelf already: its row leaves with the file, comes back on Undo and follows a new name, with
// no offer made. A Trash that gives nothing back. A file that lands while the name is typed,
// the menu open or the notice shown never takes the card. A made-up disk plays stat, mv and dms trash.
// Made-up paths only. Run with tests/qml/run.sh.
Item {
    id: h

    width: 700
    height: 400

    readonly property string rec: "/d/Videos/rec.mp4"
    readonly property string zip: "/d/Downloads/a.zip"
    readonly property string auto: "/d/Pictures/auto.png"
    readonly property string one: "/d/Downloads/one.zip"
    readonly property string two: "/d/Downloads/two.zip"
    readonly property var card: sheet.item
    readonly property var w: daemon.arrivals
    // The made-up disk: path -> the file's identity; the Trash: its name -> where the file was
    property var disk: ({})
    property var bin: ({})
    property var calls: []
    // The new name was known to the watch when mv ran
    property bool told: false
    // How often the Island's keyboard was asked for or let go, and the folds at a step's start
    property int flips: 0
    property int folds: 0

    // run/Files.qml's programs on that disk
    function fake(argv, done) {
        h.calls = h.calls.concat([argv]);
        const last = argv[argv.length - 1];
        if (argv[0] === "stat")
            return h.disk[last] ? done(0, h.disk[last] + "\n") : done(1, "");
        if (argv[0] === "mv") {
            const from = argv[argv.length - 2];
            h.told = w._told[last] === true;
            // -n: never over a file
            if (h.disk[from] && !h.disk[last]) {
                h.disk[last] = h.disk[from];
                delete h.disk[from];
                // The watcher sees the old name go before the rename has answered
                w.drop(from);
            }
            return done(0, "");
        }
        if (argv[0] === "dms" && argv[2] === "put") {
            if (!h.disk[last])
                return done(1, "");
            h.bin[last.slice(last.lastIndexOf("/") + 1)] = [last, h.disk[last]];
            delete h.disk[last];
            return done(0, "");
        }
        if (argv[0] === "dms" && argv[2] === "list")
            return done(0, JSON.stringify(Object.keys(h.bin).map(name => ({
                    "name": name,
                    "originalPath": h.bin[name][0],
                    "deletionDate": "2026-12-01T10:00:00"
                }))));
        if (argv[0] === "dms" && argv[2] === "restore") {
            h.disk[h.bin[last][0]] = h.bin[last][1];
            delete h.bin[last];
            return done(0, "");
        }
        // Whether a file is in the way (test): never
        done(1, "");
    }
    function land(path, size) {
        h.disk[path] = "1:" + (Object.keys(h.disk).length + 7);
        w.list = Rules.add(w.list, [path], Date.now(), {
            [path]: size
        });
        daemon.showNew([path]);
    }
    function part(name) {
        const walk = item => item.objectName === name ? item : Array.from(item.children).map(walk).find(i => i) ?? null;
        return h.card ? walk(h.card) : null;
    }
    function names() {
        const found = [];
        const walk = item => {
            if (String(item.objectName).startsWith("usb-"))
                found.push(item.objectName.slice(4));
            Array.from(item.children).forEach(walk);
        };
        if (h.card)
            walk(h.card);
        return found;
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
    // Every entry of the open menu's tree, as its label (a submenu's entries after it)
    function labels(list) {
        return list.reduce((all, e) => all.concat(e.id === "" ? ["|"] : e.id === "sub" ? [e.label + " ›"] : [e.label]), []);
    }
    // A click on the card itself, in the padding above its name: no button, no name there
    function click() {
        ev.mouseClick(h.card, h.card.width / 2, 4, Qt.LeftButton, Qt.NoModifier, 0);
    }
    function key(k) {
        ev.keyClick(k, Qt.NoModifier, 0);
    }
    // The pointer to that point of the window, no button held
    function move(x, y) {
        ev.mouseMove(h, x, y, 0, Qt.NoButton, Qt.NoModifier);
    }
    // A part's top and bottom on the card
    function span(name) {
        const item = part(name);
        const top = item.mapToItem(h.card, 0, 0).y;
        return [top, top + item.height];
    }
    // A click on the file's name
    function clickName() {
        const at = part("usbName").mapToItem(h.card, 4, 4);
        ev.mouseClick(h.card, at.x, at.y, Qt.LeftButton, Qt.NoModifier, 0);
    }
    function bins() {
        return h.calls.filter(a => a[0] === "dms" && a[1] === "trash").map(a => a.slice(0, 3).join(" "));
    }
    function type(text) {
        const field = part("usbNamer");
        field.text = text;
        field.textEdited();
    }

    Component {
        id: stock

        Item {}
    }
    Component {
        id: stockPower

        Item {}
    }

    ShelfDaemon {
        id: daemon
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
            id: content

            property Component clipboardExpandedComponent: stock
            property Component powerMenuExpandedComponent: stockPower
            property var controller: ctl
        }
    }
    // The Island's sheet: it builds the power menu's face when asked, as IslandContentHost does
    Loader {
        id: sheet

        active: false
        sourceComponent: content.powerMenuExpandedComponent
    }
    // DMS's own scope in the Island's window (IslandBarHost.qml islandFocus)
    FocusScope {
        id: islandFocus
    }
    QtObject {
        id: ctl

        property bool expanded: false
        property string activeActivity: "home"
        property bool transientActive: false
        property bool pointerInside: false
        // As DMS's controller: the Island holds the keyboard while this is set
        property bool keyboardDismissRequested: false
        property int destinationRevision: 0
        property var destinationState: ({
                "clipboard": {
                    "pending": false
                },
                "powermenu": {
                    "pending": false
                }
            })
        property var asked: []
        property int folded: 0
        signal sessionStarted(string activityId)

        // As IslandBarHost.qml requestKeyboardFocus, then IslandContentHost.qml
        // requestActivityFocus: its own scope takes the focus, then the face is asked to
        onKeyboardDismissRequestedChanged: {
            h.flips++;
            if (!keyboardDismissRequested)
                return;
            islandFocus.forceActiveFocus();
            if (sheet.item && !sheet.item.activeFocus)
                sheet.item.focusFace?.();
        }
        function requestActivity(id, expand, focus) {
            asked.push([id, expand, focus]);
            keyboardDismissRequested = focus === true;
            if (expanded && activeActivity === id)
                return true;
            sheet.active = true;
            expanded = true;
            activeActivity = id;
            sessionStarted(id);
            return true;
        }
        function requestCollapse() {
            folded++;
            keyboardDismissRequested = false;
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
        function setPowerMenuContentWidth(width) {}
        function setDestinationContentHeight(id, height) {}
    }

    Tally {
        id: tally
    }
    TestEvent {
        id: ev
    }

    // The daemon's timer that folds a card left alone, and its IPC verbs: found in the first step
    property var rester: null
    property var ipc: null

    readonly property var steps: [() => {
            IslandHostRegistry.hosts = {
                "a": {
                    "surface": surface,
                    "islandController": ctl
                }
            };
            h.rester = h.find(daemon, o => o.interval === daemon.usbRest && typeof o.restart === "function" && o.repeat === false);
            h.ipc = h.find(daemon, o => o.target === "shelf" && typeof o.renameNew === "function");
            // The watch's own find never answers here: the offers are made by hand
            daemon.store.runner = (argv, input, done) => {};
            daemon.files.runner = h.fake;
            daemon.tools.runner = {
                "spawn": (argv, on) => {
                    h.calls = h.calls.concat([argv]);
                    if (argv[1] === "-a")
                        on.stdout?.("abc Pixel 8");
                    on.exit?.(0);
                }
            };
            tally.check("no card: the IPC verb says so", h.ipc.renameNew(), "SHELF_NO_CARD");
            h.land(h.rec, 1500000);
            tally.check("a recording's card, without the keyboard", [daemon.newCard.name, ctl.asked], ["rec.mp4", [["powermenu", true, false]]]);
        }, () => {
            const group = h.part("usbActions");
            const members = ["open", "copy", "keep", "trash", "more"].map(id => h.part("usb-" + id));
            tally.check("its buttons: the kind's three, then the bin and the three dots", h.names(), ["open", "copy", "keep", "trash", "more"]);
            tally.check("one group as wide as the card inside its padding, to the pixel", [group.width, members[0].x, members[4].x + members[4].width, members.slice(1).every((m, i) => m.x === members[i].x + members[i].width + group.gap)], [h.card.width - h.card.pad * 2, 0, group.width, true]);
            tally.check("the three with words in equal parts, the two icons as narrow as each other", [members[0].width - members[1].width <= 2, members[1].width, members[3].width, members[3].width < members[1].width], [true, members[2].width, members[4].width, true]);
            tally.check("the first filled, the others tonal, the bin red; the icons say their words to a screen reader", [members[0].color, members[1].color, members[3].color, members[3].ink, members[3].Accessible.name, members[4].Accessible.name].map(String), [Theme.primary, Theme.secondaryContainer, Qt.tint(Theme.secondaryContainer, Theme.withAlpha(Theme.error, 0.16)), Theme.error, "Move to Trash", "More actions"].map(String));
            tally.check("the card is never narrower than its floor: one file after another keeps its edges", [h.card.least, h.card.wantWidth >= h.card.least], [530, true]);
            const [badge, name, state, cross, foot] = ["usbShape", "usbName", "usbState", "card-dismiss", "usbActions"].map(h.span);
            const mid = s => (s[0] + s[1]) / 2;
            tally.check("its header: the same room above it as under the buttons, the badge on the middle of the three lines, the cross on the name's line", [Math.min(badge[0], name[0]), h.card.height - foot[1], Math.abs(mid(badge) - (name[0] + state[1]) / 2) <= 1, Math.abs(mid(cross) - mid(name)) <= 0.5], [h.card.pad, h.card.pad, true, true]);
            tally.check("round ends, tight corners inside", [members[0].topLeftRadius, members[0].topRightRadius, members[4].topRightRadius, members[2].topLeftRadius], [20, Theme.cornerRadiusS, 20, Theme.cornerRadiusS]);
            group.held = 1;
            tally.check("the pressed button widens, its neighbours give way, the group as wide as before", [group.widths[1] - group.rest[1], group.widths[0] - group.rest[0], group.widths.reduce((a, b) => a + b, 0)], [Theme.spacingM, -Theme.spacingM / 2, group.rest.reduce((a, b) => a + b, 0)]);
            const speed = Theme.currentAnimationBaseDuration;
            Theme.currentAnimationBaseDuration = 0;
            tally.check("motion off: no button changes width under a press, its state layer still says it", [group.widths, members[1].pressed], [group.rest, true]);
            Theme.currentAnimationBaseDuration = speed;
            group.held = -1;
            tally.check("no button has the focus, nor the card: what is typed goes on", [h.card.activeFocus, ctl.keyboardDismissRequested, h.rester.running], [false, false, true]);

            // --- The bin: to the Trash, with Undo ---
            h.part("usb-trash").clicked();
            tally.check("the bin runs dms trash put on that file, at once, and nothing else", h.calls, [["dms", "trash", "put", "--", h.rec]]);
            tally.check("the card stays and says so; the file is no offer any more", [daemon.newCard.trashed, daemon.newState, h.part("usbNoticeWords").text, w.list.length, ctl.folded], ["done", "trashed", "Moved to Trash", 0, 0]);
            tally.check("held for undo as a removal on the shelf is; the card's own rest waits for it", [daemon.undo.trashed, h.rester.running, h.card.editable, h.card.carry], [[h.rec], false, false, false]);
            ctl.pointerInside = true;
            tally.check("the pointer on the card: the wait stops, Undo does not go from under it", daemon.undoPaused, true);
            ctl.pointerInside = false;
        }, () => {
            tally.check("the buttons gave way to the notice and its Undo", [h.part("usbNotice").opacity, h.names()], [1, ["open", "copy", "keep", "trash", "more", "undo"]]);
            h.calls = [];
            h.part("usb-undo").clicked();
            tally.check("Undo restores it from the Trash, never over a file", [h.calls.map(a => a.slice(0, 3).join(" ")).filter(a => a.startsWith("dms trash")), h.calls.some(a => a[0] === "rm" && a[1] === "-rf"), Object.keys(h.disk)], [["dms trash list", "dms trash restore"], false, [h.rec]]);
            tally.check("the file is offered again, never said again; the card is as it was", [daemon.newCard.trashed, daemon.newState, w.list.map(e => [e.name, e.size]), w._told[h.rec], daemon.undo, ctl.folded], ["", "normal", [["rec.mp4", 1500000]], true, null, 0]);
        }, () => {
            tally.check("its buttons are back", [h.part("usbNotice").visible, h.part("usbActions").parent.enabled], [false, true]);
            h.part("usb-trash").clicked();
            daemon.commit();
        }, () => {
            tally.check("the wait over: the file stays in the Trash, the card folds", [daemon.newCard, ctl.folded, Object.keys(h.bin)], [null, 1, ["rec.mp4"]]);
        }, () => {
            tally.check("a file the Trash refuses: said, the card as before", (() => {
                    h.land("/d/Downloads/gone.zip", 10);
                    delete h.disk["/d/Downloads/gone.zip"];
                    const before = ToastService.said.length;
                    daemon.newAct("trash", "/d/Downloads/gone.zip");
                    return [daemon.newCard.trashed, daemon.newState, ToastService.said.slice(before).map(s => s.trim())];
                })(), ["", "normal", ["The file could not be moved to the Trash"]]);
            daemon.newAct("dismiss", "/d/Downloads/gone.zip");
        }, () => {
            // --- The name, renamed in place ---
            w.list = [];
            h.land(h.zip, 48211);
            h.disk["/d/Downloads/c.zip"] = "1:99";
        }, () => {
            const asks = ctl.asked.length;
            h.calls = [];
            tally.check("the IPC verb opens the name's field, the name selected without its extension", [h.ipc.renameNew(), h.card.renaming, h.part("usbNamer").text, h.find(h.part("usbNamer"), o => typeof o.selectedText === "string").selectedText], ["SHELF_OK", true, "a.zip", "a"]);
            tally.check("the name's line, its detail and its folder stay where they were under the field", [h.part("usbMake").text, h.part("usbState").visible, h.part("usbNamer").height < Theme.buttonHeightS], ["ZIP · 47 KiB", true, true]);
            tally.check("the keyboard is asked for then, and the card does not fold meanwhile", [ctl.asked.slice(asks), ctl.keyboardDismissRequested, daemon.newHeld, h.rester.running], [[["powermenu", true, true]], true, true, false]);
            h.type("b/a.zip");
            tally.check("a slash is refused as it is typed, said in the detail's place", [h.part("usbMake").text, h.part("usbNamer").isError], ["A name cannot contain a slash", true]);
            h.card.submit();
            tally.check("Enter then renames nothing", [h.calls.length, h.card.renaming], [0, true]);
            h.type("c.zip");
            tally.check("a name that may be: nothing said", h.part("usbMake").text, "ZIP · 47 KiB");
            h.card.submit();
            tally.check("a name taken on the disk: mv -n moved nothing, said on the card, the field kept", [h.calls.find(a => a[0] === "mv"), h.part("usbMake").text, h.card.renaming, h.part("usbNamer").text, h.disk[h.zip] !== undefined], [["mv", "-n", "-T", "--", h.zip, "/d/Downloads/c.zip"], "A file with that name already exists", true, "c.zip", true]);
            tally.check("the name it did not get is not held as said", w._told["/d/Downloads/c.zip"], undefined);
            h.card.endRename();
            tally.check("Escape: the name as it was, the keys given back", [h.card.renaming, daemon.newCard.name, ctl.keyboardDismissRequested, daemon.newHeld], [false, "a.zip", false, false]);
            h.card.rename();
            h.type("b.zip");
            h.card.submit();
            tally.check("renamed (its old offer gone under it meanwhile): the card, its offer and its path follow; never said again, known to the watch before the move; the keys given back", [daemon.newCard.name, daemon.newCard.path, h.part("usbName").text, w.list.map(e => e.path), w._told["/d/Downloads/b.zip"], h.told, h.card.renaming, ctl.keyboardDismissRequested, ctl.folded], ["b.zip", "/d/Downloads/b.zip", "b.zip", ["/d/Downloads/b.zip"], true, true, false, false, 2]);
            h.card.rename();
            h.card.submit();
            tally.check("the same name: nothing to do, nothing said", [h.card.renaming, h.part("usbMake").text], [false, "ZIP · 47 KiB"]);
            h.clickName();
            tally.check("a click on the name opens its field too, and does not choose the card", [h.card.renaming, h.part("usbNamer").text, h.card.chosen], [true, "b.zip", false]);
            h.card.endRename();
            // The verb came while the sheet was still opening
            h.card.on = false;
            tally.check("the verb as the sheet opens: nothing yet", [h.ipc.renameNew(), h.card.renaming], ["SHELF_OK", false]);
            h.card.on = true;
            tally.check("and the field opens once the sheet has", [h.card.renaming, ctl.keyboardDismissRequested], [true, true]);
            h.card.endRename();

            // --- The three dots ---
            // Only the phone's tool is there
            daemon.tools.present = {
                "kdeconnect-cli": true
            };
            h.calls = [];
            h.part("usb-more").clicked();
            const menu = h.card.menu;
            tally.check("the dots open the menu, and the card does not fold under it", [menu.renderActive, daemon.newHeld, h.rester.running], [true, true, false]);
            tally.check("the devices are read again on each open", [h.calls, daemon.devices.map(d => d.name)], [[["kdeconnect-cli", "-a", "--id-name-only"]], ["Pixel 8"]]);
            tally.check("Rename, the plain verb the buttons lack, the kind's actions, the phone", h.labels(menu.tree), ["Rename", "Copy", "|", "Extract", "Contents", "Checksum ›", "Cloud ›", "|", "Install %1 with your package manager", "Install %1 with your package manager", "Install %1 with your package manager", "|", "Send to %1"]);
            tally.check("an action whose tool is missing is greyed, its package named after the actions; Rename, Copy and the phone never", menu.tree.filter(e => e.enabled === false).map(e => e.label).slice(0, 4), ["Extract", "Contents", "Checksum", "Cloud"]);
            h.calls = [];
            menu.face.picked(menu.model, menu.row.id, menu.tree.find(e => e.id === "send"));
            tally.check("Send to the phone: the file itself, the card kept", [h.calls, daemon.newCard.name], [[["kdeconnect-cli", "--device=abc", "--share=/d/Downloads/b.zip"]], "b.zip"]);
            menu.face.picked(menu.model, menu.row.id, menu.tree.find(e => e.id === "rename"));
            tally.check("its Rename is the name's field", h.card.renaming, true);
            h.card.endRename();
            const before = ToastService.said.length;
            menu.face.picked(menu.model, menu.row.id, menu.tree.find(e => e.label === "Extract"));
            tally.check("an action: the file is kept on the shelf first, its action waits for its row, the card folds", [Object.keys(daemon.store._probing), daemon.waiting.map(x => [x.action.label, x.fromTile]), daemon.newCard, w.list.length, ToastService.said.slice(before).map(s => s.trim())], [["/d/Downloads/b.zip"], [["Extract", false]], null, 0, ["On the shelf: Extract"]]);
        }, () => {
            // --- The badge, dragged out ---
            h.land("/d/Pictures/shot.png", 900);
        }, () => {
            const carry = h.part("usbCarry");
            tally.check("a picture: its badge can be dragged", [carry.enabled, String(h.part("usbPicture").source)], [true, "file:///d/Pictures/shot.png"]);
            h.card.lifted();
            tally.check("its press hands the file to the portal", daemon.portalFor, "file:///d/Pictures/shot.png");
            h.card.dropped();
            tally.check("let go without a drag: nothing left", daemon.portalFor, "");
            h.card.lifted();
            h.card.carried("");
            tally.check("dragged: the file leaves as a row does, and the card gets out of its way", [daemon.grabbed !== null, daemon.newCard, w.list.map(e => e.name)], [true, null, ["shot.png"]]);
            daemon.grabbed = null;
            daemon.unprepare();
        }, () => {
            // --- The pointer on the card ---
            w.list = [];
            // At rest where the card opens, as over an app being typed in
            h.move(120, 20);
            h.land("/d/Downloads/p.zip", 10);
        }, () => {
            const asks = ctl.asked.length;
            h.calls = [];
            h.key(Qt.Key_F2);
            // The sheet moves the card under it: still no move of the pointer
            sheet.x = 8;
            h.move(120, 20);
            sheet.x = 0;
            h.move(120, 20);
            h.key(Qt.Key_F2);
            tally.check("a card that opens, or moves, under a pointer at rest takes nothing: F2 goes on to the app", [h.card.pointed, h.card.renaming, ctl.keyboardDismissRequested, ctl.asked.length - asks], [false, false, false, 0]);
            SessionData.doNotDisturb = true;
            h.move(140, 30);
            h.move(150, 30);
            tally.check("in Do Not Disturb the pointer moved over it takes nothing either", [h.card.pointed, ctl.keyboardDismissRequested], [false, false]);
            SessionData.doNotDisturb = false;
            h.move(160, 30);
            tally.check("the pointer moved over the card: it takes the keys and the focus, and is not chosen", [h.card.pointed, h.card.chosen, h.card.activeFocus, ctl.asked.slice(asks), ctl.keyboardDismissRequested], [true, false, true, [["powermenu", true, true]], true]);
            h.key(Qt.Key_F2);
            tally.check("F2 then opens the name's field", [h.card.renaming, h.part("usbNamer").text], [true, "p.zip"]);
            h.move(696, 396);
            tally.check("the pointer leaves while the name is typed: the field keeps the keys", [h.card.pointed, h.card.renaming, ctl.keyboardDismissRequested], [false, true, true]);
            h.key(Qt.Key_Escape);
            tally.check("Escape closes it, and with the pointer away the keys go back to the app", [h.card.renaming, daemon.newCard.name, ctl.keyboardDismissRequested], [false, "p.zip", false]);
            h.move(160, 30);
            h.move(170, 30);
            tally.check("back on the card: the keys again", [h.card.pointed, h.card.activeFocus, ctl.keyboardDismissRequested], [true, true, true]);
            h.key(Qt.Key_F2);
            h.key(Qt.Key_Escape);
            tally.check("F2 and Escape in the field: the card keeps the keys while the pointer is on it", [h.card.renaming, h.card.activeFocus, ctl.keyboardDismissRequested], [false, true, true]);
            h.folds = ctl.folded;
            const again = ctl.asked.length;
            h.flips = 0;
            h.move(696, 396);
            tally.check("the pointer leaves: the keys stay a moment, the card stays", [h.card.pointed, ctl.keyboardDismissRequested, ctl.folded - h.folds], [false, true, 0]);
            h.move(170, 30);
            tally.check("back at once in one move (an edge crossed back): the keys again, the keyboard never let go nor asked again", [h.card.pointed, h.card.activeFocus, ctl.keyboardDismissRequested, h.flips, ctl.asked.length - again], [true, true, true, 0, 0]);
            h.move(696, 396);
        }, () => {
            tally.check("gone for good: the keys go back once the moment is over, the card stays", [h.card.pointed, ctl.keyboardDismissRequested, ctl.folded - h.folds], [false, false, 0]);
            h.key(Qt.Key_F2);
            h.key(Qt.Key_Delete);
            tally.check("then F2 and Delete do nothing", [h.card.renaming, h.bins()], [false, []]);
            h.move(160, 30);
            h.move(170, 30);
            h.part("usb-more").clicked();
            h.move(696, 396);
            tally.check("its menu open, the pointer gone to it: the card keeps the keys for the menu", [h.card.pointed, h.card.menu.renderActive, ctl.keyboardDismissRequested], [false, true, true]);
            h.key(Qt.Key_Escape);
            tally.check("the menu closed with the pointer away: the keys stay a moment", [h.card.menu.renderActive, ctl.keyboardDismissRequested], [false, true]);
        }, () => {
            tally.check("then go back, the card stays", [ctl.keyboardDismissRequested, ctl.folded - h.folds], [false, 0]);
            h.move(160, 30);
            h.move(170, 30);
            h.part("usb-more").clicked();
            // The menu's layer covers the whole screen: the pointer leaves the card for it
            h.move(696, 396);
            const again = ctl.asked.length;
            h.flips = 0;
            h.key(Qt.Key_Escape);
            // The layer gone, the compositor puts the pointer back on the card: one event, no move
            h.move(170, 30);
            tally.check("the menu closed over the card: it keeps the keys and the focus, never let go nor asked again", [h.card.menu.renderActive, h.card.pointed, h.card.activeFocus, ctl.keyboardDismissRequested, h.flips, ctl.asked.length - again], [false, true, true, true, 0, 0]);
        }, () => {
            tally.check("and still once the moment is over", [h.card.pointed, ctl.keyboardDismissRequested], [true, true]);
            h.key(Qt.Key_Escape);
            tally.check("Escape with the pointer on it folds the card, and the keys go with it", [daemon.newCard, h.card.pointed, ctl.keyboardDismissRequested, ctl.folded - h.folds], [null, false, false, 1]);
            daemon.newAct("dismiss", "/d/Downloads/p.zip");
        }, () => {
            // --- The keys: once the card was clicked ---
            w.list = [];
            // (the pointer away when it opens: the click is the card's first event)
            h.move(696, 396);
            h.land("/d/Downloads/k.zip", 10);
        }, () => {
            h.calls = [];
            h.key(Qt.Key_F2);
            h.key(Qt.Key_Delete);
            // Even with the focus (the Island had the keys for something else): not chosen, no key
            h.card.forceActiveFocus();
            h.key(Qt.Key_F2);
            h.key(Qt.Key_Delete);
            tally.check("before a click on the card F2 and Delete do nothing", [h.card.chosen, h.card.renaming, h.calls.length, daemon.newCard.trashed, Object.keys(h.disk).includes("/d/Downloads/k.zip")], [false, false, 0, undefined, true]);
            const asks = ctl.asked.length;
            const folds = ctl.folded;
            h.click();
            tally.check("a click on the card: it is chosen and asks for the keys", [h.card.chosen, h.card.activeFocus, ctl.asked.slice(asks), ctl.keyboardDismissRequested], [true, true, [["powermenu", true, true]], true]);
            h.key(Qt.Key_F2);
            tally.check("F2 then opens the name's field", [h.card.renaming, h.part("usbNamer").text], [true, "k.zip"]);
            h.key(Qt.Key_Delete);
            tally.check("Delete while the name is typed is the field's: nothing goes to the Trash", [h.bins(), h.card.renaming, daemon.newCard.trashed], [[], true, undefined]);
            h.key(Qt.Key_Escape);
            tally.check("Escape closes the field only; the card is still chosen and keeps the keys", [h.card.renaming, daemon.newCard.name, h.card.chosen, h.card.activeFocus, ctl.keyboardDismissRequested, ctl.folded - folds], [false, "k.zip", true, true, true, 0]);
            h.key(Qt.Key_F2);
            tally.check("so F2 opens the field again with no second click", h.card.renaming, true);
            h.key(Qt.Key_Escape);
            // Its menu open: the keys are the menu's
            h.part("usb-more").clicked();
            h.key(Qt.Key_F2);
            h.key(Qt.Key_Delete);
            tally.check("under its open menu F2 and Delete do nothing", [h.card.renaming, h.bins(), h.card.menu.renderActive], [false, [], true]);
            h.key(Qt.Key_Escape);
            tally.check("Escape closes the menu only", [h.card.menu.renderActive, daemon.newCard.name, ctl.folded - folds], [false, "k.zip", 0]);
            h.part("usb-more").clicked();
            h.key(Qt.Key_Down);
            h.key(Qt.Key_Return);
            tally.check("Down and Enter pick its first entry, Rename", [h.card.menu.renderActive, h.card.renaming], [false, true]);
            h.key(Qt.Key_Escape);
            h.calls = [];
            h.key(Qt.Key_Delete);
            tally.check("Delete, still with no second click, runs dms trash put on that file, once", [h.calls, daemon.newCard.trashed], [[["dms", "trash", "put", "--", "/d/Downloads/k.zip"]], "done"]);
            h.key(Qt.Key_Delete);
            h.key(Qt.Key_F2);
            tally.check("under the notice Delete and F2 do nothing more", [h.calls.length, h.card.renaming, daemon.newCard.trashed, Object.keys(h.bin).sort()], [1, false, "done", ["k.zip", "rec.mp4"]]);
            h.key(Qt.Key_Escape);
            tally.check("Escape folds the card; the file stays in the Trash", [daemon.newCard, ctl.folded - folds, Object.keys(h.bin).includes("k.zip")], [null, 1, true]);
            daemon.commit();
        }, () => {
            // --- A screenshot on the shelf already ---
            w.list = [];
            h.disk[h.auto] = "1:50";
            daemon.store.items.append(daemon.store.row("shot1", "image", "auto.png", h.auto, 2048, Date.now(), true, ""));
            daemon.newSay({
                "path": h.auto,
                "name": "auto.png",
                "size": 0,
                "shelved": true
            }, 1);
        }, () => {
            tally.check("its card says it is on the shelf, with Remove from shelf", [h.part("usbState").text, h.names()], ["On the shelf", ["copy", "open", "remove", "trash", "more"]]);
            h.calls = [];
            h.part("usb-trash").clicked();
            tally.check("the bin: its row leaves the shelf with the file, the card says so", [h.bins(), daemon.store.idOfPath(h.auto), daemon.newCard.trashed, h.part("usbNoticeWords").text, daemon.undo.rows.map(r => r.row.id)], [["dms trash put"], "", "done", "Moved to Trash", ["shot1"]]);
        }, () => {
            h.part("usb-undo").clicked();
            tally.check("Undo: the file and its row are back, and no offer is made of a file on the shelf", [Object.keys(h.disk).includes(h.auto), daemon.store.idOfPath(h.auto), daemon.newCard.trashed, daemon.newCard.shelved, w.list.length, w._told[h.auto]], [true, "shot1", "", true, 0, undefined]);
        }, () => {
            h.calls = [];
            h.card.rename();
            h.type("shot2.png");
            h.card.submit();
            const row = daemon.store.items.get(daemon.store.indexOf("shot1"));
            tally.check("renamed: its row follows (path and name), the card too, still on the shelf, and no offer is added", [h.calls.find(a => a[0] === "mv"), row.path, row.name, daemon.newCard.path, daemon.newCard.shelved, h.part("usbState").text, w.list.length, h.card.renaming], [["mv", "-n", "-T", "--", h.auto, "/d/Pictures/shot2.png"], "/d/Pictures/shot2.png", "shot2.png", "/d/Pictures/shot2.png", true, "On the shelf", 0, false]);
            daemon.newAct("dismiss", "/d/Pictures/shot2.png");
        }, () => {
            // --- A Trash that gives nothing back ---
            h.land("/d/Downloads/lost.zip", 10);
        }, () => {
            h.part("usb-trash").clicked();
            // Emptied meanwhile
            h.bin = {};
        }, () => {
            const before = ToastService.said.length;
            const folds = ctl.folded;
            h.part("usb-undo").clicked();
            tally.check("Undo with nothing in the Trash: said, the card folds, nothing is offered", [daemon.newCard, ctl.folded - folds, ToastService.said.slice(before).map(s => s.trim()), w.list.length, Object.keys(h.disk).includes("/d/Downloads/lost.zip")], [null, 1, ["The file could not be restored from the Trash"], 0, false]);
        }, () => {
            // --- Ctrl+Z on the shelf while the card says Moved to Trash ---
            h.land("/d/Downloads/z.zip", 10);
        }, () => {
            h.part("usb-trash").clicked();
        }, () => {
            daemon.restore();
        }, () => {
            tally.check("the shelf's own Ctrl+Z: the file is back and offered again, its card folded", [Object.keys(h.disk).includes("/d/Downloads/z.zip"), w.list.map(e => e.name), daemon.newCard], [true, ["z.zip"], null]);
            w.list = [];
        }, () => {
            // --- A file that lands while the card is held ---
            h.land(h.one, 10);
        }, () => {
            h.calls = [];
            h.card.rename();
            h.type("two.zip");
            h.land("/d/Downloads/other.pdf", 20);
            tally.check("a file lands while the name is typed: the card stays the first one's, the new one is counted", [daemon.newCard.path, daemon.newCard.more, h.card.renaming, h.part("usbNamer").text, w.list.map(e => e.name)], [h.one, 1, true, "two.zip", ["other.pdf", "one.zip"]]);
            h.card.submit();
            tally.check("Enter renames the file whose name was typed, never the one that landed", [h.calls.filter(a => a[0] === "mv"), Object.keys(h.disk).includes("/d/Downloads/other.pdf"), daemon.newCard.path, daemon.newCard.more], [[["mv", "-n", "-T", "--", h.one, h.two]], true, h.two, 1]);
            daemon.tools.present = {
                "kdeconnect-cli": true
            };
            h.part("usb-more").clicked();
            const menu = h.card.menu;
            h.land("/d/Downloads/third.pdf", 20);
            tally.check("a file lands under the open menu: the card and its menu stay", [daemon.newCard.path, daemon.newCard.more, menu.renderActive, menu.row.name], [h.two, 2, true, "two.zip"]);
            h.calls = [];
            menu.face.picked(menu.model, menu.row.id, menu.tree.find(e => e.id === "send"));
            tally.check("its entry acts on the file the menu was opened for", h.calls, [["kdeconnect-cli", "--device=abc", "--share=" + h.two]]);
            menu.hide();
            h.part("usb-trash").clicked();
            h.land("/d/Downloads/fourth.pdf", 20);
            tally.check("a file lands under the notice: the card keeps its file and its Undo", [daemon.newCard.path, daemon.newCard.trashed, daemon.newCard.more, daemon.newState], [h.two, "done", 3, "trashed"]);
        }, () => {
            h.part("usb-undo").clicked();
            tally.check("Undo brings that file back", [Object.keys(h.disk).includes(h.two), daemon.newCard.path, daemon.newCard.trashed], [true, h.two, ""]);
        }, () => {
            // The card's own guard, should a file ever take it another way
            h.card.rename();
            h.type("typed.zip");
            daemon.newCard = Object.assign({}, daemon.newCard, {
                "path": "/d/Downloads/fourth.pdf",
                "name": "fourth.pdf"
            });
            tally.check("another file on the card: the name being typed is let go", [h.card.renaming, h.part("usbName").text, ctl.keyboardDismissRequested], [false, "fourth.pdf", false]);
            h.click();
            daemon.newCard = Object.assign({}, daemon.newCard, {
                "path": "/d/Downloads/fifth.pdf",
                "name": "fifth.pdf"
            });
            tally.check("a card that was clicked is chosen no more once another file takes it, the keys given back", [h.card.chosen, ctl.keyboardDismissRequested], [false, false]);
            h.part("usb-more").clicked();
            daemon.newCard = Object.assign({}, daemon.newCard, {
                "path": h.two,
                "name": "two.zip"
            });
            tally.check("and so is its open menu", h.card.menu.renderActive, false);
        }]

    Timer {
        property int step: 0
        interval: 900
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
