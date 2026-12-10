import QtQuick
import qs.Common
import qs.Services
import "ui"

// The face loads with the daemon's made-up rows and no QML warning, takes its
// place on the daemon, switches tabs, and answers a faked drag: no target at
// rest, the drop pane's line or choice under the pointer, a family's first choice on a quick
// drop, the made-up accounts on Share, nothing once the drag ends. Drag all shows the ticked rows as
// a hand of cards (ui/Fan.qml) with their count, and the same hand is what the pointer carries.
// A plain click on Drag all says to drag it; "+" is on the shelf tab only; a 2FA code keeps one
// line in the narrowest pane.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function ev(k, modifiers) {
        return {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
    }

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    // The drop pane's family `id`, and the pointer on its line or on its choice `choice`
    function fam(id) {
        return face.dropMap.findIndex(f => f.id === id);
    }
    function over(id, choice) {
        const p = face.dropPane.spot(fam(id), choice ?? -1);
        face.dragAt(p.x, p.y);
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
    // A colour row's swatch, alone
    Component {
        id: swatchC
        Preview {
            width: 300
            height: 200
            moving: false
            spatial: null
        }
    }
    // A second face at once, as the window beside an Island
    Component {
        id: faceC
        ShelfFace {}
    }
    property var other: null
    property var eye: null
    property var spawned: []
    property var kept: null
    // What gio is asked to open
    property var opens: []
    readonly property var opener: (argv, done) => {
        h.opens.push(argv);
        done(0, "");
    }

    // Each step runs, then waits for the face's motion (500 ms at the stub's speed) to settle
    readonly property var steps: [() => {
            tally.check("the daemon holds the face", daemon.face === face, true);
            const red = Theme.accents.red;
            tally.check("a kind's colour is its DMS accent slot: the fill on dark, the glyph on light; the theme's without one; an old hex hue is not read", [Qt.colorEqual(face.accentOf({ "kind": "pdf", "hue": "#00FF00" }), red.container), Qt.colorEqual(face.accentOf({ "kind": "text" }), Theme.primary)], [true, true]);
            Theme.isLightMode = true;
            tally.check("in light mode, the glyph", Qt.colorEqual(face.accentOf({ "kind": "pdf" }), Theme.accents.red.onContainer), true);
            Theme.isLightMode = false;
            // The swatch's number in the theme's dark ink on a light colour, its light one on a dark colour
            const inks = ["#F5F5F5", "#202020"].map(c => {
                const sw = swatchC.createObject(h, { "it": { "kind": "color", "title": c }, "accent": c });
                const ink = walk(sw, x => x.text === c, [])[0]?.color;
                sw.destroy();
                return ink;
            });
            tally.check("a swatch's ink is the theme's, by the colour's lightness", [Qt.colorEqual(inks[0], Theme.surface), Qt.colorEqual(inks[1], Theme.surfaceText)], [true, true]);
            const film = swatchC.createObject(h, { "it": { "kind": "video", "title": "clip.mp4" }, "accent": "#808080" });
            tally.check("a video's poster says no made-up length", walk(film, x => /^\d+:\d\d$/.test(x.text ?? ""), []).length, 0);
            film.destroy();
            // A picture that never gives a colour: its sampler still goes
            h.eye = daemon.tintFrom(-1, "file:///nowhere.heic");
            h.eye.expiry.interval = 50;
            tally.check("made-up rows on both tabs", [daemon.shelfItems.count, daemon.clipItems.count], [6, 9]);
            tally.check("the shelf tab shows the shelf rows", face.items === daemon.shelfItems, true);
            tally.check("no drag, no target", face.target(), null);
            daemon.tab = "clipboard";
            tally.check("the clipboard tab shows the clipboard rows", face.items === daemon.clipItems, true);
            daemon.tab = "shelf";
            daemon.dragKind = "image";
            daemon.dragging = true;
        }, () => {
            tally.check("a picture from outside: its families", face.dropMap.map(f => f.id), ["own", "image", "send"]);
            over("own");
            tally.check("a quick drop on a family applies its first choice", [face.target()?.action.label, face.target()?.choice], ["Convert", "WebP"]);
            daemon.jobs.restore({
                "image/convert": "avif"
            });
            tally.check("…or the one used last, which its line shows", [face.target()?.choice, walk(face.dropPane, c => c.text === "Convert · AVIF" && c.visible, []).length], ["AVIF", 1]);
            daemon.jobs.restore({});
            face.mapOpen = fam("own");
        }, () => {
            over("own", face.dropMap[fam("own")].choices.findIndex(c => c.act.icon === "document_scanner"));
            tally.check("in an open family, the choice under the pointer is the target", face.target()?.action.icon, "document_scanner");
            over("send");
            tally.check("Send to has each made-up account once, as a place, never listed", [face.dropMap[fam("send")].choices.filter(c => c.label === "Proton Drive" || c.label === "Send to Proton Drive").length, daemon.cloud.loading], [1, false]);
            daemon.dragging = false;
            tally.check("the drag ended: no target", face.target(), null);
            // The stack from the keyboard: Ctrl+Space ticks the current row, Esc lets the stack go
            // and leaves the face open
            // F1 held: the sheet stays while the key is down, its repeats change nothing, letting
            // go closes it; a short press still switches it on, and the next one off
            const again = k => Object.assign(h.ev(k), {
                "isAutoRepeat": true
            });
            face.key(h.ev(Qt.Key_F1));
            face.key(again(Qt.Key_F1));
            face.key(again(Qt.Key_F1));
            const shown = face.keysShown;
            face.holdMs = -1;
            face.keyUp(again(Qt.Key_F1));
            const still = face.keysShown;
            face.keyUp(h.ev(Qt.Key_F1));
            tally.check("F1 held: open through its repeats, closed when let go", [shown, still, face.keysShown], [true, true, false]);
            face.holdMs = 100000;
            face.key(h.ev(Qt.Key_F1));
            face.keyUp(h.ev(Qt.Key_F1));
            const tapped = face.keysShown;
            face.key(h.ev(Qt.Key_F1));
            face.keyUp(h.ev(Qt.Key_F1));
            tally.check("F1 tapped: it stays, and the next tap closes it", [tapped, face.keysShown], [true, false]);
            face.holdMs = -1;
            face.key(h.ev(Qt.Key_Space));
            face.key(again(Qt.Key_Space));
            const wide = face.previewing;
            face.keyUp(h.ev(Qt.Key_Space));
            tally.check("Space held: the wide preview while it is down", [wide, face.previewing], [true, false]);
            face.holdMs = 350;
            daemon.tab = "clipboard";
            face.key(h.ev(Qt.Key_Space, Qt.ControlModifier));
            tally.check("Ctrl+Space ticks the current row", daemon.ticks, [face.it.id]);
            tally.check("the stack's bar is offered what one row can do", daemon.stackActions.map(a => a.id), ["drag"]);
            const part = name => walk(face, c => c.objectName === name, [])[0];
            const cards = at => walk(part(at), c => c.objectName === "fanCard", []);
            tally.check("Drag all shows what leaves: one card, the row's kind on it, and how many", [cards("dragFan").length, part("dragCount").text], [1, "Drag 1"]);
            face.select(1);
            face.key(h.ev(Qt.Key_Space, Qt.ControlModifier));
            face.select(2);
            face.key(h.ev(Qt.Key_Space, Qt.ControlModifier));
            face.select(3);
            face.key(h.ev(Qt.Key_Space, Qt.ControlModifier));
            tally.check("four ticked: three cards at most, the first ticked in front, the count whole", [cards("dragFan").length, cards("dragFan").map(c => c.z), part("dragCount").text], [3, [3, 2, 1], "Drag 4"]);
            const count = walk(part("dragStack"), c => c.objectName === "fanCount", [])[0];
            tally.check("what the pointer carries: the same hand, open, never seen in the bar, the count on a badge", [cards("dragStack").length, part("dragStack").opacity, count.parent.implicitWidth > part("dragFan").implicitWidth * 1.5, walk(count, c => c.text !== undefined, [])[0].text], [3, 0, true, "4"]);
            [3, 2, 1].forEach(i => daemon.tick(face.items.get(i).id));
            const toasts = ToastService.shown;
            walk(face, c => c.objectName === "carry", [])[0].released(null);
            tally.check("a plain click on Drag all says to drag it", [ToastService.shown - toasts, ToastService.said[ToastService.said.length - 1].trim()], [1, "Drag me to an app"]);
            tally.check("no + on the clipboard tab: nothing to add there", walk(face, c => c.objectName === "add", [])[0].visible, false);
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc unticks", daemon.ticks, []);
            face.search.text = "zz";
            face.key(h.ev(Qt.Key_Escape));
            tally.check("Esc with words typed closes the search, not the face", [face.search.text, face.searching], ["", false]);
            daemon.tab = "shelf";
            tally.check("the shelf tab's + adds files", walk(face, c => c.objectName === "add", [])[0].visible, true);
            h.other = faceC.createObject(h, {
                "daemon": daemon,
                "width": 650,
                "height": 550
            });
            tally.check("a second face takes the slot", [daemon.face === h.other, daemon.faces.length], [true, 2]);
            h.other.destroy();
        }, () => {
            tally.check("it closed: the face still shown gets the slot back", [daemon.face === face, daemon.faces.length], [true, 1]);
            tally.check("a sampler with no colour went after its expiry", h.eye, null);
            // Not listed yet, and the programs faked: a drag passing over Share runs nothing
            daemon.cloud.loaded = false;
            daemon.tools.runner = {
                "spawn": (argv, on) => h.spawned.push(argv)
            };
            daemon.dragKind = "image";
            daemon.dragging = true;
        }, () => {
            over("send");
            over("own");
            over("send");
            tally.check("a drag passing over Send to runs no rclone", h.spawned, []);
        }, () => {
            tally.check("resting on it lists the accounts", h.spawned.map(a => a.slice(0, 2)), [["rclone", "listremotes"]]);
            daemon.dragging = false;
            // A shelf ISO with a favourite folder, dragged from its row: Move to and Copy to
            // offer Downloads first, then the favourite
            h.kept = daemon.settings;
            daemon.settings = Object.assign({}, daemon.settings, {
                "favourites": ["/home/u/ISOs"]
            });
            daemon.grabbed = {
                "model": daemon.shelfItems,
                "id": daemon.shelfItems.get(2).id
            };
            daemon.dragKind = "iso";
            // Tall enough that Send to shows every place under the pane's header
            h.width = 860;
            h.height = 860;
            daemon.dragging = true;
        }, () => {
            const send = face.dropMap[fam("send")];
            tally.check("an ISO with a favourite: Send to Downloads, the favourite, the accounts, then Other…", [send.choices.slice(0, 3).map(c => c.label), send.choices[send.choices.length - 1].label], [["Downloads", "ISOs", "Proton Drive"], "Other…"]);
            tally.check("its own actions, each choice of them", face.dropMap[fam("own")].choices.map(c => c.label), ["SHA-256", "SHA-1", "MD5", "Mount", "Folder", "Flash to USB…"]);
            over("send");
            tally.check("a quick drop on Send to copies it to Downloads, in the palette's words", [face.target()?.mapped.choice.label, face.mapSaid(face.mapTarget())], ["Downloads", "Copy to Downloads"]);
            face.sendMove = true;
            tally.check("its switch on Move: the same drop moves it", face.mapSaid(face.mapTarget()), "Move to Downloads");
            face.sendMove = false;
            daemon.dragging = false;
            daemon.grabbed = null;
            daemon.settings = h.kept;
            h.width = 650;
            h.height = 550;
        }, () => {
            // A search hides rows: the current row is always one it keeps, so Enter, F2, Ctrl+S
            // and Menu never act on a file the search hides
            face.show(0);
            const last = daemon.shelfItems.get(daemon.shelfItems.count - 1);
            face.search.text = last.title.toUpperCase();
            tally.check("a search makes the row it keeps the current one", [face.found, face.it?.id], [1, last.id]);
            face.key(h.ev(Qt.Key_Up));
            tally.check("Up stays on a row the search keeps", face.it?.id, last.id);
            // A search that keeps no row: Enter and Ctrl+Alt+C have no row to act on
            h.opens = [];
            daemon.files.runner = Qt.binding(() => h.opener);
            const toasts = ToastService.shown;
            face.search.text = "zzqq";
            face.key(h.ev(Qt.Key_Return));
            face.key(h.ev(Qt.Key_C, Qt.ControlModifier | Qt.AltModifier));
            tally.check("nothing kept: Enter and Ctrl+Alt+C do nothing", [h.opens, ToastService.shown - toasts, daemon.face === face], [[], 0, true]);
            face.search.text = "";
            face.show(0);
            // Ctrl+Enter on the clipboard: a copied path's folder, through the row's own Folder
            // action (a made-up row only says its label)
            daemon.tab = "clipboard";
            daemon.clipItems.insert(0, Object.assign({}, daemon.clipItems.get(0), {
                "id": 9999,
                "kind": "path",
                "title": "/made/up/notes.md"
            }));
            face.show(0);
            const before = ToastService.shown;
            face.key(h.ev(Qt.Key_Return, Qt.ControlModifier));
            tally.check("Ctrl+Enter on a copied path shows its folder", [ToastService.shown - before, ToastService.said[ToastService.said.length - 1].trim()], [1, "Folder"]);
            daemon.clipItems.remove(0);
            daemon.tab = "shelf";
            face.show(0);
        }, () => {
            // The pane's Convert on the made-up picture hands no choice over: the daemon picks the
            // one used last, else the setting's first one
            const convert = walk(face, c => c.installing !== undefined && c.modelData?.label === "Convert", [])[0];
            convert.clicked();
            tally.check("a pane button leaves the choice to the daemon", [face.it.kind, face.it.op], ["image", "Converting"]);
            // The narrowest panel's clipboard tab: the pane is narrow, its 2FA code first
            h.width = 500;
            h.height = 480;
            daemon.tab = "clipboard";
            face.show(0);
        }, () => {
            const code = walk(face, c => c.visible && c.wrapMode === Text.WrapAnywhere && /^•+$/.test(c.text ?? ""), [])[0];
            tally.check("a masked 2FA code stays on one line in the narrow pane", [face.it.kind, code?.lineCount], ["otp", 1]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
