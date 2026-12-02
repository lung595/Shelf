import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Palette.js" as Palette

// Ctrl+K: every action of the current row, or of the ticked rows, and the panel's own, in one
// list filtered as it is typed (core/Palette.js); Enter runs the selected one, the arrows pick
// another, Esc closes. Ctrl+M opens it on "Move to" alone (Ctrl+Shift+M: "Copy to"), its chip
// in the field; Backspace on an empty field lets the chip go. It takes the pane's place, on the
// surface the current row flows into, the list still there; a pane too narrow for a command and
// its key (the 500 px panel) gives it the whole body instead.
Item {
    id: kp

    required property var face
    readonly property bool inPane: width - kp.face.paneEdge >= kp.rowHeight * 8
    property bool shown: false
    // "" for every command, else one family ("move", "copyto")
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
    readonly property var results: kp.shown ? Palette.find(Palette.withMatching(kp.face.commands(), matches.length), scope, field.text, said) : []
    readonly property real rowHeight: Theme.buttonHeightS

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

    // Runs a command; the palette closes first
    function run(c) {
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

        // What it acts on: the row, or how many rows are ticked
        Row {
            id: who

            anchors.left: parent.left
            anchors.leftMargin: Theme.spacingM + Theme.spacingXS
            y: Theme.spacingS
            height: Theme.fontSizeSmall * 2
            spacing: Theme.spacingXS
            transform: Translate {
                x: kp.inPane ? (1 - card.inn) * Theme.spacingM : 0
            }

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: kp.about.count > 1 ? "check_circle" : kp.about.kind === "" ? "tune" : Actions.glyph[kp.about.kind] ?? "draft"
                size: Theme.fontSizeLarge
                color: kp.face.accent
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, card.width - Theme.spacingXL * 2)
                text: kp.about.count > 1 ? I18n.trFor("shelf", "%1 ticked items").arg(kp.about.count) : kp.about.kind === "" ? I18n.trFor("shelf", "Shelf") : kp.about.title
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
            y: Theme.spacingS + who.height + Theme.spacingXS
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

        EdgeFade {
            id: listEdges

            target: list
        }

        DListView {
            id: list
            // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
            fadeEdges: false
            layer.enabled: listEdges.needed
            layer.effect: listEdges.effect

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingS
            y: field.y + field.height + Theme.spacingS
            height: parent.height - y - Theme.spacingS
            clip: true
            model: kp.results
            currentIndex: kp.at
            delegate: Item {
                id: entry

                required property var modelData
                required property int index
                readonly property bool lit: index === kp.at
                readonly property color ink: modelData.danger ? Theme.error : Theme.surfaceText
                // The family's name over its first command, while nothing is typed
                readonly property bool heads: kp.field.text === "" && kp.scope === "" && (index === 0 || kp.results[index - 1]?.group !== modelData.group)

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
