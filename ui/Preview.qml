import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell
import "../core/Actions.js" as Actions
import "../core/Parse.js" as Parse
import "../core/Zoom.js" as Zoom

// The item itself, not its symbol: a picture, a page, a terminal line, a link
// card, a swatch, what a folder or an archive holds. A file with nothing to show keeps a Material shape that
// morphs into the next one. A soft glow in the item's colour sits behind it all.
// Mockup: pages, posters and link cards are drawn, not read from real files.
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

    signal opened(string name)

    readonly property string kind: it?.kind ?? ""
    readonly property bool sensitive: kind === "secret" || kind === "otp"
    // A vanished file is never read: the kind's shape stands in
    readonly property string src: it?.missing === true ? "" : it?.src ?? ""
    readonly property string form: src !== "" ? "picture" : listing ? "listing" : Actions.form[kind] ?? "shape"
    // Paper is light in both themes: the light theme's surface, the dark theme's ink, with dark type
    readonly property color sheet: Theme.isLightMode ? Theme.surface : Theme.surfaceText
    readonly property color type: Theme.isLightMode ? Theme.surfaceText : Theme.surface

    // Breathes slowly behind the content
    Shape {
        id: glow

        // One breath every 7.2 s, from 0.92 to 1.06 and back; held still it keeps scale 1
        property real breath: 0

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height) * 1.25
        height: width
        opacity: 0.55
        scale: view.moving ? 0.99 - 0.07 * Math.cos(breath) : 1
        preferredRendererType: Shape.CurveRenderer

        FrameAnimation {
            running: view.visible && view.moving
            onTriggered: glow.breath = (glow.breath + frameTime * Math.PI * 2 / 7.2) % (Math.PI * 2)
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
        anchors.fill: parent
        sourceComponent: ({
                "picture": picture,
                "page": page,
                "terminal": terminal,
                "link": link,
                "code": code,
                "swatch": swatch,
                "hidden": hidden,
                "poster": poster,
                "listing": entries
            })[view.form] ?? shape
    }

    // A picture, fitted. The wheel (or two fingers) zooms in and out about the pointer, up to
    // the picture's own pixels; a double click goes there at once, and back. Zoomed in, a drag
    // moves the picture (the middle button always, the left one beside its text), and a pill
    // says how large it is shown: a click on it fits the picture again. With Alt held, a round
    // loupe shows twice as large what its own pointer is on, and that pointer goes half as far
    // as the real one, so a small thing is easy to aim at. A new picture starts fitted.
    Component {
        id: picture

        Item {
            id: stage

            // The tests and the preview harness find it by this name
            objectName: "stage"

            // How many times its fitted size the picture is drawn, and where its corner is
            property real zoom: 1
            property real ox: 0
            property real oy: 0
            // The next change glides (a double click, the pill); the wheel and a drag do not
            property bool glide: false
            readonly property real most: Zoom.most(photo.sourceSize.width, frame.width)
            readonly property bool zoomed: zoom > 1
            // The loupe: out, where the real pointer was when it came out, and its own pointer
            property bool peering: false
            property point start: Qt.point(0, 0)
            property point eye: Qt.point(0, 0)

            function zoomTo(next, px, py, smooth) {
                const o = Zoom.about(zoom, next, px, py, ox, oy, frame.width, frame.height);
                glide = smooth && view.moving;
                zoom = next;
                ox = o.x;
                oy = o.y;
            }
            function zoomBy(notches, px, py) {
                zoomTo(Zoom.step(zoom, notches, most), px, py, false);
            }
            // As a double tap does on a phone: there at full size, or back to the whole picture
            function smart(px, py) {
                zoomTo(zoomed ? 1 : most, px, py, true);
            }
            function drag(dx, dy) {
                glide = false;
                ox = Zoom.hold(ox + dx, zoom, frame.width);
                oy = Zoom.hold(oy + dy, zoom, frame.height);
            }
            function fit() {
                zoomTo(1, frame.width / 2, frame.height / 2, true);
            }
            // The pointer at a point of the frame, with these keys held
            function hover(px, py, modifiers) {
                if (!(modifiers & Qt.AltModifier))
                    return peering = false;
                if (!peering)
                    start = Qt.point(px, py);
                peering = true;
                eye = Qt.point(Zoom.slow(start.x, px), Zoom.slow(start.y, py));
            }

            Connections {
                target: view
                function onSrcChanged() {
                    stage.glide = stage.peering = false;
                    stage.zoom = 1;
                    stage.ox = stage.oy = 0;
                }
            }

            Behavior on zoom {
                enabled: stage.glide
                NumberAnimation {
                    duration: Theme.expressiveDurations.expressiveEffects
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on ox {
                enabled: stage.glide
                NumberAnimation {
                    duration: Theme.expressiveDurations.expressiveEffects
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on oy {
                enabled: stage.glide
                NumberAnimation {
                    duration: Theme.expressiveDurations.expressiveEffects
                    easing.type: Easing.OutCubic
                }
            }

            Item {
                id: frame

                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height * photo.sourceSize.width / Math.max(1, photo.sourceSize.height))
                height: Math.min(parent.height, parent.width * photo.sourceSize.height / Math.max(1, photo.sourceSize.width))

                // Under the picture's text: what that text leaves. A drag moves a zoomed picture,
                // a double click zooms, the pointer without a button leads the loupe.
                MouseArea {
                    property point last: Qt.point(0, 0)

                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    hoverEnabled: true
                    preventStealing: stage.zoomed
                    cursorShape: stage.peering ? Qt.BlankCursor : pressed && stage.zoomed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    onPressed: mouse => last = Qt.point(mouse.x, mouse.y)
                    onPositionChanged: mouse => {
                        if (!pressed)
                            return stage.hover(mouse.x, mouse.y, mouse.modifiers);
                        stage.drag(mouse.x - last.x, mouse.y - last.y);
                        last = Qt.point(mouse.x, mouse.y);
                    }
                    onDoubleClicked: mouse => mouse.button === Qt.LeftButton && stage.smart(mouse.x, mouse.y)
                    onExited: stage.peering = false
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.cornerRadiusL
                    color: "transparent"

                    Item {
                        id: sheet

                        x: stage.ox
                        y: stage.oy
                        width: frame.width
                        height: frame.height
                        scale: stage.zoom
                        transformOrigin: Item.TopLeft

                        Image {
                            id: photo

                            anchors.fill: parent
                            source: view.src
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        // Its text, selectable where it is drawn: it zooms with the picture
                        LiveText {
                            id: words

                            anchors.fill: parent
                            live: view.live
                            liveKey: view.liveKey
                            moving: view.moving
                            zoomed: stage.zoomed
                            blank: stage.peering
                            onTwice: (x, y) => {
                                const p = words.mapToItem(frame, x, y);
                                stage.smart(p.x, p.y);
                            }
                            onHovered: (x, y, modifiers) => {
                                const p = words.mapToItem(frame, x, y);
                                stage.hover(p.x, p.y, modifiers);
                            }
                        }
                    }
                }

                WheelHandler {
                    onWheel: event => stage.zoomBy(event.angleDelta.y / 120, point.position.x, point.position.y)
                }

                // How large the picture is shown, of its own pixels; a click fits it again
                Rectangle {
                    objectName: "zoomPill"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingS
                    visible: stage.zoomed
                    width: percent.implicitWidth + Theme.spacingM * 2
                    height: Theme.buttonHeightS
                    radius: height / 2
                    color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)

                    StyledText {
                        id: percent

                        anchors.centerIn: parent
                        text: I18n.trFor("shelf", "%1 %").arg(Zoom.percent(stage.zoom, photo.sourceSize.width, frame.width))
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: stage.fit()
                    }
                }

                // The loupe, round, on its own slowed pointer; it may reach over the frame's edge
                ClippingRectangle {
                    id: loupe

                    readonly property real size: Math.round(Math.min(stage.width, stage.height) * 0.45)
                    // How many times the fitted picture it draws, and the point it looks at
                    readonly property real times: stage.zoom * Zoom.lens
                    readonly property var looks: Zoom.under(stage.eye.x, stage.eye.y, stage.ox, stage.oy, stage.zoom, frame.width, frame.height)

                    objectName: "loupe"
                    visible: stage.peering
                    x: stage.eye.x - size / 2
                    y: stage.eye.y - size / 2
                    width: size
                    height: size
                    radius: size / 2
                    color: Theme.surface
                    border.width: 2
                    border.color: Theme.withAlpha(Theme.surfaceText, 0.85)

                    Image {
                        x: loupe.size / 2 - loupe.looks.x * width
                        y: loupe.size / 2 - loupe.looks.y * height
                        width: frame.width * loupe.times
                        height: frame.height * loupe.times
                        source: loupe.visible ? view.src : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                    // Its rim, drawn inside the clip so it shows on a light picture and a dark one
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: 3
                        border.color: Theme.withAlpha(Theme.surface, 0.9)
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: width / 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.primary
                    }
                    // Its pointer: the middle of the loupe
                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 3
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.primary
                    }
                }
            }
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
                visible: view.kind !== "text"
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.sheetWidth
                height: parent.sheetHeight
                radius: Theme.cornerRadiusS
                rotation: view.kind === "text" ? 0 : -3
                color: view.sheet
                border.color: Theme.outlineHeavy
                border.width: Theme.outlineWidth

                // A written page shows its text; a document shows lines of a text it has not read
                StyledText {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    visible: view.kind === "text"
                    text: view.body
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: view.type
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: Theme.spacingM
                    visible: view.kind !== "text"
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

    Component {
        id: terminal

        Item {
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.min(parent.height, shell.implicitHeight + Theme.spacingL * 3)
                radius: Theme.cornerRadiusL
                color: Theme.withAlpha(Theme.surface, 0.7)

                Row {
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

                // The program in bold, its flags in the accent colour, as a shell would colour them.
                // A word joiner after each hyphen: lines break at spaces, never inside a flag
                // ("--force-with-" / "lease"); only a word wider than the card breaks anywhere
                StyledText {
                    id: shell

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingM
                    isMonospace: true
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceText
                    text: `<font color="${view.accent}">❯</font> ` + view.body.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/-/g, "-\u2060").split(" ").map((word, i) => i === 0 ? `<b>${word}</b>` : word.startsWith("-") ? `<font color="${view.accent}">${word}</font>` : word).join(" ")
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
                        font.weight: Font.Bold
                        color: Theme.surface
                    }
                }

                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: card.host
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Medium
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
                color: view.accent

                StyledText {
                    anchors.centerIn: parent
                    text: view.body
                    isMonospace: true
                    font.pixelSize: Theme.fontSizeXLarge * 1.6
                    // Whichever ink reads on that colour
                    color: chip.color.hslLightness > 0.55 ? "#1B1B1B" : "#FFFFFF"
                }

                // The same colour from light to dark
                Row {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: Theme.spacingM
                    spacing: Theme.spacingXS

                    Repeater {
                        model: [1.5, 1.25, 1, 0.8, 0.6]

                        Rectangle {
                            required property real modelData

                            width: Theme.spacingXL
                            height: width
                            radius: width / 2
                            color: modelData >= 1 ? Qt.lighter(chip.color, modelData) : Qt.darker(chip.color, 1 / modelData)
                            border.width: 2
                            border.color: Theme.withAlpha("#000000", 0.12)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: hidden

        Item {
            StyledText {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                isMonospace: true
                wrapMode: Text.WrapAnywhere
                text: !view.it ? "" : view.it.revealed ? view.it.plain : Actions.mask(view.it.plain, view.kind)
                font.pixelSize: Theme.fontSizeXLarge * (view.kind === "otp" ? 2 : 1.2)
                font.letterSpacing: view.kind === "otp" ? Theme.spacingS : 0
                // A code stays on one line: the clipboard tab's narrow pane shrinks it instead
                fontSizeMode: view.kind === "otp" ? Text.HorizontalFit : Text.FixedSize
                minimumPixelSize: Theme.fontSizeLarge
                color: view.it?.revealed ? view.accent : Theme.surfaceText
            }
        }
    }

    // A film frame with its length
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

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Theme.spacingS
                    width: length.implicitWidth + Theme.spacingS * 2
                    height: length.implicitHeight + Theme.spacingXS
                    radius: Theme.cornerRadiusS
                    color: Theme.withAlpha("#000000", 0.6)

                    StyledText {
                        id: length

                        anchors.centerIn: parent
                        text: "1:24"
                        font.pixelSize: Theme.fontSizeSmall
                        color: "#FFFFFF"
                    }
                }
            }
        }
    }

    // What a folder or an archive holds: its first entries, all of them once Space widened the pane
    Component {
        id: entries

        Item {
            StyledText {
                anchors.centerIn: parent
                width: parent.width
                visible: view.listing?.error !== undefined || view.listing?.total === 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: view.listing?.error ?? I18n.trFor("shelf", "Nothing inside")
                color: Theme.surfaceVariantText
            }

            DListView {
                anchors.fill: parent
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
                        size: Theme.iconSize - 4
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

                footer: StyledText {
                    width: ListView.view.width
                    height: (view.listing?.total ?? 0) > (view.listing?.entries ?? []).length ? Theme.buttonHeightS : 0
                    visible: height > 0
                    verticalAlignment: Text.AlignVCenter
                    text: I18n.trFor("shelf", "%1 more").arg((view.listing?.total ?? 0) - (view.listing?.entries ?? []).length)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // Nothing to show inside: a Material shape, which turns into the next kind's shape
    Component {
        id: shape

        Item {
            id: body

            property string from: Actions.shape[view.kind] ?? "cookie9"
            property string to: from
            readonly property string wanted: Actions.shape[view.kind] ?? "cookie9"

            onWantedChanged: {
                from = to;
                to = wanted;
                turn.restart();
            }

            Shell.MorphShape {
                id: morph

                anchors.centerIn: parent
                width: Math.min(parent.width, parent.height) * 0.72
                height: width
                fromShape: body.from
                toShape: body.to
                progress: 1
                color: Theme.withAlpha(view.accent, 0.26)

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

            DIcon {
                anchors.centerIn: parent
                name: Actions.glyph[view.kind] ?? "draft"
                size: morph.width * 0.4
                color: view.accent
            }
        }
    }
}
