import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Code.js" as Code
import "../core/Detect.js" as Detect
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
// when it leaves; a click on those words pins it. A file dropped straight on the Cloud tile only
// passes through: its row wears a dashed edge while it is sent and leaves upward once it is up. A
// file a copy of which is on a cloud account wears a small cloud on its leading visual. A file
// dropped again says "Already on the shelf" for a moment.
// The rows of a place being browsed (ui/Places.qml) are drawn here too: a folder shows a chevron
// and opens on a double click, a file not ready to leave (still downloading, on the drive only)
// comes down first when dragged, and none is swept over; a right click opens a file manager's
// menu (ShelfFace.placeMenuAt). Ticks there are the place's own (PlaceStore.ticks), by file, and a
// ticked row's drag carries every ticked file.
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
    // (and while a file waits for its folder, or a path is typed, the places did the search: every
    // row they give shows, as ShelfFace.kept counts them)
    readonly property bool shown: line.face.placing || line.face.address !== null || Stack.shows(model.title ?? "", line.face.search.text, line.face.remote)
    readonly property bool secret: model.kind === "secret" || model.kind === "otp"
    // " · from Proton Pass" after a held secret's countdown, so it is told from another; "" when
    // the app it was copied in is not known
    readonly property string from: (model.from ?? "") !== "" ? " · " + I18n.trFor("shelf", "from %1").arg(model.from) : ""
    // A copied text the pane shows as code (Code.detect, never on a secret: Source.qml's guard):
    // the code glyph, a monospace title and Code in the status line.
    // shortcut: a binding, so worked out once per row built, again when a scroll builds it anew;
    // a cache by id across rows needs a home outside the delegate, give it one if long lists stutter
    readonly property bool code: !line.face.onShelf && !line.face.browsing && model.kind === "text" && line.label === ""
                                 && Detect.secret(model.title ?? "") === null && Code.detect(model.title ?? "") !== null
    readonly property bool busy: model.op !== ""
    // Its file went missing (store.refresh): greyed as DMS greys a disabled control, only Remove left
    readonly property bool gone: model.missing === true
    // The user's own Cancel is no failure: grey here as on the pane's card, not red
    readonly property bool stopped: line.face.onShelf && model.done !== "" && !model.ok && line.face.daemon.details?.[model.id]?.cancelled === true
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
    readonly property bool ticked: line.face.ticks.includes(line.face.tickOf(model))
    // Hours before this shelf row leaves, in its last 2 h; 0 otherwise (core/Store.js)
    // shortcut: read on each build, so it refreshes only when the face opens or the row repaints;
    // give the row a minute Timer if the hour must turn while the panel stays open
    readonly property int expiring: line.face.onShelf && !placed ? Store.expiresIn(model, line.face.daemon.store.lifetime * 3600000, Date.now()) : 0
    // The status line shows it: nothing busier says something else there
    readonly property bool soon: expiring > 0 && !busy && model.done === "" && !(model.ttl > 0) && !gone
    // Dropped straight on the Cloud tile (daemon.passing): on the shelf only while it is sent.
    // `transit` while it is sent and once it is up; a send that failed, or a row pinned meanwhile,
    // is a row like any other. `sent`: up, for the moment before it leaves (daemon.passBeat).
    // A row the palette or the drop pane moves (daemon.carried): the same look while its file is on
    // its way, a local place's own icon in the ring; whole once there
    readonly property var carried: line.face.onShelf ? line.face.daemon.carried[model.id] ?? null : null
    readonly property bool transit: line.face.onShelf && (carried !== null || line.face.daemon.passing.includes(model.id)) && !(model.done !== "" && !model.ok) && model.pinned !== true
    readonly property bool sent: transit && (carried !== null ? carried.there === true : model.done !== "")
    // This row copied while the panel shows and stays (daemon.copied): one light crosses it and
    // its status line says Copied, in place of a toast
    property bool copiedNow: false
    // A file manager's cut, kept in face.cuts: the row is half there behind a dashed edge.
    // shortcut: nothing fills face.cuts yet; Ctrl+X waits for DMS's clipboard.copyFile with cut
    // and several files, then sets it
    readonly property bool cut: line.face.onShelf && line.face.cuts.includes(model.id)
    // The dashes of a cut step along once as they come
    property real march: 0
    // The account a copy of this shelf file is on (store.setCloud), "" for none
    // (a place's row has a role of that name too: where a file of the drive is, not an account)
    readonly property string onCloud: line.face.onShelf && !line.face.browsing ? model.cloud ?? "" : ""
    // Dropped again while on the shelf (daemon.here, about 1.5 s): the row says so, no second row
    readonly property bool here: line.face.onShelf && line.face.daemon.here.includes(model.id)
    // How a removed row goes. The list's remove transition (ShelfFace) runs `shrink` and `rise`
    // from 0 to 1 on every removed row, and the row reads them its own way: one that only passed
    // through (noted once up: its model is no longer read by then) rises to where the Cloud tile
    // was, hardly smaller; any other shrinks away in place. A view transition cannot tell rows
    // apart itself: its "to" is read before it has an item.
    property bool lifted: false
    property real shrink: 0
    property real rise: 0
    // The row's picture, grabbed on press; kept so its url still loads when the drag starts
    property var shot: null
    // The clipboard image whose thumbnail this row asked for, to cancel it when the row leaves
    property var thumb: null

    // Where the leading visual is drawn, in the face: a kept file's icon leaves from there (ShelfFace.flew)
    function leadRect() {
        return lead.mapToItem(line.face, 0, 0, lead.width, lead.height);
    }

    // Kept again while on the shelf already: its check says so with one more ring
    function nod() {
        if (sky.kept && line.face.moving)
            ring.restart();
    }

    // "Link · 5 min ago", or "Image · PNG · 2,1 Mo · 2560×1440" from the feed; read on each
    // build, no timer keeps it fresh
    function status() {
        const when = model.pinned ? [I18n.trFor("shelf", "Pinned"), 0] : Actions.ago(model.time, Date.now());
        const said = when[0] === "" ? "" : when[1] > 0 ? I18n.trFor("shelf", when[0]).arg(when[1]) : I18n.trFor("shelf", when[0]);
        return [line.code ? I18n.trFor("shelf", "Code") : I18n.trFor("shelf", Actions.named[model.kind] ?? "Text"), model.sub, said].filter(s => s !== "").join(" · ");
    }

    width: ListView.view.width
    height: shown ? line.face.rowHeight : 0
    visible: shown
    transform: [
        Scale {
            origin.x: line.width / 2
            origin.y: line.height / 2
            xScale: 1 - line.shrink * (line.lifted ? 0.06 : 1)
            yScale: xScale
        },
        Translate {
            y: line.lifted ? -line.rise * line.height * 0.8 : 0
        }
    ]
    // Up: the leading visual swells once, and the row will leave upward
    onSentChanged: {
        if (!sent)
            return;
        lifted = true;
        pop.restart();
    }
    onCutChanged: {
        if (cut && line.face.moving)
            marching.restart();
    }
    // Already here: the same swell, and the words come in
    onHereChanged: {
        if (!here)
            return;
        pop.restart();
        told.restart();
    }

    Connections {
        target: line.face.daemon

        function onCopiedChanged() {
            // The two tabs count their rows apart: the same id is another row on the other one
            if (!(line.face.daemon.copied?.ids ?? []).includes(model.id) || line.face.daemon.copied.model !== line.face.items)
                return;
            pop.restart();
            sheen.restart();
            line.copiedNow = true;
            uncopied.restart();
        }
    }

    Timer {
        id: uncopied

        interval: 1400
        onTriggered: line.copiedNow = false
    }

    Motion.Effect {
        id: marching

        target: line
        property: "march"
        from: 21
        to: 0
    }

    // What a drag carries under the pointer: the row's picture on a tonal plate with a hairline
    // edge, so its words read over any window (bare, light words were lost on a light one). Put
    // together here and never seen (a grab takes it whatever its opacity): the row in the list
    // does not change under a press
    Item {
        id: lift

        objectName: "lift"
        anchors.fill: parent
        opacity: 0

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: Theme.spacingXXS
            anchors.bottomMargin: Theme.spacingXXS
            anchors.rightMargin: Theme.spacingS
            radius: line.face.bend
            color: Theme.surfaceContainerHigh
            border.width: Theme.outlineWidth
            border.color: Theme.outlineHeavy
        }

        Image {
            id: bare

            anchors.fill: parent
        }
    }

    Sheen {
        id: sheen

        radius: line.face.bend
        tint: line.accent
    }

    SequentialAnimation {
        id: pop

        Motion.Effect {
            target: lead
            property: "scale"
            to: 1.22
        }
        Motion.Spatial {
            target: lead
            property: "scale"
            to: 1
        }
    }

    // The current row has no background of its own: the shared surface draws it. Nor has the
    // row under the pointer when the surface's tab goes to it at once (face.fxShapeFirst): the
    // tab is the one sign, except on a pinned pane, whose tab stays where it was clicked.
    // Kept off the pane's edge and a little apart: rows ticked one under another stay pills, and
    // their rounded corners leave no notches against the pane (Ctrl+A on many rows)
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: Theme.spacingXXS
        anchors.bottomMargin: Theme.spacingXXS
        anchors.rightMargin: Theme.spacingS
        radius: line.face.bend
        // M3E's state layer: hover and press tint the row, and the tint fades rather than snaps
        color: line.ticked && !line.ListView.isCurrentItem ? Theme.withAlpha(line.accent, 0.1) : Theme.withAlpha(Theme.surfaceText, line.ListView.isCurrentItem || line.face.fxShapeFirst && !line.face.pinned ? 0 : press.pressed ? Theme.stateLayerPressed : hover.hovered ? Theme.stateLayerHover : 0)

        Behavior on color {
            Motion.Tint {
                duration: Theme.expressiveDurations.expressiveFastEffects
            }
        }
    }

    // A file on its way to a folder of the drive (store/PlaceStore.qml): a plain row, its ring
    // and how far it is, as any running action
    readonly property bool passing: model.passing === true && line.busy
    // A held drag rests on this folder: its ring fills, then it opens (ShelfFace.springAt)
    readonly property bool sprung: line.placed && line.face.springAt === line.at
    // An image wears the pane's shape, small, with its system's logo (ui/OsBadge.qml); round
    // inside the ring of a flash or a checksum running
    readonly property bool disc: model.kind === "iso" && !line.sprung && !line.transit && !(model.ttl > 0) && model.recent !== true

    // Already here: the row breathes once in its colour, in quickly, out slowly
    Rectangle {
        anchors.fill: parent
        anchors.margins: Theme.spacingXXS
        radius: line.face.bend
        visible: opacity > 0
        opacity: line.here ? 1 : 0
        color: Theme.withAlpha(line.accent, 0.2)

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveSlowEffects * (line.here ? 1 : 3)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    // Shift held alone on this file (ShelfFace.heldWarn): the foot says Del moves it to the Trash,
    // and the row it means is tinted in the error colour meanwhile. Over nothing, moving nothing.
    Rectangle {
        objectName: "warnWash"
        anchors.fill: parent
        anchors.margins: Theme.spacingXXS
        radius: line.face.bend
        visible: opacity > 0
        opacity: line.face.heldWarn && line.ListView.isCurrentItem ? 1 : 0
        color: Theme.withAlpha(Theme.error, 0.14)

        Behavior on opacity {
            Motion.Effect {}
        }
    }

    // Passing through: a dashed edge, as the drop zone wears (a place held, nothing kept); whole
    // once the file is up
    Shape {
        anchors.fill: parent
        visible: opacity > 0
        opacity: line.transit || line.cut ? 1 : 0
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            Motion.Effect {}
        }

        ShapePath {
            strokeColor: line.transit ? Theme.withAlpha(line.accent, line.sent ? 0.9 : 0.55) : Theme.outline
            strokeWidth: 1
            strokeStyle: line.sent ? ShapePath.SolidLine : ShapePath.DashLine
            dashPattern: [4, 3]
            dashOffset: line.march
            fillColor: line.transit ? Theme.withAlpha(line.accent, line.sent ? 0.14 : 0.04) : "transparent"

            PathRectangle {
                x: Theme.spacingXXS
                y: Theme.spacingXXS
                width: line.width - Theme.spacingXXS * 2
                height: line.height - Theme.spacingXXS * 2
                radius: line.face.bend
            }
        }
    }

    // The current row says so too: the pointer may be back on it before another row took its place
    HoverHandler {
        id: hover

        onHoveredChanged: {
            if (hovered)
                line.face.rest(line.at, point.scenePosition);
            line.hint(hovered);
        }
    }

    // rclone's own words for a send that failed (run/Cloud.qml's why), under the row's sentence
    readonly property string why: model.done !== "" && !model.ok ? model.why ?? "" : ""

    // A title cut short: its whole text in DMS's tooltip while the pointer rests on the row; a
    // failed send's reason too
    function hint(on) {
        if (on && (title.truncated || line.why !== "") && !line.editing) {
            tip.active = true;
            tip.item.schedule();
        } else {
            tip.item?.dismiss();
        }
    }

    Loader {
        id: tip

        active: false
        sourceComponent: DTooltipHost {
            readonly property bool idle: !shown && !presenting

            text: line.why !== "" ? [title.truncated ? title.text : "", model.done, line.why].filter(s => s !== "").join("\n") : title.text
            multiline: true
            target: title
            // Gone once its own close has ended, as DMS's StateLayer lets its tooltip go
            onIdleChanged: idle ? letGo.restart() : letGo.stop()
        }
    }

    Timer {
        id: letGo

        interval: Theme.shorterDuration
        onTriggered: tip.active = false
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
        // The row's lock as the press found it: Qt reads the target again right after
        // drag.onActiveChanged, where a drive file's fetch locks its row; null there crashed the shell
        property bool locked: false

        function unsweep() {
            if (!sweeping)
                return;
            sweeping = false;
            line.face.sweepEnd();
        }

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        drag.target: line.gone || sweeping || locked ? null : ghost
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
            locked = model.lock === true;
            // The row as it is first, alone should the drag start at once; then on its plate
            line.grabToImage(result => {
                line.shot = result;
                bare.source = result.url;
                lift.grabToImage(plated => line.shot = plated);
            });
            // The portal key must exist before the drag leaves the shell; the dwell that made
            // this row current usually started it already
            // A ticked row leaves with every ticked row: their files go to the portal together
            const many = line.placed && line.ticked ? line.face.daemon.places.tickedFiles() : [];
            if (!line.placed && line.ticked && line.face.daemon.picked.length > 1)
                line.face.daemon.prepareStack();
            // A place's ticked files, under the key grabFiles will look for (made-up ones have none)
            else if (many.length > 1 && !line.face.daemon.mock)
                line.face.daemon.prepareFiles(many);
            else if (!line.placed)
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
            if (mouse.modifiers & Qt.ControlModifier)
                line.face.tick(model);
            // A folder of a place opens at one click, as in a file manager
            else if (line.placed && model.folder && !line.editing) {
                if (Date.now() - line.face.enteredAt > Qt.styleHints.mouseDoubleClickInterval)
                    line.face.openRow(line.at);
            }
            else if (line.face.onShelf)
                line.face.select(line.at);
            else
                line.face.daemon.paste(line.face.items, line.at, ((mouse.modifiers & Qt.ShiftModifier) !== 0) !== line.face.daemon.copyFirst, true);
        }
        // Comes on the second press, which also starts its own drag if the pointer moves on
        onDoubleClicked: mouse => {
            if (!dragged && line.placed && !model.folder)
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
            const places = line.face.daemon.places;
            // Ticked rows on the drive only come down first, each ringed, and all leave with the
            // next drag. Offline they stay, and the files of this computer leave without them
            const coming = line.placed && line.ticked ? places.fetchTicked() : 0;
            if (coming > 0)
                return places.said(coming === 1 ? I18n.trFor("shelf", "Coming down from Proton: drag it again once it is here") : I18n.trFor("shelf", "Coming down from Proton (%1): drag them again once they are here").arg(coming));
            if (line.placed && line.ticked && places.offline && places.chosen(-1).some(i => places.online(places.rows.get(i))))
                places.said(I18n.trFor("shelf", "Files on Proton only stay there while it does not answer"));
            // A file or a folder that is on the drive only comes down first: its row wears the
            // ring, and leaves with the next drag
            if (line.placed && places.online(model))
                return places.fetch(line.at);
            // A ticked row carries every ticked row, as the bar's "Drag all" does; a place's, every
            // ticked file of this computer (those on the drive only came down above)
            if (!line.placed && line.ticked && line.face.daemon.picked.length > 1)
                return line.face.daemon.grabStack(line.shot?.url ?? "");
            const here = line.placed && line.ticked ? line.face.daemon.places.tickedFiles() : [];
            if (here.length > 1)
                return line.face.daemon.grabFiles(here, line.shot?.url ?? "");
            // shortcut: a made-up row has no file, so it leaves as its name; real rows carry their file.
            // grab() swaps in a history text's whole text, a copied picture's bytes, a dropped text's words
            line.face.daemon.grab(line.face.items, line.at, model.url !== "" ? {
                "text/uri-list": model.url
            } : {
                "text/plain": line.secret ? model.plain : model.title
            }, line.shot?.url ?? "");
        }
    }

    // A right click opens the row menu where the pointer is (a place's own, ShelfFace.placeMenuAt)
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: point => {
            const at = line.mapToItem(line.face, point.position.x, point.position.y);
            line.face.menuAt(line.at, at.x, at.y, false);
        }
    }

    onEditingChanged: {
        tip.item?.dismiss();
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

        // Built for an image only; it turns in when the row takes its own look back
        Loader {
            anchors.fill: parent
            active: model.kind === "iso"
            visible: scale > 0
            scale: line.disc ? 1 : 0
            rotation: line.disc ? 0 : -30

            Behavior on scale {
                Motion.Spatial {}
            }
            Behavior on rotation {
                Motion.Spatial {}
            }

            sourceComponent: OsBadge {
                objectName: "rowOs"
                size: lead.width
                color: line.accent
                glyph: Actions.glyph.iso
                shape: line.busy ? "circle" : Actions.shape.iso
                os: line.face.daemon.os?.of(model.path ?? "") ?? ""
                Component.onCompleted: line.face.daemon.os?.ask(model.path)
            }
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: model.kind === "color" || model.ttl > 0 || line.busy || line.sprung || line.sent ? width / 2 : Theme.cornerRadiusM
            color: line.disc ? "transparent" : line.sent ? line.accent : model.tint !== "" ? model.tint : Theme.withAlpha(line.accent, 0.16)

            Behavior on color {
                Motion.Tint {}
            }

            Behavior on radius {
                Motion.Spatial {}
            }

            Image {
                anchors.fill: parent
                // A vanished file is never read: its kind's icon stands in
                visible: model.src !== "" && !line.gone && line.small === "" && !line.transit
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
                visible: model.tint === "" && ((model.src === "" && line.small === "") || line.gone || line.transit) && !line.disc
                // Passing through: on its way up, then up there
                name: line.carried && !line.carried.cloud ? (line.sent ? "check" : line.carried.icon) : line.sent ? "cloud_done" : (line.transit || line.passing) && model.kind !== "folder" ? "cloud_upload" : line.sprung ? "folder_open" : model.recent === true ? "history" : line.code ? "code" : Actions.glyph[model.kind] ?? "draft"
                size: Theme.iconSizeMedium
                filled: line.sent || model.folder === true
                color: line.sent ? Theme.surface : line.accent
            }
        }
    }

    WavyRing {
        anchors.fill: lead
        anchors.margins: -Theme.spacingXXS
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

        readonly property bool wanted: line.ticked || hover.hovered || line.face.ticks.length > 0

        x: lead.x + lead.width - width / 2 - Theme.spacingXXS
        y: lead.y + lead.height - height / 2 - Theme.spacingXXS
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
            onClicked: line.face.tick(model)
        }
    }

    // Already on a cloud account: a small cloud on the corner the stack's check leaves free. It
    // lands as a send ends (a quarter turn, a little overshoot, one ring going out) and is simply
    // there on a row built with it. A row passing through says it with its whole leading visual.
    // A place's row whose file is on the shelf (daemon.shelfPaths) wears a tonal check there, which
    // lands the same way when the file is kept (Ctrl+S, the menu)
    Item {
        id: sky

        readonly property bool kept: line.placed && (model.path ?? "") !== "" && line.face.daemon.shelfPaths[model.path] === true
        readonly property bool on: kept || line.onCloud !== "" && !line.busy && !line.gone && !line.transit
        property bool built: false

        objectName: "sky"
        x: lead.x + lead.width - width / 2 - 3
        y: lead.y - height / 2 + 3
        width: 18
        height: width
        visible: tag.scale > 0
        onOnChanged: {
            if (on && built && line.face.moving)
                ring.restart();
        }
        Component.onCompleted: built = true

        Rectangle {
            id: halo

            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: Theme.outlineWidth
            border.color: Theme.primary
            opacity: 0
        }

        ParallelAnimation {
            id: ring

            NumberAnimation {
                target: halo
                property: "scale"
                from: 1
                to: 2.6
                duration: Theme.expressiveDurations.expressiveSlowEffects * 1.5
                easing.type: Theme.standardEasing
            }
            NumberAnimation {
                target: halo
                property: "opacity"
                from: 0.9
                to: 0
                duration: Theme.expressiveDurations.expressiveSlowEffects * 1.5
            }
        }

        Rectangle {
            id: tag

            anchors.fill: parent
            radius: width / 2
            color: sky.kept ? Theme.secondaryContainer : Theme.surfaceContainerHighest
            border.width: Theme.outlineWidth
            border.color: Theme.withAlpha(sky.kept ? Theme.primary : Theme.outline, 0.5)
            scale: sky.on ? 1 : 0
            rotation: sky.on ? 0 : -90

            Behavior on scale {
                Motion.Spatial {}
            }
            Behavior on rotation {
                Motion.Spatial {}
            }

            DIcon {
                anchors.centerIn: parent
                name: sky.kept ? "check" : "cloud_done"
                filled: true
                weight: sky.kept ? 700 : 400
                size: parent.width - 5
                color: Theme.primary
            }
        }
    }

    Column {
        anchors.left: lead.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: lang.left
        anchors.rightMargin: Theme.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        visible: !line.editing
        spacing: Theme.spacingXXS

        StyledText {
            id: title

            width: parent.width
            // A line break or a tab in a file's name shows as ⏎ or a space: its whole name stays on the line
            text: line.secret && !model.revealed ? Actions.mask(model.plain, model.kind) : line.secret ? model.plain : line.label !== "" ? line.label : Actions.files.includes(model.kind) ? String(model.title ?? "").replace(/\r\n?|\n/g, "⏎").replace(/\t/g, " ") : model.title
            isMonospace: line.label === "" && (Actions.mono.includes(model.kind) || line.code)
            wrapMode: Text.NoWrap
            // A copied snippet's preview holds line breaks: only its first line, or it spills over the rows below
            maximumLineCount: 1
            // A file's version and extension sit at its end ("Fedora-…-x86_64-45.iso"): keep both ends
            elide: line.label === "" && !line.secret && Actions.files.includes(model.kind) ? Text.ElideMiddle : Text.ElideRight
            font.pixelSize: Theme.fontSizeMedium
            // Passing through: lighter than a row that stays
            color: line.dim ? Theme.onSurface_38 : line.transit ? Theme.surfaceVariantText : Theme.surfaceText

            Behavior on color {
                Motion.Tint {}
            }
        }

        StyledText {
            width: parent.width
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            // Empty (a folder has no subtitle): it takes no room, so the title sits in the middle
            visible: text !== ""
            objectName: "status"
            text: line.copiedNow ? I18n.trFor("shelf", "Copied") : line.cut ? I18n.trFor("shelf", "Cut · waits for a paste") : line.carried && !line.busy && model.done === "" ? I18n.trFor("shelf", "Moving to %1").arg(line.carried.name) : line.here && !line.busy ? I18n.trFor("shelf", "Already on the shelf") : line.busy ? line.face.progressText(model.op, model.progress) : model.done !== "" ? model.done : model.ttl > 0 ? I18n.trFor("shelf", "Erased in %1").arg(Actions.countdown(model.left)) + line.from : line.gone ? I18n.trFor("shelf", "File not found") : line.expiring > 0 ? I18n.trFor("shelf", "expires in %1 h").arg(line.expiring) : line.label !== "" && model.title !== "" ? model.title.trim().split("\n")[0] : line.face.remote ? line.status() : line.onCloud !== "" ? [model.sub, line.onCloud].filter(s => s !== "").join(" · ") : model.sub
            color: line.copiedNow ? Theme.primary : line.busy || line.dim || line.here || line.carried ? line.accent : model.done !== "" ? (model.ok ? Theme.success : line.stopped ? Theme.surfaceVariantText : Theme.error) : model.tone === "warn" ? Theme.warning : line.soon ? Theme.primary : Theme.surfaceVariantText

            // "Already on the shelf" comes in, it does not blink in
            NumberAnimation on opacity {
                id: told

                running: false
                from: 0
                to: 1
                duration: Theme.expressiveDurations.expressiveEffects
            }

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

    // A copied text in a language that is not one of the user's (core/Lang.js tagged it): its
    // code, so the eye finds what the pane can translate. Never on a secret, a held row or a
    // shelf file. The settings are read here, not when the row was tagged: changing "My
    // language" shows or hides the chips with no new fetch.
    Chip {
        id: lang

        readonly property string code: !line.face.onShelf && !line.face.browsing && !line.secret && (model.id ?? -1) >= 0 ? model.lang ?? "" : ""
        readonly property var translator: line.face.daemon.translator

        objectName: "lang"
        anchors.right: tail.left
        anchors.rightMargin: visible ? Theme.spacingXS : 0
        anchors.verticalCenter: parent.verticalCenter
        visible: code !== "" && translator.on && !translator.mine(code) && !line.editing && !seal.landed
        width: visible ? implicitChip : 0
        readonly property real implicitChip: Theme.fontSizeSmall * 2 + Theme.spacingXS + pad
        pad: Theme.spacingS
        word: code.toUpperCase()
        tone: line.ListView.isCurrentItem ? line.accent : Theme.surfaceVariantText

        Behavior on tone {
            Motion.Tint {}
        }
    }

    // A place's row: a folder leads further, a cloud file already downloaded says so, one changed
    // here asks for a look
    DIcon {
        id: tail

        readonly property string glyph: !line.placed || seal.landed || line.busy ? "" : model.folder === true ? "chevron_right" : model.cloud === "changed" ? "sync_problem" : model.cloud === "local" ? "offline_pin" : ""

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

        // A row passing through says it is up with its leading visual
        readonly property bool landed: model.done !== "" && !line.sent

        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        width: landed ? 24 : 0
        height: 24
        shape: model.ok ? "cookie9" : "burst"
        color: model.ok ? Theme.success : line.stopped ? Theme.surfaceVariantText : Theme.error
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
            name: model.ok ? "check" : line.stopped ? "block" : "close"
            size: Theme.fontSizeLarge
            weight: 700
            color: Theme.surface
        }
    }
}
