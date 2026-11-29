import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions

// One row of the face's list, the delegate of both tabs: its leading visual, title
// and status line, and the check that lands when an action ends. A click pastes; a
// drag hands the row to the daemon, which carries it (never Drag.* here: the row
// can be unloaded before the drag ends).
Item {
    id: line

    required property var face
    required property var model
    required property int index

    // Named here: nested views have a "model" and an "index" of their own
    readonly property var entry: model
    readonly property int at: index
    // The clipboard's backend already searched its rows
    readonly property bool shown: line.face.remote || line.face.search.text === "" || model.title.toLowerCase().includes(line.face.search.text.toLowerCase())
    readonly property bool secret: model.kind === "secret" || model.kind === "otp"
    readonly property bool busy: model.op !== ""
    readonly property color accent: line.face.accentOf(model)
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

    // The current row has no background of its own: the shared surface draws it
    Rectangle {
        anchors.fill: parent
        radius: line.face.bend
        color: Theme.withAlpha(Theme.surfaceText, hover.hovered && !line.ListView.isCurrentItem ? 0.04 : 0)
    }

    HoverHandler {
        id: hover

        onHoveredChanged: {
            if (!hovered || line.ListView.isCurrentItem)
                return;
            line.face.rest(line.at);
        }
    }

    // A click pastes; a drag takes the row out of the shelf, to a tile or to another app.
    // The daemon carries the drag: this row can be unloaded before the drag ends.
    MouseArea {
        id: press

        // This press became a drag: its release must leave the portal job alone
        property bool dragged: false

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        drag.target: ghost
        onPressed: {
            dragged = false;
            line.grabToImage(result => line.shot = result);
            // The portal key must exist before the drag leaves the shell; the dwell that made
            // this row current usually started it already
            line.face.daemon.prepare(line.face.items, line.at);
        }
        onReleased: {
            if (!dragged)
                line.face.daemon.unprepare();
        }
        onClicked: mouse => line.face.daemon.paste(line.face.items, line.at, (mouse.modifiers & Qt.ShiftModifier) !== 0)
        drag.onActiveChanged: {
            // The ghost went where the pointer did: back to the row, so the next drag starts from it
            if (!press.drag.active) {
                ghost.x = 0;
                ghost.y = 0;
                return;
            }
            press.dragged = true;
            // shortcut: a made-up row has no file, so it leaves as its name; real rows carry their file
            line.face.daemon.grab(line.face.items, line.at, model.url !== "" ? {
                "text/uri-list": model.url
            } : {
                "text/plain": line.secret ? model.plain : model.title
            }, line.shot?.url ?? "");
        }
    }

    Component.onCompleted: {
        if (line.face.remote && model.kind === "image" && model.src === "") {
            thumb = model.id;
            line.face.daemon.feed.request(thumb);
        }
    }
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
        strokeWidth: 3
        value: model.ttl > 0 ? model.left / model.ttl : -1
        ringColor: value < 0.2 ? Theme.error : line.accent

        ClippingRectangle {
            anchors.fill: parent
            radius: model.kind === "color" || model.ttl > 0 || line.busy ? width / 2 : Theme.cornerRadiusM
            color: model.tint !== "" ? model.tint : Theme.withAlpha(line.accent, 0.16)

            Behavior on radius {
                Motion.Spatial {}
            }

            Image {
                anchors.fill: parent
                visible: model.src !== ""
                source: model.src
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            DIcon {
                anchors.centerIn: parent
                visible: model.tint === "" && model.src === ""
                name: Actions.glyph[model.kind] ?? "draft"
                size: Theme.iconSize - 4
                color: line.accent
            }
        }
    }

    DCircularWavyProgress {
        anchors.fill: lead
        anchors.margins: -2
        visible: line.busy
        progress: model.progress
        color: line.accent
    }

    Column {
        anchors.left: lead.right
        anchors.leftMargin: Theme.spacingM
        anchors.right: seal.left
        anchors.rightMargin: Theme.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        StyledText {
            width: parent.width
            text: line.secret && !model.revealed ? Actions.mask(model.plain, model.kind) : line.secret ? model.plain : model.title
            isMonospace: Actions.mono.includes(model.kind)
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.surfaceText
        }

        StyledText {
            width: parent.width
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            text: line.busy ? model.op + "  ·  " + Math.round(model.progress * 100) + " %" : model.done !== "" ? model.done : model.ttl > 0 ? I18n.trFor("shelf", "Erased in %1").arg(Actions.countdown(model.left)) : line.face.remote ? line.status() : model.sub
            color: line.busy ? line.accent : model.done === "" ? Theme.surfaceVariantText : model.ok ? Theme.success : Theme.error
        }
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
