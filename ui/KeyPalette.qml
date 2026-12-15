import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Palette.js" as Palette

// Ctrl+K: every action of the current row, or of the ticked rows, and the panel's own, in one
// list filtered as it is typed (core/Palette.js); Enter or a click runs one, the arrows pick
// another, Esc closes. On top, a card says what the actions apply to; under the field, the list
// comes in sections: the row's, the panel's, then the dangerous ones in the error colour
// (Palette.sectioned), walked by the keys in that order. Ctrl+M opens it on "Move to" alone
// (Ctrl+Shift+M: "Copy to"), its chip in the field; Backspace on an empty field lets the chip
// go. It takes the pane's place, on the surface the current row flows into, the list still
// there; a pane too narrow for a command and its key (the 500 px panel) gives it the whole body.
Item {
    id: kp

    required property var face
    readonly property bool inPane: width - kp.face.paneEdge >= Theme.buttonHeightS * 8
    property bool shown: false
    // "" for every command, else one family ("move", "copyto", a row menu's "Open with")
    property string scope: ""
    // "Open with"'s apps for the current row, asked on each open (daemon.appsFor)
    property var apps: null
    // The selected answer
    property int at: 0
    readonly property alias field: field
    // What the commands act on: the ticked rows, else the current one
    readonly property var about: kp.face.acting()
    // The clipboard entries a typed search found, which "Clear N matching" takes (ClipFeed.matching)
    readonly property var matches: kp.shown && !kp.face.onShelf ? kp.face.daemon.feed?.matching?.() ?? [] : []
    readonly property var results: kp.shown ? Palette.sectioned(Palette.find(Palette.withMatching(kp.face.commands(), matches.length), scope, field.text, said)) : []
    // Where Danger starts in results: the list scrolls what is above, Danger stays under it
    readonly property int split: results.some(c => Palette.section(c) === "danger") ? results.findIndex(c => Palette.section(c) === "danger") : results.length
    // Compact, so the common case fits with no scrolling
    readonly property real rowHeight: Theme.buttonHeightS - Theme.spacingS
    // The families that need no name of their own under the section's title
    readonly property var plain: ["Row", "Clipboard", "File"]

    // A section's title (Palette.section)
    function title(part) {
        if (part === "panel")
            return I18n.trFor("shelf", "Panel");
        if (part === "danger")
            return I18n.trFor("shelf", "Danger");
        return kp.about.count > 1 ? I18n.trFor("shelf", "Selection") : kp.face.onShelf ? I18n.trFor("shelf", "File") : I18n.trFor("shelf", "Entry");
    }

    // A command as its row says it, in the user's language
    function label(c) {
        if (c.plain)
            return c.label;
        if (c.choice)
            return I18n.trFor("shelf", c.label) + " › " + I18n.trFor("shelf", c.choice);
        const s = I18n.trFor("shelf", c.label);
        // On one family, the chip in the field says "Move to" already: the place alone, and the
        // picked folder's mid-sentence words starting with a capital as a line of their own
        if (c.arg !== undefined && kp.scope !== "") {
            const arg = c.place ? c.arg : I18n.trFor("shelf", c.arg);
            return c.place ? arg : arg.charAt(0).toUpperCase() + arg.slice(1);
        }
        return c.arg !== undefined ? s.arg(c.place || c.id === "do" || c.entry ? c.arg : I18n.trFor("shelf", c.arg)) : s;
    }

    // Everything the search reads of a command
    function said(c) {
        return label(c) + " " + I18n.trFor("shelf", c.text) + " " + I18n.trFor("shelf", c.group);
    }

    function open(family) {
        scope = family;
        apps = null;
        const d = kp.face.daemon;
        // The accounts are read once, when first needed: the places list them when they come
        if (kp.face.onShelf && !d.cloud.loaded && !d.cloud.loading)
            d.cloud.load();
        const row = kp.face.it;
        if (row && kp.face.onShelf && Actions.files.includes(row.kind))
            d.appsFor(kp.face.items, row, list => {
                if (kp.face.it === row)
                    kp.apps = list;
            });
        field.text = "";
        at = 0;
        shown = true;
        field.forceActiveFocus();
    }

    function close() {
        shown = false;
        kp.face.focusFace();
    }

    // Runs a command; the palette closes first. "Move to…", "Open with…" and the like open their
    // list in it instead, the chip in the field naming it
    function run(c) {
        if (c.id === "scope") {
            scope = c.what;
            field.text = "";
            at = 0;
            return;
        }
        const ids = kp.matches;
        close();
        if (c.what !== "clearMatching")
            return kp.face.command(c);
        // Held as one removal, as the full clear is: Ctrl+Z brings them back for 5 s
        const d = kp.face.daemon;
        d.commit();
        d.hold("clipboard", ids.map(id => ({
                    "model": d.feed.rows,
                    "row": {
                        id
                    }
                })));
    }

    // The face hands every key here while the palette shows
    function key(event) {
        const k = event.key;
        // Ctrl+M again on "Move to" (Ctrl+Shift+M on "Copy to") runs the selected place, as Enter
        const again = k === Qt.Key_M && (event.modifiers & Qt.ControlModifier) && scope === ((event.modifiers & Qt.ShiftModifier) ? "copyto" : "move");
        // ← with nothing typed: back to the rows on the left, as Esc
        if (k === Qt.Key_Escape || k === Qt.Key_K && (event.modifiers & Qt.ControlModifier) || k === Qt.Key_Left && field.text === "")
            close();
        else if (k === Qt.Key_Down || k === Qt.Key_Up)
            at = Math.max(0, Math.min(results.length - 1, at + (k === Qt.Key_Down ? 1 : -1)));
        else if (k === Qt.Key_Backspace && field.text === "" && scope !== "")
            scope = "";
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter || again) && results[at])
            run(results[at]);
        else
            return false;
        return true;
    }

    visible: backdrop.opacity > 0
    onResultsChanged: at = 0

    // Keeps clicks and the wheel away from the rows under it
    Rectangle {
        id: backdrop

        anchors.fill: parent
        radius: Theme.cornerRadiusL
        color: "transparent"
        opacity: kp.shown ? 1 : 0

        Behavior on opacity {
            id: fade

            Motion.Fade {
                out: fade.targetValue === 0
            }
        }

        MouseArea {
            anchors.fill: parent
            onWheel: wheel => wheel.accepted = true
            onClicked: kp.close()
        }
    }

    Rectangle {
        id: card

        // How far in it is: it slides in from the pane's side
        property real inn: kp.shown ? 1 : 0

        x: kp.inPane ? kp.face.paneEdge : 0
        width: parent.width - x
        height: parent.height
        radius: Theme.cornerRadiusL
        // In the pane, the row's own surface shows through: the palette belongs to that row
        color: kp.inPane ? "transparent" : Theme.surfaceContainerHigh
        opacity: backdrop.opacity
        scale: kp.inPane ? 1 : 0.97 + 0.03 * inn
        clip: true

        Behavior on inn {
            Motion.Spatial {}
        }

        // A click anywhere on the card stays on it: under it, the backdrop closes the palette
        MouseArea {
            anchors.fill: parent
            onClicked: field.forceActiveFocus()
        }

        // What the actions apply to: the row (its picture or its kind's glyph, its name, its
        // kind and size), the ticked rows, or the panel itself
        Rectangle {
            id: who

            // The one ticked row, else the current one: the same as about's title
            readonly property var row: kp.about.count > 1 ? null : kp.about.count === 1 ? kp.face.daemon.picked[0] : kp.face.it
            // Read only while it shows, and never the picture of a file that is gone
            readonly property string src: kp.shown && who.row?.missing !== true ? who.row?.src ?? "" : ""
            // A clipboard text by its first line; a held secret, which has none, by its kind
            readonly property string name: kp.about.count > 1 ? I18n.trFor("shelf", "%1 ticked items").arg(kp.about.count) : kp.about.kind === "" ? I18n.trFor("shelf", "Shelf") : kp.about.title.trim().split("\n")[0] || I18n.trFor("shelf", Actions.named[kp.about.kind] ?? "Text")

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: Theme.spacingS
            height: Theme.buttonHeightS + Theme.spacingS
            radius: Theme.cornerRadiusM
            color: Theme.withAlpha(kp.face.accent, 0.1)
            transform: Translate {
                x: kp.inPane ? (1 - card.inn) * Theme.spacingM : 0
            }

            ClippingRectangle {
                id: lead

                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.buttonHeightS
                height: width
                radius: Theme.cornerRadiusS
                color: Theme.withAlpha(kp.face.accent, 0.16)

                Image {
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: who.src
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                DIcon {
                    anchors.centerIn: parent
                    visible: who.src === ""
                    name: kp.about.count > 1 ? "check_circle" : kp.about.kind === "" ? "tune" : Actions.glyph[kp.about.kind] ?? "draft"
                    size: Theme.iconSizeMedium
                    color: kp.face.accent
                }
            }

            Column {
                anchors.left: lead.right
                anchors.leftMargin: Theme.spacingS
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter

                StyledText {
                    width: parent.width
                    text: who.name
                    elide: Text.ElideMiddle
                    wrapMode: Text.NoWrap
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    visible: text !== ""
                    text: (who.row?.sub ?? "") === who.name ? "" : who.row?.sub ?? ""
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }

        DSearchField {
            id: field

            anchors.left: chip.visible ? chip.right : parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: who.y + who.height + Theme.spacingS
            fieldHeight: Theme.buttonHeightS
            placeholderText: kp.scope === "move" || kp.scope === "copyto" ? I18n.trFor("shelf", "Where to?") : I18n.trFor("shelf", "What to do with it?")
            keyForwardTargets: [keys]
        }

        // Ctrl+M: only "Move to", said in the field as a chip; so is a family opened from its line
        Rectangle {
            id: chip

            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingS
            anchors.verticalCenter: field.verticalCenter
            visible: kp.scope !== ""
            width: chipText.implicitWidth + Theme.spacingM * 2
            height: field.height
            radius: height / 2
            color: Theme.withAlpha(Theme.primary, 0.2)

            StyledText {
                id: chipText

                anchors.centerIn: parent
                text: I18n.trFor("shelf", kp.scope === "copyto" ? "Copy to" : kp.scope === "move" ? "Move to" : kp.scope)
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: Theme.primary
            }
        }

        Item {
            id: keys

            Keys.onPressed: event => event.accepted = kp.key(event)
        }

        EdgeFade {
            id: listEdges

            target: list
        }

        DListView {
            id: list
            // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
            fadeEdges: false

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: field.y + field.height + Theme.spacingS
            // As tall as its rows, Danger right under them; it scrolls only when they do not fit
            height: Math.min(contentHeight, parent.height - y - Theme.spacingS - tail.height)
            clip: true
            model: kp.results.slice(0, kp.split)
            currentIndex: kp.at < kp.split ? kp.at : -1
            delegate: entryRow
        }

        // Danger stays in sight under the list, never scrolled away: still last, as the keys walk it
        Column {
            id: tail

            anchors.left: list.left
            anchors.right: list.right
            y: list.y + list.height

            Repeater {
                model: kp.results.slice(kp.split)
                delegate: entryRow
            }
        }

        // One command's row, in the list or in Danger under it
        Component {
            id: entryRow

            Item {
                id: entry

                required property var modelData
                required property int index
                // Its place in kp.results, which the keys walk: the list's and Danger's rows count as one
                readonly property int spot: index + (ListView.view ? 0 : kp.split)
                readonly property bool lit: spot === kp.at
                readonly property bool danger: modelData.danger === true
                readonly property color ink: danger ? Theme.error : Theme.surfaceText
                readonly property string part: Palette.section(modelData)
                // The section's title over its first command; Move to alone has its chip instead
                readonly property bool heads: kp.scope === "" && (spot <= 0 || Palette.section(kp.results[spot - 1]) !== part)
                // Inside the row's section, a family's name over its first command ("Open with",
                // "Move to"), while nothing is typed
                readonly property bool names: part === "item" && kp.scope === "" && kp.field.text === "" && !kp.plain.includes(modelData.group) && (spot <= 0 || kp.results[spot - 1].group !== modelData.group)

                width: list.width
                height: head.height + family.height + kp.rowHeight

                // The section's title, a line beside it to the edge
                Item {
                    id: head

                    width: parent.width
                    visible: entry.heads
                    height: visible ? Theme.fontSizeSmall + Theme.spacingS + (entry.spot > 0 ? Theme.spacingXS : 0) : 0

                    StyledText {
                        id: headText

                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.spacingXS
                        text: kp.title(entry.part)
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightBold
                        font.capitalization: Font.AllUppercase
                        font.letterSpacing: 0.6
                        color: entry.part === "danger" ? Theme.error : Theme.surfaceVariantText
                    }

                    Rectangle {
                        anchors.left: headText.right
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: headText.verticalCenter
                        height: Theme.dividerWidth
                        color: entry.part === "danger" ? Theme.withAlpha(Theme.error, 0.3) : Theme.outlineHeavy
                    }
                }

                StyledText {
                    id: family

                    anchors.top: head.bottom
                    visible: entry.names
                    height: visible ? Theme.fontSizeSmall + Theme.spacingS + Theme.spacingXXS : 0
                    leftPadding: Theme.spacingS
                    verticalAlignment: Text.AlignBottom
                    bottomPadding: Theme.spacingXXS
                    text: I18n.trFor("shelf", entry.modelData.group)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                // Selected: the accent's tint, the error's for a danger; under the pointer, a lighter one
                Rectangle {
                    anchors.fill: line
                    radius: Theme.cornerRadiusM
                    color: entry.danger ? (entry.lit ? Theme.errorSelected : Theme.errorHover) : entry.lit ? Theme.selectedContainer : Theme.withAlpha(Theme.surfaceText, Theme.stateLayerHover)
                    opacity: entry.lit || pointer.containsMouse ? 1 : 0

                    Behavior on opacity {
                        Motion.Effect {}
                    }
                }

                Item {
                    id: line

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: kp.rowHeight

                    // The rows had no pointer handler: a click fell through to the list or the
                    // backdrop and never ran anything. A click runs the command, as Enter does.
                    MouseArea {
                        id: pointer

                        objectName: "paletteRow"
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            kp.at = entry.spot;
                            kp.run(entry.modelData);
                        }
                    }

                    DIcon {
                        id: glyph

                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        name: entry.modelData.icon
                        size: Theme.iconSizeMedium
                        filled: entry.lit
                        color: entry.danger ? Theme.error : entry.lit ? Theme.onSelectedContainer : Theme.surfaceVariantText
                    }

                    StyledText {
                        id: name

                        anchors.left: glyph.right
                        anchors.leftMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, cap.x - x - Theme.spacingXS)
                        text: kp.label(entry.modelData)
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: entry.lit ? Theme.fontWeightMedium : Theme.fontWeight
                        color: entry.ink
                    }

                    // What the label leaves unsaid ("opens drive.proton.me"), when there is room
                    StyledText {
                        anchors.left: name.right
                        anchors.leftMargin: Theme.spacingS
                        anchors.right: cap.left
                        anchors.rightMargin: Theme.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== "" && width > Theme.spacingXL * 2
                        text: entry.modelData.place || entry.modelData.id === "link" ? entry.modelData.text : I18n.trFor("shelf", entry.modelData.text)
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    // Its own key when it has one, so the palette teaches it; Enter on the selected one
                    DKeycap {
                        id: cap

                        anchors.right: parent.right
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text !== ""
                        width: visible ? implicitWidth : 0
                        text: entry.modelData.keys !== "" ? I18n.trFor("shelf", entry.modelData.keys) : entry.lit ? "↵" : ""
                    }
                }
            }
        }

        StyledText {
            anchors.centerIn: list
            visible: kp.results.length === 0
            text: I18n.trFor("shelf", "No action of that name")
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.surfaceVariantText
        }
    }
}
