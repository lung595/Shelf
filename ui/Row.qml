import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Files.js" as Files
import "../core/Stack.js" as Stack
import "../core/Store.js" as Store

// One row of the face's list, the delegate of both tabs: its leading visual, title
// and status line, and the check that lands when an action ends. On the clipboard tab
// a click pastes; on the shelf tab a click selects and a double-click opens the file.
// A drag hands the row to the daemon, which carries it (never Drag.* here: the row
// can be unloaded before the drag ends). F2 turns the title into a field: a shelf file's new
// name, or the name of a pinned clipboard entry, which then is its title, its content under it.
// A check on the leading visual ticks the row into the selection stack; Ctrl+click too, and a
// press held still 400 ms sweeps ticks over the rows the pointer then reaches (ShelfFace.sweepTo).
// A right click opens the row menu (ui/RowMenu.qml). In its last 2 h an unpinned shelf row says
// when it leaves; a click on those words pins it.
// The rows of a place being browsed (ui/Places.qml) are drawn here too: a folder shows a chevron
// and opens on a double click, a file not ready to leave (still downloading, on the drive only)
// is not dragged, and none is ticked, renamed or given the row menu.
Item {
    id: line

    required property var face
    required property var model
    required property int index

    // Named here: nested views have a "model" and an "index" of their own
    readonly property var entry: model
    readonly property int at: index
    // The clipboard's backend already searched its rows
    // A row on its way out has no title any more
    readonly property bool shown: Stack.shows(model.title ?? "", line.face.search.text, line.face.remote)
    readonly property bool secret: model.kind === "secret" || model.kind === "otp"
    readonly property bool busy: model.op !== ""
    // Its file went missing (store.refresh): greyed as DMS greys a disabled control, only Remove left
    readonly property bool gone: model.missing === true
    // A place's row (folder, cloud, lock, dim and tone are its roles alone)
    readonly property bool placed: line.face.browsing
    // Greyed: gone, or a place's row that cannot be read or reached now
    readonly property bool dim: gone || model.dim === true
    readonly property color accent: dim ? Theme.onSurface_38 : line.face.accentOf(model)
    // The name given to a pinned clipboard entry (F2), its title then; a shelf row has none
    readonly property string label: model.label ?? ""
    // F2 was pressed on this row: its title is a field
    readonly property bool editing: line.face.renaming !== null && line.face.renaming === model.id
    // In the selection stack (core/Stack.js)
    readonly property bool ticked: line.face.daemon.ticks.includes(model.id)
    // Hours before this shelf row leaves, in its last 2 h; 0 otherwise (core/Store.js)
    // shortcut: read on each build, so it refreshes only when the face opens or the row repaints;
    // give the row a minute Timer if the hour must turn while the panel stays open
    readonly property int expiring: line.face.onShelf && !placed ? Store.expiresIn(model, line.face.daemon.store.lifetime * 3600000, Date.now()) : 0
    // The status line shows it: nothing busier says something else there
    readonly property bool soon: expiring > 0 && !busy && model.done === "" && !(model.ttl > 0) && !gone
    // The row's picture, grabbed on press; kept so its url still loads when the drag starts
    property var shot: null
    // The clipboard image whose thumbnail this row asked for, to cancel it when the row leaves
    property var thumb: null

    // "Link · 5 min ago", or "Image · PNG · 2,1 Mo · 2560×1440" from the feed; read on each
    // build, no timer keeps it fresh
    function status() {
        const when = model.pinned ? [I18n.trFor("shelf", "Pinned"), 0] : Actions.ago(model.time, Date.now());
        const said = when[0] === "" ? "" : when[1] > 0 ? I18n.trFor("shelf", when[0]).arg(when[1]) : I18n.trFor("shelf", when[0]);
        return [I18n.trFor("shelf", Actions.named[model.kind] ?? "Text"), model.sub, said].filter(s => s !== "").join(" · ");
    }

    width: ListView.view.width
    height: shown ? line.face.rowHeight : 0
    visible: shown

    // The current row has no background of its own: the shared surface draws it. Nor has the
    // row under the pointer when the surface's tab goes to it at once (face.fxShapeFirst): the
    // tab is the one sign, except on a pinned pane, whose tab stays where it was clicked.
    Rectangle {
        anchors.fill: parent
        radius: line.face.bend
        color: line.ticked && !line.ListView.isCurrentItem ? Theme.withAlpha(line.accent, 0.1) : Theme.withAlpha(Theme.surfaceText, hover.hovered && !line.ListView.isCurrentItem && (!line.face.fxShapeFirst || line.face.pinned) ? 0.04 : 0)
    }

    // proto(cloudfs): a file on its way to the drive wears the "Outline" look chosen for a file
    // that only passes through: a dashed edge, a place held; once sent the edge goes and a small
    // cloud leaves upward
    readonly property bool passing: model.passing === true && line.busy
    // A held drag rests on this folder: its ring fills, then it opens (ShelfFace.springAt)
    readonly property bool sprung: line.placed && line.face.springAt === line.at

    Shape {
        anchors.fill: parent
        opacity: line.passing ? 1 : 0
        visible: opacity > 0
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            Motion.Effect {}
        }

        ShapePath {
            strokeColor: Theme.withAlpha(Theme.primary, 0.7)
            strokeWidth: 1.5
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: Theme.withAlpha(Theme.primary, 0.05)

            PathRectangle {
                x: 1
                y: 2
                width: line.width - 2
                height: line.height - 4
                radius: line.face.bend
            }
        }
    }

    DIcon {
        id: flown

        x: lead.x + (lead.width - width) / 2
        y: lead.y
        name: "cloud_done"
        size: Theme.iconSize - 4
        color: Theme.primary
        opacity: 0

        ParallelAnimation {
            running: model.passing === true && model.done !== "" && line.face.moving

            Motion.Spatial {
                target: flown
                property: "y"
                from: lead.y
                to: lead.y - line.height * 1.4
            }
            SequentialAnimation {
                PropertyAction {
                    target: flown
                    property: "opacity"
                    value: 1
                }
                PauseAnimation {
                    duration: Theme.expressiveDurations.expressiveDefaultSpatial * 0.5
                }
                Motion.Effect {
                    target: flown
                    property: "opacity"
                    to: 0
                }
            }
        }
    }

    // The current row says so too: the pointer may be back on it before another row took its place
    HoverHandler {
        id: hover

        onHoveredChanged: {
            if (hovered)
                line.face.rest(line.at);
        }
    }

    // A click pastes (clipboard) or selects (shelf); a double-click opens a shelf row's file;
    // a drag takes the row out of the shelf, to a tile or to another app, and is never a click.
    // The daemon carries the drag: this row can be unloaded before the drag ends.
    MouseArea {
        id: press

        // This press became a drag: its release must leave the portal job alone
        property bool dragged: false
        // Held still 400 ms: this press sweeps ticks over the rows (ShelfFace.sweepTo), never drags
        property bool sweeping: false

        function unsweep() {
            if (!sweeping)
                return;
            sweeping = false;
            line.face.sweepEnd();
        }

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        drag.target: line.gone || sweeping || model.lock === true ? null : ghost
        // The list must not take the press for a scroll while it sweeps
        preventStealing: sweeping
        pressAndHoldInterval: 400
        // Qt sends no click after it, so a hold released in place only ticks this row
        onPressAndHold: mouse => {
            if (line.placed)
                return;
            sweeping = true;
            line.face.sweepFrom(line.at, mapToItem(line.ListView.view, mouse.x, mouse.y).y);
        }
        onPositionChanged: mouse => {
            if (sweeping)
                line.face.sweepTo(mapToItem(line.ListView.view, mouse.x, mouse.y).y);
        }
        onCanceled: unsweep()
        // A row scrolled far enough away unloads, and its press with it
        Component.onDestruction: unsweep()
        onPressed: {
            dragged = false;
            line.grabToImage(result => line.shot = result);
            // The portal key must exist before the drag leaves the shell; the dwell that made
            // this row current usually started it already
            if (!line.placed)
                line.face.daemon.prepare(line.face.items, line.at);
        }
        onReleased: {
            unsweep();
            if (!dragged)
                line.face.daemon.unprepare();
        }
        onClicked: mouse => {
            if (dragged)
                return;
            if (mouse.modifiers & Qt.ControlModifier && !line.placed)
                line.face.daemon.tick(model.id);
            else if (line.face.onShelf)
                line.face.select(line.at);
            else
                line.face.daemon.paste(line.face.items, line.at, ((mouse.modifiers & Qt.ShiftModifier) !== 0) !== line.face.daemon.copyFirst, true);
        }
        // Comes on the second press, which also starts its own drag if the pointer moves on
        onDoubleClicked: mouse => {
            if (!dragged && line.placed)
                line.face.openRow(line.at);
            else if (!dragged && line.face.onShelf && !(mouse.modifiers & Qt.ControlModifier))
                line.face.daemon.launch(line.face.items, line.at);
        }
        drag.onActiveChanged: {
            // The ghost went where the pointer did: back to the row, so the next drag starts from it
            if (!press.drag.active) {
                ghost.x = 0;
                ghost.y = 0;
                return;
            }
            press.dragged = true;
            // A file that is on the drive only comes down first: its row wears the ring, and
            // leaves with the next drag
            if (line.placed && model.cloud === "online")
                return line.face.daemon.places.fetch(line.at);
            // shortcut: a made-up row has no file, so it leaves as its name; real rows carry their file.
            // grab() swaps in a history text's whole text, a copied picture's bytes, a dropped text's words
            line.face.daemon.grab(line.face.items, line.at, model.url !== "" ? {
                "text/uri-list": model.url
            } : {
                "text/plain": line.secret ? model.plain : model.title
            }, line.shot?.url ?? "");
        }
    }

    // A right click opens the row menu where the pointer is
    TapHandler {
        enabled: !line.placed
        acceptedButtons: Qt.RightButton
        onTapped: point => {
            const at = line.mapToItem(line.face, point.position.x, point.position.y);
            line.face.menuAt(line.at, at.x, at.y, false);
        }
    }

    onEditingChanged: {
        if (!editing)
            return;
        // A file's name, its extension left out of the selection; a clipboard entry's name, whole
        namer.text = line.face.onShelf ? model.title : line.label;
        namer.forceActiveFocus();
        namer.select(0, line.face.onShelf ? Files.stem(model.title, model.kind === "folder") : namer.text.length);
    }

    // A copied picture's small copy from an earlier look (store/ClipFeed.qml), "" for none
    readonly property string small: line.face.remote && model.kind === "image" && line.face.daemon.feed.smalls >= 0 ? String(line.face.daemon.feed.thumb(model.id)) : ""

    // The whole picture is asked for by a row never drawn before, and by the current row, whose
    // picture the pane shows: that one a moment later, so the panel's opening is not held up
    function ask() {
        if (!line.face.remote || model.kind !== "image" || model.src !== "" || thumb !== null)
            return;
        if (small !== "")
            return line.ListView.isCurrentItem ? later.restart() : later.stop();
        thumb = model.id;
        line.face.daemon.feed.request(thumb);
    }

    Timer {
        id: later

        interval: 250
        onTriggered: {
            if (line.thumb !== null || !line.ListView.isCurrentItem)
                return;
            line.thumb = model.id;
            line.face.daemon.feed.request(line.thumb);
        }
    }

    ListView.onIsCurrentItemChanged: ask()
    Component.onCompleted: ask()
    Component.onDestruction: {
        if (thumb !== null)
            line.face.daemon.feed.cancel(thumb);
    }

    // Moved by the MouseArea only, so the MouseArea sees the drag start
    Item {
        id: ghost
    }

    // Leading visual: a swatch, the dropped picture, or the kind's icon.
    // A secret wears the ring of the time it has left; a running action, a wavy ring.
    DRingGauge {
        id: lead

        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.buttonHeightS
        height: width
        strokeWidth: 2
        value: line.sprung ? line.face.springT : model.ttl > 0 ? model.left / model.ttl : -1
        ringColor: line.sprung ? Theme.primary : value < 0.2 ? Theme.error : line.accent

        ClippingRectangle {
            anchors.fill: parent
            radius: model.kind === "color" || model.ttl > 0 || line.busy || line.sprung ? width / 2 : Theme.cornerRadiusM
            color: model.tint !== "" ? model.tint : Theme.withAlpha(line.accent, 0.16)

            Behavior on radius {
                Motion.Spatial {}
            }

            Image {
                anchors.fill: parent
                // A vanished file is never read: its kind's icon stands in
                visible: model.src !== "" && !line.gone && line.small === ""
                source: line.gone || line.small !== "" ? "" : model.src
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                // A copied picture drawn for the first time: its small copy is kept for the next opening
                onStatusChanged: {
                    if (status !== Image.Ready || !line.face.remote || line.small !== "" || model.src === "")
                        return;
                    const id = model.id, feed = line.face.daemon.feed;
                    grabToImage(grab => feed.keepSmall(id, grab), Qt.size(80, 80));
                }
            }

            // Its small copy from an earlier look, drawn as kept (a kept picture takes no sourceSize)
            Image {
                anchors.fill: parent
                visible: line.small !== "" && !line.gone
                source: line.small
                fillMode: Image.PreserveAspectCrop
            }

            DIcon {
                anchors.centerIn: parent
                visible: model.tint === "" && ((model.src === "" && line.small === "") || line.gone)
                filled: model.folder === true
                name: line.passing ? "cloud_upload" : line.sprung ? "folder_open" : Actions.glyph[model.kind] ?? "draft"
                size: Theme.iconSize - 4
                color: line.accent
            }
        }
    }

    DCircularWavyProgress {
        strokeWidth: 2
        anchors.fill: lead
        anchors.margins: -2
        visible: line.busy
        progress: model.progress
        indeterminate: model.progress < 0
        color: line.accent
    }

    // The stack's check, on the corner of the leading visual: shown on hover, on every row once
    // one is ticked, filled on a ticked row. Its own press area sits above the row's, so a click
    // on it ticks and never pastes or selects.
    Item {
        id: pick

        readonly property bool wanted: !line.placed && (line.ticked || hover.hovered || line.face.daemon.ticks.length > 0)

        x: lead.x + lead.width - width / 2 - Theme.spacingXS / 2
        y: lead.y + lead.height - height / 2 - Theme.spacingXS / 2
        width: Theme.buttonHeightS * 0.75
        height: width
        visible: dot.scale > 0
        enabled: wanted

        Rectangle {
            id: dot

            anchors.centerIn: parent
            width: Math.round(Theme.iconSize * 0.75)
            height: width
            radius: width / 2
            color: line.ticked ? Theme.primary : Theme.surfaceContainerHighest
            border.width: line.ticked ? 0 : 1
            border.color: Theme.outline
            scale: pick.wanted ? 1 : 0

            Behavior on scale {
                Motion.Spatial {}
            }
            Behavior on color {
                Motion.Tint {}
            }

            DIcon {
                anchors.centerIn: parent
                name: "check"
                size: parent.width - 4
                weight: 700
                color: Theme.primaryText
                visible: line.ticked
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: line.face.daemon.tick(model.id)
        }
    }

    Column {
        anchors.left: lead.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: tail.left
        anchors.rightMargin: Theme.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        visible: !line.editing
        spacing: 2

        StyledText {
            width: parent.width
            text: line.secret && !model.revealed ? Actions.mask(model.plain, model.kind) : line.secret ? model.plain : line.label !== "" ? line.label : model.title
            isMonospace: line.label === "" && Actions.mono.includes(model.kind)
            wrapMode: Text.NoWrap
            // A copied snippet's preview holds line breaks: only its first line, or it spills over the rows below
            maximumLineCount: 1
            // A file's version and extension sit at its end ("Fedora-…-x86_64-45.iso"): keep both ends
            elide: line.label === "" && !line.secret && Actions.files.includes(model.kind) ? Text.ElideMiddle : Text.ElideRight
            font.pixelSize: Theme.fontSizeMedium
            color: line.dim ? Theme.onSurface_38 : Theme.surfaceText
        }

        StyledText {
            width: parent.width
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            // Empty (a folder has no subtitle): it takes no room, so the title sits in the middle
            visible: text !== ""
            text: line.busy ? line.face.progressText(model.op, model.progress) : model.done !== "" ? model.done : model.ttl > 0 ? I18n.trFor("shelf", "Erased in %1").arg(Actions.countdown(model.left)) : line.gone ? I18n.trFor("shelf", "File not found") : line.expiring > 0 ? I18n.trFor("shelf", "expires in %1 h").arg(line.expiring) : line.label !== "" && model.title !== "" ? model.title.trim().split("\n")[0] : line.face.remote ? line.status() : model.sub
            color: line.busy || line.dim ? line.accent : model.done !== "" ? (model.ok ? Theme.success : Theme.error) : model.tone === "warn" ? Theme.warning : line.soon ? Theme.primary : Theme.surfaceVariantText

            // "expires in 1 h" takes a click: the row is pinned and stays
            MouseArea {
                objectName: "keep"
                width: Math.min(parent.width, parent.implicitWidth)
                height: parent.height
                visible: line.soon
                cursorShape: Qt.PointingHandCursor
                onClicked: line.face.daemon.togglePin(line.face.items, line.at)
            }
        }
    }

    // The name without its extension comes selected. Enter renames (a pinned clipboard entry: names
    // it, an empty name takes the name away), Esc leaves the name as it was; both stay here, or
    // the face would take them (Esc closes the Island, Enter opens).
    DTextField {
        id: namer

        anchors.left: lead.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        visible: line.editing
        fieldHeight: Theme.buttonHeightS
        // The keyboard went elsewhere, a click on the search field: nothing is renamed
        onInputFocusedChanged: {
            if (!inputFocused && line.editing)
                line.face.finishRename(null);
        }
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape)
                line.face.finishRename(null);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                line.face.finishRename(namer.text);
            else if (![Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab, Qt.Key_Backtab].includes(k))
                return;
            event.accepted = true;
        }
    }

    // A place's row: a folder leads further, a cloud file already downloaded says so, one changed
    // here or whose name is taken asks for a look
    DIcon {
        id: tail

        readonly property string glyph: !line.placed || seal.landed || line.busy ? "" : model.folder === true ? "chevron_right" : model.conflict === true ? "error" : model.cloud === "changed" ? "sync_problem" : model.cloud === "local" ? "offline_pin" : ""

        anchors.right: seal.left
        anchors.verticalCenter: parent.verticalCenter
        visible: glyph !== ""
        width: visible ? size + Theme.spacingXS : 0
        name: glyph
        size: Theme.fontSizeXLarge
        color: line.dim ? Theme.onSurface_38 : model.tone === "warn" ? Theme.warning : model.folder === true ? Theme.surfaceVariantText : Theme.primary
    }

    // The check that lands when an action ends, or when the row was dropped elsewhere
    DMaterialShape {
        id: seal

        readonly property bool landed: model.done !== ""

        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        width: landed ? 24 : 0
        height: 24
        shape: model.ok ? "cookie9" : "burst"
        color: model.ok ? Theme.success : Theme.error
        visible: scale > 0
        scale: landed ? 1 : 0
        rotation: landed ? 0 : -90

        Behavior on scale {
            Motion.Spatial {}
        }
        Behavior on rotation {
            Motion.Spatial {}
        }

        DIcon {
            anchors.centerIn: parent
            name: model.ok ? "check" : "close"
            size: Theme.fontSizeLarge
            weight: 700
            color: Theme.surface
        }
    }
}
