import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "../core/Drive.js" as Drive
import "../core/Format.js" as Format
import "../core/Places.js" as Rules

// The places of the Shelf tab, always there under the header: Recents, Downloads, Screenshots,
// Proton Drive, and a USB drive or a phone while one is there. A tile is its icon in a round
// badge (a ring for the drive's quota or a transfer, the last capture for Screenshots), its name
// and one line of detail. A row too narrow for every name reduces the least telling tiles to
// their badge; the tile under the pointer or the keys opens again, taking its room from the
// others (core/Places.js, layout). A click opens the place in the face (ShelfFace.openPlace);
// a right click on the drive's tile, or the Menu key on it, opens its menu: Open, Format…, Eject.
// While something is dragged, the drop pane (ui/DropPane.qml) takes the pane's place and the
// places a drop can go to become slim chips; the drive's is the drop pane's Share itself.
// While the drive is formatted its tile shows the step on a wave bar: it neither opens nor
// ejects then, a click shows the format's sheet again.
Item {
    id: strip

    required property var face
    readonly property var source: strip.face.daemon.places
    readonly property var all: source.tiles
    readonly property var formatter: strip.face.daemon.formatter
    // A file is dragged: only the places it can be dropped on, as chips (a text has no file
    // to copy or send: no chip for it). The drive is not among them: the Cloud tile is its entry.
    readonly property bool rail: strip.face.dropHot && Rules.carries(strip.face.daemon.dragKind)
    readonly property bool shown: strip.face.onShelf && source.ready && !strip.face.browsing
    // The tile under the pointer, and the one the keys are on (face.tileFocus); -1 for none
    property int hovered: -1
    readonly property int open: strip.face.tileFocus >= 0 ? strip.face.tileFocus : hovered
    // The tile on its way to or from the header (ShelfFace's hop), and how much of it shows
    // here meanwhile: the hop fades into it as it lands
    property int away: -1
    property real awayShown: 0
    // The chip under the dragged pointer
    readonly property point at: mapFromItem(strip.face, strip.face.dragPos.x, strip.face.dragPos.y)
    readonly property int hot: {
        if (!rail || !shown)
            return -1;
        // A row still opening holds nothing
        return height < 20 || at.y < 0 || at.y >= height ? -1 : Rules.hit(at.x, plan.widths, gap);
    }
    // What a drop on the aimed chip does, for the landing label
    readonly property string aim: hot < 0 ? "" : (all[hot].id === "phone" ? I18n.trFor("shelf", "Send to %1") : I18n.trFor("shelf", "Copy to %1")).arg(strip.name(all[hot]))

    readonly property real gap: Theme.spacingXS
    readonly property real badge: Theme.buttonHeightS - Theme.spacingXS
    readonly property real pad: (Theme.buttonHeightM - badge) / 2
    // Each tile's width with its name whole; a detail that must not be cut ("12 / 200 GB") counts too
    readonly property var needs: all.map(t => pad + badge + Theme.spacingS + Math.max(names.advanceWidth(strip.name(t)), t.firm ? details.advanceWidth(strip.detail(t)) : 0) + Theme.spacingM + (t.eject ? Theme.buttonHeightXS : 0))
    readonly property var plan: {
        if (rail) {
            // Each chip its icon and its name, and an even share of what room is left; even
            // shares alone when the names do not all fit
            const chips = all.map(t => t.drop ? Theme.iconSize + Theme.spacingS * 3 + names.advanceWidth(strip.name(t)) : 0);
            const n = all.filter(t => t.drop).length;
            const spare = (width - gap * (n - 1) - chips.reduce((sum, w) => sum + w, 0)) / Math.max(1, n);
            return {
                "widths": all.map((t, i) => !t.drop ? 0 : spare >= 0 ? chips[i] + spare : (width - gap * (n - 1)) / n),
                "shown": all.map(t => t.drop)
            };
        }
        return Rules.layout(needs, Theme.buttonHeightM, all.map(t => t.rank), width, gap, open, wants);
    }
    // What more each tile would take to show its detail whole (a file's name in Recents)
    readonly property var wants: all.map((t, i) => Math.max(0, pad + badge + Theme.spacingS + details.advanceWidth(strip.detail(t)) + Theme.spacingM - needs[i]))
    // Where each tile starts: a tile that left the row (no width) leaves no gap behind
    readonly property var lefts: {
        let x = 0;
        return plan.widths.map(w => {
            const left = x;
            x += w > 0 ? w + gap : 0;
            return left;
        });
    }
    // The tiles unfold only after the first layout: the row is there, whole, when the panel opens
    property bool live: false
    readonly property alias menu: menu

    // The menu of tile i, at x, y in the row (under the tile from the keys, or for a click on a
    // drive with nothing to open): only the drive has one. true when it opened.
    function menuAt(i, x, y, keyboard) {
        if (all[i]?.id !== "usb")
            return false;
        if (strip.formatter.working) {
            strip.face.daemon.formatAsk();
            return true;
        }
        const where = strip.face.surface();
        const at = mapToItem(strip.face, keyboard ? lefts[i] : x, keyboard ? height : y);
        menu.transientSurfaceTracker = where?.tracker ?? null;
        menu.open(where?.screen ?? null, (where?.x ?? 0) + at.x + Theme.spacingXS, (where?.y ?? 0) + at.y + Theme.spacingXS, keyboard === true);
        return true;
    }

    function name(tile) {
        return tile.named ? tile.label : I18n.trFor("shelf", tile.label);
    }

    // A detail is [template, arg...]: "%1" alone is a file's or a device's own word
    function detail(tile) {
        const d = tile.detail;
        if (!d)
            return "";
        let said = d[0] === "%1" ? "%1" : I18n.trFor("shelf", d[0]);
        for (let i = 1; i < d.length; i++)
            said = said.arg(d[i]);
        return said;
    }

    // Tile i at rest, whatever the row shows now: where the face's hop leaves from and lands
    function restOf(i) {
        const rest = Rules.layout(needs, Theme.buttonHeightM, all.map(t => t.rank), width, gap, -1, wants).widths;
        return {
            "x": Rules.leftOf(i, rest, gap),
            "width": rest[i] ?? 0
        };
    }

    // The wide preview (Space) takes its room meanwhile. `room` is its height once folded or
    // unfolded: the face lays its body out under that at once, its height only moves the row
    readonly property real room: !shown || strip.face.previewing ? 0 : rail ? Theme.buttonHeightS : Theme.buttonHeightM

    height: room
    visible: height > 0
    opacity: shown && !strip.face.previewing ? 1 : 0
    clip: true
    Component.onCompleted: {
        Qt.callLater(() => strip.live = true);
        if (shown)
            source.glance();
    }
    // What the tiles say is read each time the row shows (the panel opens, a place closes)
    onShownChanged: {
        hovered = -1;
        menu.hide();
        if (shown)
            source.glance();
    }

    // The pointer rests on the drive's tile: its root is read now, so that the click finds it there
    Timer {
        interval: 250
        running: strip.shown && strip.all[strip.hovered]?.id === "proton"
        onTriggered: strip.source.warm(Drive.fresh)
    }

    Behavior on height {
        enabled: strip.live

        Motion.Spatial {}
    }
    Behavior on opacity {
        enabled: strip.live

        Motion.Effect {}
    }

    StyledText {
        id: nameProbe

        visible: false
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
    }
    FontMetrics {
        id: names

        font: nameProbe.font
    }
    StyledText {
        id: detailProbe

        visible: false
        font.pixelSize: Theme.fontSizeSmall
    }
    FontMetrics {
        id: details

        font: detailProbe.font
    }

    Repeater {
        model: strip.all

        Rectangle {
            id: tile

            required property var modelData
            required property int index
            readonly property bool chip: strip.rail
            // Aimed at by a drag, or chosen with the keys: filled, as an aimed action tile is
            readonly property bool lit: chip ? index === strip.hot : index === strip.face.tileFocus
            readonly property bool hover: !chip && index === strip.hovered
            readonly property bool named: strip.plan.shown[index] ?? false
            readonly property color tone: modelData.tone === "error" ? Theme.error : modelData.tone === "off" ? Theme.onSurface_38 : Theme.primary
            readonly property color ink: lit ? Theme.primaryText : Theme.surfaceText
            // The drive being formatted: its step on a wave bar, under its name
            readonly property bool formatting: modelData.id === "usb" && strip.formatter.working

            objectName: "place-" + modelData.id
            x: strip.lefts[index] ?? 0
            width: strip.plan.widths[index] ?? 0
            height: strip.height
            visible: width > 0.5
            opacity: index === strip.away ? strip.awayShown : 1
            // M3E morphs on selection (round) and under a press (a smaller corner), never on hover
            radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : press.pressed || chip ? Theme.cornerRadiusS : Theme.cornerRadiusM
            color: lit ? Theme.primary : chip ? Theme.withAlpha(Theme.primary, 0.14) : Theme.surfaceContainerHigh
            clip: true

            Behavior on x {
                enabled: strip.live

                Motion.Spatial {}
            }
            Behavior on width {
                enabled: strip.live

                Motion.Spatial {}
            }
            Behavior on radius {
                Motion.Spatial {}
            }
            Behavior on color {
                Motion.Tint {}
            }

            HoverHandler {
                onHoveredChanged: {
                    if (hovered)
                        strip.hovered = tile.index;
                    else if (strip.hovered === tile.index)
                        strip.hovered = -1;
                }
            }

            // M3E's state layer, the tile's ink over its unchanged container
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.withAlpha(tile.ink, press.pressed ? Theme.stateLayerPressed : tile.hover ? Theme.stateLayerHover : 0)
            }

            MouseArea {
                id: press

                anchors.fill: parent
                enabled: !tile.chip
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => mouse.button === Qt.RightButton ? strip.menuAt(tile.index, tile.x + mouse.x, mouse.y, false) : strip.face.openPlace(tile.index)
            }

            // The badge: the place's icon, or its last picture, in a ring when there is one to show
            Item {
                id: mark

                // A chip's icon is bare and sits with its name in the middle
                readonly property real size: tile.chip ? Theme.iconSize : strip.badge

                x: tile.chip ? Math.max(Theme.spacingS, (tile.width - size - Theme.spacingS - names.advanceWidth(strip.name(tile.modelData))) / 2) : strip.pad
                anchors.verticalCenter: parent.verticalCenter
                width: size
                height: size

                Behavior on x {
                    enabled: strip.live

                    Motion.Spatial {}
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: tile.modelData.src !== "" ? Theme.cornerRadiusS : width / 2
                    color: tile.chip || tile.lit ? "transparent" : Theme.withAlpha(tile.tone, 0.14)

                    Image {
                        anchors.fill: parent
                        visible: tile.modelData.src !== "" && !tile.chip
                        source: visible ? tile.modelData.src : ""
                        sourceSize: Qt.size(80, 80)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    DIcon {
                        anchors.centerIn: parent
                        visible: tile.modelData.src === "" || tile.chip
                        name: tile.modelData.icon
                        size: tile.chip ? Theme.iconSize : Theme.iconSizeMedium
                        filled: tile.lit
                        color: tile.lit ? Theme.primaryText : tile.tone
                    }
                }

                // The drive's quota: a thin ring, the Depot way
                DRingGauge {
                    anchors.fill: parent
                    visible: !tile.chip && !tile.modelData.busy && tile.modelData.fill >= 0
                    strokeWidth: 2
                    value: tile.modelData.fill
                    ringColor: tile.lit ? Theme.primaryText : tile.modelData.fill > 0.9 ? Theme.error : Theme.primary
                }

                // A download or a drop on its way
                WavyRing {
                    anchors.fill: parent
                    anchors.margins: -Theme.spacingXXS
                    visible: !tile.chip && tile.modelData.busy
                    progress: Math.max(0, tile.modelData.fill)
                    indeterminate: tile.modelData.fill < 0
                    color: tile.lit ? Theme.primaryText : Theme.primary
                }
            }

            Column {
                anchors.left: mark.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: eject.visible ? eject.left : parent.right
                anchors.rightMargin: eject.visible ? 0 : Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                opacity: tile.named ? 1 : 0
                visible: opacity > 0

                Behavior on opacity {
                    Motion.Effect {}
                }

                StyledText {
                    id: word

                    width: parent.width
                    text: strip.name(tile.modelData)
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: tile.ink
                }

                // The tile has its width from the row: the bar gets the text's, as DMS's needs one
                WaveBar {
                    objectName: "tileFormatBar"
                    width: parent.width
                    height: Theme.spacingS
                    visible: tile.formatting && !tile.chip
                    progress: strip.formatter.progress
                    tone: tile.lit ? Theme.primaryText : Theme.primary
                    ground: tile.lit ? Theme.primary : Theme.surfaceContainerHigh
                }

                StyledText {
                    objectName: "tileDetail"
                    width: parent.width
                    visible: !tile.chip && text !== ""
                    text: tile.formatting ? Format.said(I18n.trFor("shelf", Format.steps[strip.formatter.step] ?? Format.steps.format), strip.formatter.progress) : strip.detail(tile.modelData)
                    wrapMode: Text.NoWrap
                    // A file's name keeps both ends
                    elide: tile.modelData.detail?.[0] === "%1" ? Text.ElideMiddle : Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: tile.lit ? Theme.primaryText : tile.modelData.tone === "error" ? Theme.error : tile.modelData.tone === "live" ? Theme.primary : Theme.surfaceVariantText
                }
            }

            // The drive leaves from its own tile
            DActionButton {
                id: eject

                objectName: "eject"
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                visible: tile.modelData.eject && tile.named && !tile.chip && !tile.formatting
                buttonSize: Theme.buttonHeightXS
                iconSize: Theme.iconSizeMedium
                iconName: "eject"
                iconColor: tile.lit ? Theme.primaryText : Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Eject %1").arg(tile.modelData.label)
                onClicked: strip.source.eject()
            }
        }
    }

    // The drive's menu, on DMS's own context menu as the row menu is: it never takes the
    // keyboard, the face routes the keys to it while it is open. "Format…" only for a drive on
    // USB; it opens the format sheet, which asks before anything is erased. A blank or locked
    // drive has nothing to open or to unmount: "Format…" alone.
    DContextMenu {
        id: menu

        readonly property bool bare: strip.source.usbBare !== ""

        menuItems: [{
                "type": "item",
                "icon": "folder_open",
                "text": I18n.trFor("shelf", "Open"),
                "hidden": menu.bare,
                "action": () => strip.face.openPlace(strip.all.findIndex(t => t.id === "usb"))
            }, {
                "type": "item",
                "icon": "usb",
                "text": I18n.trFor("shelf", "Format…"),
                "hidden": strip.source.usb?.tran !== "usb",
                "action": () => strip.face.daemon.formatAsk()
            }, {
                "type": "separator",
                "hidden": menu.bare
            }, {
                "type": "item",
                "icon": "eject",
                "text": I18n.trFor("shelf", "Eject %1").arg(strip.source.usb?.name ?? ""),
                "hidden": menu.bare,
                "action": () => strip.source.eject()
            }]
    }
}
