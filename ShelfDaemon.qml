import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modals.FileBrowser
import "core/Actions.js" as Actions
import "ui"

// Mockup of the shelf: every item is made up and no action touches a file.
//
// The Island has no plugin entry, so the daemon swaps the Island's clipboard
// face for its own (clipboardExpandedComponent, an undocumented internal of
// IslandContentHost) and gives the original back when it unloads. A DropArea
// added over the Island opens the shelf when a drag reaches it, and is the only
// drop target: the face works out which of its tiles the pointer is on.
Item {
    id: root

    property var pluginService: null
    property string pluginId: "shelf"

    property string tab: "shelf"
    property bool dragging: false
    // True from the shelf's own request for the Island until the Island opens; Mod+V (DMS's own clipboard call) finds it false
    property bool asked: false
    property var face: null
    // Kind of what is being dragged over the Island, to offer that kind's actions
    property string dragKind: ""
    // The shelf row being dragged out, { model, index }; null when the drag comes from outside
    property var grabbed: null
    // The action a tile just started, { model, index, icon, label }: the tiles show it running
    property var acted: null
    property real actedProgress: 0
    property string actedDone: ""
    property bool actedOk: true
    // One entry per Island: { content, original, drop, controller }
    property var taken: []
    readonly property alias shelfItems: shelfItems
    readonly property alias clipItems: clipItems

    ListModel {
        id: shelfItems
    }
    ListModel {
        id: clipItems
    }

    function item(fields) {
        return Object.assign({
            "kind": "text",
            "title": "",
            "sub": "",
            "plain": "",
            "tint": "",
            "src": "",
            "url": "",
            "hue": "",
            "ttl": 0,
            "left": 0,
            "op": "",
            "progress": 0,
            "next": "",
            "nextOk": true,
            "done": "",
            "ok": true,
            "revealed": false
        }, fields);
    }

    function seed() {
        shelfItems.clear();
        clipItems.clear();
        [["image", "capture-island.png", "PNG · 2,1 Mo"], ["pdf", "devis-2026.pdf", "PDF · 340 Ko"], ["iso", "Fedora-Workstation-45.iso", "ISO · 2,4 Go"], ["doc", "rapport.docx", "DOCX · 88 Ko"], ["archive", "sources.zip", "ZIP · 12 Mo"], ["video", "demo.mp4", "MP4 · 48 Mo"]].forEach(f => shelfItems.append(item({
                    "kind": f[0],
                    "title": f[1],
                    "sub": f[2]
                })));
        // The one real file of the mockup: the wallpaper, to show a true picture and drag a true file out
        if (Theme.wallpaperPath)
            shelfItems.set(0, {
                "src": "file://" + Theme.wallpaperPath,
                "url": "file://" + Theme.wallpaperPath
            });
        clipItems.append(item({
            "kind": "otp",
            "plain": "482916",
            "sub": "Code à usage unique",
            "ttl": 60,
            "left": 60
        }));
        clipItems.append(item({
            "kind": "secret",
            "plain": "ghp_a1b2c3d4e5f6g7h83f",
            "sub": "Jeton GitHub",
            "ttl": 300,
            "left": 252
        }));
        clipItems.append(item({
            "kind": "command",
            "title": "git push --force-with-lease origin main",
            "sub": "Commande · il y a 2 min"
        }));
        clipItems.append(item({
            "kind": "link",
            "title": "github.com/AvengeMedia/DankMaterialShell",
            "sub": "Lien · 2 traqueurs"
        }));
        clipItems.append(item({
            "kind": "color",
            "title": "#FDB975",
            "sub": "Couleur",
            "tint": "#FDB975"
        }));
        clipItems.append(item({
            "kind": "json",
            "title": "{\"id\": 42, \"name\": \"shelf\", \"tags\": [\"dms\"]}",
            "sub": "JSON · 3 clés"
        }));
        clipItems.append(item({
            "kind": "text",
            "title": "Rendez-vous jeudi 14 h devant la gare",
            "sub": "Texte · il y a 1 h"
        }));
    }

    function run(model, index, action, choice, fromTile) {
        const row = model.get(index);
        if (action.icon === "visibility")
            return; // held, not clicked: the face reveals while the button is down
        if (action.icon === "lock_open") {
            model.set(index, {
                "kind": "text",
                "title": row.plain,
                "sub": I18n.trFor("shelf", "Text · marked not sensitive"),
                "ttl": 0
            });
            return;
        }
        if (action.run === "") {
            ToastService.showInfo(I18n.trFor("shelf", action.done));
            return;
        }
        model.set(index, {
            "op": choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.run),
            "progress": 0,
            "next": I18n.trFor("shelf", action.done),
            "nextOk": action.ok,
            "done": ""
        });
        if (!fromTile)
            return;
        settle.stop();
        actedProgress = 0;
        actedDone = "";
        acted = {
            "model": model,
            "index": index,
            "icon": action.icon,
            "label": choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.run)
        };
    }

    // The dominant colour of a dropped picture becomes its row's colour
    function tintFrom(url) {
        const eye = sampler.createObject(root, {
            "source": url
        });
        eye.colorsChanged.connect(() => {
            if (eye.colors.length === 0)
                return;
            for (let i = 0; i < shelfItems.count; i++)
                if (shelfItems.get(i).url === url)
                    shelfItems.setProperty(i, "hue", eye.colors[0].toString());
            eye.destroy();
        });
    }

    // A row leaves the shelf by drag. The drag starts from carrier, not from the row:
    // Qt frees a drag with the item that started it, and the Island unloads its rows
    // when it closes mid-drag; the next drop or cancel then crashes the shell.
    function grab(model, index, mime, picture) {
        grabbed = {
            "model": model,
            "index": index
        };
        carrier.Drag.mimeData = mime;
        carrier.Drag.imageSource = picture;
        carrier.Drag.active = true;
    }

    // The drag that left the shelf ended; a brief check when another app took it
    function release(action) {
        const from = grabbed;
        grabbed = null;
        dragging = false;
        if (!from || action === Qt.IgnoreAction || from.index >= from.model.count || from.model.get(from.index).op !== "")
            return;
        from.model.set(from.index, {
            "done": I18n.trFor("shelf", "Dropped"),
            "ok": true
        });
        flash.restart();
    }

    function kindOfDrag(drag) {
        const url = (drag.urls ?? [])[0]?.toString() ?? "";
        if (url.startsWith("file://"))
            return Actions.kindOf(decodeURIComponent(url.slice(url.lastIndexOf("/") + 1)));
        return url !== "" ? "link" : "text";
    }

    function paste(model, index) {
        // No row field in a toast: it may be a secret, and toasts can reach the journal
        ToastService.showInfo(I18n.trFor("shelf", "Pasted"));
        PopoutService.closeClipboardHistory();
    }

    // Takes a drop, or the file picker's choice: files, web links, then plain text.
    // What it adds goes on top of the shelf; true when something was added.
    function accept(drop) {
        const urls = (drop.urls ?? []).map(url => url.toString());
        for (const url of urls) {
            if (!url.startsWith("file://") && !url.startsWith("/")) {
                shelfItems.insert(0, item({
                    "kind": "link",
                    "title": url,
                    "sub": I18n.trFor("shelf", "Link · dropped just now")
                }));
                continue;
            }
            const name = decodeURIComponent(url.slice(url.lastIndexOf("/") + 1));
            const kind = Actions.kindOf(name);
            shelfItems.insert(0, item({
                "kind": kind,
                "title": name,
                "sub": I18n.trFor("shelf", "Dropped just now"),
                "url": url.startsWith("/") ? "file://" + url : url,
                "src": kind !== "image" ? "" : url.startsWith("/") ? "file://" + url : url
            }));
            if (kind === "image")
                tintFrom(url.startsWith("/") ? "file://" + url : url);
        }
        const text = urls.length === 0 && drop.hasText ? drop.text.trim() : "";
        if (text !== "")
            shelfItems.insert(0, item({
                "title": text.split("\n")[0],
                "sub": I18n.trFor("shelf", "Text · dropped just now")
            }));
        return urls.length > 0 || text !== "";
    }

    function browse() {
        picker.open();
    }

    // The Island says so each time one of its sheets opens
    function arrive(activityId) {
        if (activityId !== "clipboard")
            return;
        if (!asked)
            tab = "clipboard";
        asked = false;
    }

    function contentOf(node) {
        if (!node)
            return null;
        if (node.clipboardExpandedComponent !== undefined)
            return node;
        const kids = node.children ?? [];
        for (let i = 0; i < kids.length; i++) {
            const found = contentOf(kids[i]);
            if (found)
                return found;
        }
        return null;
    }

    function take() {
        for (const key in IslandHostRegistry.hosts) {
            const host = IslandHostRegistry.hosts[key];
            const content = contentOf(host?.surface);
            if (!content || taken.some(t => t.content === content))
                continue;
            taken.push({
                "content": content,
                "original": content.clipboardExpandedComponent,
                "controller": host.islandController,
                "drop": dropZone.createObject(host.surface.inputMaskItem, {
                    "controller": host.islandController
                })
            });
            content.clipboardExpandedComponent = faceComponent;
            host.islandController.sessionStarted.connect(root.arrive);
        }
    }

    function giveBack() {
        for (const t of taken) {
            try {
                t.controller.sessionStarted.disconnect(root.arrive);
                t.content.clipboardExpandedComponent = t.original;
                t.drop.destroy();
            } catch (e) {} // the Island left first (screen unplugged)
        }
        taken = [];
    }

    // Asks an Island for its clipboard sheet and keeps the tab the shelf chose.
    // The Island answers at once, or later when the sheet still has to load
    // (pending), or never when that sheet is already open.
    function ask(request) {
        asked = true;
        request();
        asked = asked && taken.some(t => t.controller.destinationState.clipboard.pending);
    }

    // DMS picks the Island of the focused screen, as it does for Mod+V
    function open(wanted, toggle) {
        if (taken.length === 0)
            return "SHELF_NO_ISLAND";
        const shown = taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard");
        const same = shown && tab === wanted;
        tab = wanted === "clipboard" ? "clipboard" : "shelf";
        if (same && toggle)
            PopoutService.closeClipboardHistory();
        else
            ask(() => PopoutService.openClipboardHistory());
        return "SHELF_OK";
    }

    FileBrowserModal {
        id: picker

        browserTitle: I18n.trFor("shelf", "Add to the shelf")
        bucket: "shelf"
        multiple: true
        onAccepted: paths => {
            root.accept({
                "urls": paths
            });
            root.open("shelf", false);
        }
    }

    // Lives as long as the daemon, so the drag of a shelf row outlives the face
    Item {
        id: carrier

        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.hotSpot: Qt.point(28, 28)
        Drag.onDragFinished: action => root.release(action)
    }

    Component {
        id: faceComponent

        ShelfFace {
            daemon: root
        }
    }

    Component {
        id: dropZone

        DropArea {
            required property var controller

            function track(drag) {
                if (!root.face)
                    return;
                const at = mapToItem(root.face, drag.x, drag.y);
                root.face.dragAt(at.x, at.y);
            }

            anchors.fill: parent
            onEntered: drag => {
                root.dragKind = root.grabbed ? root.grabbed.model.get(root.grabbed.index).kind : root.kindOfDrag(drag);
                if (!root.grabbed)
                    root.tab = "shelf";
                root.dragging = true;
                root.ask(() => controller.requestActivity("clipboard", true, false));
                track(drag);
            }
            onPositionChanged: drag => track(drag)
            onExited: {
                root.dragging = false;
                // A row on its way to another app: the Island gets out of the way
                if (root.grabbed)
                    PopoutService.closeClipboardHistory();
            }
            onDropped: drop => {
                const target = root.face?.target() ?? null;
                if (root.grabbed) {
                    root.dragging = false;
                    // Back on the shelf: only a tile does something
                    if (!target)
                        return;
                    drop.accept(Qt.CopyAction);
                    root.run(root.grabbed.model, root.grabbed.index, target.action, target.choice, true);
                    return;
                }
                drop.accept(Qt.CopyAction);
                root.face?.land();
                root.dragging = false;
                if (root.accept(drop) && target)
                    root.run(shelfItems, 0, target.action, target.choice, true);
            }
        }
    }

    Component {
        id: sampler

        ColorQuantizer {
            depth: 2
            rescaleSize: 64
        }
    }

    // Leaves the finished tile on screen long enough to be read
    Timer {
        id: settle

        interval: 1300
        onTriggered: root.acted = null
    }

    // Takes the "dropped" check away again
    Timer {
        id: flash

        interval: 1400
        onTriggered: {
            for (const model of [shelfItems, clipItems])
                for (let i = 0; i < model.count; i++)
                    if (model.get(i).done === I18n.trFor("shelf", "Dropped"))
                        model.setProperty(i, "done", "");
        }
    }

    // Moves the made-up work forward: running actions and the life of secrets
    Timer {
        interval: 50
        repeat: true
        running: root.face !== null
        onTriggered: {
            for (const model of [shelfItems, clipItems]) {
                for (let i = model.count - 1; i >= 0; i--) {
                    const row = model.get(i);
                    if (row.op !== "") {
                        const progress = row.progress + interval / 3000;
                        const mine = root.acted && root.acted.model === model && root.acted.index === i;
                        if (mine)
                            root.actedProgress = Math.min(1, progress);
                        if (progress < 1) {
                            model.setProperty(i, "progress", progress);
                        } else {
                            if (mine) {
                                root.actedDone = row.next;
                                root.actedOk = row.nextOk;
                                settle.restart();
                            }
                            model.set(i, {
                                "op": "",
                                "progress": 0,
                                "done": row.next,
                                "ok": row.nextOk
                            });
                        }
                    }
                    if (row.ttl > 0) {
                        if (row.left <= 0)
                            model.remove(i);
                        else
                            model.setProperty(i, "left", row.left - interval / 1000);
                    }
                }
            }
        }
    }

    Connections {
        target: IslandHostRegistry

        function onHostsChanged() {
            root.take();
        }
    }

    IpcHandler {
        target: "shelf"

        function open(tab: string): string {
            return root.open(tab, false);
        }

        function toggle(tab: string): string {
            return root.open(tab, true);
        }

        function reset(): string {
            root.seed();
            return "SHELF_OK";
        }

        // Starts one made-up action on three shelf rows, to watch progress and both results
        function demo(): string {
            root.seed();
            root.open("shelf", false);
            [1, 2, 4].forEach(i => root.run(shelfItems, i, Actions.quick[shelfItems.get(i).kind][i === 4 ? 2 : 0], ""));
            return "SHELF_OK";
        }

        // Shows or hides the preview of the current row, as the space bar does
        function preview(): string {
            if (!root.face)
                return "SHELF_CLOSED";
            root.face.previewing = !root.face.previewing;
            return "SHELF_OK";
        }

        // Mockup only: shows that row in the pane
        function show(index: string): string {
            root.face?.show(parseInt(index));
            return "SHELF_OK";
        }

        // Mockup only: pretends the first shelf row was dropped on its first tile
        function act(): string {
            root.open("shelf", false);
            const action = Actions.tiles(shelfItems.get(0).kind)[0];
            root.run(shelfItems, 0, action, action.choices[0] ?? "", true);
            return "SHELF_OK";
        }

        // Mockup only: pretends a drag of that kind is at x, y of the face; an empty kind ends it
        function fake(kind: string, x: string, y: string): string {
            root.dragKind = kind;
            root.dragging = kind !== "";
            root.face?.dragAt(parseInt(x), parseInt(y));
            return "SHELF_OK";
        }

        // Reloads the whole shell: a plugin reload keeps the old ShelfFace.qml and Actions.js
        function refresh(): string {
            Quickshell.reload(false);
            return "SHELF_OK";
        }

        function status(): string {
            const drop = root.taken[0]?.drop;
            return JSON.stringify({
                "islands": root.taken.length,
                "open": root.taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard"),
                "tab": root.tab,
                "faceLive": root.face !== null,
                "faceSize": root.face ? [root.face.width, root.face.height] : null,
                "dropSize": drop ? [drop.width, drop.height] : null
            });
        }

        // Saves a picture of the shelf's own face, never of the screen
        function grab(path: string): string {
            if (!root.face)
                return "SHELF_CLOSED";
            root.face.grabToImage(result => result.saveToFile(path));
            return "SHELF_OK";
        }
    }

    Component.onCompleted: {
        seed();
        take();
    }
    Component.onDestruction: giveBack()
}
