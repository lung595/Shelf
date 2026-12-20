import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Columns.js" as Rules
import "../core/Files.js" as Files
import "../core/Parse.js" as Parse

// One column of a folder's wide preview (ui/Columns.qml): the folder's entries, each with its
// glyph or its picture, its name and its size, the chosen one on a tonal pill that glides from
// row to row. A folder still being read says so after a moment; an empty one, one that may not
// be read and one that went each say it in one line. Only the rows on view are built. An entry
// is dragged into another app (dragged: the daemon carries the drag, never Drag.* here; under the
// pointer it is drawn as a shelf row, `carried`) and has its menu on a right click (menu). One whose file is on the shelf wears a small tonal check on
// its glyph's corner, as a place's row does (kept). F2 opens a field on the chosen entry's name (naming).
Item {
    id: column

    required property var face
    // The folder's name, said while it is read, and its path on this computer ("" on the
    // drive): a picture there is its own thumbnail
    property string name: ""
    property string dir: ""
    // { total, entries } or { error, gone }; null while it is read
    property var listing: null
    // A place showing its hidden files (Ctrl+H) lists them here too
    property bool hidden: false
    // The entry chosen, -1 for none
    property int chosen: -1
    // How far a file's preview is open beside it, 0 to 1 (ui/Columns.qml opening): the sizes
    // fade with it, and fold away once it rests (snug), so the names keep the room. The glyphs'
    // gutter stays as it is: a picture would sit glued to its name, and the glyphs would step
    // aside as a file opens
    property real tight: 0
    // That preview has come to rest open: the sizes give their room to the names. Only then, so
    // the rows are laid out once and not at each frame of the way (ui/Columns.qml snug)
    property bool snug: false
    // How much of the column's width shows while a window cuts it on that way: the chosen
    // entry's pill ends there, round
    property real seen: width
    // Whether an entry's file is on the shelf (ui/Columns.qml reads the daemon's shelfPaths)
    property var kept: e => false
    // F2 is renaming the chosen entry: its name is a field (ShelfFace.finishRename takes it)
    property bool naming: false
    // How far a drive entry coming down is, 0 to 1; undefined for none (PlaceStore coming)
    property var pull: e => undefined
    readonly property real squeeze: Math.max(0, Math.min(1, tight))
    readonly property var rows: Rules.rows(listing, hidden)
    readonly property real rowHeight: Theme.buttonHeightS + Theme.spacingXS
    // What PgUp and PgDn move by
    readonly property int page: Math.max(1, Math.floor(view.height / rowHeight) - 1)
    // What it says in place of rows: [glyph, words], null when it has rows to show
    readonly property var said: listing === null ? (slow ? ["hourglass_empty", I18n.trFor("shelf", "Reading %1…").arg(name)] : ["", ""]) : listing.gone ? ["folder_off", I18n.trFor("shelf", "This folder is no longer there")] : listing.error !== undefined ? ["lock", listing.error] : rows.length === 0 ? ["folder_open", I18n.trFor("shelf", "Nothing inside")] : null
    // A folder of this computer is read in a few milliseconds: nothing flashes for it
    property bool slow: false

    signal picked(int index)
    signal opened(int index)
    // A press that may become a drag, the drag itself (picture: the entry as it looked), a press
    // let go without one; a right click at x, y in the face
    signal pressing(int index)
    signal dragged(int index, string picture)
    signal letGo()
    signal menu(int index, real x, real y)

    // Where an entry is drawn, in the face; an empty rect when it is not built
    function rectOf(index) {
        const row = view.itemAtIndex(index);
        return row ? row.mapToItem(column.face, 0, 0, row.width, row.height) : Qt.rect(0, 0, 0, 0);
    }

    // Where an entry's glyph is drawn, in the face: a kept file's icon leaves from there
    function markOf(index) {
        return view.itemAtIndex(index)?.markRect() ?? Qt.rect(0, 0, 0, 0);
    }

    // Kept again while on the shelf already: its check says so with one more ring
    function nod(index) {
        view.itemAtIndex(index)?.nod();
    }

    // The chosen entry is on view: when the choice moves, and when the rows come (a column
    // built again on the way back up is already on the folder left). Its neighbours are too,
    // so it never sits on the dimmed row of an edge (EdgeFade below) while more lies past it
    function reveal() {
        if (chosen < 0)
            return;
        view.positionViewAtIndex(Math.max(0, chosen - 1), ListView.Contain);
        if (chosen >= view.count - 1)
            view.positionViewAtEnd();
        else
            view.positionViewAtIndex(chosen + 1, ListView.Contain);
    }

    onChosenChanged: reveal()
    onListingChanged: {
        slow = false;
        if (listing === null)
            patience.restart();
    }

    Timer {
        id: patience

        interval: 150
        running: true
        onTriggered: column.slow = column.listing === null
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - Theme.spacingL * 2
        visible: column.said !== null
        spacing: Theme.spacingS

        DIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: name !== ""
            name: column.said?.[0] ?? ""
            size: Theme.iconSize + Theme.spacingS
            color: Theme.surfaceVariantText
        }

        StyledText {
            objectName: "columnSaid"
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: column.said?.[1] ?? ""
            color: Theme.surfaceVariantText
        }
    }

    // What a dragged entry carries under the pointer: drawn as a row of the shelf draws itself
    // (ui/Row.qml: its icon on its tinted tile, its name, its format and size), not as the column's
    // line with its size a whole column away, so a file leaves the same from everywhere. Never
    // seen here (a grab takes it whatever its opacity), filled at the press
    Item {
        id: carried

        property var of: null
        readonly property string kind: !of ? "" : of.folder ? "folder" : Actions.kindOf(of.name)
        readonly property color accent: column.face.accentOf({
            "kind": kind
        })

        function take(entry, then) {
            of = entry;
            grabToImage(then);
        }

        objectName: "columnCarried"
        opacity: 0
        width: Math.min(column.width, Theme.buttonHeightS * 8)
        height: column.face.rowHeight

        // The plate a carried row stands on (ui/Row.qml's lift), so its words read over any window
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: Theme.spacingXXS
            anchors.bottomMargin: Theme.spacingXXS
            radius: column.face.bend
            color: Theme.surfaceContainerHigh
            border.width: Theme.outlineWidth
            border.color: Theme.outlineHeavy
        }

        ClippingRectangle {
            id: tile

            x: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.buttonHeightS
            height: width
            radius: Theme.cornerRadiusM
            color: Theme.withAlpha(carried.accent, 0.16)

            DIcon {
                anchors.centerIn: parent
                visible: shot.status !== Image.Ready
                name: Actions.glyph[carried.kind] ?? "draft"
                filled: carried.kind === "folder"
                size: Theme.iconSizeMedium
                color: carried.accent
            }

            // The entry's own thumbnail, as its line loaded it: there at once
            Image {
                id: shot

                anchors.fill: parent
                source: carried.kind === "image" && column.dir !== "" ? Rules.row(carried.of, column.dir, "").url : ""
                sourceSize: Qt.size((Theme.iconSize + Theme.spacingXS) * 2, (Theme.iconSize + Theme.spacingXS) * 2)
                fillMode: Image.PreserveAspectCrop
            }
        }

        Column {
            anchors.left: tile.right
            anchors.leftMargin: Theme.spacingM
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS

            StyledText {
                width: parent.width
                text: (carried.of?.name ?? "").replace(/[\n\r\t]/g, " ")
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
            }

            StyledText {
                width: parent.width
                visible: text !== ""
                text: !carried.of || carried.of.folder ? "" : Actions.fileLine(carried.kind, carried.of.name, carried.of.size ?? 0)
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }

    EdgeFade {
        id: edges

        target: view
        // A whole row, and no blur: the row at an edge with more past it shows dimmed and still
        // reads, where a blurred name is a smear
        length: column.rowHeight
        blurred: false
    }

    // The wheel leaves the list anywhere (DListView moves it by pixels): once it rests, it
    // comes to a whole row, so no half row waits under the faded edge
    Timer {
        id: rest

        interval: 120
        onTriggered: {
            if (view.moving || view.dragging)
                return;
            const most = Math.max(0, view.contentHeight - view.height);
            const to = view.originY + Math.min(most, Math.round((view.contentY - view.originY) / column.rowHeight) * column.rowHeight);
            if (Math.abs(to - view.contentY) < 0.5)
                return;
            settle.to = to;
            if (column.face.moving)
                settle.restart();
            else
                view.contentY = to;
        }
    }

    NumberAnimation {
        id: settle

        target: view
        property: "contentY"
        duration: Theme.expressiveDurations.expressiveFastEffects
        easing.type: Theme.standardEasing
    }

    DListView {
        id: view

        // Its edges melt into the card when it scrolls (ui/EdgeFade.qml)
        fadeEdges: false

        // As tall as whole rows: with the snap, the first and the last row on view are whole
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.floor(parent.height / column.rowHeight) * column.rowHeight
        visible: column.said === null
        clip: true
        snapMode: ListView.SnapToItem
        onContentYChanged: rest.restart()
        model: column.rows
        currentIndex: column.chosen
        highlightFollowsCurrentItem: false
        onCountChanged: column.reveal()

        // The chosen entry's pill, under the rows: it glides to the next one, the echo of the
        // list's own tab; it comes in with a small swell
        Rectangle {
            parent: view.contentItem
            z: -1
            y: Math.max(0, column.chosen) * column.rowHeight
            width: Math.min(view.width, column.seen)
            height: column.rowHeight
            radius: Theme.cornerRadiusM
            color: Theme.selectedContainer
            opacity: column.chosen >= 0 ? 1 : 0
            scale: column.chosen >= 0 ? 1 : 0.94

            Behavior on y {
                enabled: column.face.moving && column.chosen >= 0

                Motion.Spatial {}
            }
            Behavior on scale {
                enabled: column.face.moving

                Motion.Spatial {}
            }
            Behavior on opacity {
                enabled: column.face.moving

                Motion.Effect {}
            }
        }

        delegate: Item {
            id: entry

            required property var modelData
            required property int index
            readonly property string kind: modelData.folder ? "folder" : Actions.kindOf(modelData.name)
            // A picture of this computer is its own thumbnail
            readonly property bool pictured: kind === "image" && column.dir !== ""
            readonly property bool kept: column.kept(modelData)
            readonly property bool chosen: index === column.chosen
            readonly property bool editing: column.naming && chosen
            readonly property var pulled: column.pull(modelData)
            // Built with its check: only one that comes later lands
            property bool built: false

            function markRect() {
                return mark.mapToItem(column.face, 0, 0, mark.width, mark.height);
            }

            function nod() {
                if (kept && column.face.moving)
                    ring.restart();
            }

            objectName: "columnRow"
            onKeptChanged: {
                if (kept && built && column.face.moving)
                    ring.restart();
            }
            Component.onCompleted: built = true
            width: ListView.view.width
            height: column.rowHeight
            // A folder that may not be read: it cannot be entered
            opacity: modelData.denied ? 0.4 : 1

            Rectangle {
                anchors.fill: parent
                radius: Theme.cornerRadiusM
                color: Theme.withAlpha(Theme.surfaceText, over.hovered && entry.index !== column.chosen ? Theme.stateLayerHover : 0)
            }

            ClippingRectangle {
                id: mark

                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.iconSize + Theme.spacingXS
                height: width
                radius: Theme.cornerRadiusS
                color: entry.pictured ? Theme.withAlpha(Theme.surfaceText, 0.08) : "transparent"

                DIcon {
                    anchors.centerIn: parent
                    visible: !thumb.visible
                    name: Actions.glyph[entry.kind] ?? "draft"
                    filled: entry.modelData.folder === true
                    size: Theme.iconSizeMedium
                    color: column.face.accent
                }

                Image {
                    id: thumb

                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: entry.pictured ? Rules.row(entry.modelData, column.dir, "").url : ""
                    asynchronous: true
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                }
            }

            // Coming down from the drive: a place's row's ring (ui/Row.qml), around the glyph
            WavyRing {
                objectName: "columnRing"
                anchors.fill: mark
                anchors.margins: -Theme.spacingXXS
                visible: entry.pulled !== undefined
                progress: entry.pulled ?? 0
                color: column.face.accent
            }

            // On the shelf: the check of a place's row (ui/Row.qml), smaller, on the glyph's corner.
            // It lands with a quarter turn and one ring going out
            Item {
                objectName: "columnKept"
                x: mark.x + mark.width - width / 2 - 2
                y: mark.y - height / 2 + 2
                width: Math.round(Theme.iconSize * 0.6)
                height: width
                visible: tag.scale > 0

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
                    color: Theme.secondaryContainer
                    border.width: Theme.outlineWidth
                    border.color: Theme.withAlpha(Theme.primary, 0.5)
                    scale: entry.kept ? 1 : 0
                    rotation: entry.kept ? 0 : -90

                    Behavior on scale {
                        enabled: column.face.moving

                        Motion.Spatial {}
                    }
                    Behavior on rotation {
                        enabled: column.face.moving

                        Motion.Spatial {}
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: "check"
                        weight: 700
                        size: parent.width - 4
                        color: Theme.primary
                    }
                }
            }

            // A name may hold a newline: one line here all the same. One too long for the column
            // is cut in its middle, with "…": its extension stays, so a track still reads as
            // one beside its neighbours
            StyledText {
                objectName: "columnLabel"
                visible: !entry.editing
                anchors.left: mark.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: tail.left
                anchors.rightMargin: entry.modelData.folder || !column.snug ? Theme.spacingS : 0
                anchors.verticalCenter: parent.verticalCenter
                text: entry.modelData.name.replace(/[\n\r\t]/g, " ")
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSizeMedium
                font.weight: entry.chosen ? Theme.fontWeightMedium : Theme.fontWeight
                color: entry.chosen ? Theme.onSelectedContainer : Theme.surfaceText
            }

            // A file's size, or the arrow that says a folder opens to the right
            Item {
                id: tail

                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                visible: !entry.editing
                width: entry.modelData.folder ? into.width : column.snug ? 0 : weight.implicitWidth
                height: parent.height
                clip: true
                // A folder's arrow stays on the edge that shows while a window cuts the column
                transform: Translate {
                    x: entry.modelData.folder ? Math.min(0, column.seen - column.width) : 0
                }

                DIcon {
                    id: into

                    anchors.verticalCenter: parent.verticalCenter
                    visible: entry.modelData.folder === true
                    name: "chevron_right"
                    size: Theme.iconSizeMedium
                    color: Theme.surfaceVariantText
                }

                StyledText {
                    id: weight

                    anchors.verticalCenter: parent.verticalCenter
                    visible: !entry.modelData.folder && opacity > 0
                    opacity: 1 - column.squeeze
                    text: Parse.size(entry.modelData.size ?? 0)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            HoverHandler {
                id: over
            }

            // Moved by the press area only, so it sees the drag start
            Item {
                id: ghost
            }

            MouseArea {
                id: press

                // This press became a drag: its release leaves the portal job alone
                property bool dragged: false
                // The entry's picture as a shelf row (carried), grabbed on press, for the drag to carry
                property var shot: null

                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // Set at the press, never inside drag.onActiveChanged: Qt reads it again right after
                drag.target: pressedButtons & Qt.LeftButton ? ghost : null
                onPressed: mouse => {
                    dragged = false;
                    if (mouse.button !== Qt.LeftButton)
                        return;
                    carried.take(entry.modelData, result => press.shot = result);
                    column.pressing(entry.index);
                }
                onReleased: mouse => {
                    if (!dragged && mouse.button === Qt.LeftButton)
                        column.letGo();
                }
                onClicked: mouse => {
                    if (dragged)
                        return;
                    if (mouse.button === Qt.RightButton) {
                        const at = mapToItem(column.face, mouse.x, mouse.y);
                        column.menu(entry.index, at.x, at.y);
                    } else
                        column.picked(entry.index);
                }
                onDoubleClicked: mouse => {
                    if (!dragged && mouse.button === Qt.LeftButton)
                        column.opened(entry.index);
                }
                drag.onActiveChanged: {
                    // The ghost went where the pointer did: back to the entry for the next drag
                    if (!drag.active) {
                        ghost.x = 0;
                        ghost.y = 0;
                        return;
                    }
                    dragged = true;
                    column.dragged(entry.index, shot?.url ?? "");
                }
            }

            // Over the press area, so a click inside it places the caret. Enter renames, Esc keeps
            // the name; both stay here, or the face would take them (Esc closes the preview).
            // Built only while it shows: a field in every entry would weigh on a long folder's scroll
            Loader {
                anchors.left: mark.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                active: entry.editing
                // A file's name, its extension left out of the selection, as a shelf row's (ui/Row.qml)
                onLoaded: {
                    item.text = entry.modelData.name;
                    item.forceActiveFocus();
                    item.select(0, Files.stem(entry.modelData.name, entry.modelData.folder === true));
                }

                sourceComponent: DTextField {
                    id: namer

                    objectName: "columnNamer"
                    fieldHeight: Theme.buttonHeightS
                    // The keyboard went elsewhere, a click on another entry: nothing is renamed
                    onInputFocusedChanged: {
                        if (!inputFocused && entry.editing)
                            column.face.finishRename(null);
                    }
                    Keys.onPressed: event => {
                        const k = event.key;
                        if (k === Qt.Key_Escape)
                            column.face.finishRename(null);
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                            column.face.finishRename(namer.text);
                        else if (![Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab, Qt.Key_Backtab].includes(k))
                            return;
                        event.accepted = true;
                    }
                }
            }
        }

        // Past what is listed (core/Files.js cap): how many are not on view
        footer: StyledText {
            readonly property int beyond: Rules.count(column.listing, column.hidden) - column.rows.length

            objectName: "columnMore"
            width: view.width
            height: beyond > 0 ? column.rowHeight : 0
            visible: beyond > 0
            leftPadding: Theme.spacingS
            verticalAlignment: Text.AlignVCenter
            text: I18n.trFor("shelf", "%1 more").arg(beyond)
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
