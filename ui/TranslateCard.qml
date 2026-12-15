import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Catalogue.js" as Catalogue
import "../core/Peek.js" as Peek
import "../core/Translate.js" as Rules

// The pane's preview of a text in another language: the original and, under it, its translation
// into the user's language, made on this machine by the daemon's translator
// (run/Translate.qml). One header row names the two languages ("EN → FR"), swaps which one
// shows first, copies the translation and closes the card; in the pane it takes the row of the
// kind's word and tools (ui/Pane.qml), so the texts get the room. The original is a dim excerpt
// (seen wide, "Show all" unfolds it), the translation crisp, each paragraph a block of its own. While it is made, soft bars shimmer
// where its lines will be and each paragraph lands as it comes; without the engine or a model,
// the card offers to install it, the button always in view, and shows how far the download is,
// with a Cancel; a failure says why and offers to try again.
// It shows by itself for a copied text whose row wears a language chip, once that language can
// be translated (the engine and its model are there), 300 ms after the row is selected (the
// rows passed on the way are never asked); its close button gives the row its plain preview
// back (face.untranslated), Ctrl+T brings the card again. Esc does the same only on a card the
// user asked for or chose with Ctrl+T: on one that came by itself it closes the search, the
// ticks, then Shelf, as on any row. Before the engine or the
// model is there, the plain preview stays, with one line under it that offers the translation
// (`banner`, drawn by the pane). It also shows for any row the menu's Translate was asked on
// (face.translating: a copied text, a .txt or Markdown file, a PDF). A secret, a held row or
// code never gets here. Nothing is copied or pasted in the row's place: copying the
// translation is this card's button, or Ctrl+T then Enter (face.useTranslation).
Item {
    id: card

    required property var face
    // Seen wide (Space), between the pane's bars: the sheet's corners are the bars' own
    property bool wide: false
    // In the pane, the room its header leaves at the right for the pane's own menu button
    property real inset: 0

    readonly property var it: face.it
    readonly property var translator: face.daemon.translator
    // The menu's Translate on this row: { id, text }; null when the row only wears a chip
    readonly property var asked: face.translating && face.translating.id === it?.id ? face.translating : null
    // A copied text in another language, which the user did not send away (Esc, the close button)
    readonly property bool foreign: asked === null && it !== null && !face.onShelf && !face.browsing && (it.kind === "text" || it.kind === "markdown") && (it.id ?? -1) >= 0
                                    && (it.lang ?? "") !== "" && translator.on && !translator.mine(it.lang) && face.untranslated[it.id] !== true
    // Translated unasked once the selection rests on it, when nothing has to be downloaded first
    readonly property bool unasked: foreign && translator.ready(it.lang)
    // Else the plain preview stays, and the pane offers the translation in one line under it
    readonly property bool banner: foreign && translator.probed && (!unasked || status === "missing")
    // The whole text, once the clipboard gave it; a made-up row has its title only
    readonly property string text: asked ? asked.text : !unasked ? "" : face.remote ? face.full : it.title ?? ""
    readonly property string key: text === "" || it === null ? "" : (asked ? "ask|" : "clip|") + it.id + "|" + Peek.hash(text)
    readonly property var result: translator.revision >= 0 && key !== "" ? translator.results[key] ?? null : null
    // "waiting" before the answer, then the translator's own state; a file with no text is a failure of its own
    readonly property string status: asked && text === "" ? "failed" : result === null || result.state === "detecting" ? "waiting" : result.state
    // The plain preview stays for a text that turned out to be in one of the user's languages,
    // unless the user asked: then the card says there is nothing to translate
    readonly property bool shows: asked !== null || unasked && status !== "same" && status !== "missing"
    readonly property string from: result?.from || (it?.lang ?? "")
    readonly property string to: result?.to || translator.my
    // The translation whole, "" until then; what is there of it while it is made
    readonly property string translated: status === "done" ? result.text : ""
    readonly property string partial: status === "translating" ? result.text : ""
    readonly property bool busy: status === "waiting" || status === "translating"
    // The paragraphs still to come while it is made; one at least before the worker said
    readonly property int owed: status === "translating" ? result.left ?? 1 : 1
    // The engine or a model is to come: the offer and its progress take the card
    readonly property bool offering: status === "missing" && !sealed.running
    // The translation first (the swap button); Ctrl+T chose it for Enter and Ctrl+C
    property bool swapped: false
    // In the pane the original then leaves the scroll for one line at the card's foot
    readonly property bool pinned: swapped && !wide
    readonly property bool chosen: face.useTranslation && translated !== ""
    // Seen wide, the original is an excerpt too, so the translation starts near the sheet's
    // top; "Show all" unfolds it whole, for this text only
    property bool whole: false
    // The pane's card and the wide one are the same: its scroll starts again from the top
    onWideChanged: scroll.contentY = 0
    // The height that shows both texts whole, for the wide preview's growth (ShelfFace.regrow)
    readonly property real natural: shows ? head.height + Theme.spacingM * 2 + body.height + Theme.spacingM * 2 : 0
    // The card's own colour: the theme's primary (a text row's accent is a quiet grey)
    readonly property color tint: Theme.primary
    // The original's ink, dimmed for real under the translation's full one: surfaceVariantText
    // reads almost as bright. 0.65 keeps 4.5:1 on a light surface
    readonly property color dim: Theme.withAlpha(Theme.surfaceText, 0.65)
    readonly property color dimLabel: Theme.withAlpha(Theme.surfaceText, 0.72)
    readonly property var working: translator.working
    readonly property string why: asked && text === "" ? "empty" : result?.why ?? ""
    // The original as it was given, and the translation's paragraphs, the finished ones while it is made
    readonly property string source: text !== "" ? text : it?.title ?? ""
    // Read from the answer itself, not from `translated` and `partial`: when it ends they change
    // one after the other, and for a moment both are empty, which would take every paragraph
    // away and land them all again
    readonly property var paragraphs: (status === "done" || status === "translating" ? result.text : "").split(/\n[ \t]*\n\s*/).map(p => p.replace(/^\n+|\s+$/g, "")).filter(p => p !== "")
    // One line of the translation and of the original, in whole pixels: the bars to come, the
    // card's visible height and its fade are counted in lines
    readonly property int pitch: Math.round(ink.height * 1.35)
    readonly property int fine: Math.round(faint.height * 1.25)
    readonly property real knob: Theme.buttonHeightXS

    function name(code) {
        return I18n.trFor("shelf", Rules.nameOf(code));
    }

    // A language's name inside a sentence ("the German model", « le modèle allemand »)
    function inline(code) {
        return Rules.inline(Rules.nameOf(code), name(code));
    }

    // The translation to the clipboard; the daemon's toast never shows it
    function copy() {
        if (translated === "")
            return;
        face.daemon.pasteText(translated, true);
        told.restart();
        morph.restart();
    }

    function retry() {
        if (key !== "")
            translator.ask(key, text, asked !== null);
    }

    // The two texts trade places: what shows fades out, the places change unseen, the new
    // order fades in and rises a little; at once with motion off. The scroll goes back to its top
    function swap() {
        if (face.moving)
            return trade.restart();
        swapped = !swapped;
        scroll.contentY = 0;
    }

    // The visible height of the scroll in a `room`: all of it when the texts fit, else cut back
    // to the end of a line, so no line is cut through its letters
    function fit(room) {
        if (body.height <= room)
            return Math.max(0, room);
        let best = 0;
        const take = (top, lines, each) => {
            const n = Math.min(lines, Math.floor((room - top) / each));
            if (n > 0)
                best = Math.max(best, top + n * each);
        };
        if (original.visible && excerpt.visible)
            take(original.y + excerpt.y, excerpt.lineCount, fine);
        for (let i = 0; i < paras.count; i++) {
            const p = paras.itemAt(i);
            if (p)
                take(answer.y + texts.y + p.y, p.lineCount, pitch);
        }
        if (shimmer.visible)
            take(answer.y + texts.y + shimmer.y, bars.count, pitch);
        return best > 0 ? best : Math.max(0, room);
    }

    // What the card says in place of a translation: a tinted tile with an icon, then a headline,
    // a line of detail and a button, given as its children. One layout for a missing engine, a
    // missing model, a failure and a text with nothing to translate, each starting where the
    // translation's first line would. An inline component sees none of the card's ids: the
    // colour and the smallest pane are told to it
    component Notice: Row {
        id: notice

        property string icon: ""
        property color tone: Theme.primary
        property bool low: false
        default property alias words: side.data

        topPadding: Theme.spacingXS
        spacing: Theme.spacingM

        // The smallest pane gives its width to the words and the button
        Rectangle {
            id: tile

            objectName: "translateTile"
            visible: !notice.low
            width: Theme.buttonHeightS
            height: width
            radius: Theme.cornerRadiusM
            color: Theme.withAlpha(notice.tone, 0.16)

            DIcon {
                anchors.centerIn: parent
                name: notice.icon
                size: Theme.iconSize
                color: notice.tone
            }
        }

        Column {
            id: side

            width: notice.width - (tile.visible ? tile.width + notice.spacing : 0)
            spacing: Theme.spacingS
        }
    }

    FontMetrics {
        id: ink

        font.family: probe.font.family
        font.pixelSize: Theme.fontSizeMedium
    }
    FontMetrics {
        id: faint

        font.family: probe.font.family
        font.pixelSize: Theme.fontSizeSmall
    }
    FontMetrics {
        id: bold

        font.family: probe.font.family
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
    }
    StyledText {
        id: probe

        visible: false
    }

    // The paragraphs shown, kept in step with `paragraphs` one by one: a paragraph that comes
    // is a new block that lands, those already there do not move. Held by a property, not as a
    // child: a model among the card's children has a `data` method where an item has its
    // children, and whoever walks the face's tree (the tests do) trips on it
    readonly property ListModel blocks: ListModel {
        id: parts
    }
    onParagraphsChanged: {
        while (parts.count > paragraphs.length)
            parts.remove(parts.count - 1);
        paragraphs.forEach((words, i) => {
            if (i >= parts.count)
                parts.append({
                    "words": words
                });
            else if (parts.get(i).words !== words)
                parts.setProperty(i, "words", words);
        });
    }

    // Quick moves through the list ask nothing: only the row the selection rests on. What the
    // menu asked for is asked at once
    Timer {
        id: dwell

        interval: 300
        onTriggered: card.key !== "" && card.result === null && card.translator.ask(card.key, card.text)
    }
    property string last: ""
    onKeyChanged: {
        whole = false;
        // The row left: its answer is dropped (a finished one stays in the translator's memory)
        if (last !== "")
            translator.forget(last);
        last = key;
        dwell.stop();
        trade.stop();
        body.opacity = 1;
        scroll.contentY = 0;
        if (key === "")
            return;
        asked ? translator.ask(key, text, true) : dwell.restart();
    }
    Component.onDestruction: last !== "" && translator.forget(last)

    // The seal of an install that ended well, for a moment, before the translation comes
    Connections {
        target: card.translator
        function onFinished(ok) {
            if (ok && card.shows)
                sealed.restart();
        }
    }
    Timer {
        id: sealed

        interval: 600
    }

    SequentialAnimation {
        id: trade

        NumberAnimation {
            target: body
            property: "opacity"
            to: 0
            duration: Theme.expressiveDurations.expressiveFastEffects
        }
        ScriptAction {
            script: {
                card.swapped = !card.swapped;
                scroll.contentY = 0;
            }
        }
        ParallelAnimation {
            Motion.Effect {
                target: body
                property: "opacity"
                to: 1
            }
            Motion.Spatial {
                target: lift
                property: "y"
                from: 6
                to: 0
            }
        }
    }

    // In the pane, on the pane's own surface, in the row of the kind's word and tools; wide, on
    // the sheet itself: the glass around a wide preview is dark in both themes
    Item {
        id: head

        // The two languages and the three buttons do not all fit in the narrowest pane: the
        // close button stands down there, and the row's menu says "Close the translation"
        readonly property bool tight: width < langs.width + card.knob * 3 + Theme.spacingS

        z: 1
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: card.wide ? Theme.spacingM : 0
        anchors.rightMargin: card.wide ? Theme.spacingM : card.inset
        height: card.wide ? Math.max(chips.height, copy.height) : card.face.rowHeight

        Row {
            id: chips

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            Row {
                id: langs

                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXS

                Chip {
                    objectName: "fromChip"
                    visible: word !== ""
                    pad: card.wide ? Theme.spacingM : Theme.spacingS
                    word: card.from.toUpperCase()
                }

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "arrow_forward"
                    size: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                }

                // In the card's colour once the way into it is there; an outline until then
                Chip {
                    objectName: "toChip"
                    pad: card.wide ? Theme.spacingM : Theme.spacingS
                    word: card.to.toUpperCase()
                    tone: hollow ? Theme.surfaceVariantText : card.tint
                    hollow: card.status === "missing"
                }
            }

            // The quiet word of trust: this text went nowhere. Seen wide only, an icon with
            // its words: in the pane a lone glyph beside the buttons reads as one more button
            Row {
                objectName: "translateTrust"
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: Theme.spacingS
                spacing: Theme.spacingXS
                visible: card.wide && card.width >= 360

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "computer"
                    size: Theme.fontSizeMedium
                    color: Theme.surfaceVariantText
                    opacity: 0.7
                }

                StyledText {
                    id: offline

                    anchors.verticalCenter: parent.verticalCenter
                    text: card.result?.cut ? I18n.trFor("shelf", "On this computer · first %1 characters").arg(Rules.most.chars) : I18n.trFor("shelf", "On this computer")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }

        Row {
            id: buttons

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // Said in words beside the tick, for whoever pressed it from the keyboard; in the
            // pane the tick alone has the room
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: Theme.spacingXS
                opacity: told.running && card.wide ? 1 : 0
                visible: opacity > 0
                text: I18n.trFor("shelf", "Copied")
                font.pixelSize: Theme.fontSizeSmall
                color: card.tint

                Behavior on opacity {
                    enabled: card.face.moving
                    Motion.Effect {}
                }
            }

            DActionButton {
                id: swap

                objectName: "translateSwap"
                buttonSize: card.knob
                iconSize: Theme.iconSizeMedium
                iconName: "swap_vert"
                iconColor: Theme.surfaceVariantText
                tooltipText: card.swapped ? I18n.trFor("shelf", "Original on top") : I18n.trFor("shelf", "Translation on top")
                rotation: card.swapped ? 180 : 0
                onClicked: card.swap()

                Behavior on rotation {
                    enabled: card.face.moving
                    Motion.Spatial {}
                }
            }

            DActionButton {
                id: copy

                objectName: "translateCopy"
                buttonSize: card.knob
                iconSize: Theme.iconSizeMedium
                enabled: card.translated !== ""
                opacity: enabled ? 1 : 0.38
                iconName: told.running ? "check" : "content_copy"
                iconColor: told.running ? card.tint : Theme.surfaceVariantText
                tooltipText: told.running ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Copy the translation")
                onClicked: card.copy()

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

            // Back to the row's plain preview (the row menu's "Close the translation" does the
            // same, and Esc on a card that was asked for); Ctrl+T brings the card again
            DActionButton {
                objectName: "translateClose"
                visible: !head.tight
                buttonSize: card.knob
                iconSize: Theme.iconSizeMedium
                iconName: "close"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Close the translation")
                onClicked: card.face.closeTranslation()
            }
        }
    }

    Rectangle {
        id: sheet

        // Short, as in the smallest pane: the original keeps one line, an offer none
        readonly property bool low: !card.wide && height < 340

        anchors.top: card.wide ? parent.top : head.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        radius: card.wide ? 0 : Theme.cornerRadiusM
        color: Theme.surface
        clip: true

        // An accent bar beside the translation while it is the one Enter pastes
        Item {
            x: 0
            y: scroll.y
            width: Theme.spacingM
            height: scroll.height
            clip: true

            Rectangle {
                objectName: "translateMark"
                x: (Theme.spacingM - width) / 2
                y: answer.y + texts.y - scroll.contentY
                width: 3
                height: texts.height
                radius: width / 2
                color: card.tint
                opacity: card.chosen ? 1 : 0

                Behavior on opacity {
                    enabled: card.face.moving
                    Motion.Effect {}
                }
            }
        }

        DFlickable {
            id: scroll

            // What is left under the header, above the original's line at the foot
            readonly property real room: sheet.height - y - Theme.spacingM - (foot.visible ? foot.height + Theme.spacingS : 0)
            // More than fits, the bars of what is to come not counted: they stand for a text
            // that may well fit, and promise no scroll
            readonly property bool over: contentHeight - (shimmer.visible ? shimmer.height + (paras.count > 0 ? texts.spacing : 0) : 0) > height + 1

            objectName: "translateScroll"
            fadeEdges: false
            showScrollBar: over
            x: Theme.spacingM
            y: card.wide ? head.height + Theme.spacingM * 2 : Theme.spacingM
            width: sheet.width - Theme.spacingM * 2
            // An offer keeps the original's excerpt only, the rest of the sheet is its own
            height: card.offering ? body.height : card.fit(room)
            contentWidth: width
            contentHeight: body.height
            interactive: !card.offering
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Item {
                id: body

                // What stands between the two texts: the line and the room around it
                readonly property real gap: line.height + Theme.spacingS * 2

                // The scroll's own mark runs along the right edge: the text ends 8 px before it
                width: scroll.width - Theme.spacingM
                height: (original.visible ? original.height : 0) + (line.visible ? gap : 0) + (answer.visible ? answer.height : 0)
                transform: Translate {
                    id: lift
                }

                Column {
                    id: original

                    objectName: "translateOriginal"
                    width: parent.width
                    y: card.swapped ? answer.height + body.gap : 0
                    // Its line at the foot says it while the translation is first; a low offer has no room for it
                    visible: !card.pinned && !(card.offering && sheet.low)
                    spacing: Theme.spacingXS

                    // The language's name and, seen wide where the excerpt leaves some of the
                    // text out, the button that unfolds it: in the name's row, so it takes no
                    // line from the translation
                    Item {
                        width: parent.width
                        height: Math.max(tongueFrom.height, unfold.visible ? unfold.height : 0)

                        StyledText {
                            id: tongueFrom

                            anchors.verticalCenter: parent.verticalCenter
                            text: card.from === "" ? I18n.trFor("shelf", "Original") : card.name(card.from)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Theme.fontWeightMedium
                            color: card.dimLabel
                        }

                        DButton {
                            id: unfold

                            objectName: "translateWhole"
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            visible: card.wide && (card.whole || excerpt.truncated)
                            variant: "text"
                            textColor: Theme.surfaceVariantText
                            buttonHeight: Theme.buttonHeightXS
                            iconName: card.whole ? "expand_less" : "expand_more"
                            text: card.whole ? I18n.trFor("shelf", "Show less") : I18n.trFor("shelf", "Show all")
                            onClicked: {
                                card.whole = !card.whole;
                                scroll.contentY = 0;
                            }
                        }
                    }

                    // Its first lines, the line breaks kept, an empty line taken out (a single
                    // line runs them together): the translation is what is read. A
                    // copied text is never read as rich text; a script that runs from the right
                    // aligns by itself
                    StyledText {
                        id: excerpt

                        objectName: "translateSource"
                        width: parent.width
                        visible: !(card.wide && card.whole)
                        text: card.source.replace(/[ \t]*\n\s*/g, sheet.low ? " " : "\n").trim()
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: sheet.low ? 1 : 2
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        lineHeightMode: Text.FixedHeight
                        lineHeight: card.fine
                        color: card.dim
                    }

                    // Wide and unfolded: whole, its paragraphs apart as the translation's are
                    Column {
                        width: parent.width
                        visible: card.wide && card.whole
                        spacing: Theme.spacingS

                        Repeater {
                            model: card.wide && card.whole ? card.source.split(/\n[ \t]*\n\s*/).filter(p => p.trim() !== "") : []

                            StyledText {
                                required property string modelData

                                width: original.width
                                text: modelData
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: Theme.fontSizeSmall
                                lineHeightMode: Text.FixedHeight
                                lineHeight: card.fine
                                color: card.dim
                            }
                        }
                    }
                }

                Rectangle {
                    id: line

                    y: (card.swapped ? answer.height : original.height) + Theme.spacingS
                    width: parent.width
                    height: Theme.dividerWidth
                    visible: original.visible && answer.visible
                    color: Theme.withAlpha(Theme.outline, 0.25)
                }

                Column {
                    id: answer

                    objectName: "translateAnswer"
                    width: parent.width
                    y: original.visible && !card.swapped ? original.height + body.gap : 0
                    visible: !card.offering
                    spacing: Theme.spacingXS

                    // The language's name; once Ctrl+T chose the translation, what Enter does now
                    Row {
                        id: brow

                        // One height, the hint there or not: its key is cut to the word's
                        // own, so choosing the translation moves no line of it
                        height: tongueTo.implicitHeight
                        spacing: Theme.spacingS

                        StyledText {
                            id: tongueTo

                            objectName: "translateEyebrow"
                            anchors.verticalCenter: parent.verticalCenter
                            text: card.busy ? I18n.trFor("shelf", "Translating…") : card.name(card.to)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Theme.fontWeightMedium
                            color: card.tint

                            // "Translating…" turns into the language's name: the word alone
                            // fades in, the paragraphs under it stay as they are
                            onTextChanged: card.face.moving && relabel.restart()
                            Motion.Effect {
                                id: relabel

                                target: tongueTo
                                property: "opacity"
                                from: 0
                                to: 1
                            }
                        }

                        Row {
                            objectName: "translateChosen"
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.spacingXS
                            visible: opacity > 0
                            opacity: card.chosen ? 1 : 0

                            Behavior on opacity {
                                enabled: card.face.moving
                                Motion.Effect {}
                            }

                            DKeycap {
                                id: enter

                                anchors.verticalCenter: parent.verticalCenter
                                height: brow.height
                                text: "↵"
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                // In a narrow pane the words end in the card, not past it
                                width: Math.min(implicitWidth, answer.width - tongueTo.width - enter.width - brow.spacing - Theme.spacingXS)
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                                maximumLineCount: 1
                                text: I18n.trFor("shelf", "pastes the translation")
                                font.pixelSize: Theme.fontSizeSmall
                                color: card.tint
                            }
                        }
                    }

                    // The translation, a block a paragraph, half a line apart; under what is
                    // there of it, the bars of what is to come. A click chooses it for Enter
                    Column {
                        id: texts

                        objectName: "translateText"
                        // The whole of it, as it reads
                        readonly property string said: card.paragraphs.join("\n\n")

                        width: parent.width
                        visible: paras.count > 0 || card.busy
                        spacing: Theme.spacingS

                        Repeater {
                            id: paras

                            model: parts

                            StyledText {
                                id: para

                                required property string words

                                objectName: "translatePara"
                                width: texts.width
                                text: words
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                font.pixelSize: Theme.fontSizeMedium
                                lineHeightMode: Text.FixedHeight
                                lineHeight: card.pitch
                                color: Theme.surfaceText

                                // It fades in and rises into its place; its place itself never
                                // moves, so nothing around it jumps
                                transform: Translate {
                                    id: rise
                                }
                                Component.onCompleted: card.face.moving && land.start()
                                ParallelAnimation {
                                    id: land

                                    Motion.Effect {
                                        target: para
                                        property: "opacity"
                                        from: 0
                                        to: 1
                                    }
                                    Motion.Spatial {
                                        target: rise
                                        property: "y"
                                        from: 6
                                        to: 0
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: card.translated !== ""
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: card.face.useTranslation = !card.face.useTranslation
                                }
                            }
                        }

                        // The text to come, as soft bars a light travels over, still with motion
                        // off. Each bar sits in a line of the text's own height, so the
                        // paragraph that comes takes their very place
                        Column {
                            id: shimmer

                            objectName: "translateShimmer"
                            property real phase: 0

                            width: parent.width
                            // Gone in the very frame the last paragraph lands, before the
                            // worker says it is done: the card is never taller than its text
                            visible: card.busy && !sealed.running && card.owed > 0

                            FrameAnimation {
                                objectName: "translateShimmerRun"
                                running: shimmer.visible && card.visible && card.face.moving
                                onTriggered: shimmer.phase = (shimmer.phase + frameTime * 1000 / (Theme.extraLongDuration * 1.4)) % 1
                            }

                            Repeater {
                                id: bars

                                // Two lines under the paragraphs already there, one when a single
                                // paragraph is left (it has a line at least), four for a whole text
                                model: card.partial === "" ? [0.92, 0.78, 0.86, 0.54] : card.owed === 1 ? [0.54] : [0.92, 0.54]

                                Item {
                                    required property real modelData
                                    required property int index

                                    width: shimmer.width
                                    height: card.pitch

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width * modelData
                                        height: Theme.fontSizeSmall
                                        radius: height / 2
                                        color: Theme.withAlpha(Theme.surfaceText, 0.07)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.radius
                                            visible: card.face.moving
                                            opacity: 0.5 + 0.5 * Math.sin((shimmer.phase - index * 0.08) * Math.PI * 2)
                                            gradient: Gradient {
                                                orientation: Gradient.Horizontal

                                                GradientStop {
                                                    position: 0
                                                    color: Theme.withAlpha(card.tint, 0.04)
                                                }
                                                GradientStop {
                                                    position: Math.max(0.01, Math.min(0.99, shimmer.phase))
                                                    color: Theme.withAlpha(card.tint, 0.3)
                                                }
                                                GradientStop {
                                                    position: 1
                                                    color: Theme.withAlpha(card.tint, 0.04)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // It failed, or there is nothing to translate: one sentence, and another try where one can help
                    Notice {
                        id: fault

                        objectName: "translateFault"
                        readonly property bool same: card.status === "same"

                        width: parent.width
                        visible: (card.status === "failed" || same) && !sealed.running
                        icon: same ? "check" : "error"
                        low: sheet.low
                        tone: same ? Theme.surfaceVariantText : Theme.error

                        StyledText {
                            objectName: "translateWhy"
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: fault.same ? I18n.trFor("shelf", "Nothing to translate: this text is in your language, or its language is not clear.") : card.why === "timeout" ? I18n.trFor("shelf", "The translation took too long.") : card.why === "empty" ? I18n.trFor("shelf", "There is no text to translate in this file.") : card.why === "huge" ? I18n.trFor("shelf", "This text is too long to translate.") : I18n.trFor("shelf", "The translator stopped.")
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Theme.fontWeightMedium
                            color: Theme.surfaceText
                        }

                        DButton {
                            objectName: "translateRetry"
                            visible: card.status === "failed" && card.why !== "empty" && card.why !== "huge"
                            variant: "tonal"
                            maximumWidth: parent.width
                            iconName: "refresh"
                            text: I18n.trFor("shelf", "Try again")
                            onClicked: card.retry()
                        }
                    }
                }
            }
        }

        // More to read above or under: the lines there melt into the card's own colour, over the
        // text. Only while there is something left to scroll to
        Rectangle {
            objectName: "translateFadeTop"
            x: scroll.x
            y: scroll.y
            width: scroll.width
            height: fade.height
            visible: !card.offering && scroll.contentY > 1
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: sheet.color
                }
                GradientStop {
                    position: 1
                    color: Theme.withAlpha(sheet.color, 0)
                }
            }
        }
        Rectangle {
            id: fade

            objectName: "translateFade"
            x: scroll.x
            y: scroll.y + scroll.height - height
            width: scroll.width
            // The last line shown, and a little of the room over it
            height: card.pitch + Theme.spacingS
            visible: !card.offering && scroll.over && scroll.contentY + scroll.height < scroll.contentHeight - 1
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Theme.withAlpha(sheet.color, 0)
                }
                GradientStop {
                    position: 1
                    color: sheet.color
                }
            }
        }

        // The translation is first: the original keeps one line at the card's foot, always in view
        Item {
            id: foot

            objectName: "translateFoot"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spacingM
            height: Theme.dividerWidth + Theme.spacingS + card.fine
            visible: card.pinned && !card.offering
            opacity: body.opacity

            Rectangle {
                width: parent.width
                height: Theme.dividerWidth
                color: Theme.withAlpha(Theme.outline, 0.25)
            }

            Row {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: Theme.spacingS

                StyledText {
                    id: tongue

                    text: card.from === "" ? I18n.trFor("shelf", "Original") : card.name(card.from)
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: card.dimLabel
                }

                StyledText {
                    objectName: "translateFootText"
                    width: parent.width - tongue.width - parent.spacing
                    text: card.source.replace(/\s+/g, " ").trim()
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    maximumLineCount: 1
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: card.dim
                }
            }
        }

        // The engine or a model is not there: what it takes and one button, then how far the
        // download is. On the sheet itself, never in the scroll, under the original's excerpt and
        // its line, where the translation would start, as a failure does; where the room is
        // short it moves up, so the button is whole in the smallest pane
        Item {
            id: offer

            objectName: "translateOffer"
            readonly property bool engine: card.result?.need === "engine"
            readonly property int mb: card.result?.mb ?? 0
            readonly property string lang: card.inline(card.from)
            // The button names the model and its size where they fit, else the model, else the deed
            // alone: the headline names the model and the line under it the size
            readonly property string plain: I18n.trFor("shelf", "Download the %1 model").arg(lang)
            readonly property string full: mb > 0 ? I18n.trFor("shelf", "Download the %1 model (%2 MB)").arg(lang).arg(mb) : plain
            readonly property string label: card.translator.needsPython ? I18n.trFor("shelf", "Install Python first") : card.translator.installError !== "" ? I18n.trFor("shelf", "Try again") : engine ? (fits(I18n.trFor("shelf", "Install translation")) ? I18n.trFor("shelf", "Install translation") : I18n.trFor("shelf", "Install")) : fits(full) ? full : fits(plain) ? plain : I18n.trFor("shelf", "Download")

            // Beside the notice's tile, where the button stands
            readonly property real room: width - (sheet.low ? 0 : Theme.buttonHeightS + Theme.spacingM)
            // Under the line, where the translation's own eyebrow and text would start
            readonly property real under: original.visible ? Theme.dividerWidth + Theme.spacingS : 0

            function fits(words) {
                return bold.advanceWidth(words) + Theme.spacingL * 2 + Theme.iconSize + Theme.spacingS <= room;
            }

            x: scroll.x
            width: scroll.width
            y: original.visible ? scroll.y + scroll.height + Theme.spacingS : Theme.spacingM
            height: sheet.height - y - Theme.spacingM
            visible: card.offering

            Rectangle {
                width: parent.width
                height: Theme.dividerWidth
                visible: original.visible
                color: Theme.withAlpha(Theme.outline, 0.25)
            }

            // The language the translation will be in, as over a translation; the smallest pane
            // has no line to spare for it
            StyledText {
                id: aim

                y: offer.under
                height: brow.height
                visible: !sheet.low
                verticalAlignment: Text.AlignVCenter
                text: card.name(card.to)
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightMedium
                color: card.tint
            }

            Notice {
                id: pitchIn

                objectName: "translatePitch"
                readonly property real rest: offer.under + (aim.visible ? aim.height + Theme.spacingXS : 0)

                // Under the eyebrow; where it does not fit, its foot, the button, stays in view
                y: Math.min(rest, parent.height - height)
                width: parent.width
                visible: card.working === null
                icon: offer.engine ? "translate" : "download"
                tone: card.tint
                low: sheet.low

                StyledText {
                    objectName: "translateHeadline"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    // The sentence where its two lines hold it, else the short name
                    readonly property string whole: offer.engine ? I18n.trFor("shelf", "Translate what you copy, on this computer.") : I18n.trFor("shelf", "The %1 model is missing.").arg(offer.lang)
                    readonly property bool brief: sheet.low || bold.advanceWidth(whole) > width * 1.7

                    text: !brief ? whole : offer.engine ? I18n.trFor("shelf", "Offline translation") : I18n.trFor("shelf", "%1 model missing").arg(offer.lang)
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    objectName: "translateStep"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: card.translator.installError !== "" ? card.translator.installError : offer.engine ? I18n.trFor("shelf", "About %1 GB, downloaded once. Nothing you copy is ever sent.").arg(Rules.engineGb) : offer.label === offer.full ? I18n.trFor("shelf", "Downloaded once, then it works offline.") : I18n.trFor("shelf", "%1 MB, downloaded once, then it works offline.").arg(offer.mb)
                    font.pixelSize: Theme.fontSizeSmall
                    color: card.translator.installError !== "" ? Theme.error : Theme.surfaceVariantText
                }

                DButton {
                    objectName: "translateInstall"
                    iconName: "download"
                    text: offer.label
                    maximumWidth: parent.width
                    enabled: !card.translator.needsPython || card.face.daemon.tools.installing === ""
                    onClicked: card.translator.needsPython ? card.face.daemon.tools.install(Catalogue.pkgs.python3) : offer.engine ? card.translator.install(card.from) : card.translator.fetch(card.from, card.to)
                }
            }

            // The download: what comes now and how far it is in large, the bar, then which step
            // of how many and the megabytes, with Cancel
            Column {
                id: progress

                objectName: "translateProgress"
                readonly property var at: card.working
                readonly property bool known: (at?.share ?? -1) >= 0

                // Where the offer stood, so the click that starts it moves nothing
                y: Math.min(pitchIn.rest + Theme.spacingXS, Math.max(0, parent.height - height))
                width: parent.width
                visible: card.working !== null
                spacing: Theme.spacingS

                Item {
                    width: parent.width
                    height: Math.max(step.height, percent.height)

                    StyledText {
                        id: step

                        objectName: "translateStepTitle"
                        anchors.left: parent.left
                        anchors.right: percent.left
                        anchors.rightMargin: Theme.spacingS
                        elide: Text.ElideRight
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        text: progress.at ? I18n.trFor("shelf", Rules.stepTitle(progress.at)).replace("%1", card.inline(card.translator.fetched)) : ""
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        color: Theme.surfaceText
                    }

                    // Digits of one width: the figure does not shake as it counts
                    StyledText {
                        id: percent

                        objectName: "translatePercent"
                        anchors.right: parent.right
                        text: progress.known ? I18n.trFor("shelf", "%1 %").arg(Math.floor(progress.at.share * 100)) : ""
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        font.features: ({
                                "tnum": 1
                            })
                        color: card.tint
                    }
                }

                WaveBar {
                    objectName: "translateBar"
                    width: parent.width
                    lineWidth: 4
                    progress: progress.at?.share ?? -1
                    tone: card.tint
                    ground: sheet.color
                }

                Item {
                    width: parent.width
                    height: Math.max(stop.height, detail.height)

                    StyledText {
                        id: detail

                        objectName: "translateStepDetail"
                        anchors.left: parent.left
                        anchors.right: stop.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        // "Step 2 of 3" for a whole install, the megabytes while a model comes
                        readonly property string stage: (progress.at?.of ?? 0) > 1 ? I18n.trFor("shelf", "Step %1 of %2").arg(Rules.stage(progress.at)).arg(progress.at.of) : ""
                        readonly property string size: progress.at?.step === "model" && progress.known ? I18n.trFor("shelf", "%1 / %2 MB").arg(Math.round(progress.at.done / 1e6)).arg(Math.round(progress.at.total / 1e6)) : ""
                        readonly property string both: [stage, size].filter(s => s !== "").join(" · ")

                        // One line, never broken in a figure: beside Cancel in the smallest pane
                        // the step gives way and the megabytes, which move, stay
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        text: size === "" || faint.advanceWidth(both) <= width ? both : size
                        font.pixelSize: Theme.fontSizeSmall
                        font.features: ({
                                "tnum": 1
                            })
                        color: Theme.surfaceVariantText
                    }

                    DButton {
                        id: stop

                        objectName: "translateCancel"
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "text"
                        buttonHeight: Theme.buttonHeightXS
                        text: I18n.trFor("shelf", "Cancel")
                        onClicked: card.translator.abort()
                    }
                }
            }
        }

        // An install that ended well: its seal lands in the middle, where the offer was
        DMaterialShape {
            objectName: "translateSeal"
            anchors.centerIn: parent
            width: Theme.buttonHeightM
            height: width
            shape: "cookie9"
            color: Theme.success
            visible: scale > 0
            scale: sealed.running ? 1 : 0
            rotation: sealed.running || !card.face.moving ? 0 : -90

            Behavior on scale {
                enabled: card.face.moving
                Motion.Spatial {}
            }
            Behavior on rotation {
                enabled: card.face.moving
                Motion.Spatial {}
            }

            DIcon {
                anchors.centerIn: parent
                name: "check"
                size: Theme.fontSizeXLarge
                weight: 700
                color: Theme.surface
            }
        }
    }
}
