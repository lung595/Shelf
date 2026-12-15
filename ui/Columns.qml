import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Columns.js" as Rules
import "../core/Drag.js" as Outgoing
import "../core/Drive.js" as Drive
import "../core/Places.js" as Places

// The wide preview of a folder, as a file manager's column view (core/Columns.js holds its
// rules). At rest it lists what the folder holds and every key is the face's, as before. → goes
// in: ↑ ↓ choose an entry, → or Space opens it to the right (a folder lists what it holds, a
// file shows its own preview beside the list: the pane's own ui/Preview.qml and
// ui/FilePreview.qml, so a picture, a PDF, code, music or a video each get their usual card),
// ← goes back (from the first column it is the face's: the wide preview closes), ↵ opens the
// entry in its app. A breadcrumb says where we are from the folder
// previewed. Two things show at most, the list and the chosen file's preview; the folders
// above live in the breadcrumb. A folder is read only once it is the column shown (run/Files.qml
// on this computer, store/PlaceStore.qml on the drive), never ahead; a file only once its
// preview is opened.
Item {
    id: view

    // The real face
    required property var face
    // The folder previewed: { id (its row's), name, path, where (on the drive) }
    required property var root
    // A folder of the cloud drive: listed by the places' source, its files on this computer
    // only once downloaded
    property bool cloud: false

    readonly property var daemon: view.face.daemon
    readonly property var places: view.daemon.places
    property var nav: Rules.start(view.root)
    readonly property bool entered: nav.cursor >= 0
    readonly property int depth: nav.trail.length
    readonly property var here: nav.trail[nav.trail.length - 1]
    // The folder shown, as one string: a new one is read
    readonly property string at: keyOf(here)
    readonly property bool hidden: view.face.browsing && view.places.hidden
    readonly property var listing: listingOf(here)
    readonly property var rows: Rules.rows(listing, hidden)
    readonly property var entry: entered ? rows[nav.cursor] ?? null : null
    // The chosen file's preview shows beside the list
    readonly property bool panelOn: nav.open && entry !== null
    // What the foot's hints say of the keys (core/Help.js); "" at rest on a folder with nothing to go into
    // Kept as it was while the folder just gone into is still read (say): the foot does not blink
    property string hint: ""
    // How deep the folder that hint is about lies, 1 for the one previewed: no "parent" there
    property int hintDepth: 1
    // The window keeps its size: a column asks for none (ShelfFace.regrow)
    readonly property real natural: 0
    // A drive folder that did not answer, by its key
    property var failed: ({})
    // A name F2 just gave the chosen entry, { at, name }: the cursor lands on it once that folder
    // lists it; null for none
    property var renamed: null
    // F2 may rename the chosen entry: one of this computer, or of the drive while it answers
    readonly property bool nameable: entry !== null && !(view.cloud && view.places.offline)

    // The card's inner margin, and what the list and the panel share inside it
    readonly property real pad: Theme.spacingS
    readonly property real gap: Theme.spacingS
    // The card's corners: square where the pane's bars lie flush on it (ui/Pane.qml)
    property real round: Theme.cornerRadiusM
    readonly property real room: width - pad * 2
    // How far the chosen file's preview is open, 0 to 1. The list's width, the panel's place
    // and opacity, and what the list folds away for it all read this one value: they move as one
    property real opening: panelOn ? 1 : 0
    readonly property real listWidth: room - (room - Rules.widths(room, true, gap)[0]) * opening
    // The preview has come to rest open. The list is laid out twice only, never frame by frame:
    // narrow once that is so, wide the rest of the time, seen through a window that follows
    // listWidth meanwhile (its slot). A name too long is cut by that window on the way, and
    // gets its "…" where the motion ends
    readonly property bool snug: panelOn && opening === 1
    // The folder on view is not the row's any more, or a file of it is open: what the pane's
    // bars say and do of the row would be about something else (ui/Pane.qml, ui/PlacePane.qml)
    readonly property bool away: depth > 1 || panelOn
    // The zooming stage of the file open beside the list (a picture, a page, a video's frame), null otherwise
    readonly property Item stage: !panelOn ? null : inner.shows ? inner.stage : plain.stage
    // The open file in a few words: on the drive only (nothing of it is here to show), its
    // format and its size
    readonly property string line: !shown ? "" : [shown.path === "" ? I18n.trFor("shelf", "Online only") : "", Actions.fileLine(shown.kind, shown.title, shown.size, inner.pixels.width > 0 ? inner.pixels.width + " × " + inner.pixels.height : "")].filter(w => w !== "").join(" · ")
    // What the preview's foot says of the columns: how many entries the folder on view lists,
    // which is its rows (hidden ones aside). The file open beside the list says its own format
    // and size under its name, once. Nothing for a folder that is empty, still read, closed to
    // us or gone: the column says that itself. Kept as the hint is while a folder is read
    property string facts: ""
    // What the hint and the facts are to say, null while the folder shown is still read. Read
    // from the trail itself, as settle does: the bindings above may not have followed yet
    readonly property var told: {
        const known = listingOf(nav.trail[nav.trail.length - 1]);
        if (known === null)
            return null;
        const list = Rules.rows(known, hidden);
        const e = nav.cursor >= 0 ? list[nav.cursor] ?? null : null;
        return {
            "hint": nav.cursor < 0 ? (list.length > 0 ? "rest" : "") : !e ? "none" : e.folder ? "folder" : nav.open ? "open" : "file",
            "facts": list.length > 0 ? Rules.count(known, hidden) + " " + I18n.trFor("shelf", "items") : ""
        };
    }
    // The row the panel shows (Rules.row), kept while the panel fades out; what it was made for
    property var shown: null
    property string shownFor: ""
    readonly property string wanted: panelOn ? at + "|" + (entry?.name ?? "") : ""
    // The folders drawn, one column each: the trail's, and for a moment the one just left
    readonly property ListModel levels: ListModel {}

    function keyOf(level) {
        return view.cloud ? view.places.keyOf("proton", level.where ?? []) : level.path;
    }

    // { total, entries }, { error } or null while it is read
    function listingOf(level) {
        if (!view.cloud)
            return view.daemon.files.listings[level.path] ?? null;
        const key = keyOf(level);
        const list = view.places.seen[key];
        if (list)
            return {
                "total": list.length,
                "entries": Places.sorted(list.slice(), "name", true)
            };
        return view.failed[key] || view.places.offline ? {
            "error": I18n.trFor("shelf", "This folder cannot be read")
        } : null;
    }

    // Read once it is the column shown. On this computer stat says whether it changed since; a
    // drive folder read before is not asked for again (F5 in the place reads it anew)
    function ask(level) {
        if (!view.cloud)
            return view.daemon.files.list(level.path, false);
        const key = keyOf(level);
        if (view.places.seen[key] || view.places.offline)
            return;
        const source = view.places, self = view;
        source.readCloud(level.where ?? [], list => {
            if (list)
                source.remember(key, list);
            // The preview may be closed by the time the drive answers
            else if (self)
                self.failed = Object.assign({}, self.failed, {
                    [key]: true
                });
        });
    }

    // The entry's file on this computer: its own, or a drive file's downloaded copy; "" for
    // what is on the drive only
    function fileOf(e) {
        return fileIn(here, e);
    }

    // The same for an entry of any folder drawn (level): its column says whether it is on the shelf
    function fileIn(level, e) {
        if (!view.cloud)
            return Rules.child(level.path, e.name);
        const file = copyIn(level, e);
        const down = e.folder ? view.places.pulled[file] === true : Drive.copyState(e.time, view.places.copies[keyOf(level)]?.[e.name]) !== "online";
        return down ? file : "";
    }

    // Where a drive entry's copy lands in the cache, there or not
    function copyIn(level, e) {
        return Drive.landing(view.places.cache, view.places.remote, level.where ?? [], e.name);
    }

    // ↵, or the panel's button: the chosen entry in its app. One that is on the drive only: the
    // place goes to its folder, where it comes down as any file of the drive does
    function launch() {
        const e = entry;
        if (!e)
            return;
        const file = fileOf(e);
        if (file !== "")
            return view.daemon.launchPath(file);
        view.face.previewing = false;
        view.places.goto((here.where ?? []).concat(e.folder ? [e.name] : []));
    }

    // An entry of the column shown as a model of one row, for the daemon and the menu
    // (daemon.fileOf reads its path: "" for one on the drive only)
    function standFor(index) {
        const e = rows[index];
        const row = e ? {
            "id": "column",
            "kind": e.folder ? "folder" : Actions.kindOf(e.name),
            "title": e.name,
            "path": fileOf(e),
            "missing": false
        } : undefined;
        return {
            "count": row ? 1 : 0,
            "files": true,
            "get": i => i === 0 ? row : undefined
        };
    }

    // The column shown, its entries drawn (ui/ColumnList.qml)
    function shownList() {
        return columns.itemAt(view.depth - 1)?.item?.list ?? null;
    }

    // A press on an entry may become its drag: its file goes to the portal now, since the drag's
    // data is fixed when it starts
    function prepare(index) {
        const file = standFor(index).get(0)?.path ?? "";
        if (file !== "")
            view.daemon.prepareFiles([file]);
    }

    // The entry leaves for another app as its file, carried by the daemon. One on the drive only
    // comes down first, as a place's row does, and leaves with the next drag
    function carry(index, picture) {
        const file = standFor(index).get(0)?.path ?? "";
        if (file !== "")
            view.daemon.grabFiles([file], picture);
        else if (view.cloud && rows[index])
            pull(rows[index]);
    }

    // A drive entry of the column shown comes down to the cache (PlaceStore.bring) as the download
    // "column:" and its copy, ringed while it does (places.coming: a preview opened again rings it
    // too). Once down, the next drag carries the copy. A failure is said even once the preview closed
    function pull(e) {
        const file = copyIn(here, e), source = view.places;
        const end = (got, why) => got === "" && why !== "stopped" && source.failed(I18n.trFor("shelf", "The download failed"));
        if (file !== "")
            source.bring(here.where ?? [], e.name, e.folder === true, e.time, "column:" + file, n => {}, end);
    }

    // Ctrl+S, the menu's Keep: the entry's file on the shelf, and the face shows it landing
    // (its icon flies to the Shelf pill); one that was there already says so with its check
    function keep(index) {
        const r = standFor(index).get(0);
        if (!r || r.path === "")
            return;
        if (!view.daemon.shelve(r.path, view.cloud, {
            "kind": r.kind,
            "title": r.title,
            "size": rows[index].size ?? 0
        }))
            return shownList()?.nod(index);
        view.face.shelved(shownList()?.markOf(index) ?? Qt.rect(0, 0, 0, 0), r.kind === "image" && !view.cloud && !view.daemon.mock ? Outgoing.uri(r.path) : Actions.glyph[r.kind] ?? "draft", 1, view.face.accent);
    }

    // A right click, Menu or Shift+F10 on an entry: a file manager's menu on its file (core/Menu.js
    // placeEntries). What is on the drive only has no file here: what needs one is greyed
    function menuAt(index, x, y, keyboard) {
        const model = standFor(index);
        const r = model.get(0);
        if (!r)
            return;
        pick(index, false);
        view.face.fileMenu(model, "column", {
            "kind": r.kind,
            "name": r.title,
            "folder": r.kind === "folder",
            "online": r.path === "",
            "keep": r.path !== "",
            "rename": nameable,
            "trash": !view.cloud && r.path !== ""
        }, entry => {
            if (entry.id === "open")
                launch();
            else if (entry.id === "keep")
                keep(index);
            else if (entry.id === "rename")
                view.face.renaming = "column";
            // The folder is read again once the file went; the preview may be closed by then
            else if (entry.id === "trash") {
                const self = view;
                view.daemon.discard(model, 0, false, () => self && self.ask(self.here));
            }
            else
                return false;
            return true;
        }, x, y, keyboard);
    }

    // A plain key (no Ctrl, Alt, Shift or Meta: those stay the face's): true when it was taken.
    // With an entry chosen, Ctrl+S keeps it on the shelf, Menu and Shift+F10 open its menu
    function key(event) {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        // F2 names the chosen entry in its line (ShelfFace.finishRename). Inside the columns it is
        // never the face's: that would rename the row previewed
        if (entered && event.key === Qt.Key_F2) {
            if (nameable)
                view.face.renaming = "column";
            return true;
        }
        if (entered && entry && (event.key === Qt.Key_S && ctrl || event.key === Qt.Key_Menu || event.key === Qt.Key_F10 && shift)) {
            if (event.key === Qt.Key_S)
                keep(nav.cursor);
            else {
                const at = shownList()?.rectOf(nav.cursor) ?? Qt.rect(0, 0, 0, 0);
                menuAt(nav.cursor, at.x + Theme.spacingXL, at.y + at.height, true);
            }
            return true;
        }
        // A video or a song open beside the list takes its own keys (ui/peek/MediaPeek.qml, AudioPeek.qml): letters, digits,
        // Shift+← →. ↑ ↓ (and a PDF's page keys) stay the columns' (they choose an entry), as Space, ↵ and ← →, which it never takes
        if (panelOn && inner.shows && ![Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Home, Qt.Key_End].includes(event.key) && inner.key(event))
            return true;
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier))
            return false;
        // Esc first stops what a drag brings down in the column shown: the entry dragged need not
        // be the chosen one
        if (event.key === Qt.Key_Escape && view.cloud) {
            const mine = "column:" + Drive.drop(view.places.cache, view.places.remote, here.where ?? []) + "/";
            return Object.keys(view.places.coming).filter(id => id.startsWith(mine)).map(id => view.places.stop(id)).includes(true);
        }
        const k = ({
                [Qt.Key_Up]: "up",
                [Qt.Key_Down]: "down",
                [Qt.Key_Home]: "home",
                [Qt.Key_End]: "end",
                [Qt.Key_PageUp]: "pgup",
                [Qt.Key_PageDown]: "pgdn",
                [Qt.Key_Right]: "right",
                [Qt.Key_Left]: "left",
                [Qt.Key_Space]: "space",
                [Qt.Key_Return]: "enter",
                [Qt.Key_Enter]: "enter",
                [Qt.Key_Delete]: "delete",
                [Qt.Key_Backspace]: "delete"
            })[event.key];
        if (k === undefined)
            return false;
        const r = Rules.press(nav, rows, k, strip.page);
        if (r.does === "pass")
            return false;
        if (r.does === "launch")
            launch();
        // → with nowhere to go: the panel nods, so the key is felt
        else if (r.state === nav && k === "right" && panelOn && view.face.moving)
            nod.restart();
        nav = r.state;
        return true;
    }

    // F2's field gave the chosen entry a name: its file takes it, never over another one, and the
    // cursor stays on it (renamed) once its folder is read again
    function rename(name) {
        const e = entry;
        if (!e || name === e.name)
            return;
        const self = view, source = view.places, files = view.daemon.files, folder = at;
        if (!view.cloud) {
            const dir = here.path;
            return files.rename(fileOf(e), name, result => {
                if (!result.ok)
                    return result.error !== "" && files.failed(result.error);
                if (self)
                    self.renamed = {
                        "at": folder,
                        "name": name
                    };
                files.list(dir, false, true);
            });
        }
        const why = source.refused(name, (source.seen[folder] ?? []).map(x => x.name));
        if (why !== "")
            return source.failed(why);
        const where = here.where ?? [], before = source.seen[folder];
        // The new name shows at once; the drive's own listing follows the move
        renamed = {
            "at": folder,
            "name": name
        };
        source.remember(folder, before.map(x => x.name === e.name ? Object.assign({}, x, {
                "name": name
            }) : x));
        // shortcut: rclone moveto replaces a file of that name made since the folder was read; ask the drive first if that ever bites
        source.run(Drive.move(source.remote, where.concat([e.name]), where.concat([name])), code => {
            if (code !== 0) {
                source.failed(I18n.trFor("shelf", "Could not rename %1").arg(e.name));
                if (self)
                    self.renamed = {
                        "at": folder,
                        "name": e.name
                    };
                // The old name back now: a drive that refused the move may not answer the read either
                source.remember(folder, before);
            }
            source.readCloud(where, list => list && source.remember(folder, list));
        });
    }

    // A click chooses an entry (and enters the columns); a double click does what → does
    function pick(index, open) {
        nav = Object.assign({}, nav, {
            "cursor": index
        });
        if (open)
            nav = Rules.press(nav, rows, "right", 1).state;
    }

    // The listing came, or the trail moved: the choice lands on an entry that is there. Read
    // from the trail itself: called as it changes, before the bindings above have followed
    function settle() {
        const known = listingOf(nav.trail[nav.trail.length - 1]);
        if (known === null)
            return;
        const list = Rules.rows(known, hidden);
        const named = renamed?.at !== keyOf(nav.trail[nav.trail.length - 1]) ? -1 : list.findIndex(e => e.name === renamed.name);
        if (named >= 0) {
            renamed = null;
            nav = Rules.at(nav, {
                "cursor": named
            });
            return;
        }
        const next = Rules.landed(nav, list);
        if (next !== nav)
            nav = next;
    }

    // The foot follows a folder that is listed at once. One still read keeps what the foot said
    // until it is, or until the column itself says it is reading (ui/ColumnList.qml, 150 ms)
    function say() {
        late.stop();
        hint = told?.hint ?? (entered ? "none" : "");
        hintDepth = nav.trail.length;
        facts = told?.facts ?? "";
    }

    // One column for each folder of the trail; those that stay are kept as they are, so only
    // what changes moves. A folder just left stays drawn while it slides away
    function sync() {
        const trail = nav.trail;
        let same = 0;
        while (same < levels.count && same < trail.length && levels.get(same).at === keyOf(trail[same]))
            same++;
        // Another folder took a place of the trail: nothing of the old one stays
        if (same < trail.length)
            while (levels.count > same)
                levels.remove(levels.count - 1);
        while (levels.count < trail.length)
            levels.append({
                "at": keyOf(trail[levels.count])
            });
        levels.count > trail.length && view.face.moving ? leaving.restart() : trim();
    }

    function trim() {
        while (levels.count > nav.trail.length)
            levels.remove(levels.count - 1);
    }

    function show() {
        if (wanted === "")
            return;
        shownFor = wanted;
        shown = Rules.row(entry, view.cloud ? "" : here.path, view.root.id, view.cloud ? fileOf(entry) : undefined);
        // The first file comes in with the panel itself; only the next ones fade in its place
        if (view.face.moving && opening > 0)
            arrive.restart();
    }

    // Another row is previewed, or another folder: the columns start again at rest
    readonly property string rootKey: view.root.id + "|" + view.root.path + "|" + (view.root.where ?? []).join("/")
    onRootKeyChanged: {
        nav = Rules.start(view.root);
        shown = null;
        renamed = null;
    }
    onNavChanged: {
        sync();
        settle();
    }
    onListingChanged: settle()
    onToldChanged: told ? say() : late.running || late.start()
    onAtChanged: ask(here)
    Component.onCompleted: {
        sync();
        ask(here);
        say();
    }
    // The panel opens at once; while it is open it follows the choice once the arrows rest, so
    // a held ↓ reads nothing on its way
    onWantedChanged: {
        if (wanted === "") {
            rest.stop();
            shownFor = "";
        } else if (shownFor === "")
            show();
        else
            rest.restart();
    }

    clip: true

    // One card for the breadcrumb, the list and the chosen file: its words are read on the
    // theme's surface, never on the glass behind the wide preview
    Rectangle {
        anchors.fill: parent
        radius: view.round
        color: Theme.surface
    }

    Behavior on opening {
        enabled: view.face.moving

        Motion.Spatial {}
    }

    Timer {
        id: rest

        interval: 120
        onTriggered: view.show()
    }

    Timer {
        id: late

        interval: 150
        onTriggered: view.say()
    }

    Timer {
        id: leaving

        interval: Theme.expressiveDurations.expressiveDefaultSpatial
        onTriggered: view.trim()
    }

    Component {
        id: spatial

        Motion.Spatial {}
    }

    // Stands for the face in front of the panel's previews: they read the chosen entry as they
    // read the current row, and nothing else of the face changes for them
    QtObject {
        id: lens

        readonly property var it: view.shown
        readonly property string kind: it?.kind ?? ""
        readonly property var daemon: view.daemon
        readonly property bool onShelf: true
        readonly property bool browsing: false
        // The real shelf's rows: ui/FilePreview.qml reads only a file that is one of them
        readonly property var items: view.daemon.store.items
        readonly property bool remote: false
        // A pane beside a list, as the face's own before Space: the previews draw as they do there
        readonly property bool previewing: false
        // The face's search open: what is typed is a search, never a video's key
        readonly property bool searching: view.face.searching
        readonly property bool moving: view.face.moving
        readonly property bool busy: false
        readonly property color accent: view.face.accent
        readonly property string full: ""
        readonly property var listing: null
        // The panel's head says a picture's pixels and size: its view lays no tag over it
        readonly property bool headed: true

        function focusFace() {
            return view.face.focusFace();
        }
    }

    // Where we are, from the folder previewed: the folder shown is the tonal pill, the others
    // are words to click; a path too long folds its middle into "…" (core/Places.js crumbs).
    // Only below the folder previewed: there the pane's header already names it, and a lone
    // crumb would say it twice. The line folds away, its room goes to the list; on its way out
    // it keeps the crumbs it had, so the folder previewed is never seen alone
    Row {
        id: crumbs

        // How far the line is unfolded, 0 to 1
        property real on: view.depth > 1 ? 1 : 0

        readonly property real slash: words.advanceWidth("/") + Theme.spacingS
        readonly property var fresh: Places.crumbs(view.nav.trail[0].name, view.nav.trail.slice(1).map(t => t.name), fits)
        property var list: []
        // How many there were: only a crumb that was not there pops in
        property int before: 1

        function widthOf(label) {
            return Math.min(words.advanceWidth(label), view.room / 2) + Theme.spacingM * 2;
        }
        function fits(labels) {
            return labels.reduce((sum, l) => sum + slash + widthOf(l), Theme.iconSize) <= view.room;
        }

        objectName: "columnCrumbs"
        x: view.pad
        y: Theme.spacingXS
        height: Theme.buttonHeightS * Math.max(0, on)
        opacity: Math.max(0, Math.min(1, on))
        visible: on > 0
        clip: true
        onListChanged: Qt.callLater(() => crumbs.before = view.depth > 1 ? crumbs.list.length : 1)
        // Back at the folder previewed, the next crumb to come pops in again
        onFreshChanged: fresh.length > 1 ? list = fresh : before = 1

        Behavior on on {
            enabled: view.face.moving

            Motion.Spatial {}
        }

        FontMetrics {
            id: words

            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
        }

        Repeater {
            model: crumbs.list

            Row {
                id: crumb

                required property var modelData
                required property int index
                readonly property bool last: index === crumbs.list.length - 1

                objectName: "columnCrumb"
                height: Theme.buttonHeightS
                Component.onCompleted: {
                    if (index >= crumbs.before && view.face.moving)
                        pop.start();
                }

                ParallelAnimation {
                    id: pop

                    Motion.Spatial {
                        target: pill
                        property: "scale"
                        from: 0.7
                        to: 1
                    }
                    Motion.Effect {
                        target: crumb
                        property: "opacity"
                        from: 0
                        to: 1
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: crumb.index > 0
                    width: crumbs.slash
                    horizontalAlignment: Text.AlignHCenter
                    text: "/"
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    id: pill

                    anchors.verticalCenter: parent.verticalCenter
                    width: crumbs.widthOf(crumb.modelData.label) + (crumb.index === 0 ? Theme.iconSize : 0)
                    height: Theme.buttonHeightS - Theme.spacingS
                    radius: Math.min(height / 2, Theme.cornerRadiusFull)
                    color: crumb.last ? Theme.selectedContainer : Theme.withAlpha(Theme.surfaceText, over.hovered ? Theme.stateLayerHover : 0)

                    HoverHandler {
                        id: over
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: crumb.index === 0
                            name: "folder"
                            filled: true
                            size: Theme.iconSizeMedium
                            color: name.color
                        }

                        StyledText {
                            id: name

                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, view.room / 2)
                            text: crumb.modelData.label.replace(/[\n\r\t]/g, " ")
                            textFormat: Text.PlainText
                            elide: Text.ElideMiddle
                            wrapMode: Text.NoWrap
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: crumb.last ? Theme.fontWeightMedium : Theme.fontWeight
                            color: crumb.last ? Theme.onSelectedContainer : Theme.surfaceVariantText
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !crumb.last
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: view.nav = Rules.jump(view.nav, crumb.modelData.depth)
                    }
                }
            }
        }
    }

    // The columns side by side, the one shown under the card's left edge: going into a folder
    // slides the strip one column to the left, going back one to the right. Its small overshoot
    // stays inside the preview (clip).
    Item {
        id: strip

        readonly property real step: view.room + view.gap
        readonly property int page: columns.itemAt(view.depth - 1)?.item?.page ?? 1

        // The breadcrumb's foot, unfolded that far: where the columns' top is drawn. Without
        // the breadcrumb the list keeps the card's own margin above it
        function topAt(on) {
            return crumbs.y + Theme.buttonHeightS * Math.max(0, on) + (view.pad - Theme.spacingXS) * (1 - Math.max(0, Math.min(1, on)));
        }

        // Laid out under the whole breadcrumb as long as any of it shows, and only drawn higher
        // while it folds (rise): the columns and the panel take their height once, not at each frame
        readonly property bool low: crumbs.on > 0 || view.depth > 1
        readonly property real rise: topAt(crumbs.on) - anchors.topMargin

        objectName: "columnStrip"
        anchors.top: parent.top
        anchors.topMargin: topAt(low ? 1 : 0)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: view.pad
        x: view.pad - (view.depth - 1) * step
        transform: Translate {
            y: strip.rise
        }

        Behavior on x {
            enabled: view.face.moving

            Motion.Spatial {}
        }

        Repeater {
            id: columns

            model: view.levels

            Loader {
                id: slot

                required property int index
                required property string at
                // The folder it lists, kept as it was: a column on its way out is not in the trail any more
                property var level: null
                readonly property bool last: index === view.depth - 1

                x: index * strip.step
                width: last ? view.listWidth : view.room
                height: strip.height
                // The folder shown and the one above it; the others are only crumbs
                active: index >= view.depth - 2
                opacity: last ? 1 : 0
                visible: opacity > 0
                enabled: last
                Component.onCompleted: level = view.nav.trail[index]

                Behavior on opacity {
                    enabled: view.face.moving

                    Motion.Effect {}
                }

                // Beside a file's preview the list stands on a tone of its own, as a side bar does
                sourceComponent: Rectangle {
                    readonly property alias page: list.page
                    readonly property alias list: list

                    radius: Theme.cornerRadiusM
                    color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0, Math.min(1, view.opening)))
                    // The window on the list while a file's preview opens or closes (view.snug)
                    clip: list.width > width

                    ColumnList {
                        id: list

                        objectName: "columnList"
                        width: slot.last && view.snug ? view.listWidth : view.room
                        height: parent.height
                        seen: parent.width
                        snug: slot.last && view.snug
                        face: view.face
                        name: slot.level?.name ?? ""
                        // No thumbnail where there is no file: on the drive, and for the mockup's made-up rows
                        dir: view.cloud || view.daemon.mock ? "" : slot.level?.path ?? ""
                        listing: slot.level ? view.listingOf(slot.level) : null
                        hidden: view.hidden
                        // F2's field, on the chosen entry of the column shown
                        naming: slot.last && view.face.renaming === "column"
                        // The folder above keeps the one we went into chosen
                        chosen: slot.last ? view.nav.cursor : rows.findIndex(e => e.name === view.nav.trail[slot.index + 1]?.name)
                        tight: view.opening
                        kept: e => !!slot.level && view.daemon.shelfPaths[view.fileIn(slot.level, e)] === true
                        pull: e => !!slot.level && view.cloud ? view.places.coming["column:" + view.copyIn(slot.level, e)] : undefined
                        onPicked: at => view.pick(at, false)
                        onOpened: at => view.pick(at, true)
                        onPressing: at => view.prepare(at)
                        onLetGo: view.daemon.unprepare()
                        onDragged: (at, picture) => view.carry(at, picture)
                        onMenu: (at, x, y) => view.menuAt(at, x, y, false)
                    }
                }
            }
        }
    }

    // The chosen file beside the list: its name, what it is and its size, a button that opens
    // it, then its preview as the pane draws it for a shelf row
    Item {
        id: panel

        objectName: "columnPanel"
        anchors.top: strip.top
        anchors.bottom: strip.bottom
        // Against the list's edge, so it comes from the card's right edge as the list
        // narrows and leaves that way: one motion (view.opening), started on the same frame
        x: view.pad + view.listWidth + view.gap
        width: Rules.widths(view.room, true, view.gap)[1]
        opacity: Math.max(0, Math.min(1, view.opening))
        visible: opacity > 0

        transform: [
            Translate {
                id: nodBy
            },
            // Drawn with the columns while the breadcrumb folds
            Translate {
                y: strip.rise
            }
        ]

        SequentialAnimation {
            id: nod

            NumberAnimation {
                target: nodBy
                property: "x"
                to: Theme.spacingXS
                duration: Theme.shorterDuration
            }
            Motion.Spatial {
                target: nodBy
                property: "x"
                to: 0
            }
        }

        // The next entry's preview fades in over nothing: the old one went with its row
        Motion.Effect {
            id: arrive

            target: body
            property: "opacity"
            from: 0
            to: 1
        }

        Item {
            id: head

            width: parent.width
            height: Theme.buttonHeightS

            Column {
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingXS
                anchors.right: open.left
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    objectName: "columnName"
                    width: parent.width
                    text: (view.shown?.title ?? "").replace(/[\n\r\t]/g, " ")
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    wrapMode: Text.NoWrap
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    text: view.line
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            DActionButton {
                id: open

                objectName: "columnOpen"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSizeMedium
                iconName: "open_in_new"
                iconColor: Theme.surfaceText
                tooltipText: I18n.trFor("shelf", "Open (↵)")
                onClicked: view.launch()
            }
        }

        Item {
            id: body

            anchors.top: head.bottom
            anchors.topMargin: Theme.spacingXS
            anchors.bottom: parent.bottom
            width: parent.width

            Preview {
                id: plain

                anchors.fill: parent
                visible: !inner.shows
                it: view.shown
                accent: view.face.accent
                moving: view.face.moving
                spatial: spatial
                systems: view.daemon.os
            }

            // Its keys are asked by key() only for a video's own (inner.key): the arrows are the columns'
            FilePreview {
                id: inner

                objectName: "columnPeek"
                anchors.fill: parent
                face: lens
                current: -1
            }
        }
    }
}
