import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Qr.js" as Qr
import "Curves.js" as Curves

// The pane beside the list: the current row's title, its badge and the actions of
// its kind on top, its preview in the middle (copied code: ui/Source.qml; a picture's text,
// selectable on it: ui/LiveText.qml, aimed by ui/LiveTextAim.qml), its figures
// and any running action at the bottom. Drawn over the shared surface the face paints in the row's colour.
// The three dots open the row menu; its QR code takes the preview's place.
Item {
    id: pane

    required property var face
    // The current row's index in the face's list
    required property int current
    // The current row's figures and pill: a real row's own (Actions.facts), never the mockup's
    // made-up tables, which only made-up rows (mock on) wear
    readonly property var facts: !pane.face.it ? null : pane.face.daemon.mock ? {
        "stats": Actions.stats[pane.face.kind] ?? [],
        "badge": Actions.badge[pane.face.kind] ?? ["", ""]
    } : Actions.facts(pane.face.it, pane.face.full)
    // Each button has its place; those that do not fit wait for the overflow menu
    readonly property real button: Theme.buttonHeightS
    // The cloud send on this shelf row, { id }: running or failed; id "" when no account was found
    // The figures under the preview, [value, word] each: a folder or an archive read for real
    // says how many entries it holds. Copied code has its figures in Source's header; a JSON row
    // keeps its count of keys
    readonly property var figured: source.shows && pane.face.kind !== "json" ? [] : pane.face.listing ? pane.face.listing.error === undefined ? [[String(pane.face.listing.total), "items"]] : [] : pane.facts?.stats ?? []
    readonly property var sending: pane.face.onShelf && pane.face.it ? pane.face.daemon.cloudOf[pane.face.it.id] ?? null : null
    // Its file went missing (store.refresh): its actions are greyed, the menu keeps Remove
    readonly property bool gone: pane.face.it?.missing === true
    // The three dots: the face opens the row menu under them from the keyboard too
    readonly property alias more: more
    // The QR code: the face opens its menu from its middle with the keys
    readonly property alias qrCode: code
    readonly property var deeds: {
        const all = Actions.actions(pane.face.kind, pane.face.remote);
        const room = Math.floor((pane.width - mark.width - aloft.room - Theme.spacingM * 2) / button) - (pin.visible ? 2 : 1);
        return all.slice(0, Math.max(1, room));
    }

    // The face's fxGlide: the preview of a new current row slides in over the old one, which fades.
    // What the preview shows now, noted for when another row takes its place: a copy of the
    // row, its whole text, small picture, listing and colour, whether the plain preview showed
    // it, and the tab; null with no row
    property var seen: null
    // The current row before this one, and where the new content comes from: 1 from below
    // (the list was travelled down), -1 from above
    property int before: 0
    property int way: 1
    readonly property real slide: Theme.spacingM
    // The new content: how far it still is from its place (1 to 0) and how much of it shows
    property real off: 0
    property real fresh: 1
    // How far the old row's copy has faded out (fxGlide): it is gone before the new one comes in
    property real faded: 1
    // It stays hidden, the old one in its place, until it is ready (a picture being read)
    property bool waiting: false
    // Space: the preview takes the whole pane, a card inside a glass margin (gap), with a bar
    // of glass floating over its top and its bottom edge (M3E's floating toolbar: bar high, full
    // round ends, a thin inset from the card's edges, as ui/PlacePane.qml's)
    readonly property bool wide: pane.face.previewing
    readonly property real gap: Theme.spacingL
    readonly property real bar: Theme.buttonHeightS
    readonly property real round: Theme.cornerRadiusL
    // A bar and its thin inset: what each bar covers of the card
    readonly property real room: pane.bar + Theme.spacingXS
    // What the bottom bar covers of the card: the bar, and over it the band of what stood under
    // the preview (an action's card, the picture's text) when there is one
    readonly property real low: band.visible ? pane.height - pane.gap - band.y : pane.room
    // A picture or a page fills the card and runs under the bars (Zoomable's roomTop and
    // roomBottom); any other preview stays between them
    readonly property bool under: pane.stage === null
    // The bottom of the header (icon, name, pill, actions): the drop pane opens under it
    readonly property real head: actions.y + actions.height
    // What the drop pane's cards take under the header: the content's top comes down by it, its
    // bottom stays, as the cards open and close (a picture stops running under the top bar)
    // (never more than the content has: a family taller than the frame scrolls in its place)
    readonly property real push: Math.min(pane.face.dropPane.room, pane.face.dropPane.spare)
    // The content's bottom, which the drop pane never moves: what it may take is above it
    // (as the hero's bottom anchors say: read off the hero, it would follow push)
    readonly property real floor: pane.wide ? pane.height - pane.gap - (pane.under ? pane.low : 0) : foot.y - (foot.height > 0 ? Theme.spacingM : 0)
    // Wide, a picture or a page starts under its stage's top room (Zoomable roomTop), less than
    // the header's height: what more it comes down so it starts under the cards, growing with them
    readonly property real shield: pane.wide && pane.stage !== null ? Math.min(pane.push, Math.max(0, pane.head - pane.gap - pane.stage.roomTop)) : 0
    // Wide, the kind's own actions that fit beside the name and the fixed few (pin, copy, open,
    // the menu, delete); the others wait in the menu and Ctrl+K
    readonly property var wideDeeds: {
        const fixed = (pane.face.remote ? 1 : 0) + (pane.face.onShelf ? 1 : 0) + 4;
        const room = Math.floor((pane.width - (pane.gap + Theme.spacingS) * 2 - mark.width - Theme.buttonHeightS * 4 - fixed * button) / button);
        return Actions.actions(pane.face.kind, pane.face.remote).slice(0, Math.max(0, room));
    }
    // What the wide preview shows now, for the glass behind it and the face's size (ShelfFace.want)
    // The editor first: the preview under it is hidden, so the wide one is sized from what is drawn
    // A folder's columns first (ui/Columns.qml): they take the whole preview. Their chosen
    // file's picture is never the pane's stage: the bars and the window's size are the folder's
    readonly property Item shown: cols.item ?? (editor.visible ? editor : translate.visible ? translate : peek.shows ? peek : source.visible ? source : hero)
    readonly property alias translate: translate
    readonly property Item stage: wide && !cols.active ? shown?.stage ?? null : null
    // The folder's columns while it is seen wide, null otherwise: the face hands them its keys first
    readonly property alias columns: cols.item
    // The columns show a folder below the row's, or a file of it: the bar's buttons, which are
    // the row's, stand down, so none of them (Delete least of all) leaves a doubt about its target
    readonly property bool away: cols.item?.away ?? false

    // Ctrl+E: the terminal card's text edited in place, or a code file's card turned into its
    // editor; false when the row has neither
    function edit() {
        return hero.visible && hero.edit() || editor.begin();
    }

    // A copy of row `id` reached the clipboard (Ctrl+C): the terminal card's tick says so
    function confirmCopy(id) {
        hero.confirm(id);
    }

    // Later, once every binding followed: until then `seen` is the row before
    function note() {
        const face = pane.face;
        seen = face.it && face.fxGlide && pane.current >= 0 && pane.current < face.items.count ? {
            "it": Object.assign({}, face.items.get(pane.current)),
            "full": hero.full,
            "small": hero.small,
            "listing": hero.listing,
            "accent": face.accent,
            "plain": hero.visible,
            "tab": face.daemon.tab
        } : null;
    }

    // A new current row, `at`: the figures swell, and the preview pops in or, with fxGlide,
    // slides in over the old one. With motion off it is there at once.
    function freshen(at) {
        const from = at < before ? -1 : 1;
        before = at;
        swell.restart();
        if (!pane.face.fxGlide)
            return pop.restart();
        glide.stop();
        // Only a plain preview of the same tab is worth fading out: code, a file's own preview
        // and the rest are gone at once, as before
        const old = pane.face.moving && seen?.plain && seen.tab === pane.face.daemon.tab ? seen : null;
        ghost.full = old?.full ?? "";
        ghost.small = old?.small ?? "";
        ghost.listing = old?.listing ?? null;
        ghost.accent = old?.accent ?? Theme.primary;
        ghost.it = old?.it ?? null;
        faded = 0;
        waiting = pane.face.moving;
        off = waiting ? 1 : 0;
        fresh = waiting ? 0 : 1;
        way = from;
        Qt.callLater(pane.enter);
    }

    // The new content is ready (at once, but for a picture): it comes in
    function enter() {
        if (!waiting || hero.visible && !hero.ready)
            return;
        waiting = false;
        glide.restart();
    }

    Connections {
        target: pane.face

        function onItChanged() {
            Qt.callLater(pane.note);
        }
        function onFullChanged() {
            Qt.callLater(pane.note);
        }
        function onListingChanged() {
            Qt.callLater(pane.note);
        }
    }

    // M3E's fade through: the old copy leaves fast and accelerating, then the new one fades and
    // slides in; the two are never drawn through each other
    SequentialAnimation {
        id: glide

        NumberAnimation {
            target: pane
            property: "faded"
            to: 1
            duration: ghost.it ? Theme.expressiveDurations.expressiveFastEffects : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Curves.emphasizedAccel
        }
        ParallelAnimation {
            Motion.Effect {
                target: pane
                property: "off"
                from: 1
                to: 0
            }
            Motion.Effect {
                target: pane
                property: "fresh"
                from: 0
                to: 1
            }
        }
        // The copy of the old row is let go
        onFinished: ghost.it = null
    }

    // A comparison of two ticked texts (ui/Compare.qml) takes its place
    // A place's row has its own pane (ui/PlacePane.qml)
    // The drive being formatted (ui/FormatCard.qml) hides it too
    visible: pane.face.it !== null && pane.face.daemon.diff === null && !pane.face.browsing && !pane.face.formatting
    clip: true

    Component {
        id: spatial

        Motion.Spatial {}
    }

    // Keeps clicks away from the list while the pane covers it; a click on the pane beside the
    // picture's text lets its selection go, as a click beside it on the picture does. A right
    // click anywhere on the preview the pieces over it leave alone opens the row's menu there
    MouseArea {
        objectName: "paneBack"
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse?.button !== Qt.RightButton)
                return pane.face.daemon.ocr.clear();
            const at = mapToItem(pane.face, mouse.x, mouse.y);
            pane.face.menuAt(pane.current, at.x, at.y, false);
        }
    }

    // Built only while wide or fading out: live effects in the list slowed every row change
    Loader {
        anchors.fill: parent
        opacity: pane.wide ? 1 : 0
        visible: opacity > 0
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true
        sourceComponent: Ambient {
            radius: pane.face.bend
            on: true
            accent: pane.face.accent
        }

        Behavior on opacity {
            id: ambientFade

            Motion.Fade {
                out: ambientFade.targetValue === 0
            }
        }
    }

    // The wide preview's top bar: back, the name, the pill and the actions, on glass
    Loader {
        id: glass

        // The glass's ink (Glass.ink), read by the words and icons over it
        readonly property color ink: Theme.surfaceText

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.gap + Theme.spacingS
        anchors.topMargin: pane.gap + Theme.spacingXS
        height: pane.bar
        // Over the preview, which runs under it: a scrolled page or a zoomed picture never covers it
        z: 2
        opacity: pane.wide ? 1 : 0
        visible: opacity > 0
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true
        sourceComponent: Glass {
            look: pane.shown
        }

        Behavior on opacity {
            id: glassFade

            Motion.Fade {
                out: glassFade.targetValue === 0
            }
        }
    }

    // The middle of what the wide bar leaves free between the name and the buttons: the Shelf pill
    // comes there for a file kept from the columns (ShelfFace.shelfSpot)
    readonly property point barSpot: Qt.point((top.x + top.width + actions.x) / 2, top.y + top.height / 2)

    Row {
        id: top

        // What the name and the pill share beside the buttons
        readonly property real roomy: pane.width - actions.width - Theme.buttonHeightS * 2 - (pane.gap + Theme.spacingS) * 2 - Theme.spacingL
        // Wide and narrow, the name keeps its room: the pill shrinks to its icon, or stands down
        readonly property bool tight: pane.wide && title.implicitWidth + mark.natural + spacing > roomy

        z: 2
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: pane.wide ? pane.gap + Theme.spacingXS : 0
        anchors.leftMargin: pane.wide ? pane.gap + Theme.spacingS + Theme.spacingXS : Theme.spacingM
        height: pane.wide ? pane.bar : pane.face.rowHeight
        spacing: Theme.spacingS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            buttonSize: pane.button
            iconSize: Theme.iconSize
            iconName: "arrow_back"
            iconColor: glass.ink
            tooltipText: I18n.trFor("shelf", "Back to the list")
            onClicked: pane.face.narrow()
        }

        StyledText {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            width: Math.max(0, Math.min(implicitWidth, top.roomy - (mark.visible ? mark.width + top.spacing : 0)))
            // One line, however long the title is and whatever line breaks a copied text holds
            text: !pane.face.it ? "" : String(pane.face.it.title || pane.face.it.sub).replace(/\s+/g, " ")
            wrapMode: Text.NoWrap
            maximumLineCount: 1
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: glass.ink
        }

        // The one word about this item: its format, or what to watch out for
        Rectangle {
            id: mark

            // Copied code says Code; its language is in Source's own pill
            readonly property var said: source.shows && pane.face.kind === "text" ? ["%1", "", I18n.trFor("shelf", "Code")] : pane.facts?.badge ?? ["", ""]
            readonly property color tone: said[1] === "error" ? Theme.error : said[1] === "warning" ? Theme.warning : said[1] === "success" ? Theme.success : pane.face.accent

            readonly property real natural: word.implicitWidth + Theme.spacingM * 2
            // Squeezed, a warning, an error or a success keeps only its icon; a format stands down
            readonly property string glyph: said[1] === "error" ? "error" : said[1] === "warning" ? "warning" : said[1] === "success" ? "check_circle" : ""

            anchors.verticalCenter: parent.verticalCenter
            visible: said[0] !== "" && (!top.tight || glyph !== "") && !translate.heads
            // Wide, the name comes first
            width: top.tight ? height : natural
            height: word.implicitHeight + Theme.spacingXS * 2
            radius: Math.min(height / 2, Theme.cornerRadiusFull)
            // On the dark glass of the wide preview: a light pill whatever the theme's accent; a
            // warning keeps its tone, lifted
            color: !pane.wide ? Theme.withAlpha(tone, 0.18) : said[1] === "" ? Theme.withAlpha(glass.ink, 0.16) : Theme.withAlpha(tone, 0.6)

            StyledText {
                id: word

                anchors.centerIn: parent
                visible: !top.tight
                width: Math.min(implicitWidth, mark.width - Theme.spacingM * 2)
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
                maximumLineCount: 1
                // An item's own value ("%1") is shown as is; a phrase is translated, its %1 filled in
                text: mark.said[2] === undefined ? I18n.trFor("shelf", mark.said[0]) : mark.said[0] === "%1" ? String(mark.said[2]) : I18n.trFor("shelf", mark.said[0]).arg(mark.said[2])
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightMedium
                color: pane.wide ? glass.ink : mark.tone
            }

            DIcon {
                anchors.centerIn: parent
                visible: top.tight
                name: mark.glyph
                size: Theme.fontSizeMedium
                color: glass.ink
            }
        }

        // Where a copy of this shelf file already is, beside its format: "On Proton Drive" while
        // every button of the kind still fits beside it, else the cloud alone (the row names the
        // account under its title). It says, it does nothing.
        Rectangle {
            id: aloft

            readonly property string where: pane.face.onShelf ? pane.face.it?.cloud ?? "" : ""
            readonly property bool shown: where !== "" && !translate.heads
            // In words it would push a button of this kind into the three dots
            readonly property real wordy: Theme.fontSizeMedium + Theme.spacingXS + name.implicitWidth + Theme.spacingS * 3
            readonly property bool terse: Math.floor((pane.width - mark.width - wordy - Theme.spacingM * 2) / pane.button) - (pin.visible ? 2 : 1) < Actions.actions(pane.face.kind, pane.face.remote).length
            // What it takes from the buttons beside it, known before it has grown
            readonly property real room: shown ? aloftWords.width + Theme.spacingS * 3 : 0

            objectName: "aloft"
            anchors.verticalCenter: parent.verticalCenter
            visible: width > 0.5
            width: shown ? aloftWords.width + Theme.spacingS * 2 : 0
            height: mark.height
            radius: Math.min(height / 2, Theme.cornerRadiusFull)
            color: Theme.secondaryContainer
            opacity: shown ? 1 : 0
            clip: true

            Behavior on width {
                Motion.Resize {}
            }
            Behavior on opacity {
                Motion.Effect {}
            }

            // Not `said`: an id wins over mark's own `said` property in mark's bindings
            Row {
                id: aloftWords

                x: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "cloud_done"
                    filled: true
                    size: Theme.fontSizeMedium
                    color: Theme.onSecondaryContainer
                }
                StyledText {
                    id: name

                    objectName: "aloftName"
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !aloft.terse
                    text: I18n.trFor("shelf", "On %1").arg(aloft.where)
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: Theme.onSecondaryContainer
                }
            }
        }
    }

    // The actions of this kind of item, always at the same place
    Row {
        id: actions

        z: 2
        enabled: !pane.away
        opacity: pane.away ? 0.38 : 1

        Behavior on opacity {
            enabled: pane.face.moving

            Motion.Effect {}
        }

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: pane.wide ? pane.gap + Theme.spacingXS : 0
        anchors.rightMargin: pane.wide ? pane.gap + Theme.spacingS + Theme.spacingXS : Theme.spacingS
        height: pane.wide ? pane.bar : pane.face.rowHeight

        // Wide, those of the kind that fit, then the same few everywhere
        Repeater {
            model: pane.wide ? pane.wideDeeds : translate.heads ? [] : pane.deeds

            // A missing tool greys the icon as DMS greys a disabled one; a click installs its package.
            // A missing file greys them all, and no click does anything.
            DActionButton {
                id: deed

                required property var modelData
                readonly property var need: pane.face.daemon.lacking(pane.face.items, pane.face.kind, modelData, "")
                // Cloud's choices are the accounts, which the daemon knows (as the row menu has them)
                readonly property int offers: (modelData.icon === "cloud_upload" ? pane.face.daemon.clouds.choices : modelData.choices).length
                readonly property bool installing: need !== null && pane.face.daemon.tools.installing === need.pkg

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: pane.button
                iconSize: Theme.iconSizeMedium
                iconName: installing ? "downloading" : modelData.icon
                iconColor: need || pane.gone ? Theme.onSurface_38 : Theme.surfaceText
                tooltipText: need ? need.can === false ? I18n.trFor("shelf", "Install %1 with your package manager").arg(need.pkg) : (installing ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(pane.face.daemon.tools.nameOf(need.pkg)) : I18n.trFor("shelf", modelData.label)
                enabled: !pane.face.busy && !installing && !pane.gone && need?.can !== false
                // A job leaves "" to the daemon: the choice used last, else the setting's first one
                onClicked: pane.face.daemon.run(pane.face.items, pane.current, modelData, modelData.key ? (modelData.choices[0] ?? "") : "")
                onPressedChanged: {
                    if (modelData.icon === "visibility")
                        pane.face.items.setProperty(pane.current, "revealed", pressed);
                }

                // A right click offers the action's choices (FLAC rather than MP3): the row menu,
                // opened on that action's submenu. One choice only: nothing to offer, nothing done.
                TapHandler {
                    enabled: deed.enabled && deed.need === null && deed.offers > 1
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        const at = deed.mapToItem(pane.face, 0, deed.height);
                        pane.face.menuAt(pane.current, at.x, at.y, false, "act:" + deed.modelData.icon + ":" + deed.modelData.label);
                    }
                }
            }
        }

        // Ctrl+S does the same
        DActionButton {
            id: pin

            readonly property bool pinned: pane.face.it?.pinned ?? false

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.remote && !translate.heads
            buttonSize: pane.button
            iconSize: Theme.iconSizeMedium
            iconName: pinned ? "keep_off" : "keep"
            iconColor: pinned ? pane.face.accent : pane.wide ? glass.ink : Theme.surfaceText
            tooltipText: pinned ? I18n.trFor("shelf", "Unpin") : I18n.trFor("shelf", "Pin")
            onClicked: pane.face.daemon.togglePin(pane.face.items, pane.current)
        }

        // Wide: copy (Ctrl+C), open (↵, a shelf file), then the menu, and delete last (Del)
        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            // The terminal card has its own corner copy
            visible: pane.wide && !(hero.visible && hero.form === "terminal")
            buttonSize: pane.button
            iconSize: Theme.iconSizeMedium
            iconName: "content_copy"
            iconColor: enabled ? glass.ink : Theme.withAlpha(glass.ink, 0.38)
            tooltipText: I18n.trFor("shelf", "Copy")
            enabled: !pane.gone
            onClicked: pane.face.onShelf ? pane.face.daemon.copy(pane.face.items, pane.current) : pane.face.daemon.paste(pane.face.items, pane.current, true, true)
        }

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.wide && pane.face.onShelf
            buttonSize: pane.button
            iconSize: Theme.iconSizeMedium
            iconName: "open_in_new"
            iconColor: enabled ? glass.ink : Theme.withAlpha(glass.ink, 0.38)
            tooltipText: I18n.trFor("shelf", "Open (Enter)")
            enabled: !pane.gone
            onClicked: pane.face.daemon.launch(pane.face.items, pane.current)
        }

        DActionButton {
            id: more

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: pane.button
            iconSize: Theme.iconSizeMedium
            iconName: "more_vert"
            iconColor: pane.wide ? glass.ink : Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "More actions")
            onClicked: {
                const at = mapToItem(pane.face, 0, height);
                pane.face.menuAt(pane.current, at.x, at.y, false);
            }
        }

        // In the error colour under the pointer
        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.wide
            buttonSize: pane.button
            iconSize: Theme.iconSizeMedium
            iconName: "delete"
            iconColor: danger.hovered ? Theme.error : glass.ink
            tooltipText: pane.face.onShelf ? I18n.trFor("shelf", "Remove from the shelf") : I18n.trFor("shelf", "Delete")
            onClicked: pane.face.daemon.remove(pane.face.items, pane.current)

            HoverHandler {
                id: danger
            }
        }
    }

    // A picture or a page keeps its bottom where it was while the drop pane takes the content's
    // top (Zoomable.lift)
    Binding {
        target: pane.shown?.stage ?? null
        property: "lift"
        value: pane.push + pane.shield
        when: target !== null
    }

    Preview {
        id: hero

        anchors.top: pane.wide ? parent.top : actions.bottom
        anchors.bottom: pane.wide ? parent.bottom : foot.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.wide ? pane.gap : Theme.spacingM
        anchors.topMargin: pane.wide ? pane.gap + (pane.under ? pane.room : 0) + pane.push + pane.shield : pane.push
        // An empty foot (the music card has no figures under it) asks for no gap over it
        anchors.bottomMargin: pane.wide ? pane.gap + (pane.under ? pane.low : 0) : foot.height > 0 ? Theme.spacingM : 0
        visible: !code.visible && !source.shows && !peek.shows && !pane.gone && !usb.visible && !editor.shows && !translate.shows && !cols.active
        opacity: pane.fresh
        small: pane.face.fxGlide && pane.face.remote && pane.face.kind === "image" && pane.face.daemon.feed.smalls >= 0 ? String(pane.face.daemon.feed.thumb(pane.face.it.id)) : ""
        hold: pane.face.fxGlide
        onReadyChanged: pane.enter()
        onVisibleChanged: Qt.callLater(pane.note)
        onSmallChanged: Qt.callLater(pane.note)
        it: pane.face.it
        systems: pane.face.daemon.os
        // Enough to fill the pane: a whole book would only slow the layout down
        full: pane.face.full.slice(0, 4000)
        accent: pane.face.accent
        moving: pane.face.moving
        spatial: spatial
        listing: pane.face.listing
        wide: pane.face.previewing
        openable: pane.face.kind === "folder"
        foot: peek.hint
        // A picture's text, selectable on it (ui/LiveText.qml)
        live: pane.face.daemon.ocr
        liveKey: words.key
        aim: words
        onOpened: name => pane.face.daemon.launchPath(pane.face.listPath + "/" + name)
        // The terminal card: edited in place when its whole text was read (no more than `full`
        // above holds), saved as the editor saves a copied text; its Copy button is Ctrl+C
        editable: pane.face.remote && (pane.face.it?.id ?? -1) >= 0 && pane.face.full !== "" && pane.face.full.length <= 4000
        // Copies asked while edits are being saved wait for DMS's answers, so the new text is
        // copied; no answer in a few seconds (DMS gone), they go anyway
        property int saving: 0
        property var later: []
        function saved() {
            const go = later;
            later = [];
            saving = 0;
            wait.stop();
            go.forEach(f => f());
        }
        onEdited: (id, text) => {
            hero.saving++;
            wait.restart();
            pane.face.daemon.feed.edit(id, text, () => --hero.saving > 0 || hero.saved());
            if (pane.face.it?.id === id)
                pane.face.full = text;
        }
        onEnded: pane.face.focusFace()
        copyable: true
        onCopied: {
            // By id: the list may move before DMS answers the save (a new copy comes in)
            const id = pane.face.it?.id;
            const go = () => {
                const items = pane.face.items;
                const at = Array.from({
                    "length": items.count
                }, (_, i) => items.get(i).id).indexOf(id);
                if (at < 0)
                    return;
                const done = () => hero.confirm(id);
                pane.face.onShelf ? pane.face.daemon.copy(items, at, done) : pane.face.daemon.paste(items, at, true, true, done);
            };
            hero.saving > 0 ? hero.later.push(go) : go();
        }

        Timer {
            id: wait

            interval: 3000
            onTriggered: hero.saved()
        }

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }

        Motion.Spatial {
            id: pop

            target: hero
            property: "scale"
            from: 0.94
            to: 1
        }
        Motion.Spatial {
            id: swell

            target: pane.face
            property: "heft"
            from: 300
            to: 700
        }
    }

    // fxGlide: the row just left, as its preview showed it, fading out over the new one and
    // drifting on the way the new one comes. Nothing is built in it between two rows.
    Preview {
        id: ghost

        // The tests find it by this name
        objectName: "ghost"
        anchors.fill: hero
        visible: it !== null
        opacity: 1 - pane.faded
        it: null
        accent: Theme.primary
        moving: false
        spatial: spatial
        systems: pane.face.daemon.os
        bare: true
        wide: pane.face.previewing

        transform: Translate {
            y: -pane.way * (1 - pane.off) * pane.slide
        }
    }

    // Copied code takes the preview's place: its language, figures and coloured lines
    Source {
        id: source

        anchors.fill: hero
        visible: shows && !code.visible && !usb.visible && !editor.shows && !translate.shows
        opacity: pane.fresh
        face: pane.face
        current: pane.current
        wide: pane.face.previewing

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A shelf file's own preview over the plain one: Markdown, text, PDF page, office document
    FilePreview {
        id: peek

        anchors.fill: hero
        visible: !code.visible && !usb.visible && !editor.shows && !translate.shows && !cols.active
        opacity: pane.fresh
        face: pane.face
        current: pane.current
        editable: editor.can
        aim: words
        onAsked: at => editor.begin(at)

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A folder seen wide (Space): its columns, in the preview's place (ui/Columns.qml). Built
    // only then: the narrow pane keeps the folder's own preview
    Loader {
        id: cols

        anchors.fill: hero
        active: pane.wide && pane.face.kind === "folder" && pane.face.listPath !== "" && !usb.visible && !editor.shows && !code.visible
        opacity: pane.fresh

        sourceComponent: Columns {
            face: pane.face
            round: 0
            root: ({
                    "id": pane.face.it?.id ?? "",
                    "name": pane.face.it?.title ?? "",
                    "path": pane.face.listPath
                })
        }

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A text file, a dropped or a copied text, edited in the preview's place (ui/Editor.qml)
    Editor {
        id: editor

        anchors.fill: hero
        visible: shows && !code.visible && !usb.visible && !pane.gone && !translate.shows
        opacity: pane.fresh
        face: pane.face
        peek: peek

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A text in another language with its translation under it, where the preview was: a
    // copied text whose row wears a language chip, or any row the menu's Translate was asked on
    TranslateCard {
        id: translate

        // In the pane its header is the pane's own first row: the kind's word and tools stand
        // down (they wait in the menu), so the two texts get their height
        readonly property bool heads: visible && !pane.wide

        anchors.fill: hero
        // Narrow, its header takes the actions' row; the drop pane's cards come under that row
        // and push it down with the rest, frame by frame. Only at rest is it wholly under them:
        // while push is below the row's height its top sits that height less push above the
        // cards' foot, a few frames' overlap no smooth formula avoids (the cards are opaque)
        anchors.topMargin: pane.wide ? 0 : -Math.max(0, actions.height - pane.push)
        inset: pane.wide ? 0 : pane.button + Theme.spacingS - Theme.spacingM
        // Over the editor too: a copied text or a Markdown file opens in it at once
        visible: shows && !code.visible && !usb.visible && !pane.gone
        opacity: pane.fresh
        face: pane.face
        wide: pane.face.previewing

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // The row menu's QR code of this row's text, where the preview was: dark modules on a light
    // card in both themes, as phone cameras read best, a whole number of pixels a module. A right
    // click opens its menu (ShelfFace.qrMenu)
    Rectangle {
        id: code

        readonly property var rows: pane.face.qr && pane.face.qr.id === pane.face.it?.id ? pane.face.qr.rows : null
        readonly property int cell: rows ? Math.max(1, Math.floor(Math.min(hero.width, hero.height) / (rows.length + 8))) : 1

        visible: rows !== null
        anchors.centerIn: hero
        width: rows ? cell * (rows.length + 8) : 0
        height: width
        radius: Theme.cornerRadiusM
        color: Theme.isLightMode ? Theme.surface : Theme.surfaceText

        Shape {
            anchors.fill: parent

            ShapePath {
                fillColor: Theme.isLightMode ? Theme.surfaceText : Theme.surface
                strokeColor: "transparent"

                PathSvg {
                    path: code.rows ? Qr.path(code.rows, code.cell) : ""
                }
            }
        }

        MouseArea {
            objectName: "qrArea"
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: mouse => {
                const at = mapToItem(pane.face, mouse.x, mouse.y);
                pane.face.qrMenu(at.x, at.y, false);
            }
        }
    }

    DActionButton {
        anchors.top: hero.top
        anchors.right: hero.right
        visible: code.visible
        buttonSize: pane.button
        iconSize: Theme.iconSizeMedium
        iconName: "close"
        iconColor: Theme.surfaceVariantText
        tooltipText: I18n.trFor("shelf", "Close the QR code")
        onClicked: pane.face.qr = null
    }

    // "Flash to USB…": the drives to write this ISO to, where the preview was (ui/FlashPicker.qml)
    FlashPicker {
        id: usb

        anchors.fill: hero
        visible: shows && !code.visible && !pane.gone
        face: pane.face
    }

    // A missing file: where it was last, then find it elsewhere or let it go. No figures, no shape
    Column {
        anchors.left: hero.left
        anchors.right: hero.right
        anchors.verticalCenter: hero.verticalCenter
        visible: pane.gone
        spacing: Theme.spacingS

        StyledText {
            text: I18n.trFor("shelf", "Last known place")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        StyledText {
            width: parent.width
            text: pane.face.it?.path ?? ""
            wrapMode: Text.WrapAnywhere
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Theme.surfaceText
        }

        Row {
            topPadding: Theme.spacingS
            spacing: Theme.spacingS

            DButton {
                variant: "tonal"
                iconName: "search"
                text: I18n.trFor("shelf", "Find…")
                tooltipText: I18n.trFor("shelf", "Pick the file where it is now; the row keeps its place")
                onClicked: pane.face.daemon.findFile(pane.face.it.id)
            }

            DButton {
                variant: "tonal"
                iconName: "delete"
                text: I18n.trFor("shelf", "Remove")
                onClicked: pane.face.daemon.remove(pane.face.items, pane.current)
            }
        }
    }

    // Seen wide (Space), what stood under the preview lies on a band over the bottom bar, in its
    // tint: one panel flush on the card's foot, the bar's glass standing down (wideBar)
    Rectangle {
        id: band

        objectName: "band"
        visible: pane.wide && foot.visible && foot.height > 0
        z: 2
        anchors.top: foot.top
        anchors.topMargin: -Theme.spacingS
        anchors.left: wideBar.left
        anchors.right: wideBar.right
        anchors.bottom: wideBar.bottom
        topLeftRadius: pane.round
        topRightRadius: pane.round
        bottomLeftRadius: wideBar.height / 2
        bottomRightRadius: wideBar.height / 2
        color: wideBar.item?.tint ?? "transparent"
        opacity: foot.opacity
    }

    // Figures first, the Depot way: a large value, a small word under it
    Column {
        id: foot

        // Wide, over the preview and its band
        z: pane.wide ? 2 : 0
        anchors.bottom: pane.wide ? wideBar.top : parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.wide ? pane.gap + Theme.spacingM : Theme.spacingM
        anchors.bottomMargin: pane.wide ? 0 : Theme.spacingM
        spacing: Theme.spacingS
        // The landing label takes this place while something is dragged; the drop pane's cards
        // too when they need more than the content has and reach it (narrow, its gap above them
        // is theirs first: the figures stay while the cards end over that gap)
        opacity: pane.face.dropHot || pane.face.dropPane.room > pane.face.dropPane.spare + (pane.wide ? 0 : foot.y - pane.floor) ? 0 : 1
        // A missing file has no figures to give
        visible: !pane.gone

        // A copied text in another language whose translation needs a download first: the plain
        // preview stays, this one line offers the translation. It opens the card, which says
        // what the download is before anything comes
        DButton {
            objectName: "translateBanner"
            visible: translate.banner && !translate.visible && !pane.wide
            variant: "text"
            buttonHeight: Theme.buttonHeightXS
            maximumWidth: parent.width
            iconName: "translate"
            text: I18n.trFor("shelf", "Translate into %1").arg(translate.inline(pane.face.daemon.translator.my))
            onClicked: pane.face.translateRow(pane.face.it.id)
        }

        Row {
            id: figures

            // The figures shown, each its fair share of the width; the room a short one leaves
            // goes to those that need more, which elide past it
            readonly property var shown: Array.prototype.filter.call(children, c => c.visible && c.natural !== undefined)
            readonly property real share: (width - spacing * Math.max(0, shown.length - 1)) / Math.max(1, shown.length)
            readonly property real slack: shown.reduce((s, c) => s + Math.max(0, share - c.natural), 0)
            readonly property int over: shown.filter(c => c.natural > share).length

            objectName: "figures"
            width: parent.width
            // Wide, they are one small line in the bar (wideBar); under the translation card
            // they give their height to the two texts
            visible: !pane.wide && !translate.heads
            spacing: Theme.spacingL

            component Figure: Column {
                id: figure

                property string value
                property string caption
                property color ink: Theme.surfaceText
                readonly property real natural: Math.max(valueText.implicitWidth, captionText.implicitWidth)

                width: natural <= figures.share ? natural : figures.share + figures.slack / Math.max(1, figures.over)

                StyledText {
                    id: valueText

                    width: parent.width
                    elide: Text.ElideRight
                    text: figure.value
                    font.pixelSize: Theme.fontSizeXLarge
                    font.variableAxes: ({
                            "wght": pane.face.heft
                        })
                    font.weight: Theme.fontWeightBold
                    color: figure.ink
                }

                StyledText {
                    id: captionText

                    width: parent.width
                    elide: Text.ElideRight
                    text: figure.caption
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            Figure {
                visible: (pane.face.it?.ttl ?? 0) > 0
                value: Actions.countdown(pane.face.it?.left ?? 0)
                caption: I18n.trFor("shelf", "before it is erased")
                ink: (pane.face.it?.left ?? 1) / Math.max(1, pane.face.it?.ttl ?? 1) < 0.2 ? Theme.error : pane.face.accent
            }

            Repeater {
                // While the action card shows, they stand on its grid, with its own figures
                // None under the music card either (FilePreview's whole)
                model: card.visible || peek.whole ? [] : pane.figured

                Figure {
                    required property var modelData
                    required property int index

                    value: modelData[0]
                    caption: I18n.trFor("shelf", modelData[1])
                    ink: index === 0 ? pane.face.accent : Theme.surfaceText
                }
            }
        }

        // One action over several files (ui/BatchCard.qml): it takes the place of the cards below
        BatchCard {
            id: batchCard

            width: parent.width
            face: pane.face
        }

        // The last action on this shelf item, or on the one it came from (ui/ActionCard.qml);
        // a cloud send keeps the lines below
        ActionCard {
            id: card

            width: parent.width
            face: pane.face
            stats: pane.figured
            // A short pane keeps a place for the preview; the card's Details never climb over
            // the pane's buttons
            tight: pane.height < Theme.buttonHeightS * 9
            room: pane.height - pane.face.rowHeight - Theme.spacingM * 2 - y
            visible: rec !== null && pane.sending === null && !batchCard.visible
        }

        // A running action: what it does, how far, and a thin wavy bar
        Column {
            width: parent.width
            visible: pane.face.busy && !card.visible && !batchCard.visible
            spacing: Theme.spacingXS

            StyledText {
                text: pane.face.progressText(pane.face.it?.op ?? "", pane.face.it?.progress ?? 0)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            Row {
                width: parent.width
                spacing: Theme.spacingS

                M3WaveProgress {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (stop.visible ? stop.width + parent.spacing : 0)
                    height: Theme.spacingM
                    value: Math.max(0, pane.face.it?.progress ?? 0)
                    isPlaying: pane.face.busy
                    fillColor: pane.face.accent
                    playheadColor: pane.face.accent
                }

                // A cloud send can be stopped; it then waits to be tried again or dismissed
                DActionButton {
                    id: stop

                    anchors.verticalCenter: parent.verticalCenter
                    visible: (pane.sending?.id ?? "") !== ""
                    buttonSize: pane.button
                    iconSize: Theme.iconSizeMedium
                    iconName: "close"
                    iconColor: Theme.surfaceText
                    tooltipText: I18n.trFor("shelf", "Cancel")
                    onClicked: pane.face.daemon.cloudCancel(pane.face.it.id)
                }
            }
        }

        StyledText {
            width: parent.width
            visible: !pane.face.busy && !card.visible && !batchCard.visible && text !== ""
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Theme.fontWeightMedium
            text: pane.face.it?.done ?? ""
            color: pane.face.it?.ok ?? true ? Theme.success : Theme.error
        }

        // A failed cloud send: try again or let it go. No account found: what mends that.
        Row {
            visible: !pane.face.busy && pane.sending !== null && !batchCard.visible
            spacing: Theme.spacingS

            DButton {
                visible: (pane.sending?.id ?? "") !== ""
                variant: "tonal"
                iconName: "refresh"
                text: I18n.trFor("shelf", "Retry")
                onClicked: pane.face.daemon.cloudRetry(pane.face.it.id)
            }

            DButton {
                variant: "tonal"
                iconName: "close"
                text: I18n.trFor("shelf", "Dismiss")
                onClicked: pane.face.daemon.cloudDismiss(pane.face.it.id)
            }

            Repeater {
                model: pane.sending?.id === "" ? pane.face.daemon.cloudFixes : []

                DButton {
                    required property string modelData

                    variant: "tonal"
                    iconName: modelData === pane.face.daemon.cloudInstall ? "download" : "terminal"
                    text: modelData
                    onClicked: pane.face.daemon.toCloud(pane.current, modelData, false)
                }
            }
        }
    }

    // Which picture or PDF page the reader of Live Text is aimed at (ui/LiveTextAim.qml): it
    // draws nothing and takes no room, the Text button on the picture says the rest
    LiveTextAim {
        id: words

        face: pane.face
        page: peek.words
    }

    // The wide preview's foot: pages, zoom, then the figures in one small line (ui/WideBar.qml)
    // Built only while wide or fading out, as the glass above
    Loader {
        id: wideBar

        z: 2
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.gap + Theme.spacingS
        anchors.bottomMargin: pane.gap + Theme.spacingXS
        height: pane.bar
        // Only faded while the drop pane's cards run over it: its bindings on the stage stay
        opacity: pane.wide && !pane.face.dropHot && !pane.face.dropPane.over ? 1 : 0
        visible: opacity > 0 || pane.wide && !pane.face.dropHot
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true

        Behavior on opacity {
            id: barFade

            Motion.Fade {
                out: barFade.targetValue === 0
            }
        }

        sourceComponent: WideBar {
            // On the band, whose tint is its own
            plain: band.visible
            look: pane.shown
            roomTop: pane.room
            roomBottom: pane.low
            stage: pane.stage
            pager: peek
            // Its expiry, its figures, then when its file was last changed (stat's, once the file's own
            // preview read it), else when it came (as its row says it)
            facts: {
                const it = pane.face.it;
                const when = Actions.ago(peek.modified || it?.time || it?.added || 0, Date.now());
                // A folder's columns say how many entries the folder on view lists, in the
                // folder's own figures' place; the row's age is said only while
                // the folder on view is the row's
                const figures = cols.item ? [cols.item.facts].filter(f => f !== "") : pane.figured.map(f => ["size", I18n.trFor("shelf", "size")].includes(f[1]) ? f[0] : f[0] + " " + I18n.trFor("shelf", f[1]));
                return ((it?.ttl ?? 0) > 0 ? [Actions.countdown(it?.left ?? 0)] : []).concat(figures).concat(when[0] === "" || it?.pinned || pane.away ? [] : [when[1] > 0 ? I18n.trFor("shelf", when[0]).arg(when[1]) : I18n.trFor("shelf", when[0])]).join(" · ");
            }
        }
    }
}
