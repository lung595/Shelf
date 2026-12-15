import QtQuick
import qs.Common
import qs.DCommon.Widgets

// The drop pane: under the pane's header while something is dragged over the Island, or Alt is
// held over a row, the pane's content making room for it (room), in
// its words and its order (core/Palette.js map). The list does not move: a dragged row has its
// targets beside it. A family is a line that says what a drop on it does now (its first
// choice: the one used last); resting on it opens its choices under it, as a folder under a
// held file does in the Finder, and the other families step back to one thin line each. Under
// Alt each line, then each choice, wears its digit. A choice whose tool is missing is greyed as
// DMS greys a disabled control and says Install (daemon.lacking): a drop on it installs it.
// Send to opens on a Copy | Move switch (an M3 Expressive connected button group) over its
// places: the pointer resting on a side picks it, as Alt+M does.
Item {
    id: pane

    required property var face
    readonly property var map: face.dropMap
    readonly property bool keyed: face.mapByKey
    // Where the choices act: the dragged row's tab, else the shelf a drop from outside lands on
    readonly property var model: face.mapWho?.outside === false ? face.items : face.daemon.shelfItems
    // The height of the content under the pane's header before it makes room (ShelfFace sets it)
    property real spare: height
    // How many families there are, and Send to's choices that are no place (a drive, Other…):
    // kept apart from map, which reads most
    property int families: 0
    property int extra: 0
    // Every place, four or two: the most whose open Send to still leaves the content a preview.
    // Set, not bound: map reads it, and the room under the header moves with the map's cards
    property int most: 6
    readonly property real line: Theme.listItemHeight - Theme.spacingS
    // A family's line while another one is open
    readonly property real thin: Theme.buttonHeightS - Theme.spacingXS
    // 0 to 1 as the cards come and go: the room and the cards' reveal follow it, so the content
    // moves with them on Alt and on a drag coming in or leaving; where motion is off, both jump
    property real grown: face.mapOn ? 1 : 0
    // The cards' column as last seen with cards in it: the room it takes while they leave
    property real held: 0
    // The families the cards show: the map, kept as it was while the cards fold away with the
    // content (grown going down), let go once they are gone; where motion is off, at once
    property var shown: []
    // What the cards take under the pane's header, a gap above and below them: the pane's content
    // gives it up (Pane.push, PlacePane.push), following the cards' height frame by frame
    readonly property real room: (held + Theme.spacingS * 2) * grown
    // The cards need more than the content has: they run on over the pane's foot, which steps
    // back (Pane, PlacePane), and the content shows nothing
    readonly property bool over: room > spare

    // The height of the cards with Send to open on t places, two abreast, the others closed
    function need(t) {
        const rows = Math.ceil((t + extra) / 2);
        return Theme.spacingS * 3 + Math.max(0, families - 1) * (thin + Theme.spacingXS) + line + thin + Theme.spacingXS + rows * thin + (rows - 1) * Theme.spacingXS;
    }

    // The most for the room there is now
    function tier() {
        // A call queued just before the pane went away
        if (typeof need !== "function")
            return;
        const t = [6, 4].find(t => need(t) <= spare - Theme.listItemHeight * 2) ?? 2;
        if (t !== most)
            most = t;
    }

    onMapChanged: {
        if (map.length > 0)
            shown = map;
        else if (grown === 0)
            shown = [];
        if (map.length !== families)
            families = map.length;
        const send = map.find(f => f.verbs);
        const more = send ? send.choices.filter(c => !c.place).length : 0;
        if (more !== extra)
            extra = more;
    }
    // Later, not while map is being worked out
    onFamiliesChanged: Qt.callLater(tier)
    onExtraChanged: Qt.callLater(tier)
    onSpareChanged: tier()
    Component.onCompleted: tier()

    onGrownChanged: if (grown === 0 && !face.mapOn)
        shown = []

    Behavior on grown {
        enabled: pane.face.moving

        Motion.Spatial {}
    }

    // The pointer moved: the family whose line or choices it is on, and the choice
    function aim() {
        // The cards still folding away after the drag left are no targets
        if (!face.mapOn)
            return;
        const p = column.mapFromItem(face, face.dragPos.x, face.dragPos.y);
        if (p.x < -Theme.spacingS || p.x >= column.width + Theme.spacingS)
            return face.mapAim(-1, -1);
        for (let i = 0; i < cards.count; i++) {
            const card = cards.itemAt(i);
            if (p.y >= card.y - column.spacing / 2 && p.y < card.y + card.height + column.spacing / 2) {
                const verb = card.verbAt(p.x, p.y - card.y);
                if (verb >= 0)
                    face.sendMove = verb === 1;
                return face.mapAim(i, card.choiceAt(p.x, p.y - card.y));
            }
        }
        face.mapAim(-1, -1);
    }

    // The middle of a family's line, or of the open family's choice, in the face
    function spot(family, choice) {
        const card = cards.itemAt(family);
        if (!card)
            return Qt.point(-1, -1);
        const chip = choice >= 0 ? card.chipAt(choice) : null;
        return chip ? chip.mapToItem(face, chip.width / 2, chip.height / 2) : card.mapToItem(face, card.width / 2, card.lineHeight / 2);
    }

    // { tools, pkg, can } when choice c needs a package installed first; null otherwise
    function lack(c) {
        return c?.act ? face.daemon.lacking(model, face.mapWho?.kind ?? "", c.act, c.choice) : null;
    }

    // What a greyed choice says: "Install %1", that it installs, or how to get it
    function installText(need) {
        const tools = face.daemon.tools;
        if (need.can === false)
            return I18n.trFor("shelf", "Install %1 with your package manager").arg(need.pkg);
        return (tools.installing === need.pkg ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(tools.nameOf(need.pkg));
    }

    // A choice in its open family: the action goes without saying, "JPG" not "Convert · JPG"
    function chipText(c) {
        const said = face.mapChoiceText(c);
        return c.act && c.choice !== "" ? said.slice(said.lastIndexOf(" · ") + 3) : said;
    }

    opacity: face.mapOn ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        id: fade

        Motion.Fade {
            out: fade.targetValue === 0
        }
    }

    StyledText {
        id: probe

        visible: false
        font.pixelSize: Theme.fontSizeMedium
    }
    FontMetrics {
        id: metrics

        font: probe.font
    }

    // The cards show as far as the room reaches: they unfold with the content moving down. A
    // family with more choices than the frame holds scrolls inside it, never past its foot: it
    // stops a gap above the pane's edge, where what scrolls on melts away (ui/EdgeFade.qml)
    // shortcut: a drag reaches only the choices in view (the wheel or a finger scrolls the rest),
    // scroll at the frame's edges under the pointer if a family that outgrows it gets used
    EdgeFade {
        target: frame
    }

    DFlickable {
        id: frame

        width: parent.width
        height: Math.min(pane.room, pane.height - Theme.spacingS)
        contentWidth: width
        contentHeight: pane.room
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: column

            x: Theme.spacingS
            y: Theme.spacingS
            width: parent.width - Theme.spacingS * 2
            spacing: Theme.spacingXS
            onHeightChanged: if (cards.count > 0)
                pane.held = height

            Repeater {
                id: cards

                model: pane.shown

                Rectangle {
                    id: card

                    required property var modelData
                    required property int index
                    readonly property bool open: index === pane.face.mapOpen
                    readonly property bool lit: index === pane.face.mapHot && (!open || pane.face.mapChoice < 0)
                    // Its line: thin while another family is open
                    readonly property real lineHeight: pane.face.mapOpen >= 0 && !open ? pane.thin : pane.line
                    // What a drop does now: the choice under the pointer, else the first one
                    readonly property var aimed: modelData.choices[open && index === pane.face.mapHot && pane.face.mapChoice >= 0 ? pane.face.mapChoice : 0]
                    readonly property var need: pane.lack(aimed)
                    // Three choices abreast when the longest fits a third, else two
                    // The Copy | Move switch's room, open Send to only
                    readonly property real verbsHeight: shows && modelData.verbs ? pane.thin + Theme.spacingXS : 0
                    // Its choices show while it is open, and while it closes: they fold away under
                    // its edge (clip) instead of leaving an empty block to shrink, down to its own
                    // line. Only a card that was open closes (a thin line growing back never does);
                    // where motion is off its height jumps, and closing ends at once
                    property bool closing: false
                    readonly property bool shows: open || closing
                    readonly property int abreast: modelData.choices.every(c => Theme.spacingS * 2 + Theme.fontSizeLarge + Theme.spacingXS + metrics.advanceWidth(pane.chipText(c)) + (pane.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0) <= (grid.width - grid.spacing * 2) / 3) ? 3 : 2

                    // The choice at x, y of the card, -1 on its line or between two
                    function choiceAt(x, y) {
                        for (let i = 0; open && i < chips.count; i++) {
                            const chip = chips.itemAt(i);
                            if (x >= grid.x + chip.x && x < grid.x + chip.x + chip.width && y >= grid.y + chip.y && y < grid.y + chip.y + chip.height)
                                return i;
                        }
                        return -1;
                    }
                    // 0 on Copy, 1 on Move, -1 off the switch
                    function verbAt(x, y) {
                        if (!open || !modelData.verbs || y < verbs.y || y >= verbs.y + verbs.height || x < verbs.x || x >= verbs.x + verbs.width)
                            return -1;
                        return x < verbs.x + (verbs.width - verbs.spacing) * (pane.face.sendMove ? 0.44 : 0.56) + verbs.spacing / 2 ? 0 : 1;
                    }
                    function chipAt(i) {
                        return open ? chips.itemAt(i) : null;
                    }

                    onOpenChanged: closing = !open && height > lineHeight + Theme.spacingXS
                    onHeightChanged: if (closing && height <= lineHeight + 0.5)
                        closing = false

                    width: column.width
                    height: lineHeight + (open ? (modelData.verbs ? pane.thin + Theme.spacingXS : 0) + grid.height + Theme.spacingS : 0)
                    radius: lit && !open ? Math.min(lineHeight / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                    // Opaque: the pane's content and a wide preview's backdrop never show through
                    color: lit && !open ? Theme.primary : open ? Qt.tint(Theme.surfaceContainerHighest, Theme.withAlpha(Theme.primary, 0.14)) : Theme.surfaceContainerHighest
                    clip: true

                    // The content under the cards follows this height (room): where motion is off, both jump
                    Behavior on height {
                        enabled: pane.face.moving

                        Motion.Resize {
                            id: fold
                        }
                    }
                    Behavior on radius {
                        Motion.Spatial {}
                    }
                    Behavior on color {
                        Motion.Tint {}
                    }

                    // It fills while the pointer rests: full, the family opens. Not where motion is
                    // off: the family still opens after the same rest
                    Rectangle {
                        objectName: "gauge"
                        width: parent.width * (card.lit && !card.open && pane.face.moving ? pane.face.mapDwell : 0)
                        height: card.lineHeight
                        color: Theme.withAlpha(Theme.primaryText, 0.18)
                    }

                    Row {
                        x: Theme.spacingM
                        height: card.lineHeight
                        spacing: Theme.spacingS

                        DKeycap {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pane.keyed && pane.face.mapOpen < 0
                            text: String(card.index + 1)
                        }

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: card.modelData.icon
                            size: Theme.iconSize
                            filled: card.lit || card.open
                            color: card.lit && !card.open ? Theme.primaryText : Theme.primary
                        }

                        // As wide as the card leaves it before the chevron (its margin, size, gap)
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: card.width - Theme.spacingM - x - Theme.spacingS - Theme.fontSizeLarge - Theme.spacingM

                            StyledText {
                                width: parent.width
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                text: I18n.trFor("shelf", card.modelData.label)
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Theme.fontWeightMedium
                                color: card.lit && !card.open ? Theme.primaryText : Theme.surfaceText
                            }

                            StyledText {
                                width: parent.width
                                wrapMode: Text.NoWrap
                                elide: Text.ElideRight
                                visible: card.lineHeight === pane.line
                                text: card.need ? pane.installText(card.need) : card.modelData.id === "send" ? pane.face.mapSaid({
                                    "family": pane.face.famOf(card.modelData, card.aimed),
                                    "choice": card.aimed
                                }) : pane.face.mapChoiceText(card.aimed)
                                font.pixelSize: Theme.fontSizeSmall
                                color: card.lit && !card.open ? Theme.primaryText : Theme.surfaceVariantText
                                // It comes in as the card grows from a thin line, never sliced by its edge
                                opacity: (card.lit && !card.open ? 0.8 : 1) * Math.min(1, Math.max(0, (card.height - pane.thin) / (pane.line - pane.thin)))
                            }
                        }
                    }

                    DIcon {
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingM
                        y: (card.lineHeight - height) / 2
                        visible: card.modelData.choices.length > 1
                        name: "keyboard_arrow_down"
                        size: Theme.fontSizeLarge
                        color: card.lit && !card.open ? Theme.primaryText : Theme.surfaceVariantText
                        rotation: card.open ? 180 : 0

                        Behavior on rotation {
                            Motion.Spatial {}
                        }
                    }

                    // Copy | Move: the side on is a full pill a little wider than the other, with a
                    // check; the inner corners of the side off stay square-ish, as M3E's connected
                    // buttons
                    Row {
                        id: verbs

                        objectName: "verbs"

                        x: Theme.spacingS
                        y: card.lineHeight
                        width: grid.width
                        height: pane.thin
                        spacing: Theme.spacingXXS
                        visible: card.verbsHeight > 0

                        Repeater {
                            model: [{
                                    "label": I18n.trFor("shelf", "Copy"),
                                    "icon": "content_copy"
                                }, {
                                    "label": I18n.trFor("shelf", "Move"),
                                    "icon": "drive_file_move"
                                }]

                            Rectangle {
                                id: side

                                required property var modelData
                                required property int index
                                readonly property bool on: pane.face.sendMove === (index === 1)

                                width: (verbs.width - verbs.spacing) * (on ? 0.56 : 0.44)
                                height: verbs.height
                                radius: height / 2
                                color: on ? Theme.primary : Theme.surfaceContainerHighest

                                // The inner side's own corners, over the round ones
                                Rectangle {
                                    x: side.index === 0 ? parent.width - width : 0
                                    width: parent.height / 2
                                    height: parent.height
                                    visible: !side.on
                                    radius: Theme.cornerRadiusS
                                    color: parent.color
                                }

                                Behavior on width {
                                    Motion.Spatial {}
                                }
                                Behavior on color {
                                    Motion.Tint {}
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: Theme.spacingXS

                                    DKeycap {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: pane.keyed && side.index === 1
                                        text: "M"
                                    }

                                    DIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: side.on ? "check" : side.modelData.icon
                                        size: Theme.fontSizeLarge
                                        color: side.on ? Theme.primaryText : Theme.surfaceVariantText
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: side.modelData.label
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: side.on ? Theme.fontWeightMedium : Theme.fontWeight
                                        color: side.on ? Theme.primaryText : Theme.surfaceText
                                    }
                                }
                            }
                        }
                    }

                    Grid {
                        id: grid

                        x: Theme.spacingS
                        y: card.lineHeight + card.verbsHeight
                        width: parent.width - Theme.spacingS * 2
                        columns: card.abreast
                        spacing: Theme.spacingXS

                        Repeater {
                            id: chips

                            model: card.shows ? card.modelData.choices : []

                            Rectangle {
                                id: chip

                                required property var modelData
                                required property int index
                                readonly property bool lit: card.open && index === pane.face.mapChoice && card.index === pane.face.mapHot
                                readonly property var need: pane.lack(modelData)
                                readonly property color ink: need ? Theme.onSurface_38 : lit ? Theme.primaryText : Theme.surfaceText

                                width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                                height: Theme.buttonHeightS - Theme.spacingXS
                                radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusS
                                color: need ? Theme.onSurface_10 : lit ? Theme.primary : Theme.surfaceContainerHighest

                                Behavior on radius {
                                    Motion.Spatial {}
                                }
                                Behavior on color {
                                    Motion.Tint {}
                                }

                                Row {
                                    x: Theme.spacingS
                                    height: parent.height
                                    spacing: Theme.spacingXS

                                    DKeycap {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: pane.keyed
                                        text: String(chip.index + 1)
                                    }

                                    DIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: chip.modelData.icon
                                        size: Theme.fontSizeLarge
                                        filled: chip.lit
                                        color: chip.need ? Theme.onSurface_38 : chip.lit ? Theme.primaryText : Theme.primary
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, chip.width - Theme.spacingS * 2 - Theme.fontSizeLarge - Theme.spacingXS - (pane.keyed ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0))
                                        text: chip.need ? I18n.trFor("shelf", "Install") : pane.chipText(chip.modelData)
                                        wrapMode: Text.NoWrap
                                        elide: Text.ElideRight
                                        font.pixelSize: Theme.fontSizeMedium
                                        font.weight: chip.lit ? Theme.fontWeightMedium : Theme.fontWeight
                                        color: chip.ink
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
