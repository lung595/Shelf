import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modals.FileBrowser
import "core/Actions.js" as Actions
import "core/Detect.js" as Detect
import "core/Drag.js" as Outgoing
import "run"
import "store"
import "ui"

// The shelf: what the user dropped in this session, kept in memory only, and the
// clipboard tab: DMS's clipboard history through store/ClipFeed.qml, whose text actions
// are real. `dms ipc call shelf mock on` swaps in made-up rows for previews and checks;
// no shelf action touches a file yet.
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
    // The shelf row being dragged out, { model, id }; null when the drag comes from outside.
    // By id, not index: a drop or a countdown can move the rows during the drag.
    property var grabbed: null
    // The action a tile just started, { model, id, icon, label }: the tiles show it running
    property var acted: null
    property real actedProgress: 0
    property string actedDone: ""
    property bool actedOk: true
    // A row has a running action or a countdown: the tick runs. Set by whatever starts one,
    // cleared by the tick once a pass finds none.
    property bool working: false
    // The last row id given out; every row of the shelf's own models gets the next one
    property int serial: 0
    // One entry per Island: { host, content, original, drop, controller }
    property var taken: []
    // Islands left alone because an internal the shelf needs is missing (a DMS update)
    property int incompatible: 0
    // The face failed to open once: the Islands keep DMS's own until the plugin reloads
    property bool gaveUp: false
    // Made-up rows; on only in the offscreen preview and tests, whose stand-ins have no Island.
    // shortcut: the harness is told apart by its platform; upgrade when its files set mock themselves.
    property bool mock: Qt.platform.pluginName === "offscreen"
    // The document portal's key for the row that was last pressed (portalFor), "" until it answers
    property string portalKey: ""
    property string portalFor: ""
    property var portal: null
    // Prints the transfer key, then stays alive: the portal drops the key when its sender
    // leaves. Silent on failure, so no path reaches the journal.
    readonly property string portalScript: ["try:", "    import os, sys, gi", "    gi.require_version('Gio', '2.0')", "    from gi.repository import Gio, GLib", "    N, P, I = 'org.freedesktop.portal.Documents', '/org/freedesktop/portal/documents', 'org.freedesktop.portal.FileTransfer'", "    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)", "    opts = {'writable': GLib.Variant('b', False), 'autostop': GLib.Variant('b', False)}", "    key = bus.call_sync(N, P, I, 'StartTransfer', GLib.Variant('(a{sv})', (opts,)), GLib.VariantType('(s)'), 0, 2000, None).unpack()[0]", "    fds = Gio.UnixFDList()", "    for path in sys.argv[1:]:", "        fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC)", "        fds.append(fd)", "        os.close(fd)", "    bus.call_with_unix_fd_list_sync(N, P, I, 'AddFiles', GLib.Variant('(saha{sv})', (key, list(range(len(sys.argv) - 1)), {})), None, 0, 2000, fds, None)", "    print(key, flush=True)", "    loop = GLib.MainLoop()", "    GLib.timeout_add_seconds(60, loop.quit)", "    loop.run()", "except Exception:", "    pass"].join("\n")
    // DMS's services, or the fakes a test hands; the preview stand-ins have none, hence typeof
    property var dms: typeof DMSService !== "undefined" ? DMSService : null
    property var clipboard: typeof ClipboardService !== "undefined" ? ClipboardService : null
    // Asks for confirmation in the terminal when the command looks risky ($2), then runs it ($1)
    // and leaves a shell open on its output
    readonly property string runScript: 'printf "$ %s\\n" "$1"; if [ -n "$2" ]; then printf "%s " "$2"; read -r a; case "$a" in [yYoO]*) ;; *) exec "${SHELL:-sh}" ;; esac; fi; eval "$1"; exec "${SHELL:-sh}"'
    readonly property alias dropped: dropped
    readonly property alias feed: feed
    readonly property alias files: files
    // What the face shows: with mock on, only made-up rows, so a grab never pictures real data
    readonly property var shelfItems: mock ? mockShelf : dropped
    readonly property var clipItems: mock ? mockClips : feed.rows

    // What the user dropped, kept while mock is on
    ListModel {
        id: dropped
    }
    ListModel {
        id: mockShelf
    }
    ListModel {
        id: mockClips
    }

    ClipFeed {
        id: feed

        service: root.dms
        active: root.face !== null && !root.mock
        onFailed: reason => ToastService.showError(reason)
    }

    // The Shelf tab's file keys: open, copy as a file, rename, and the folder and archive listings
    Files {
        id: files

        service: root.dms
        onFailed: reason => ToastService.showError(reason)
    }

    function item(fields) {
        return Object.assign({
            "id": ++serial,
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

    // Made-up rows in their own models, shown instead of the real ones while mock is on
    function seed() {
        unseed();
        const shelf = [["image", "capture-island.png", "PNG · 2,1 Mo"], ["pdf", "devis-2026.pdf", "PDF · 340 Ko"], ["iso", "Fedora-Workstation-45.iso", "ISO · 2,4 Go"], ["doc", "rapport.docx", "DOCX · 88 Ko"], ["archive", "sources.zip", "ZIP · 12 Mo"], ["video", "demo.mp4", "MP4 · 48 Mo"]].map(f => ({
                    "kind": f[0],
                    "title": f[1],
                    "sub": f[2]
                }));
        // The one real file of the mockup: the wallpaper, to show a true picture and drag a true file out
        if (Theme.wallpaperPath)
            Object.assign(shelf[0], {
                "src": Outgoing.uri(Theme.wallpaperPath),
                "url": Outgoing.uri(Theme.wallpaperPath)
            });
        const clip = [{
            "kind": "otp",
            "plain": "482916",
            "sub": "Code à usage unique",
            "ttl": 60,
            "left": 60
        }, {
            "kind": "secret",
            "plain": "ghp_a1b2c3d4e5f6g7h83f",
            "sub": "Jeton GitHub",
            "ttl": 300,
            "left": 252
        }, {
            "kind": "command",
            "title": "git push --force-with-lease origin main",
            "sub": "Commande · il y a 2 min"
        }, {
            "kind": "link",
            "title": "github.com/duxlabs-dev/dux-shell",
            "sub": "Lien · 2 traqueurs"
        }, {
            "kind": "color",
            "title": "#FDB975",
            "sub": "Couleur",
            "tint": "#FDB975"
        }, {
            "kind": "json",
            "title": "{\"id\": 42, \"name\": \"shelf\", \"tags\": [\"dms\"]}",
            "sub": "JSON · 3 clés"
        }, {
            "kind": "text",
            "title": "Rendez-vous jeudi 14 h devant la gare",
            "sub": "Texte · il y a 1 h"
        }];
        shelf.forEach(f => mockShelf.append(item(f)));
        clip.forEach(f => mockClips.append(item(f)));
        working = true; // the made-up secrets count down
    }

    function unseed() {
        acted = null; // it may be a row that leaves
        mockShelf.clear();
        mockClips.clear();
    }

    // Index of the row with that id, -1 once it left
    function indexOf(model, id) {
        for (let i = 0; i < model.count; i++)
            if (model.get(i).id === id)
                return i;
        return -1;
    }

    function run(model, index, action, choice, fromTile) {
        const row = model.get(index);
        if (action.key)
            return use(model, index, action, choice);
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
        working = true;
        if (!fromTile)
            return;
        settle.stop();
        actedProgress = 0;
        actedDone = "";
        acted = {
            "model": model,
            "id": row.id,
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
            for (let i = 0; i < dropped.count; i++)
                if (dropped.get(i).url === url)
                    dropped.setProperty(i, "hue", eye.colors[0].toString());
            eye.destroy();
        });
    }

    // A row leaves the shelf by drag. The drag starts from carrier, not from the row:
    // Qt frees a drag with the item that started it, and the Island unloads its rows
    // when it closes mid-drag; the next drop or cancel then crashes the shell.
    // It starts on the next turn of the event loop (lift): the system drag runs a nested
    // loop, which may free the face, so the row's handler must have returned first.
    function grab(model, index, mime, picture) {
        grabbed = {
            "model": model,
            "id": model.get(index).id
        };
        const url = mime["text/uri-list"] ?? "";
        carrier.Drag.mimeData = url === "" ? mime : Outgoing.mime([Outgoing.uri(url)], url === portalFor ? portalKey : "");
        carrier.Drag.imageSource = picture;
        lift.restart();
    }

    // The drag that left the shelf ended; a brief check when another app took it
    function release(action) {
        const from = grabbed;
        grabbed = null;
        dragging = false;
        portalStop.restart();
        const at = from ? indexOf(from.model, from.id) : -1;
        if (action === Qt.IgnoreAction || at < 0 || from.model.get(at).op !== "")
            return;
        from.model.set(at, {
            "done": I18n.trFor("shelf", "Dropped"),
            "ok": true
        });
        flash.restart();
    }

    // The pointer rests on a row, or presses it: it may be dragged next. Its file goes to the
    // document portal now, since the drag's data is fixed when it starts and the portal takes
    // a moment. Never during a drag, whose key must stay; once per row.
    // Copied in short from quickCapture's portal_transfer.py (same author).
    function prepare(model, index) {
        const url = model.get(index)?.url ?? "";
        if (grabbed || (portal?.running && url === portalFor))
            return;
        unprepare();
        const path = Outgoing.pathOf(url);
        portalFor = url;
        if (path === "")
            return;
        // Built here, not declared: tests that never press a file row never build one
        const job = Qt.createQmlObject("import Quickshell.Io\nProcess { stdout: SplitParser {} }", root, "portal");
        job.stdout.read.connect(line => {
            if (portal === job)
                portalKey = line.trim();
        });
        // The key dies with its sender (60 s): the next prepare() starts a fresh job
        job.exited.connect(() => {
            if (portal === job)
                portalKey = "";
        });
        job.command = ["python3", "-I", "-c", portalScript, path];
        job.running = true;
        portal = job;
    }

    // The portal job goes: a press that ended without a drag, the face gone, or a drag read
    function unprepare() {
        portalStop.stop();
        portal?.destroy();
        portal = null;
        portalKey = "";
        portalFor = "";
    }

    function kindOfDrag(drag) {
        const url = (drag.urls ?? [])[0]?.toString() ?? "";
        if (url.startsWith("file://"))
            return Actions.kindOf(decodeURIComponent(url.slice(url.lastIndexOf("/") + 1)));
        return url !== "" ? "link" : "text";
    }

    function close() {
        PopoutService.closeClipboardHistory();
    }

    // Click or Enter pastes into the app below, Shift only copies. A clipboard row goes through
    // DMS's own paste: copy, close, then the paste key (Shift+Insert in a terminal).
    function paste(model, index, copyOnly) {
        const row = model.get(index);
        if (model !== feed.rows || !clipboard) {
            // No row field in a toast: it may be a secret, and toasts can reach the journal
            ToastService.showInfo(copyOnly ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Pasted"));
            return close();
        }
        if (copyOnly)
            return feed.copy(row.id, () => {
                ToastService.showInfo(I18n.trFor("shelf", "Copied"));
                close();
            });
        clipboard.pasteEntry({
            "id": row.id,
            "isImage": row.kind === "image"
        }, close);
    }

    // What an action put on the clipboard goes to the app below
    function deliver() {
        clipboard ? clipboard.pasteClipboard(close) : close();
    }

    function remove(model, index) {
        if (model === feed.rows)
            feed.remove(model.get(index).id);
        else
            model.remove(index);
    }

    function togglePin(model, index) {
        const row = model.get(index);
        if (model === feed.rows)
            row.pinned ? feed.unpin(row.id) : feed.pin(row.id);
    }

    // A real action on a clipboard row (Actions.tool). It works on the whole text, fetched
    // first; a transform's result is pasted as a new clipboard text, the entry stays as it was.
    // A made-up row's outward actions only say their name: its text is made up.
    function use(model, index, action, choice) {
        const row = model.get(index);
        const real = model === feed.rows;
        const key = action.key;
        const id = row.id;
        const kind = row.kind;
        if (key === "plain")
            return real ? feed.copy(id, deliver, true) : paste(model, index);
        if (!real && Actions.outward.includes(key))
            return ToastService.showInfo(I18n.trFor("shelf", action.label));
        const work = text => {
            if (key === "open" && kind === "path")
                return opened(Outgoing.uri(pathFrom(text)));
            if (key === "open")
                return opened(Actions.target(kind, text));
            if (key === "reveal")
                return reveal(pathFrom(text));
            if (key === "qr")
                return qrCode(text);
            if (key === "run")
                return runCommand(text);
            const out = Actions.transform(key, choice, text);
            if (out === null)
                return ToastService.showError(I18n.trFor("shelf", "This text cannot be converted"));
            real ? feed.put(out, deliver) : paste(model, index);
        };
        real ? feed.fullText(id, work) : work(row.title || row.plain);
    }

    function opened(url) {
        close();
        Qt.openUrlExternally(url);
    }

    // Double-click or Enter on a shelf row: its file in its default app, a dropped link in the browser
    function launch(model, index) {
        const row = model.get(index);
        const uri = row.url !== "" ? row.url : row.kind === "link" ? row.title : "";
        if (uri === "")
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to open"));
        close();
        files.open(uri);
    }

    // A folder's entry, double-clicked in the pane
    function launchPath(path) {
        close();
        files.open(Outgoing.uri(path));
    }

    // Ctrl+Enter on a shelf row: its file, selected in its folder
    function locate(model, index) {
        const path = Outgoing.pathOf(model.get(index).url);
        if (path === "")
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to show"));
        reveal(path);
    }

    // Ctrl+C on a shelf row: its file goes on the clipboard as a file, a text or a link as text
    function copy(model, index) {
        const row = model.get(index);
        const path = Outgoing.pathOf(row.url);
        const said = () => ToastService.showInfo(I18n.trFor("shelf", "Copied"));
        if (path !== "")
            return files.copyFile(path, said);
        feed.put(row.plain || row.title, said);
    }

    // F2's new name for a shelf row's file. By id: rows may move while mv runs. A made-up row
    // has no file of its own, even the one that shows the wallpaper.
    function rename(model, id, name) {
        const at = indexOf(model, id);
        const path = at < 0 || model === mockShelf ? "" : Outgoing.pathOf(model.get(at).url);
        files.rename(path, name, result => {
            const now = indexOf(model, id);
            if (result.ok && now >= 0)
                moved(model, now, result.path);
            else if (result.error !== "")
                ToastService.showError(result.error);
        });
    }

    // A shelf row's file has a new path: the row follows it
    function moved(model, index, newPath) {
        const row = model.get(index);
        const name = newPath.slice(newPath.lastIndexOf("/") + 1);
        const kind = row.kind === "folder" ? "folder" : Actions.kindOf(name);
        const url = Outgoing.uri(newPath);
        model.set(index, {
            "url": url,
            "title": name,
            "kind": kind,
            "src": kind === "image" ? url : ""
        });
        // Once ShelfStore is wired here: also store.moved(row.id, newPath), so the saved item follows
    }

    // A copied path as an absolute one: file:// and ~ undone
    function pathFrom(text) {
        const t = text.trim();
        if (t.startsWith("file://"))
            return Outgoing.pathOf(t);
        return t === "~" || t.startsWith("~/") ? (Quickshell.env("HOME") ?? "") + t.slice(1) : t;
    }

    // shortcut: needs a file manager that speaks FileManager1 (Nautilus, Dolphin, Thunar...); add an xdg-open of the folder if one is missed
    function reveal(path) {
        close();
        Quickshell.execDetached(["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path", "/org/freedesktop/FileManager1", "--method", "org.freedesktop.FileManager1.ShowItems", "['" + Outgoing.uri(path).replace(/'/g, "%27") + "']", ""]);
    }

    function qrCode(text) {
        if (typeof PopoutService.showQRGeneratorModal !== "function")
            return ToastService.showError(I18n.trFor("shelf", "This DMS has no QR code window"));
        close();
        PopoutService.showQRGeneratorModal(text);
    }

    // In the user's terminal, as DMS starts its own commands; a risky one asks there first
    function runCommand(text) {
        const command = text.trim().replace(/^\$\s+/, "");
        const ask = Detect.risk(command).length > 0 ? I18n.trFor("shelf", "This command may be dangerous. Run it? [y/N]") : "";
        close();
        Quickshell.execDetached([SessionData.resolveTerminal() || "xterm", "-e", "sh", "-c", runScript, "sh", command, ask]);
    }

    // Takes a drop, or the file picker's choice: files, web links, then plain text.
    // What it adds goes on top of the shelf; true when something was added.
    function accept(drop) {
        const urls = (drop.urls ?? []).map(url => url.toString());
        for (const url of urls) {
            const path = Outgoing.pathOf(url);
            if (path === "") {
                dropped.insert(0, item({
                    "kind": "link",
                    "title": url,
                    "sub": I18n.trFor("shelf", "Link · dropped just now")
                }));
                continue;
            }
            const name = path.slice(path.lastIndexOf("/") + 1);
            const kind = Actions.kindOf(name);
            const file = Outgoing.uri(path);
            dropped.insert(0, item({
                "kind": kind,
                "title": name,
                "sub": I18n.trFor("shelf", "Dropped just now"),
                "url": file,
                "src": kind === "image" ? file : ""
            }));
            if (kind === "image")
                tintFrom(file);
        }
        const text = urls.length === 0 && drop.hasText ? drop.text.trim() : "";
        if (text !== "")
            dropped.insert(0, item({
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

    // Every internal the shelf leans on, checked on each Island before it touches one:
    // after a DMS update that renames one, that Island keeps its own clipboard. Without
    // DMS's clipboard services the clipboard tab could neither list nor paste: same.
    function fits(host, content) {
        const c = host?.islandController;
        const services = mock || typeof dms?.sendRequest === "function" && typeof clipboard?.pasteEntry === "function";
        return services && !!host?.surface?.inputMaskItem && ["requestActivity", "requestCollapse", "markVisualsReady", "setVisualsReady"].every(f => typeof c?.[f] === "function") && typeof c.sessionStarted?.connect === "function" && typeof c.expanded === "boolean" && typeof c.activeActivity === "string" && !!c.destinationState?.clipboard && !!content?.controller && typeof PopoutService.routeToIsland === "function" && typeof PopoutService.closeClipboardHistory === "function";
    }

    // A shelf face, ours or the one of the shelf this one replaces (plugin reload)
    function ours(component) {
        // After a plugin reload the url ends in "?revision=N"
        return String(component?.url ?? "").split("?")[0].endsWith("/ShelfDaemon.qml");
    }

    function take() {
        const hosts = Object.values(IslandHostRegistry.hosts ?? {});
        // An Island that left (screen unplugged) takes its entry along
        taken = taken.filter(t => {
            if (hosts.includes(t.host))
                return true;
            try {
                t.drop.destroy();
            } catch (e) {}
            return false;
        });
        let misses = 0;
        for (const host of hosts) {
            if (gaveUp || taken.some(t => t.host === host))
                continue;
            const content = contentOf(host?.surface);
            if (!fits(host, content)) {
                misses++;
                continue;
            }
            // On a plugin reload the old shelf may still own the face: its drop zone holds DMS's own
            const handed = Array.from(host.surface.inputMaskItem.children).find(c => c.shelfOriginal !== undefined)?.shelfOriginal;
            const current = content.clipboardExpandedComponent;
            const original = handed ?? (ours(current) ? null : current);
            taken.push({
                "host": host,
                "content": content,
                "original": original,
                "controller": host.islandController,
                "drop": dropZone.createObject(host.surface.inputMaskItem, {
                    "controller": host.islandController,
                    "shelfOriginal": original
                })
            });
            content.clipboardExpandedComponent = faceComponent;
            host.islandController.sessionStarted.connect(root.arrive);
            // Mod+V asks the Island through DMS's own path, not through ask(): the watchdog
            // learns of that request here
            host.islandController.destinationRevisionChanged?.connect(root.watch);
        }
        incompatible = misses;
    }

    function giveBack() {
        for (const t of taken) {
            try {
                t.controller.sessionStarted.disconnect(root.arrive);
                t.controller.destinationRevisionChanged?.disconnect(root.watch);
                // A newer shelf that took the face already keeps it
                if (t.original && t.content.clipboardExpandedComponent === faceComponent)
                    t.content.clipboardExpandedComponent = t.original;
                t.drop.destroy();
            } catch (e) {} // the Island left first (screen unplugged)
        }
        taken = [];
    }

    // Asks an Island for its clipboard sheet and keeps the tab the shelf chose.
    // The Island answers at once, or later when the sheet still has to load
    // (pending), or never when that sheet is already open. Gives the request's answer.
    function ask(request) {
        asked = true;
        const ok = request();
        const pending = taken.some(t => t.controller.destinationState.clipboard.pending);
        asked = asked && pending;
        watch();
        return ok;
    }

    // A clipboard sheet is pending and no face has built yet: the watchdog keeps an eye on it
    function watch() {
        if (face || watchdog.running || !taken.some(t => t.controller.destinationState.clipboard.pending))
            return;
        watchdog.misses = 0;
        watchdog.start();
    }

    // DMS picks the Island of the focused screen, as it does for Mod+V
    function open(wanted, toggle) {
        const shown = taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard");
        const same = shown && tab === wanted;
        tab = wanted === "clipboard" ? "clipboard" : "shelf";
        if (same && toggle) {
            PopoutService.closeClipboardHistory();
            return "SHELF_OK";
        }
        // Never a toggle: on the other tab it would close the sheet instead of switching
        if (!ask(() => PopoutService.routeToIsland("clipboard", null, false)))
            // shortcut: no Island to route to gives DMS's stock modal; lot 8 brings the shelf's own window
            toggle ? PopoutService.toggleClipboardHistory() : PopoutService.openClipboardHistory();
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
            // DMS's own clipboard face, for the shelf that replaces this one on a plugin reload
            property var shelfOriginal: null

            function track(drag) {
                if (!root.face)
                    return;
                const at = mapToItem(root.face, drag.x, drag.y);
                root.face.dragAt(at.x, at.y);
            }

            anchors.fill: parent
            onEntered: drag => {
                const at = root.grabbed ? root.indexOf(root.grabbed.model, root.grabbed.id) : -1;
                root.dragKind = at >= 0 ? root.grabbed.model.get(at).kind : root.grabbed ? "" : root.kindOfDrag(drag);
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
                    const at = root.indexOf(root.grabbed.model, root.grabbed.id);
                    // Back on the shelf: only a tile does something, on a row still there
                    if (!target || at < 0)
                        return;
                    drop.accept(Qt.CopyAction);
                    root.run(root.grabbed.model, at, target.action, target.choice, true);
                    return;
                }
                drop.accept(Qt.CopyAction);
                root.face?.land();
                root.dragging = false;
                if (root.accept(drop) && target)
                    root.run(dropped, 0, target.action, target.choice, true);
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

    // A face that failed to build leaves the request pending and the clipboard dead:
    // DMS gets its own face back and the sheet is asked for once more. The Island loads
    // the face asynchronously and a cold first build can pass 1.5 s: one more wait first.
    Timer {
        id: watchdog

        property int misses: 0

        interval: 1500
        onTriggered: {
            if (root.face || !root.taken.some(t => t.controller.destinationState.clipboard.pending))
                return;
            if (++misses < 2)
                return restart();
            root.gaveUp = true;
            root.giveBack();
            ToastService.showError(I18n.trFor("shelf", "The shelf could not open: the clipboard is back to normal"));
            PopoutService.openClipboardHistory();
        }
    }

    // The other app has read the drag by then; the portal job can go
    Timer {
        id: portalStop

        interval: 5000
        onTriggered: root.unprepare()
    }

    // Starts the drag grab() set up, once the row's handler has returned; not one that already ended
    Timer {
        id: lift

        interval: 0
        onTriggered: {
            if (root.grabbed)
                carrier.Drag.active = true;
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
            for (const model of [dropped, mockShelf, mockClips])
                for (let i = 0; i < model.count; i++)
                    if (model.get(i).done === I18n.trFor("shelf", "Dropped"))
                        model.setProperty(i, "done", "");
        }
    }

    // Moves the made-up work forward: running actions and the life of secrets. Runs while
    // there is such work, face open or not, motion on or off: it is state, not animation.
    Timer {
        interval: 50
        repeat: true
        running: root.working
        onTriggered: {
            let left = false;
            for (const model of [dropped, mockShelf, mockClips]) {
                for (let i = model.count - 1; i >= 0; i--) {
                    const row = model.get(i);
                    if (row.op !== "" || row.ttl > 0)
                        left = true;
                    if (row.op !== "") {
                        const progress = row.progress + interval / 3000;
                        const mine = root.acted && root.acted.model === model && root.acted.id === row.id;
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
            root.working = left;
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

        // Made-up rows on both tabs for previews and checks, shown instead of the real ones
        function mock(state: string): string {
            if (state !== "on" && state !== "off")
                return "SHELF_USAGE: mock on|off";
            root.mock = state === "on";
            return "SHELF_OK";
        }

        function reset(): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.seed();
            return "SHELF_OK";
        }

        // Starts one made-up action on three shelf rows, to watch progress and both results
        function demo(): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.seed();
            root.open("shelf", false);
            [1, 2, 4].forEach(i => root.run(root.shelfItems, i, Actions.quick[root.shelfItems.get(i).kind][i === 4 ? 2 : 0], ""));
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
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.open("shelf", false);
            const action = Actions.tiles(root.shelfItems.get(0).kind)[0];
            root.run(root.shelfItems, 0, action, action.choices[0] ?? "", true);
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
                "incompatible": root.incompatible,
                "gaveUp": root.gaveUp,
                "mock": root.mock,
                "open": root.taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard"),
                "tab": root.tab,
                "faceLive": root.face !== null,
                "faceSize": root.face ? [root.face.width, root.face.height] : null,
                "dropSize": drop ? [drop.width, drop.height] : null,
                "entries": root.feed.total
            });
        }

        // Saves a picture of the shelf's own face, never of the screen, and only of made-up rows
        function grab(path: string): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            if (!root.face)
                return "SHELF_CLOSED";
            root.face.grabToImage(result => result.saveToFile(path));
            return "SHELF_OK";
        }
    }

    onMockChanged: mock ? seed() : unseed()
    // The face closed with no drag under way and none just handed over: the portal job goes
    onFaceChanged: {
        if (!face && !grabbed && !portalStop.running)
            unprepare();
    }
    Component.onCompleted: {
        if (mock)
            seed();
        take();
    }
    Component.onDestruction: giveBack()
}
