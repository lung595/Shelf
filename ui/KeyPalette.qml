import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Palette.js" as Palette

// proto(palette): design exploration. Ctrl+K: every action of the current row, or of the ticked
// rows, in one list filtered as it is typed; Enter runs the first, the arrows pick another, Esc
// closes. Ctrl+M opens it on "Move to" alone (its chip in the field; Backspace on an empty field
// lets it go). Three places for it, face.proto.palette:
// - "feuille": over the list and the pane, as the F1 sheet;
// - "volet": in the pane's place, on the surface the current row flows into, the list still there;
// - "barre": a low sheet rising from the foot, its field at the bottom, the best answer just above.
Item {
    id: kp

    required property var face
    // A pane too narrow for a command and its key (the 500 px panel) takes the whole body instead
    readonly property string look: {
        const picked = kp.face.proto.palette ?? "";
        return picked === "volet" && width - kp.face.paneEdge < kp.rowHeight * 8 ? "feuille" : picked;
    }
    readonly property bool low: look === "barre"
    property bool shown: false
    // "" for every command, else one family ("move", "copyto")
    property string scope: ""
    // The selected answer
    property int at: 0
    readonly property alias field: field
    // What the commands act on: the ticked rows, else the current one
    readonly property var about: kp.face.acting()
    readonly property var results: kp.shown ? Palette.find(Palette.commands(about), scope, field.text, said) : []
    readonly property real rowHeight: Theme.buttonHeightS
    // How many rows the low sheet shows at most
    readonly property int most: 5

    // A command as its row says it, in the user's language
    function label(c) {
        const s = I18n.trFor("shelf", c.label);
        // On one family, the chip in the field says "Move to" already: the place alone
        if (c.arg !== undefined && kp.scope !== "")
            return I18n.trFor("shelf", c.arg);
        return c.arg !== undefined ? s.arg(I18n.trFor("shelf", c.arg)) : s;
    }

    // Everything the search reads of a command
    function said(c) {
        return label(c) + " " + I18n.trFor("shelf", c.text) + " " + I18n.trFor("shelf", c.group);
    }

    function open(family) {
        if (kp.look === "" || !kp.face.it)
            return;
        scope = family;
        field.text = "";
        at = 0;
        shown = true;
        field.forceActiveFocus();
    }

    function close() {
        shown = false;
        kp.face.focusFace();
    }

    // The face hands every key here while the palette shows
    function key(event) {
        const k = event.key;
        if (k === Qt.Key_Escape || k === Qt.Key_K && (event.modifiers & Qt.ControlModifier))
            close();
        else if (k === Qt.Key_Down || k === Qt.Key_Up)
            at = Math.max(0, Math.min(results.length - 1, at + ((k === Qt.Key_Down) !== kp.low ? 1 : -1)));
        else if (k === Qt.Key_Backspace && field.text === "" && scope !== "")
            scope = "";
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && results[at]) {
            const picked = results[at];
            close();
            kp.face.command(picked);
        } else
            return false;
        return true;
    }

    visible: backdrop.opacity > 0
    onResultsChanged: at = 0

    // Keeps clicks and the wheel away from the rows under it; the low sheet dims what it leaves
    Rectangle {
        id: backdrop

        anchors.fill: parent
        radius: Theme.cornerRadiusL
        color: kp.low ? Theme.withAlpha(Theme.surface, 0.55) : "transparent"
        opacity: kp.shown ? 1 : 0

        Behavior on opacity {
            Motion.Effect {}
        }

        MouseArea {
            anchors.fill: parent
            onWheel: wheel => wheel.accepted = true
            onClicked: kp.close()
        }
    }

    Rectangle {
        id: card

        // The low sheet is as tall as its answers, never more than `most` rows
        readonly property real want: Theme.spacingS * 3 + field.height + who.height + Math.min(kp.most, Math.max(1, kp.results.length)) * kp.rowHeight
        // How far in it is: it slides from where it lives (the pane's side, or the foot)
        property real inn: kp.shown ? 1 : 0

        x: kp.look === "volet" ? kp.face.paneEdge : 0
        width: parent.width - x
        height: kp.low ? want : parent.height
        y: parent.height - height + (kp.low ? (1 - inn) * Theme.spacingXL : 0)
        radius: Theme.cornerRadiusL
        // In the pane, the row's own surface shows through: the palette belongs to that row
        color: kp.look === "volet" ? "transparent" : Theme.surfaceContainerHigh
        opacity: backdrop.opacity
        scale: kp.look === "feuille" ? 0.97 + 0.03 * inn : 1
        clip: true

        Behavior on inn {
            Motion.Spatial {}
        }
        Behavior on height {
            enabled: kp.shown
            Motion.Spatial {}
        }

        // What it acts on: the row, or how many rows are ticked
        Row {
            id: who

            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM + Theme.spacingXS
            y: kp.low ? card.height - field.height - Theme.spacingS - height : Theme.spacingS
            height: Theme.fontSizeSmall * 2
            spacing: Theme.spacingXS
            transform: Translate {
                x: kp.look === "volet" ? (1 - card.inn) * Theme.spacingM : 0
            }

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: kp.about.count > 1 ? "check_circle" : Actions.glyph[kp.about.kind] ?? "draft"
                size: Theme.fontSizeLarge
                color: kp.face.accent
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, card.width - Theme.spacingXL * 2)
                text: kp.about.count > 1 ? I18n.trFor("shelf", "%1 ticked items").arg(kp.about.count) : kp.about.title
                elide: Text.ElideMiddle
                wrapMode: Text.NoWrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }

        DSearchField {
            id: field

            anchors.left: chip.visible ? chip.right : parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: kp.low ? card.height - height - Theme.spacingS : Theme.spacingS + who.height + Theme.spacingXS
            fieldHeight: Theme.buttonHeightS
            placeholderText: kp.scope === "" ? I18n.trFor("shelf", "What to do with it?") : I18n.trFor("shelf", "Where to?")
            keyForwardTargets: [keys]
        }

        // Ctrl+M: only "Move to", said in the field as a chip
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
                text: kp.scope === "copyto" ? I18n.trFor("shelf", "Copy to") : I18n.trFor("shelf", "Move to")
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.primary
            }
        }

        Item {
            id: keys

            Keys.onPressed: event => event.accepted = kp.key(event)
        }

        DListView {
            id: list

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: kp.low ? Theme.spacingS : field.y + field.height + Theme.spacingS
            height: kp.low ? who.y - y : parent.height - y - Theme.spacingS
            clip: true
            // The low sheet reads from its field up: the best answer sits just above it
            verticalLayoutDirection: kp.low ? ListView.BottomToTop : ListView.TopToBottom
            model: kp.results
            currentIndex: kp.at
            delegate: Item {
                id: entry

                required property var modelData
                required property int index
                readonly property bool lit: index === kp.at
                readonly property color ink: modelData.danger ? Theme.error : Theme.surfaceText
                // The family's name over its first command, while nothing is typed
                readonly property bool heads: kp.field.text === "" && kp.scope === "" && !kp.low && (index === 0 || kp.results[index - 1]?.group !== modelData.group)

                width: list.width
                height: kp.rowHeight + family.height

                StyledText {
                    id: family

                    visible: entry.heads
                    height: visible ? Theme.fontSizeSmall * 2.2 : 0
                    leftPadding: Theme.spacingS
                    verticalAlignment: Text.AlignBottom
                    bottomPadding: Theme.spacingXS
                    text: I18n.trFor("shelf", entry.modelData.group)
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceVariantText
                }

                Rectangle {
                    anchors.fill: line
                    radius: Theme.cornerRadiusM
                    color: Theme.withAlpha(Theme.primary, 0.16)
                    opacity: entry.lit ? 1 : 0

                    Behavior on opacity {
                        Motion.Effect {}
                    }
                }

                Item {
                    id: line

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: kp.rowHeight

                    DIcon {
                        id: glyph

                        anchors.left: parent.left
                        anchors.leftMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        name: entry.modelData.icon
                        size: Theme.iconSize - 4
                        filled: entry.lit
                        color: entry.modelData.danger ? Theme.error : entry.lit ? Theme.primary : Theme.surfaceVariantText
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
                        font.weight: entry.lit ? Font.Medium : Font.Normal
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
                        text: I18n.trFor("shelf", entry.modelData.text)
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
