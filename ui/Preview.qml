import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell
import "../core/Actions.js" as Actions
import "../core/Detect.js" as Detect
import "../core/Parse.js" as Parse
import "../core/Shape.js" as Shape

// The item itself, not its symbol: a picture, a page, a terminal line, a link
// card, an e-mail address's contact card, a swatch, what a folder or an archive holds. A file with nothing to show keeps a Material shape that
// morphs into the next one. A soft glow in the item's colour sits behind it all.
// Pages and posters are drawn, not read from the files.
Item {
    id: view

    // The list row to show; null when the list is empty
    required property var it
    // The whole text when the feed gave it, else the row's own short one
    property string full: ""
    readonly property string body: full !== "" ? full : it?.title ?? ""
    required property color accent
    // False while the face is hidden or DMS's motion is off: the glow holds still
    required property bool moving
    // The two motions of the face, so this file animates the same way
    required property Component spatial
    // A folder's or an archive's entries as the daemon read them, { total, entries } or
    // { error }; null for any other item, or until they are read
    property var listing: null
    // The pane covers the list (Space): the whole listing scrolls and shows its sizes
    property bool wide: false
    // A folder's entries open on a double-click; an archive's stay inside it
    property bool openable: false
    // What reads the text in pictures (run/Ocr.qml) and this picture's key there; none by default
    property var live: null
    property string liveKey: ""
    // What aims that reader at this picture (ui/LiveTextAim.qml), for the Text button
    property var aim: null
    // The face's fxGlide. `small`: the row's small copy of a copied picture, "" for none, shown
    // enlarged until the picture itself is read. `hold`: a picture stays until the next one is
    // read. `bare`: no glow, for the copy of the row just left that fades out over this one's.
    property string small: ""
    property bool hold: false
    property bool bare: false
    // The room a hint under it takes at the bottom (FilePreview's hint), kept clear of the shape
    property real foot: 0
    // What knows which system an image holds (run/Os.qml), for its logo; none by default
    property var systems: null
    // The terminal card's text may be edited in place (a click on it): a clipboard row whose whole
    // text was read
    property bool editable: false
    // The terminal card shows its Copy button, the contact card's address copies at a click: only
    // where `copied` is heard
    property bool copyable: false
    // Squeezed to a sliver (the drop pane took the room above it): nothing shows, not a glow, a
    // pill of a picture or a page's dots (a drawn page needs more room than a picture or a shape
    // to read as one); a picture's own bars do not count
    readonly property bool squeezed: height - (forms.item?.roomTop ?? 0) - (forms.item?.roomBottom ?? 0) < (form === "page" ? Theme.iconSizeLarge : Theme.iconSize)
    // The terminal card is being edited
    readonly property bool editing: forms.item?.editing === true
    // Edits the terminal card from the keyboard (Ctrl+E), the caret at the end; false when it cannot
    function edit() {
        return form === "terminal" && forms.item?.begin() === true;
    }
    // The copy the terminal card's Copy, a click on the contact card's address (or Ctrl+C) asked
    // reached the clipboard: the tick shows, a light crosses the address, only while the card
    // still shows row `id`
    function confirm(id) {
        (form === "terminal" || form === "contact") && forms.item?.confirm(id);
    }
    // What it shows is the row asked for: false while that row's picture is still being read
    readonly property bool ready: form !== "picture" || forms.item?.pending === false

    // An os-release id (core/Os.js) as people write the system's name; "" for none
    function osName(id) {
        const odd = {
            "linuxmint": "Linux Mint", "pop": "Pop!_OS", "endeavouros": "EndeavourOS", "cachyos": "CachyOS",
            "opensuse": "openSUSE", "nixos": "NixOS", "freebsd": "FreeBSD", "almalinux": "AlmaLinux",
            "rhel": "Red Hat Enterprise Linux", "truenas": "TrueNAS", "raspbian": "Raspberry Pi OS", "centos": "CentOS"
        };
        return odd[id] ?? (id ? id.charAt(0).toUpperCase() + id.slice(1) : "");
    }

    signal opened(string name)
    // The terminal card's Copy button, a click on the contact card's address
    signal copied
    // An edit of the terminal card kept (Ctrl+Enter, a click out, another row): the row's id and
    // its new text; only when the text changed
    signal edited(var id, string text)
    // The edit ended, kept or cancelled (Esc): the keys go back to the face
    signal ended

    readonly property string kind: it?.kind ?? ""
    readonly property bool sensitive: kind === "secret" || kind === "otp"
    // A copied text or note: its page shows its words
    readonly property bool written: kind === "text" || kind === "markdown"
    // A vanished file is never read: the kind's shape stands in
    // A copied picture not read yet shows its row's small copy meanwhile (`small`)
    readonly property string src: it?.missing === true ? "" : (it?.src ?? "") !== "" ? it.src : small
    // The picture's zooming stage (ui/Zoomable.qml), null for any other form
    readonly property Item stage: form === "picture" ? forms.item : null
    readonly property string form: src !== "" ? "picture" : listing ? "listing" : Actions.form[kind] ?? "shape"
    // Paper is light in both themes: the light theme's surface, the dark theme's ink, with dark type
    readonly property color sheet: Theme.isLightMode ? Theme.surface : Theme.surfaceText
    readonly property color type: Theme.isLightMode ? Theme.surfaceText : Theme.surface

    onItChanged: glow.wake()
    Component.onCompleted: glow.wake()

    // Breathes slowly behind the content
    Shape {
        id: glow

        // One breath every 7.2 s, from 0.92 to 1.06 and back; held still it keeps scale 1
        property real breath: 0
        // The phase still to breathe: two breaths after each row, so an idle face stops redrawing
        property real due: 0

        // Ends on a full or an empty breath, where the glow is still, so it stops without a jolt
        function wake() {
            due = Math.PI * 4 + (Math.PI - breath % Math.PI) % Math.PI;
        }

        objectName: "glow"
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 1.25
        height: width
        visible: !view.bare
        // Not visible: the stage's bars read it
        opacity: view.squeezed ? 0 : 0.55
        // It goes with the drop pane's squeeze, not in one frame; where motion is off, at once
        Behavior on opacity {
            enabled: view.moving

            Motion.Effect {}
        }
        scale: view.moving ? 0.99 - 0.07 * Math.cos(breath) : 1
        preferredRendererType: Shape.CurveRenderer

        FrameAnimation {
            objectName: "breath"
            running: view.visible && view.moving && glow.due > 0
            onTriggered: {
                const step = Math.min(glow.due, frameTime * Math.PI * 2 / 7.2);
                glow.due -= step;
                // Its last step lands on the turn itself, not a rounding error past it
                glow.breath = glow.due > 0 ? (glow.breath + step) % (Math.PI * 2) : Math.round(glow.breath / Math.PI + step / Math.PI) % 2 * Math.PI;
            }
        }

        ShapePath {
            strokeColor: "transparent"

            fillGradient: RadialGradient {
                centerX: glow.width / 2
                centerY: glow.height / 2
                focalX: centerX
                focalY: centerY
                centerRadius: glow.width / 2

                GradientStop {
                    position: 0
                    color: Theme.withAlpha(view.accent, 0.38)
                }
                GradientStop {
                    position: 1
                    color: Theme.withAlpha(view.accent, 0)
                }
            }

            PathRectangle {
                width: glow.width
                height: glow.height
                radius: glow.width / 2
            }
        }
    }

    Loader {
        id: forms

        anchors.fill: parent
        opacity: view.squeezed ? 0 : 1
        // Faded out, nothing in it takes the pointer
        enabled: !view.squeezed
        Behavior on opacity {
            enabled: view.moving

            Motion.Effect {}
        }
        // No row, nothing built: the pane is hidden then, and the faded copy rests
        active: view.it !== null
        sourceComponent: ({
                "picture": picture,
                "page": page,
                "terminal": terminal,
                "link": link,
                "contact": contact,
                "code": code,
                "swatch": swatch,
                "hidden": hidden,
                "poster": poster,
                "listing": entries
            })[view.form] ?? shape
    }

    // A picture, fitted, which zooms where it is shown, its text selectable on it (ui/Zoomable.qml)
    Component {
        id: picture

        Zoomable {
            source: view.src
            hold: view.hold
            moving: view.moving
            live: view.live
            liveKey: view.liveKey
            aim: view.aim
        }
    }

    // A sheet of paper, with a second one behind when there are several pages
    Component {
        id: page

        Item {
            readonly property real sheetHeight: height * 0.88
            readonly property real sheetWidth: Math.min(width * 0.7, sheetHeight * 0.74)

            Rectangle {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: Theme.spacingM
                width: parent.sheetWidth
                height: parent.sheetHeight
                radius: Theme.cornerRadiusS
                rotation: 5
                color: Theme.withAlpha(view.sheet, Theme.isLightMode ? 0.7 : 0.45)
                // An edge so a near-white sheet still parts from a pale card
                border.color: Theme.outlineHeavy
                border.width: Theme.outlineWidth
                visible: !view.written
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.sheetWidth
                height: parent.sheetHeight
                radius: Theme.cornerRadiusS
                rotation: view.written ? 0 : -3
                color: view.sheet
                border.color: Theme.outlineHeavy
                border.width: Theme.outlineWidth
                // A short sheet (the drop pane took the room above it) shows the lines it has room for
                clip: true

                // A written page shows its text; a document shows lines of a text it has not read
                StyledText {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    visible: view.written
                    text: view.body
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: view.type
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    visible: !view.written
                    spacing: Theme.spacingS

                    Rectangle {
                        width: parent.width * 0.55
                        height: Theme.spacingS
                        radius: height / 2
                        color: view.accent
                    }

                    Repeater {
                        model: [1, 0.92, 0.97, 0.6, 1, 0.88, 0.95, 0.4]

                        Rectangle {
                            required property real modelData

                            width: parent.width * modelData
                            height: Theme.spacingXS
                            radius: height / 2
                            color: Theme.withAlpha(view.type, 0.3)
                        }
                    }
                }
            }
        }
    }

    // A terminal line. A click on it, or Ctrl+E, edits it in place (view.editable): Ctrl+Enter, a
    // click out of the card or another row keeps the edit, Esc puts the text back, Tab goes on to
    // the Copy button; no other key leaves the field. The Copy button sits on the dots' line.
    Component {
        id: terminal

        Item {
            id: term

            // The edit under way: the row's id, its text and the card's top when it began; null when not editing
            property var was: null
            readonly property bool editing: was !== null
            readonly property var row: view.it?.id
            readonly property bool can: view.editable
            // The height of a line of the card's text: the card shows whole lines only
            readonly property real line: Math.max(1, input.cursorRectangle.height)

            // x, y: where in the card the caret goes; none puts it at the end
            function begin(x, y) {
                if (!can)
                    return false;
                if (!editing) {
                    input.text = view.body;
                    was = {
                        "id": view.it.id,
                        "text": view.body,
                        "top": card.y
                    };
                }
                input.forceActiveFocus();
                if (x === undefined) {
                    input.cursorPosition = input.length;
                } else {
                    const p = input.mapFromItem(card, x, y);
                    input.cursorPosition = input.positionAt(p.x, p.y);
                }
                return true;
            }

            // keep: what changed is kept, else the text goes back. back: the keys go back to the face
            function end(keep, back) {
                if (!editing)
                    return;
                const w = was, text = input.text, held = input.activeFocus;
                // Cleared first: the focus leaving the field would end it a second time
                was = null;
                flick.contentY = 0;
                if (keep && text !== w.text)
                    view.edited(w.id, text);
                // The field kept the keys (another row was chosen meanwhile): the face gets them back
                if (back || held)
                    view.ended();
            }

            // Only once the copy is confirmed: a click alone says nothing yet
            function confirm(id) {
                if (id !== row)
                    return;
                told.restart();
                morph.restart();
            }

            onRowChanged: end(true, false)
            Component.onDestruction: end(true, false)
            // What the field lets through (an arrow on its first or last line, F1, a held Shift or
            // Ctrl…) is for no row while it is edited, as with the rename field
            Keys.onPressed: event => event.accepted = editing

            // While edited, a press anywhere out of the card (the list, the header, the bars) keeps
            // the edit, then goes on to what lies under it
            MouseArea {
                parent: term.editing ? term.Window.contentItem : term
                anchors.fill: parent
                z: 1000
                enabled: term.editing
                acceptedButtons: Qt.AllButtons
                onPressed: mouse => {
                    if (!card.contains(mapToItem(card, mouse.x, mouse.y)))
                        term.end(true, true);
                    mouse.accepted = false;
                }
            }

            Rectangle {
                id: card

                objectName: "terminalCard"
                // Centred, as high as its lines (whole lines, up to the preview's height), wide or
                // not; while edited its top stays put, so it grows downward and never moves under the pointer
                y: term.editing ? term.was.top : (parent.height - height) / 2
                width: parent.width
                height: Math.min(Math.floor((parent.height - (term.editing ? term.was.top : 0) - Theme.spacingL * 3) / term.line) * term.line, shell.implicitHeight) + Theme.spacingL * 3
                radius: Theme.cornerRadiusL
                color: Theme.withAlpha(Theme.surface, 0.7)
                // Its states, faint: an accent edge while edited, a fainter one under the pointer
                border.width: term.editing ? Theme.outlineWidth * 2 : Theme.outlineWidth
                border.color: term.editing ? view.accent : click.containsMouse ? Theme.withAlpha(view.accent, 0.4) : "transparent"

                Behavior on border.color {
                    enabled: view.moving

                    ColorAnimation {
                        duration: Theme.shortDuration
                    }
                }

                // A click anywhere on the card edits it, or moves the caret while it is edited
                MouseArea {
                    id: click

                    anchors.fill: parent
                    enabled: term.can
                    hoverEnabled: true
                    cursorShape: Qt.IBeamCursor
                    onClicked: mouse => term.begin(mouse.x, mouse.y)
                }

                Row {
                    id: dots

                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingXS

                    Repeater {
                        model: [Theme.error, Theme.warning, Theme.success]

                        Rectangle {
                            required property color modelData

                            width: Theme.spacingS
                            height: width
                            radius: width / 2
                            color: Theme.withAlpha(modelData, 0.7)
                        }
                    }
                }

                // Copies the row (an edit under way is kept first), then says so a moment once the
                // copy is confirmed (confirm()): its icon turns into a tick. Tab from the edited text reaches it; Esc or Tab gives the keys back
                DActionButton {
                    id: copy

                    objectName: "terminalCopy"
                    visible: view.copyable
                    // Its icon's centre the same distance from the right edge as the dots' first from the left
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingM + Theme.spacingXS - width / 2
                    anchors.verticalCenter: dots.verticalCenter
                    buttonSize: Theme.buttonHeightS
                    // Tab reaches it, a click does not take the keys: the field keeps them while
                    // it is pressed, so the card never moves under the pointer before the release
                    focusPolicy: Qt.TabFocus
                    iconSize: Theme.iconSizeMedium
                    iconName: told.running ? "check" : "content_copy"
                    iconColor: told.running ? view.accent : Theme.surfaceVariantText
                    tooltipText: told.running ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Copy")
                    onClicked: {
                        term.end(true, false);
                        view.copied();
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                            return;
                        view.ended();
                        // Any other key goes on to the face, as if the button never had the keys
                        event.accepted = event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab || event.key === Qt.Key_Escape;
                    }

                    Timer {
                        id: told

                        interval: 1500
                    }

                    // The icon turning into the tick grows back from small, with M3E's overshoot
                    Motion.Spatial {
                        id: morph

                        target: copy
                        property: "scale"
                        from: 0.6
                        to: 1
                    }
                }

                // Said in words beside the tick, for whoever pressed it from the keyboard
                StyledText {
                    anchors.right: copy.left
                    anchors.rightMargin: Theme.spacingXS
                    anchors.verticalCenter: copy.verticalCenter
                    visible: copy.visible
                    opacity: told.running ? 1 : 0
                    text: I18n.trFor("shelf", "Copied")
                    font.pixelSize: Theme.fontSizeSmall
                    color: view.accent

                    Behavior on opacity {
                        enabled: view.moving

                        Motion.Effect {}
                    }
                }

                // The text, under the dots; a long one is cut after the last whole line the card
                // holds, and scrolls with the caret while edited
                DFlickable {
                    id: flick

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingM
                    height: card.height - Theme.spacingL * 3
                    contentWidth: width
                    contentHeight: shell.implicitHeight
                    clip: true
                    // shortcut: no wheel or drag scrolling while edited, the caret scrolls it; turn wheelEnabled on if long edits get common
                    interactive: false
                    wheelEnabled: false
                    // A cut text, not a scrolled one: no bar, no faded edge
                    showScrollBar: false
                    fadeEdges: false

                    StyledText {
                        id: prompt

                        text: "❯ "
                        isMonospace: true
                        font.pixelSize: shell.font.pixelSize
                        color: view.accent
                    }

                    // The program of each line in bold, its flags in the accent colour, as a shell
                    // would colour them; drawn under the edited text too. Rich text keeps every
                    // space, tab and line as the field's plain text does (core/Actions.js shell)
                    StyledText {
                        id: shell

                        objectName: "terminalText"
                        width: flick.width
                        leftPadding: prompt.implicitWidth
                        isMonospace: true
                        textFormat: Text.RichText
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        verticalAlignment: Text.AlignTop
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                        // The plain text as the field holds it, so a click lays the caret on the
                        // glyph under the pointer and nothing rewraps as the edit begins (a flag
                        // may break at a hyphen, as it will in the field). Shown, without the
                        // trailing line breaks: no empty line at the card's foot
                        text: Actions.shell(term.editing ? input.text : view.body.replace(/\n+$/, ""), view.accent)
                    }

                    // The field: the same text and layout over the coloured one, its own glyphs
                    // transparent, so only the caret and the selection show. Not DTextEdit: that is
                    // a whole field (its own box, border, padding and scroller) and would not lie
                    // glyph for glyph over the coloured copy
                    TextEdit {
                        id: input

                        objectName: "terminalInput"
                        width: flick.width
                        visible: term.editing
                        leftPadding: prompt.implicitWidth
                        font: shell.font
                        color: "transparent"
                        selectionColor: Theme.primary
                        selectedTextColor: Theme.primaryText
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        cursorDelegate: Rectangle {
                            width: Theme.outlineWidth * 2
                            color: Theme.surfaceText
                        }
                        onActiveFocusChanged: activeFocus || term.end(true, false)
                        onCursorRectangleChanged: {
                            const r = cursorRectangle;
                            if (r.y < flick.contentY)
                                flick.contentY = r.y;
                            else if (r.y + r.height > flick.contentY + flick.height)
                                flick.contentY = r.y + r.height - flick.height;
                        }
                        Keys.onPressed: event => {
                            const k = event.key;
                            if (k === Qt.Key_Escape)
                                term.end(false, true);
                            else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier))
                                term.end(true, true);
                            // The edit is kept as the field lets the keys go
                            else if (k === Qt.Key_Tab && copy.visible)
                                copy.forceActiveFocus(Qt.TabFocusReason);
                            else
                                return;
                            event.accepted = true;
                        }
                    }
                }
            }
        }
    }

    Component {
        id: link

        Item {
            id: card

            readonly property string address: view.body
            readonly property string host: address.replace(/^[a-z]+:\/\//, "").split("/")[0]

            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.spacingM

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Theme.buttonHeightM
                    height: width
                    radius: Math.min(width / 2, Theme.cornerRadiusFull)
                    color: view.accent

                    StyledText {
                        anchors.centerIn: parent
                        text: card.host.charAt(0).toUpperCase()
                        font.pixelSize: Theme.fontSizeXLarge
                        font.weight: Theme.fontWeightBold
                        color: Theme.surface
                    }
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: card.host
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: card.address.slice(card.address.indexOf(card.host) + card.host.length) || "/"
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // A copied e-mail address as a contact card: its monogram on a Material shape picked by the
    // address (two contacts differ, and one turns into the next), the local part large, the
    // domain as a pill, and the service of a known alias domain (core/Detect.js address: read
    // from the text alone, nothing is looked up). A click on the address copies it whole
    // (view.copyable), and the panel stays
    Component {
        id: contact

        Item {
            id: who

            readonly property var parts: Detect.address(view.body) ?? ({
                    "local": view.body.trim(),
                    "domain": "",
                    "initial": "",
                    "alias": ""
                })
            // A short pane keeps the words: the monogram stands down
            readonly property bool tight: height < Theme.iconSize * 8
            readonly property real side: Math.round(Math.min(Theme.iconSize * 4.5, width * 0.5, height * 0.34))
            readonly property var shapes: ["cookie9", "clover4", "cookie6", "sunny", "flower", "cookie12", "pentagon", "clover8"]
            readonly property string wanted: shapes[Array.from(parts.local + parts.domain).reduce((sum, c) => sum + c.charCodeAt(0), 0) % shapes.length]
            property string from: wanted
            property string to: wanted

            // Only once the copy is confirmed, as the terminal card's tick
            function confirm(id) {
                if (id !== view.it?.id)
                    return;
                told.restart();
                sheen.restart();
            }

            onWantedChanged: {
                from = to;
                to = wanted;
                turn.restart();
            }

            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.spacingM

                Shell.MorphShape {
                    id: monogram

                    objectName: "contactShape"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: who.side
                    height: width
                    visible: !who.tight
                    fromShape: who.from
                    toShape: who.to
                    progress: 1
                    color: Theme.withAlpha(view.accent, 0.22)

                    // Where the shape's weight sits, from the middle of its box in shares of its
                    // side: a pentagon's is lower than its box's middle. On the way from one
                    // shape to the next, between theirs. Square shapes (DMS's setting): the middle
                    readonly property var was: Shape.centroid(monogram.fromProfile)
                    readonly property var now: Shape.centroid(monogram.toProfile)
                    readonly property bool square: Theme.shapeScale === 0
                    readonly property real turned: Math.max(0, Math.min(1, progress))
                    readonly property real midX: width * (0.5 + (square ? 0 : was.x + (now.x - was.x) * turned))
                    readonly property real midY: height * (0.5 + (square ? 0 : was.y + (now.y - was.y) * turned))

                    // The letter's ink, not its line: a J, a Q or an I has no more room on one
                    // side of its line than an M, and no font puts its capitals at mid-line
                    TextMetrics {
                        id: ink

                        font: initial.font
                        text: initial.text
                    }

                    StyledText {
                        id: initial

                        objectName: "contactInitial"
                        x: Math.round(monogram.midX - ink.tightBoundingRect.x - ink.tightBoundingRect.width / 2)
                        y: Math.round(monogram.midY - baselineOffset - ink.tightBoundingRect.y - ink.tightBoundingRect.height / 2)
                        text: who.parts.initial
                        textFormat: Text.PlainText
                        // Not a token: the initial scales with the monogram disc at any size
                        font.pixelSize: Math.round(who.side * 0.42)
                        font.weight: Theme.fontWeightMedium
                        color: view.accent
                    }

                    Loader {
                        id: turn

                        function restart() {
                            if (item)
                                item.restart();
                        }

                        sourceComponent: view.spatial
                        onLoaded: {
                            item.target = monogram;
                            item.property = "progress";
                            item.from = 0;
                            item.to = 1;
                        }
                    }
                }

                // The address, one thing to click: it goes to the clipboard whole (view.copied, as
                // the terminal card's Copy), a light crosses it once it is there, the panel stays
                Item {
                    objectName: "contactAddress"
                    width: parent.width
                    height: words.height

                    // M3's state layer, a little wider than the words; it stands in the gaps
                    // around them, so nothing moves when the address can be clicked
                    Rectangle {
                        id: layer

                        anchors.centerIn: parent
                        width: Math.min(parent.width, Math.max(local.contentWidth, pill.width) + Theme.spacingM * 2)
                        height: parent.height + Theme.spacingXS * 2
                        radius: Theme.cornerRadius
                        color: Theme.withAlpha(Theme.surfaceText, press.pressed ? Theme.stateLayerPressed : press.containsMouse ? Theme.stateLayerHover : 0)

                        Behavior on color {
                            Motion.Tint {}
                        }

                        Sheen {
                            id: sheen

                            radius: layer.radius
                            tint: view.accent
                        }

                        MouseArea {
                            id: press

                            objectName: "contactCopy"
                            anchors.fill: parent
                            visible: view.copyable
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.copied()
                        }

                        DTooltipHost {
                            objectName: "contactTip"
                            text: told.running ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Click to copy")
                            target: layer
                            hoverArea: press
                        }

                        Timer {
                            id: told

                            interval: 1500
                        }
                    }

                    Column {
                        id: words

                        width: parent.width
                        spacing: Theme.spacingM

                        // An address may be long: two lines, cut anywhere, then cut short
                        StyledText {
                            id: local

                            objectName: "contactLocal"
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: who.parts.local
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeXLarge
                            font.weight: Theme.fontWeightMedium
                            color: Theme.surfaceText
                        }

                        Rectangle {
                            id: pill

                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: who.parts.domain !== ""
                            width: Math.min(parent.width, domain.implicitWidth + Theme.spacingM * 2)
                            height: Theme.buttonHeightXS
                            radius: height / 2
                            color: Theme.withAlpha(Theme.surfaceText, 0.08)

                            StyledText {
                                id: domain

                                objectName: "contactDomain"
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - Theme.spacingM * 2)
                                text: "@" + who.parts.domain
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceVariantText
                            }
                        }
                    }
                }

                // "Proton Pass alias": the address forwards to another, which this one hides
                Rectangle {
                    objectName: "contactAlias"
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: who.parts.alias !== ""
                    width: chip.width + Theme.spacingM * 2
                    height: Theme.buttonHeightXS - Theme.spacingXS
                    radius: height / 2
                    color: Theme.withAlpha(view.accent, 0.14)

                    Row {
                        id: chip

                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "shield"
                            size: Theme.fontSizeMedium
                            color: view.accent
                        }

                        StyledText {
                            objectName: "contactAliasText"
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.trFor("shelf", "%1 alias").arg(who.parts.alias)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Theme.fontWeightMedium
                            color: view.accent
                        }
                    }
                }
            }
        }
    }

    // Structured text, laid out, its keys in the accent colour
    Component {
        id: code

        Item {
            StyledText {
                anchors.fill: parent
                isMonospace: true
                textFormat: Text.RichText
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
                text: "<pre>" + Actions.pretty(view.kind, view.body).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/"([^"]+)":/g, `<font color="${view.accent}">"$1"</font>:`) + "</pre>"
            }
        }
    }

    Component {
        id: swatch

        Item {
            Rectangle {
                id: chip

                anchors.fill: parent
                radius: Theme.cornerRadiusL
                // The copied colour as it is: the face's accent is brought to a readable lightness
                color: view.it?.tint || view.accent

                StyledText {
                    anchors.centerIn: parent
                    text: view.body
                    isMonospace: true
                    font.pixelSize: Theme.fontSizeDisplay
                    // Whichever of the theme's dark and light inks reads on that colour
                    color: chip.color.hslLightness > 0.55 ? view.type : view.sheet
                }

                // The same colour from light to dark
                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: Theme.spacingM
                    spacing: Theme.spacingXS

                    Repeater {
                        // How far each shade goes toward white (above 0) or black (below 0)
                        model: [0.4, 0.2, 0, -0.2, -0.4]

                        Rectangle {
                            required property real modelData

                            width: Theme.spacingXL
                            height: width
                            radius: width / 2
                            color: Theme.blend(chip.color, modelData >= 0 ? Theme.contrastLight : Theme.contrastDark, Math.abs(modelData))
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.scrimColor, 0.12)
                        }
                    }
                }
            }
        }
    }

    // A held secret: its mask (dots, then its last three characters; a 2FA code wholly dots),
    // the app it was copied in under it, and the whole text only while the eye is held
    Component {
        id: hidden

        Item {
            Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Theme.spacingS

                StyledText {
                    objectName: "hiddenText"
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    isMonospace: true
                    wrapMode: Text.WrapAnywhere
                    textFormat: Text.PlainText
                    text: !view.it ? "" : view.it.revealed ? view.it.plain : Actions.mask(view.it.plain, view.kind)
                    font.pixelSize: view.kind === "otp" ? Theme.fontSizeDisplay : Theme.fontSizeXXLarge
                    font.letterSpacing: view.kind === "otp" ? Theme.spacingS : 0
                    // A code stays on one line: the clipboard tab's narrow pane shrinks it instead
                    fontSizeMode: view.kind === "otp" ? Text.HorizontalFit : Text.FixedSize
                    minimumPixelSize: Theme.fontSizeLarge
                    color: view.it?.revealed ? view.accent : Theme.surfaceText
                }

                StyledText {
                    objectName: "hiddenFrom"
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: (view.it?.from ?? "") !== ""
                    text: visible ? I18n.trFor("shelf", "from %1").arg(view.it.from) : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // A film frame. No length: a row holds none, and a made-up one read as real
    Component {
        id: poster

        Item {
            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height * 16 / 9)
                height: width * 9 / 16
                radius: Theme.cornerRadiusL
                color: Theme.withAlpha(Theme.surface, 0.7)

                Rectangle {
                    anchors.centerIn: parent
                    width: Theme.buttonHeightM
                    height: width
                    radius: Math.min(width / 2, Theme.cornerRadiusFull)
                    color: view.accent

                    DIcon {
                        anchors.centerIn: parent
                        name: "play_arrow"
                        filled: true
                        size: Theme.iconSize * 1.4
                        color: Theme.surface
                    }
                }
            }
        }
    }

    // What a folder or an archive holds: its first entries, all of them once Space widened the pane
    Component {
        id: entries

        Item {
            id: listBox

            readonly property real rowH: Theme.buttonHeightS
            readonly property int count: (view.listing?.entries ?? []).length
            readonly property int total: view.listing?.total ?? 0
            // The rows on view: all once wide (the list scrolls), else those that fit, one row's
            // place kept for "N more" when some are left out
            readonly property int shows: {
                const room = Math.floor(height / rowH);
                return view.wide || count >= total && count <= room ? count : Math.min(count, Math.max(0, room - 1));
            }

            StyledText {
                anchors.centerIn: parent
                width: parent.width
                visible: view.listing?.error !== undefined || view.listing?.total === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: view.listing?.error ?? I18n.trFor("shelf", "Nothing inside")
                color: Theme.surfaceVariantText
            }

            EdgeFade {
                id: rowsEdges

                target: rows
            }

            DListView {
                id: rows
                // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
                fadeEdges: false

                width: parent.width
                height: view.wide ? parent.height - (more.visible ? listBox.rowH : 0) : listBox.shows * listBox.rowH
                visible: view.listing?.error === undefined
                clip: true
                interactive: view.wide
                model: view.listing?.entries ?? []

                delegate: Item {
                    id: entry

                    required property var modelData

                    width: ListView.view.width
                    height: Theme.buttonHeightS

                    DIcon {
                        id: mark

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        name: entry.modelData.folder ? "folder" : Actions.glyph[Actions.kindOf(entry.modelData.name)] ?? "draft"
                        size: Theme.iconSizeMedium
                        color: view.accent
                    }

                    // A name may hold a newline: one line here all the same
                    StyledText {
                        anchors.left: mark.right
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: weight.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        text: entry.modelData.name.replace(/[\n\r\t]/g, " ")
                        textFormat: Text.PlainText
                        wrapMode: Text.NoWrap
                        elide: Text.ElideMiddle
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }

                    StyledText {
                        id: weight

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: view.wide && !entry.modelData.folder ? Parse.size(entry.modelData.size) : ""
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: view.openable
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onDoubleClicked: view.opened(entry.modelData.name)
                    }
                }

            }

            // Under the rows, never past the clip of a narrow pane: how many are not on view
            StyledText {
                id: more

                objectName: "more"
                anchors.top: rows.bottom
                width: parent.width
                height: listBox.rowH
                visible: rows.visible && listBox.total > listBox.shows
                verticalAlignment: Text.AlignVCenter
                text: I18n.trFor("shelf", "%1 more").arg(listBox.total - listBox.shows)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }

    // Nothing to show inside: a Material shape, which turns into the next kind's shape, its glyph
    // on it, upright, in a halo of the same shape (a turned arch or pentagon reads as askew). An image shows its system's
    // logo for glyph, when the icon theme draws one (ui/OsLogo.qml).
    Component {
        id: shape

        Item {
            id: body

            property string from: Actions.shape[view.kind] ?? "cookie9"
            property string to: from
            readonly property string wanted: Actions.shape[view.kind] ?? "cookie9"
            // A card took most of the pane: one layer, as large as the room left
            readonly property bool tight: height < Theme.iconSize * 6
            // Wide (Space), an ISO says under its shape what is known of it without another probe
            readonly property bool told: view.wide && view.kind === "iso" && !tight
            // Generous: most of the room, never so large that the glyph shouts
            readonly property real under: (told ? facts.height + Theme.spacingL : 0) + view.foot
            readonly property real side: tight ? Math.min(width, height) : Math.min(width * 0.8, (height - under) * 0.86, Theme.iconSize * 11)
            // The shape and its halo move up together, so they keep one centre above the facts and the hint
            readonly property real lift: tight ? 0 : -under / 2

            onWantedChanged: {
                from = to;
                to = wanted;
                turn.restart();
            }

            // The halo: the same shape on the same centre and turn, a size larger, so the two
            // read as one; it follows the morph step for step
            Shell.MorphShape {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: body.lift
                width: body.side
                height: width
                fromShape: body.from
                toShape: body.to
                progress: morph.progress
                visible: !body.tight
                color: Theme.withAlpha(view.accent, 0.1)
            }

            Shell.MorphShape {
                id: morph

                anchors.centerIn: parent
                anchors.verticalCenterOffset: body.lift
                width: Math.round(body.side * (body.tight ? 1 : 0.86))
                height: width
                fromShape: body.from
                toShape: body.to
                progress: 1
                color: Theme.withAlpha(view.accent, 0.22)

                Loader {
                    id: turn

                    function restart() {
                        if (item)
                            item.restart();
                    }

                    sourceComponent: view.spatial
                    onLoaded: {
                        item.target = morph;
                        item.property = "progress";
                        item.from = 0;
                        item.to = 1;
                    }
                }
            }

            OsLogo {
                id: mark

                objectName: "heroOs"
                anchors.centerIn: parent
                anchors.verticalCenterOffset: body.lift
                size: Math.round(morph.width * 0.44)
                color: view.accent
                glyph: Actions.glyph[view.kind] ?? "draft"
                os: view.kind === "iso" ? view.systems?.of(view.it?.path ?? "") ?? "" : ""
                // The logo lands on the shape: it grows into place once it is drawn
                scale: drawn || source === "" ? 1 : 0.8

                Behavior on scale {
                    enabled: view.moving

                    Motion.Spatial {}
                }
            }

            // The system the image holds (named from its label, its files or its name: run/Os.qml),
            // then its size; the bars say the rest
            Column {
                id: facts

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.verticalCenter
                anchors.topMargin: body.lift + body.side / 2 + Theme.spacingL
                width: parent.width
                visible: body.told
                spacing: Theme.spacingXS

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: view.osName(mark.os) || I18n.trFor("shelf", "ISO")
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    text: (view.it?.size ?? 0) > 0 ? Parse.size(view.it.size) : ""
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }
            }
        }
    }
}
