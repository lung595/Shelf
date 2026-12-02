import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Qr.js" as Qr

// The pane beside the list: the current row's title, its badge and the actions of
// its kind on top, its preview in the middle (copied code: ui/Source.qml; a picture's text,
// selectable on it: ui/LiveText.qml and the line of ui/LiveTextLine.qml), its figures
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
    readonly property real button: Theme.buttonHeightS - Theme.spacingXS
    // The cloud send on this shelf row, { id }: running or failed; id "" when no account was found
    readonly property var sending: pane.face.onShelf && pane.face.it ? pane.face.daemon.cloudOf[pane.face.it.id] ?? null : null
    // Its file went missing (store.refresh): its actions are greyed, the menu keeps Remove
    readonly property bool gone: pane.face.it?.missing === true
    // The three dots: the face opens the row menu under them from the keyboard too
    readonly property alias more: more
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
    // It stays hidden, the old one in its place, until it is ready (a picture being read)
    property bool waiting: false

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

    ParallelAnimation {
        id: glide

        Motion.Effect {
            target: pane
            property: "off"
            from: 1
            to: 0
        }
        NumberAnimation {
            target: pane
            property: "fresh"
            from: 0
            to: 1
            duration: Theme.shorterDuration
        }
        // The copy of the old row is let go
        onFinished: ghost.it = null
    }

    // A comparison of two ticked texts (ui/Compare.qml) takes its place
    // A place's row has its own pane (ui/PlacePane.qml)
    visible: pane.face.it !== null && pane.face.daemon.diff === null && !pane.face.browsing
    clip: true

    Component {
        id: spatial

        Motion.Spatial {}
    }

    // Keeps clicks away from the list while the pane covers it; a click on the pane beside the
    // picture's text lets its selection go, as a click beside it on the picture does
    MouseArea {
        objectName: "paneBack"
        anchors.fill: parent
        onClicked: pane.face.daemon.ocr.clear()
    }

    Row {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: pane.face.previewing ? Theme.spacingS : Theme.spacingM
        height: pane.face.rowHeight
        spacing: Theme.spacingS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "arrow_back"
            iconColor: Theme.surfaceText
            tooltipText: I18n.trFor("shelf", "Back to the list")
            onClicked: pane.face.previewing = false
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            width: Math.min(implicitWidth, pane.width - actions.width - mark.width - Theme.buttonHeightS * 2)
            // One line, however long the title is and whatever line breaks a copied text holds
            text: !pane.face.it ? "" : String(pane.face.it.title || pane.face.it.sub).replace(/\s+/g, " ")
            wrapMode: Text.NoWrap
            maximumLineCount: 1
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.Medium
            color: Theme.surfaceText
        }

        // The one word about this item: its format, or what to watch out for
        Rectangle {
            id: mark

            // Copied code says Code; its language is in Source's own pill
            readonly property var said: source.shows && pane.face.kind === "text" ? ["%1", "", I18n.trFor("shelf", "Code")] : pane.facts?.badge ?? ["", ""]
            readonly property color tone: said[1] === "error" ? Theme.error : said[1] === "warning" ? Theme.warning : said[1] === "success" ? Theme.success : pane.face.accent

            anchors.verticalCenter: parent.verticalCenter
            visible: said[0] !== ""
            width: word.implicitWidth + Theme.spacingM * 2
            height: word.implicitHeight + Theme.spacingXS * 2
            radius: Math.min(height / 2, Theme.cornerRadiusFull)
            color: Theme.withAlpha(tone, 0.18)

            StyledText {
                id: word

                anchors.centerIn: parent
                // An item's own value ("%1") is shown as is; a phrase is translated, its %1 filled in
                text: mark.said[2] === undefined ? I18n.trFor("shelf", mark.said[0]) : mark.said[0] === "%1" ? String(mark.said[2]) : I18n.trFor("shelf", mark.said[0]).arg(mark.said[2])
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: mark.tone
            }
        }

        // Where a copy of this shelf file already is, beside its format: "On Proton Drive" while
        // every button of the kind still fits beside it, else the cloud alone (the row names the
        // account under its title). It says, it does nothing.
        Rectangle {
            id: aloft

            readonly property string where: pane.face.onShelf ? pane.face.it?.cloud ?? "" : ""
            readonly property bool shown: where !== ""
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
                Motion.Spatial {}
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
                    font.weight: Font.Medium
                    color: Theme.onSecondaryContainer
                }
            }
        }
    }

    // The actions of this kind of item, always at the same place
    Row {
        id: actions

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        height: pane.face.rowHeight

        Repeater {
            model: pane.deeds

            // A missing tool greys the icon as DMS greys a disabled one; a click installs its package.
            // A missing file greys them all, and no click does anything.
            DActionButton {
                required property var modelData
                readonly property var need: pane.face.daemon.lacking(pane.face.items, pane.face.kind, modelData, "")
                readonly property bool installing: need !== null && pane.face.daemon.tools.installing === need.pkg

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: pane.button
                iconSize: Theme.iconSize - 4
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
            }
        }

        // Ctrl+S does the same
        DActionButton {
            id: pin

            readonly property bool pinned: pane.face.it?.pinned ?? false

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.remote
            buttonSize: pane.button
            iconSize: Theme.iconSize - 4
            iconName: pinned ? "keep_off" : "keep"
            iconColor: pinned ? pane.face.accent : Theme.surfaceText
            tooltipText: pinned ? I18n.trFor("shelf", "Unpin") : I18n.trFor("shelf", "Pin")
            onClicked: pane.face.daemon.togglePin(pane.face.items, pane.current)
        }

        DActionButton {
            id: more

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: pane.button
            iconSize: Theme.iconSize - 4
            iconName: "more_vert"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "More actions")
            onClicked: {
                const at = mapToItem(pane.face, 0, height);
                pane.face.menuAt(pane.current, at.x, at.y, false);
            }
        }
    }

    Preview {
        id: hero

        anchors.top: actions.bottom
        anchors.bottom: pane.edge ? parent.bottom : foot.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: 0
        visible: !code.visible && !source.shows && !peek.shows && !pane.gone && !usb.visible && !editor.shows
        opacity: pane.fresh
        small: pane.face.fxGlide && pane.face.remote && pane.face.kind === "image" && pane.face.daemon.feed.smalls >= 0 ? String(pane.face.daemon.feed.thumb(pane.face.it.id)) : ""
        hold: pane.face.fxGlide
        onReadyChanged: pane.enter()
        onVisibleChanged: Qt.callLater(pane.note)
        onSmallChanged: Qt.callLater(pane.note)
        it: pane.face.it
        // Enough to fill the pane: a whole book would only slow the layout down
        full: pane.face.full.slice(0, 4000)
        accent: pane.face.accent
        moving: pane.face.moving
        spatial: spatial
        listing: pane.face.listing
        wide: pane.face.previewing
        openable: pane.face.kind === "folder"
        // A picture's text, selectable on it (ui/LiveText.qml)
        live: pane.face.daemon.ocr
        liveKey: words.key
        onOpened: name => pane.face.daemon.launchPath(pane.face.listPath + "/" + name)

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
        opacity: 1 - pane.fresh
        it: null
        accent: Theme.primary
        moving: false
        spatial: spatial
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
        visible: shows && !code.visible && !usb.visible && !editor.shows
        opacity: pane.fresh
        face: pane.face
        current: pane.current

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A shelf file's own preview over the plain one: Markdown, text, PDF page, office document
    FilePreview {
        id: peek

        anchors.fill: hero
        visible: !code.visible && !usb.visible && !editor.shows
        opacity: pane.fresh
        face: pane.face
        current: pane.current

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // A text file, a dropped or a copied text, edited in the preview's place (ui/Editor.qml)
    Editor {
        id: editor

        anchors.fill: hero
        visible: shows && !code.visible && !usb.visible && !pane.gone
        opacity: pane.fresh
        face: pane.face
        peek: peek

        transform: Translate {
            y: pane.way * pane.off * pane.slide
        }
    }

    // The row menu's QR code of this row's text, where the preview was: dark modules on a light
    // card in both themes, as phone cameras read best, a whole number of pixels a module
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
    }

    DActionButton {
        anchors.top: hero.top
        anchors.right: hero.right
        visible: code.visible
        buttonSize: pane.button
        iconSize: Theme.iconSize - 4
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

    // A picture seen wide (Space) takes the pane down to its edge; its figures, in one line, and
    // what stood under it lie over its foot, on a band
    readonly property bool edge: pane.face.previewing && hero.visible && hero.form === "picture"

    Rectangle {
        objectName: "band"
        visible: pane.edge && foot.visible
        anchors.fill: foot
        anchors.margins: -Theme.spacingS
        radius: Theme.cornerRadiusL
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.9)
        opacity: foot.opacity
    }

    // Figures first, the Depot way: a large value, a small word under it
    Column {
        id: foot

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        spacing: Theme.spacingS
        // The landing label takes this place while something is dragged
        opacity: pane.face.dropHot ? 0 : 1
        // A missing file has no figures to give
        visible: !pane.gone

        StyledText {
            visible: pane.edge
            width: parent.width
            elide: Text.ElideRight
            text: (pane.facts?.stats ?? []).map(stat => stat[0]).join(" · ")
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceText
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
            visible: !pane.edge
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
                    font.weight: Font.Bold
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
                // A folder or an archive read for real says how many entries it holds. Copied code
                // has its figures in Source's header; a JSON row keeps its count of keys
                model: source.shows && pane.face.kind !== "json" ? [] : pane.face.listing ? pane.face.listing.error === undefined ? [[String(pane.face.listing.total), "items"]] : [] : pane.facts?.stats ?? []

                Figure {
                    required property var modelData
                    required property int index

                    value: modelData[0]
                    caption: I18n.trFor("shelf", modelData[1])
                    ink: index === 0 ? pane.face.accent : Theme.surfaceText
                }
            }
        }

        // The text in the current picture: read, found, copied (ui/LiveTextLine.qml)
        LiveTextLine {
            id: words

            width: parent.width
            face: pane.face
            page: peek.words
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
                    lineWidth: 1.5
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
                    iconSize: Theme.iconSize - 4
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
            font.weight: Font.Medium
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
}
