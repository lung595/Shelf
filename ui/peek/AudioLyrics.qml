import QtQuick
import QtQuick.Effects
import qs.Common
import qs.DCommon.Widgets
import ".." as Ui
import "../../core/Lyrics.js" as Lyrics
import "../../core/LyricsModel.js" as LyricsModel

// The lyrics of the music card (ui/peek/AudioPeek.qml). Timed and playing, they scroll: the
// sung line large and bright near the top third (in two columns: level with the middle of the
// player beside it), its words filling one by one, the others small and dimmer the further
// they are; a long silence shows three dots that fill; a click on a line goes there. A
// wheel or a drag browses freely, and a few seconds later the view follows the song again.
// Lyrics with no times, or those of a song that is not the one playing, are plain lines to
// scroll by hand. Where the card has little room (the Island's default sizes) there is no
// list: the sung line, its words filling, with the line after it and the one before it
// where they fit whole; nothing there is ever cut through its letters.
// While they are looked for: three bars that breathe; none: said. Top and
// bottom fade into the glass: a plain fade, never ui/EdgeFade.qml's blur, which smears bold
// type into a second picture of itself.
//
// Adapted from the pureLyricsPlus plugin's lyrics/LyricsOverlay.qml (MIT, (c) 2026 lung595,
// itself from DankMaterialShell, MIT, (c) 2025 Avenge Media LLC; docs/licenses/), cut down to
// the list and its follow rule.
Item {
    id: words

    // run/Lyrics.qml's answer for the song, undefined before it was asked
    property var found: undefined
    // The song plays in this card: the clock (s) runs and the lines follow it
    property bool live: false
    property real at: 0
    property bool moving: true
    // Two columns (Space): larger type, lines from the left
    property bool big: false
    // The "Online lyrics" setting, for the reason said when there are none
    property bool online: true

    signal seek(real t)

    readonly property bool timed: live && (found?.synced ?? false)
    readonly property var items: found?.state !== "ready" ? [] : timed ? LyricsModel.buildItems(LyricsModel.estimateWords(found.lines), Lyrics.look.breakGap) : LyricsModel.plainItems(found.plain)
    // The item sung now; -1 when nothing follows the clock
    readonly property int centre: timed && items.length > 0 ? LyricsModel.centreItem(items, at, -1) : -1
    // Browsed by hand: the view stays where the user left it for a moment
    property bool free: false
    // What the lines take where there is no list: a sung line of one row and of two, a dim
    // line beside it, and three lines together (a sung line of two rows then keeps the one
    // after it). The card sizes its cover by them
    readonly property real one: Math.ceil(type.lineSpacing) + Theme.spacingXS * 2
    readonly property real pair: Math.ceil(type.lineSpacing * 2) + Theme.spacingXS * 2
    readonly property real beside: Math.ceil(type.lineSpacing * restSize / size) + Theme.spacingXS
    readonly property real trio: one + beside * 2
    // Too little room for a list, whose lines would show cut at its two ends: under five
    // lines, the few that fit whole and no more. Plain lyrics always scroll
    readonly property bool brief: timed && height < pair + beside * 4
    // A narrow column (a Finder column) or a short card takes smaller type, closer lines
    property bool small: false
    // Where the sung line rests: near the top third; level with the player in two columns
    readonly property real rest: Math.round(big ? Math.max(0, height / 2 - size) : height * 0.3)
    // The share of the list that fades at each end. A few lines only: a thin band, so the
    // fade never runs through the type of the lines next to the sung one and shades their
    // glyphs from top to bottom
    readonly property real band: height < size * 8 ? Math.min(0.15, Theme.spacingXS / Math.max(1, height)) : 0.15
    // Plain lines, scrolled by hand, start anywhere: the one cut at an end fades over a
    // line's height, so no sliver of type shows there; an end the list rests on is whole
    readonly property real soft: Math.max(band, Math.min(0.4, one / Math.max(1, height)))
    readonly property real head: timed ? band : list.atYBeginning ? 0 : soft
    readonly property real tail: timed ? band : list.atYEnd ? 0 : soft
    readonly property real size: big ? Theme.fontSizeXXLarge : small ? Theme.fontSizeMedium : Theme.fontSizeXLarge
    // The lines not sung: the token one step under
    readonly property real restSize: big ? Theme.fontSizeXLarge : small ? Theme.fontSizeSmall : Theme.fontSizeLarge

    clip: true

    FontMetrics {
        id: type

        font.family: Theme.fontFamily
        font.pixelSize: words.size
        font.weight: Theme.fontWeightBold
    }

    // The line `way` lines from the sung one (-1 before, 1 after), silences skipped; null: none
    function next(way) {
        if (!timed)
            return null;
        for (let i = centre + way; i >= 0 && i < items.length; i += way)
            if (items[i].kind === "line")
                return items[i];
        return null;
    }

    Timer {
        id: back

        interval: 5000
        onTriggered: words.free = false
    }

    // The resting place moved (the card changed shape): the sung line goes there at once,
    // where the list would wait for the next line to move
    onRestChanged: Qt.callLater(settle)
    function settle() {
        const item = timed && !free ? list.itemAtIndex(centre) : null;
        if (item)
            list.contentY = item.y - rest;
    }

    function browse() {
        if (!timed)
            return;
        free = true;
        back.restart();
    }

    // What the list is seen through: whole in the middle, gone at the top and the bottom
    Item {
        id: fade

        anchors.fill: list
        visible: false
        layer.enabled: list.visible

        Rectangle {
            anchors.fill: parent
            // Black only marks the mask's opaque part (maskSource of the list); never drawn
            gradient: Gradient {
                // An end with no fade is whole from its first pixel
                GradientStop {
                    position: 0
                    color: words.head > 0 ? "transparent" : "black"
                }
                GradientStop {
                    position: words.head
                    color: "black"
                }
                GradientStop {
                    position: 1 - words.tail
                    color: "black"
                }
                GradientStop {
                    position: 1
                    color: words.tail > 0 ? "transparent" : "black"
                }
            }
        }
    }

    DListView {
        id: list

        // The mask above fades its ends; the wheel is ours (below), so a turn lets the song go
        fadeEdges: false
        showScrollBar: false
        wheelEnabled: false

        anchors.fill: parent
        visible: words.items.length > 0 && !words.brief
        layer.enabled: visible
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: fade
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
        clip: true
        model: words.items
        boundsBehavior: Flickable.StopAtBounds
        // The lines before the sung one stay in sight
        preferredHighlightBegin: words.rest
        preferredHighlightEnd: words.rest + words.size * 2
        highlightRangeMode: words.timed && !words.free ? ListView.ApplyRange : ListView.NoHighlightRange
        highlightMoveDuration: !words.moving ? 0 : Math.round((words.items[words.centre]?.move ?? 0.6) * 1000)
        highlightMoveVelocity: -1
        highlightFollowsCurrentItem: true
        currentIndex: words.free ? -1 : words.centre
        // Room above the first line and under the last, so either can reach the resting place
        header: Item {
            width: 1
            height: words.timed ? words.rest : Theme.spacingS
        }
        footer: Item {
            width: 1
            height: words.timed ? list.height * 0.5 : Theme.spacingS
        }
        onMovementStarted: words.browse()
        // DListView keeps the last place dragged to over a new model; a new song starts at its top
        onModelChanged: resetScroll()

        delegate: Loader {
            id: slot

            required property var modelData
            required property int index

            width: list.width
            sourceComponent: modelData.kind === "line" ? sung : modelData.kind === "break" ? silence : plain

            Component {
                id: sung

                AudioLyricLine {
                    group: slot.modelData.group
                    sung: slot.index === words.centre
                    at: sung ? words.at : 0
                    moving: words.moving
                    centred: !words.big
                    size: words.size
                    restSize: words.restSize
                    tight: words.small
                    rest: words.centre >= 0 && Math.abs(slot.index - words.centre) > 1 ? Lyrics.look.farAlpha : Lyrics.look.restAlpha
                    onPicked: words.seek(slot.modelData.t)
                }
            }

            // A long silence: three dots that fill as it passes
            Component {
                id: silence

                Item {
                    readonly property real share: slot.index !== words.centre ? (words.at >= slot.modelData.e ? 1 : 0) : Math.min(1, Math.max(0, (words.at - slot.modelData.t) / Math.max(0.1, slot.modelData.e - slot.modelData.t)))

                    implicitHeight: words.size + Theme.spacingS * 2

                    Row {
                        x: words.big ? 0 : (parent.width - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingS
                        opacity: slot.index === words.centre ? 1 : Lyrics.look.restAlpha

                        Repeater {
                            model: 3

                            Rectangle {
                                required property int index

                                width: Math.round(words.size * 0.45)
                                height: width
                                radius: width / 2
                                color: Theme.withAlpha(Theme.surfaceText, 0.25 + 0.75 * Math.min(1, Math.max(0, parent.parent.share * 3 - index)))
                            }
                        }
                    }
                }
            }

            Component {
                id: plain

                StyledText {
                    text: slot.modelData.text
                    width: slot.width
                    topPadding: Theme.spacingXS
                    bottomPadding: Theme.spacingXS
                    wrapMode: Text.Wrap
                    horizontalAlignment: words.big ? Text.AlignLeft : Text.AlignHCenter
                    font.pixelSize: words.big ? Theme.fontSizeLarge : Theme.fontSizeMedium
                    color: Theme.withAlpha(Theme.surfaceText, 0.78)
                }
            }
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                words.browse();
                list.contentY = Math.max(list.originY, Math.min(list.originY + list.contentHeight - list.height, list.contentY - event.angleDelta.y));
            }
        }
    }

    // Little room: the sung line, then, as the room allows, the line after it under it and
    // the line before it over it; in a silence, those two alone
    Column {
        id: few

        readonly property var cur: words.brief && words.centre >= 0 && words.items[words.centre].kind === "line" ? words.items[words.centre] : null
        // The last line sung, kept through a silence: the line's item always has one to draw
        property var held: null
        // A line too long for two rows, or for the room: plain text, cut short with an ellipsis
        readonly property bool long: lit.height > Math.min(words.height, words.pair)
        readonly property real tall: cur === null ? 0 : long ? cut.height : lit.height

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        visible: words.brief
        onCurChanged: if (cur !== null)
            held = cur.group

        Beside {
            line: words.next(-1)
            visible: line !== null && words.height >= few.tall + words.beside * 2
        }

        Item {
            width: parent.width
            height: few.tall
            visible: few.cur !== null

            Loader {
                id: lit

                width: parent.width
                active: few.held !== null
                visible: !few.long
                sourceComponent: AudioLyricLine {
                    group: few.held
                    sung: true
                    at: words.at
                    moving: words.moving
                    size: words.size
                    restSize: words.restSize
                    tight: true
                    onPicked: words.seek(few.cur.t)
                }
            }

            StyledText {
                id: cut

                width: parent.width
                visible: few.long
                text: few.cur?.group.x ?? ""
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                maximumLineCount: words.height >= words.pair ? 2 : 1
                elide: Text.ElideRight
                font.pixelSize: words.size
                font.weight: Theme.fontWeightBold
                color: Theme.surfaceText
            }
        }

        Beside {
            line: words.next(1)
            visible: line !== null && words.height >= few.tall + words.beside
        }
    }

    // A line beside the sung one where there is no list: dim, one row, a click goes there
    component Beside: StyledText {
        property var line: null

        width: parent.width
        height: words.beside
        text: line?.group.x ?? ""
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
        font.pixelSize: words.restSize
        font.weight: Theme.fontWeightBold
        color: Theme.withAlpha(Theme.surfaceText, area.containsMouse ? 0.75 : Lyrics.look.restAlpha)

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: words.seek(parent.line.t)
        }
    }

    // Back to the song after browsing
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: Theme.spacingS
        visible: words.free && list.visible
        width: follow.implicitWidth + Theme.spacingL * 2
        height: Theme.buttonHeightXS
        radius: height / 2
        color: Theme.surfaceContainerHighest

        StyledText {
            id: follow

            anchors.centerIn: parent
            text: I18n.trFor("shelf", "Follow")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                back.stop();
                words.free = false;
            }
        }
    }

    // Being looked for: three bars that breathe
    Column {
        anchors.centerIn: parent
        visible: words.found?.state === "loading"
        spacing: Theme.spacingM

        Repeater {
            model: [0.7, 0.5, 0.6]

            Rectangle {
                required property real modelData

                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(words.width, 320) * modelData
                height: Theme.spacingM
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, 0.12)

                SequentialAnimation on opacity {
                    running: parent.visible && words.moving
                    loops: Animation.Infinite

                    Ui.Motion.Effect {
                        to: 0.4
                        duration: Theme.expressiveDurations.expressiveSlowEffects * 2
                    }
                    Ui.Motion.Effect {
                        to: 1
                        duration: Theme.expressiveDurations.expressiveSlowEffects * 2
                    }
                }
            }
        }
    }

    // No words to show: none found, or a song without any. The card then gives the lyrics' room
    // to its cover and keeps only this line under the buttons
    readonly property bool none: found?.state === "none" || found?.state === "ready" && items.length === 0
    readonly property real noneHeight: blank.height

    // None, or a song without words; why, when the setting is the reason. Faint: it says what
    // is missing, it is not the card's subject
    Column {
        id: blank

        anchors.centerIn: parent
        width: parent.width
        visible: words.none
        opacity: 0.5
        spacing: Theme.spacingXXS

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingXS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "lyrics"
                size: Theme.iconSizeSmall
                color: Theme.surfaceVariantText
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: words.found?.instrumental ? I18n.trFor("shelf", "Instrumental") : I18n.trFor("shelf", "No lyrics")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }

        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            visible: !words.online && !words.found?.instrumental
            text: I18n.trFor("shelf", "Online lyrics are off")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
