import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell
import "../core/Actions.js" as Actions
import "../core/Parse.js" as Parse

// The item itself, not its symbol: a picture, a page, a terminal line, a link
// card, a swatch, what a folder or an archive holds. A file with nothing to show keeps a Material shape that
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
    // The face's fxGlide. `small`: the row's small copy of a copied picture, "" for none, shown
    // enlarged until the picture itself is read. `hold`: a picture stays until the next one is
    // read. `bare`: no glow, for the copy of the row just left that fades out over this one's.
    property string small: ""
    property bool hold: false
    property bool bare: false
    // What it shows is the row asked for: false while that row's picture is still being read
    readonly property bool ready: form !== "picture" || forms.item?.pending === false

    signal opened(string name)

    readonly property string kind: it?.kind ?? ""
    readonly property bool sensitive: kind === "secret" || kind === "otp"
    // A vanished file is never read: the kind's shape stands in
    // A copied picture not read yet shows its row's small copy meanwhile (`small`)
    readonly property string src: it?.missing === true ? "" : (it?.src ?? "") !== "" ? it.src : small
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
        visible: !view.bare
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
        id: forms

        anchors.fill: parent
        // No row, nothing built: the pane is hidden then, and the faded copy rests
        active: view.it !== null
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

    // A picture, fitted, which zooms where it is shown, its text selectable on it (ui/Zoomable.qml)
    Component {
        id: picture

        Zoomable {
            source: view.src
            hold: view.hold
            moving: view.moving
            live: view.live
            liveKey: view.liveKey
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
                        model: [1.5, 1.25, 1, 0.8, 0.6]

                        Rectangle {
                            required property real modelData

                            width: Theme.spacingXL
                            height: width
                            radius: width / 2
                            color: modelData >= 1 ? Qt.lighter(chip.color, modelData) : Qt.darker(chip.color, 1 / modelData)
                            border.width: 1
                            border.color: Theme.withAlpha(Theme.scrimColor, 0.12)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: hidden

        Item {
            id: box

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

            DListView {
                id: rows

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
