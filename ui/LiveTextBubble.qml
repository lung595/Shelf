import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Ocr.js" as Ocr
import "../core/Translate.js" as Rules

// What a selection of a picture's text offers, on a small toolbar that floats above it (under
// it when there is no room above), inside the picture and a margin from its edges (core/Ocr.js
// float): the action of the
// link, address, date or number the selection is exactly, with what it will open shown beside
// it on a first line, so a misread link is seen before the click; Copy, Select all, Search
// the web, Translate; then how much is selected (the count goes first where the picture is
// narrow, then the action's words, and the icons stay). Translate asks the daemon's
// translator (run/Translate.qml), by hand, so a short line in Latin letters is translated from
// its best guess; its button exists only while translations are offered (Settings,
// Translation). Where the engine or a model is missing, the card says so with a button that
// brings it, and the translation comes by itself once it is there. Its answer opens under the buttons: the translation crisp, a
// button to copy it, the two languages in the count's place, and over it the original dimmed
// on one line wherever three lines of the translation still fit under it (the wide preview);
// in the pane the original is the selection itself, right there on the picture. Three lines
// of the answer show wherever the stage has room for them: where the picture leaves less than that beside the selection
// (the pane's picture is some 200 pixels tall), the answer is set smaller, the card comes
// closer to the selection, then it may leave the picture for the rest of the stage, on the
// side that has more room. It is never taller than that room, so the selection stays in
// sight; a longer answer scrolls. The card casts DMS's shadow, so what its edge cuts of the
// picture's text reads as behind it. A selection that reads as a secret is never
// searched nor translated. The bubble is away while the selection is being dragged or the
// picture moves. ui/Zoomable.qml builds it over the picture, never zoomed with it.
Item {
    id: bubble

    required property Item stage
    // The selection's box on the stage's frame, null for none; where the bubble may float
    required property var box
    required property var room
    // The whole stage between its bars, on the same frame: where a translation too tall for
    // the picture may go
    required property var outer
    // The selection is being dragged, or the picture moves under it
    required property bool busy

    readonly property var live: stage.live
    readonly property var item: live?.entity ?? null
    // The daemon's translator (run/Translate.qml), null where there is none
    property var translator: stage.aim?.daemon?.translator ?? null
    // This selection's key there, and its answer: { state, from, to, text }, null before any
    readonly property string key: live === null || !live.picked ? "" : "ocr|" + stage.liveKey + "|" + Math.min(live.anchor, live.head) + "." + live.lead + "-" + Math.max(live.anchor, live.head) + "." + live.trail
    // The key Translate was pressed for: another selection closes the card
    property string asked: ""
    readonly property var answer: asked !== "" && asked === key ? ((translator?.revision, translator?.results?.[key]) ?? null) : null
    readonly property bool working: answer !== null && (answer.state === "detecting" || answer.state === "translating")
    // The engine or the model this answer waits for is being brought (translator.install, fetch)
    readonly property bool fetching: answer?.state === "missing" && (translator?.working ?? null) !== null
    // A moment after a drag or a move ends, so it does not flicker between two of them
    property bool rested: true
    readonly property bool shows: box !== null && live !== null && live.picked && live.chosen !== "" && rested && !busy
    // Too narrow for the words: the count goes first (tight), then the action's name
    // (compact); the icons stay. Counted from what the bubble would hold with its words,
    // whether they show or not
    readonly property real side: Theme.buttonHeightXS - Theme.spacingXS
    readonly property int icons: live === null ? 0 : 1 + (live.whole ? 0 : 1) + (live.guarded ? 0 : 1) + (translating.active ? 1 : 0)
    readonly property real full: (deed !== null ? named.implicitWidth + tools.spacing : 0) + icons * (side + tools.spacing) + Theme.spacingS * 2
    readonly property bool tight: full + size.implicitWidth > room.w - Theme.spacingS * 2
    readonly property bool compact: full > room.w - Theme.spacingS * 2
    // A date is shown by its own words on the picture; anything else as it will open or be copied
    readonly property bool valued: item !== null && item.kind !== "date"
    // Above the selection, or under it, clear of its handle's knob; where it last was while it fades out
    property var last: ({ "x": 0, "y": 0, "below": false })
    // Room for the handle's knob (12 pixels on screen, ui/LiveText.qml handle.knob at rest) with a
    // little air: how far the bubble stands off it when snug, and what more room builds on
    readonly property real knobClear: Theme.spacingM + Theme.spacingXS
    // Room enough for the knob with air around it
    readonly property real clear: knobClear + Theme.spacingXS + Theme.spacingXXS
    readonly property real gap: snug ? knobClear : clear
    // Where it may float: the picture less a margin, so it never touches an edge nor hides
    // what stands on one (the pane's line of the picture's size); the stage less a smaller
    // one for a translation the picture has no room for
    readonly property var inner: ({ "x": room.x + Theme.spacingS, "y": room.y + Theme.spacingS, "w": room.w - Theme.spacingS * 2, "h": room.h - Theme.spacingS * 2 })
    readonly property var bounds: loose ? ({ "x": inner.x, "y": outer.y + Theme.spacingXS, "w": inner.w, "h": outer.h - Theme.spacingXS * 2 }) : inner
    readonly property var at: box !== null ? Ocr.float(box, { "w": width, "h": height }, bounds, gap) : last
    // The card without its answer, and three lines of one at each size. None of these is
    // read from the answer itself, so nothing here turns in a circle
    readonly property real shell: tools.y + tools.height + Theme.spacingXS + Theme.spacingS
    readonly property real three: 3 * large.implicitHeight
    readonly property real threeSmall: 3 * little.implicitHeight
    // The picture leaves less than three lines beside the selection: smaller type, a closer
    // card; still less: out of the picture, into the stage
    readonly property bool snug: answer !== null && box !== null && Ocr.headroom(box, inner, clear) < shell + three
    readonly property bool loose: snug && Ocr.headroom(box, inner, gap) < shell + threeSmall
    readonly property real space: box !== null ? Ocr.headroom(box, bounds, gap) : room.h
    // The original is said again over its translation where three lines still fit under it
    readonly property bool roomy: !snug && space >= shell + little.implicitHeight + Theme.spacingXS + three
    // How tall the translation may be before it scrolls: what the selection leaves on its
    // roomier side, and no more than 45 % of the picture where that still shows three lines
    readonly property real chrome: shell + (roomy ? little.implicitHeight + Theme.spacingXS : 0)
    readonly property real most: Math.max(little.implicitHeight, Math.min(Math.max(room.h * 0.45, chrome + (snug ? threeSmall : three)), space) - chrome)
    onAtChanged: {
        if (box !== null)
            last = at;
    }
    readonly property var deeds: ({
            "link": ["open_in_new", I18n.trFor("shelf", "Open link")],
            "email": ["mail", I18n.trFor("shelf", "Write e-mail")],
            "phone": ["content_copy", I18n.trFor("shelf", "Copy number")],
            "date": ["event", I18n.trFor("shelf", "Add to calendar")],
            "address": ["map", I18n.trFor("shelf", "Open in Maps")]
        })
    readonly property var deed: item ? deeds[item.kind] : null

    objectName: "liveBubble"
    x: at.x
    y: at.y
    width: card.width
    height: card.height
    visible: shows || opacity > 0
    opacity: shows ? 1 : 0
    scale: shows ? 1 : 0.85
    // It grows from the side that faces the selection
    transformOrigin: at.below ? Item.Top : Item.Bottom

    onBusyChanged: busy ? (back.stop(), rested = false) : back.restart()

    Timer {
        id: back

        interval: 120
        onTriggered: bubble.rested = true
    }

    Behavior on opacity {
        enabled: bubble.stage.moving
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastEffects
        }
    }
    Behavior on scale {
        enabled: bubble.stage.moving
        Motion.Spatial {}
    }

    function translate() {
        asked = key;
        // By hand: an unsure language in Latin letters is translated from its best guess
        translator?.ask(key, live.chosen, true);
    }

    // A language's name inside a sentence, as the translation card says it
    function named(code) {
        return Rules.inline(Rules.nameOf(code), I18n.trFor("shelf", Rules.nameOf(code)));
    }

    // One line of each size the answer is set in
    StyledText {
        id: large

        visible: false
        text: "X"
        font.pixelSize: Theme.fontSizeMedium
    }
    StyledText {
        id: little

        visible: false
        text: "X"
        font.pixelSize: Theme.fontSizeSmall
    }

    // The card's shadow, DMS's own (and off with it): the card floats over the picture
    ElevationShadow {
        anchors.fill: card
        level: Theme.elevationLevel2
        targetRadius: card.radius
        targetColor: card.color
        shadowEnabled: Theme.elevationEnabled
    }

    Rectangle {
        id: card

        width: Math.max(tools.implicitWidth + Theme.spacingS * 2, bubble.answer !== null ? Math.min(Theme.spacingXL * 13, bubble.room.w - Theme.spacingS * 2) : 0)
        height: tools.y + tools.height + Theme.spacingXS + (bubble.answer !== null ? said.implicitHeight + Theme.spacingS : 0)
        // A pill; with a line over its buttons or the translation under them, a card
        radius: bubble.answer !== null || bubble.valued ? Theme.cornerRadiusL : height / 2
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.withAlpha(Theme.surfaceText, 0.12)
        clip: true

        Behavior on height {
            enabled: bubble.stage.moving && bubble.shows
            Motion.Spatial {}
        }

        // A click on the bubble is not one on the picture under it
        MouseArea {
            anchors.fill: parent
        }

        // As it will open or be copied: a misread link is seen before the click
        StyledText {
            id: value

            objectName: "liveBubbleValue"
            x: Theme.spacingM
            y: Theme.spacingS
            width: card.width - Theme.spacingM * 2
            visible: bubble.valued
            text: bubble.item?.value ?? ""
            wrapMode: Text.NoWrap
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        Row {
            id: tools

            x: Theme.spacingS
            y: bubble.valued ? value.y + value.height + Theme.spacingXXS : Theme.spacingXS
            height: Theme.buttonHeightXS
            spacing: Theme.spacingXS

            // The selected link, address, date or number: what it does, in words
            DButton {
                id: named

                objectName: "liveBubbleDeed"
                anchors.verticalCenter: parent.verticalCenter
                visible: bubble.deed !== null && !bubble.compact
                variant: "tonal"
                buttonHeight: Theme.buttonHeightXS - Theme.spacingXS
                iconName: bubble.deed?.[0] ?? ""
                text: bubble.deed?.[1] ?? ""
                onClicked: bubble.live.act()
            }
            DActionButton {
                id: bare

                anchors.verticalCenter: parent.verticalCenter
                visible: bubble.deed !== null && bubble.compact
                buttonSize: Theme.buttonHeightXS - Theme.spacingXS
                iconSize: Theme.iconSize - 6
                iconName: bubble.deed?.[0] ?? ""
                iconColor: Theme.primary
                focusPolicy: Qt.TabFocus
                tooltipText: bubble.deed?.[1] ?? ""
                onClicked: bubble.live.act()
            }
            DActionButton {
                objectName: "liveBubbleCopy"
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightXS - Theme.spacingXS
                iconSize: Theme.iconSize - 6
                iconName: "content_copy"
                iconColor: Theme.surfaceText
                focusPolicy: Qt.TabFocus
                tooltipText: bubble.item?.kind === "link" ? I18n.trFor("shelf", "Copy the link") : bubble.item?.kind === "email" || bubble.item?.kind === "address" ? I18n.trFor("shelf", "Copy the address") : bubble.item?.kind === "phone" ? I18n.trFor("shelf", "Copy the number") : I18n.trFor("shelf", "Copy the selection")
                onClicked: bubble.live.copy()
            }
            DActionButton {
                objectName: "liveBubbleAll"
                anchors.verticalCenter: parent.verticalCenter
                visible: bubble.live !== null && !bubble.live.whole
                buttonSize: Theme.buttonHeightXS - Theme.spacingXS
                iconSize: Theme.iconSize - 6
                iconName: "select_all"
                iconColor: Theme.surfaceText
                focusPolicy: Qt.TabFocus
                tooltipText: I18n.trFor("shelf", "Select all the text")
                onClicked: bubble.live.selectAll()
            }
            DActionButton {
                objectName: "liveBubbleSearch"
                anchors.verticalCenter: parent.verticalCenter
                visible: bubble.live !== null && !bubble.live.guarded
                buttonSize: Theme.buttonHeightXS - Theme.spacingXS
                iconSize: Theme.iconSize - 6
                iconName: "travel_explore"
                iconColor: Theme.surfaceText
                focusPolicy: Qt.TabFocus
                tooltipText: I18n.trFor("shelf", "Search the web")
                onClicked: bubble.live.search()
            }
            // Only where translations are offered; never a secret, never a whole book
            Loader {
                id: translating

                objectName: "liveBubbleTranslate"
                anchors.verticalCenter: parent.verticalCenter
                active: bubble.translator !== null && bubble.translator.on !== false && bubble.live !== null && !bubble.live.guarded && bubble.live.chosen.length <= Ocr.most.translate
                visible: active

                sourceComponent: DActionButton {
                    buttonSize: Theme.buttonHeightXS - Theme.spacingXS
                    iconSize: Theme.iconSize - 6
                    iconName: "translate"
                    iconColor: bubble.answer !== null ? Theme.primary : Theme.surfaceText
                    focusPolicy: Qt.TabFocus
                    enabled: !bubble.working
                    tooltipText: I18n.trFor("shelf", "Translate")
                    onClicked: bubble.translate()
                }
            }
            // How much is selected
            StyledText {
                id: size

                objectName: "liveBubbleSize"
                anchors.verticalCenter: parent.verticalCenter
                visible: !bubble.tight && bubble.answer?.state !== "done"
                rightPadding: Theme.spacingXS
                text: bubble.live === null ? "" : bubble.live.chosen.length === 1 ? I18n.trFor("shelf", "1 character") : I18n.trFor("shelf", "%1 characters").arg(bubble.live.chosen.length)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
            // Once translated: from which language to which, in the count's place
            StyledText {
                objectName: "liveBubblePair"
                anchors.verticalCenter: parent.verticalCenter
                visible: bubble.answer?.state === "done"
                rightPadding: Theme.spacingXS
                text: String(bubble.answer?.from ?? "").toUpperCase() + " → " + String(bubble.answer?.to ?? "").toUpperCase()
                font.pixelSize: Theme.fontSizeXSmall
                font.weight: Font.Medium
                font.letterSpacing: 0.6
                color: Theme.primary
            }
        }

        // The translator's answer, under the buttons
        Column {
            id: said

            objectName: "liveBubbleSaid"
            x: Theme.spacingM
            y: tools.y + tools.height + Theme.spacingXS
            width: card.width - Theme.spacingM * 2
            visible: bubble.answer !== null
            spacing: Theme.spacingXS

            Row {
                visible: bubble.working || bubble.fetching
                height: Theme.iconSize
                spacing: Theme.spacingS

                WavyRing {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.iconSizeSmall
                    height: width
                    indeterminate: true
                    color: Theme.primary
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: bubble.fetching ? I18n.trFor("shelf", Rules.stepTitle(bubble.translator.working)).replace("%1", bubble.named(bubble.translator.fetched)) : I18n.trFor("shelf", "Translating…")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
            // One line for what went no further: the same language (or none that is sure),
            // no engine or no model, a failure
            StyledText {
                objectName: "liveBubbleNote"
                readonly property string tongue: String(bubble.answer?.to || bubble.answer?.from || "")

                width: parent.width
                visible: text !== ""
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: bubble.answer?.state === "failed" || bubble.answer?.state === "missing" && (bubble.translator?.installError ?? "") !== "" ? Theme.error : Theme.surfaceVariantText
                text: bubble.answer?.state === "same" ? (tongue !== "" ? I18n.trFor("shelf", "Already in %1").arg(tongue.toUpperCase()) : I18n.trFor("shelf", "Nothing to translate: this text is in your language, or its language is not clear."))
                      : bubble.fetching ? ""
                      : bubble.answer?.state === "missing" ? ((bubble.translator?.installError ?? "") !== "" ? bubble.translator.installError : bubble.answer.need === "model" ? I18n.trFor("shelf", "The %1 model is missing.").arg(bubble.named(bubble.answer.from)) : I18n.trFor("shelf", "Translation is not available"))
                      : bubble.answer?.state === "failed" ? I18n.trFor("shelf", "Translation failed") : ""
            }
            // What is missing, one click away: the engine with its models, or the model alone.
            // The translation then comes by itself (the translator asks again what waited).
            // Python itself is brought from the translation card and the settings, not from here
            DButton {
                objectName: "liveBubbleGet"
                visible: bubble.answer?.state === "missing" && bubble.answer.need !== undefined && !bubble.fetching && bubble.translator.needsPython !== true
                variant: "tonal"
                maximumWidth: parent.width
                iconName: "download"
                text: bubble.answer?.need === "engine" ? I18n.trFor("shelf", "Install translation") : I18n.trFor("shelf", "Download")
                onClicked: bubble.answer.need === "engine" ? bubble.translator.install(bubble.answer.from) : bubble.translator.fetch(bubble.answer.from, bubble.answer.to)
            }
            // The original, dimmed, on one line, where the picture is large; then the
            // translation, crisp, which scrolls when it is taller than the bubble may be,
            // with the button that copies it at its top right
            StyledText {
                id: original

                objectName: "liveBubbleOriginal"
                width: parent.width
                visible: bubble.answer?.state === "done" && bubble.roomy
                text: bubble.live?.chosen.replace(/\s+/g, " ") ?? ""
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
            Item {
                width: parent.width
                height: Math.max(scroll.height, copyIt.height)
                visible: bubble.answer?.state === "done"

                DFlickable {
                    id: scroll

                    objectName: "liveBubbleScroll"
                    width: parent.width - copyIt.width - Theme.spacingXS
                    height: Math.min(contentHeight, bubble.most)
                    contentHeight: crisp.implicitHeight
                    clip: true
                    showScrollBar: contentHeight > height + 0.5

                    StyledText {
                        id: crisp

                        objectName: "liveBubbleCrisp"
                        // Clear of the scroll bar a long answer gets
                        width: scroll.width - Theme.spacingXS * 2
                        text: bubble.answer?.state === "done" ? String(bubble.answer.text ?? "") : ""
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        font.pixelSize: bubble.snug ? Theme.fontSizeSmall : Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }
                }
                DActionButton {
                    id: copyIt

                    objectName: "liveBubbleCopySaid"
                    anchors.right: parent.right
                    buttonSize: Theme.buttonHeightXS - Theme.spacingS
                    iconSize: Theme.iconSizeSmall
                    iconName: "content_copy"
                    iconColor: Theme.surfaceText
                    focusPolicy: Qt.TabFocus
                    tooltipText: I18n.trFor("shelf", "Copy the translation")
                    onClicked: bubble.live.copied(bubble.answer.text)
                }
            }
        }
    }
}
