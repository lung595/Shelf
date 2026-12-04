import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Code.js" as Code
import "../core/Detect.js" as Detect
import "../core/Peek.js" as Peek

// The pane's preview of a copied text that is code: a header with its language, its figures,
// its indentation and, for JSON and YAML, whether it holds together; under it a card on the
// theme's surface with numbered lines that bat colours. bat starts only while this view shows an entry, once per
// entry (its answer is kept), with the text on stdin, and stops when the selection moves on.
// A secret, a 2FA code or a held row never gets here: its pane stays as it was and no program
// sees it. Without bat the same card shows the text uncoloured.
// A shelf text file (ui/FilePreview.qml hands it over as file) shows in the same card: bat then
// reads the file by its path, its first 500 lines, and the language comes from its name first.
Item {
    id: view

    required property var face
    // The current row's index in the face's list, for the Format button
    required property int current

    readonly property var it: face.it
    readonly property var tools: face.daemon.tools
    readonly property bool bat: tools.has("bat")
    // A click on the card asks for the file's editor (ui/Editor.qml), as the clipboard's terminal card edits in place
    property bool editable: false
    // at: the point clicked in the card's text, for the editor's caret
    signal asked(point at)
    // A shelf file instead of the copied text: { path, name, text (its first 64 KiB), cut, key }
    property var file: null
    readonly property string text: file ? file.text : !it ? "" : face.remote ? face.full : it.title ?? ""
    // The drop shelf and every masked row keep the plain preview; a one-line command stays one
    readonly property bool open: file !== null || it !== null && !face.onShelf && (it.id ?? 0) >= 0
                                 && (it.kind === "text" || it.kind === "json" || it.kind === "command" && text.includes("\n"))
    // A text file always shows, in no language at all if it must; a copied text only as code
    readonly property var lang: file ? Peek.langOf(file.name) ?? Code.detect(text) ?? {
        "lang": "",
        "label": Peek.labelOf(file.name)
    } : open && text !== "" && Detect.secret(text) === null ? Code.detect(text) : null
    readonly property bool shows: lang !== null
    // The height that shows every line read, for the wide preview's growth (ShelfFace.regrow)
    readonly property real natural: shows ? head.height + sheet.anchors.topMargin + card.contentHeight + Theme.spacingM * 2 : 0
    // Seen wide (Space), between the pane's bars: its language and counts stand down (the bars
    // name the file and its size), the sheet's corners are the bars' own
    property bool wide: false
    // No validity pill nor Format here: a copied JSON row has the pane's own, and a file read
    // only in part cannot be judged whole
    readonly property bool told: file ? file.cut === true : it?.kind === "json"
    readonly property var capped: {
        if (!shows)
            return null;
        const c = Code.cap(text);
        // The file goes on past what was read
        if (file?.cut)
            c.cut = true;
        return c;
    }
    readonly property var figures: shows ? Code.stats(text) : null
    // JSON: null when it parses, else { line, column, error }
    readonly property var broken: lang?.lang === "json" ? Code.validJson(text) : null
    // YAML: PyYAML's { ok, line, error } once it answered, null before or without it
    property var yaml: null
    readonly property var action: !shows || file || told ? null : lang.lang === "json" && broken === null ? Code.formats.json : lang.lang === "yaml" && yaml?.ok ? Code.formats.yaml : null
    // The entry, language and theme this view paints; a run that answers for another one is
    // dropped. The theme is in it: bat's colours are picked for the card's light or dark surface.
    // it?.: a file's card read once more as the tab changes, before `shows` follows
    readonly property string at: !shows ? "" : (file ? "f" + file.key : (face.remote ? "r" : "m") + it?.id) + "|" + lang.lang + (Theme.isLightMode ? "|l" : "|d")
    property var lines: []
    // at -> bat's lines, at -> PyYAML's answer: an entry shown again needs no new run
    property var painted: ({})
    property var checked: ({})
    // The runs going on ({ kill() }) and the ticket that tells their answers from stale ones
    property var runs: []
    property var ticket: null

    function stop() {
        runs.forEach(run => run.kill());
        runs = [];
        ticket = null;
    }

    function paint() {
        stop();
        yaml = null;
        card.contentY = 0;
        if (!shows)
            return lines = [];
        const mine = ticket = {};
        const at = view.at;
        // shortcut: drops every kept answer past 30 entries, fine for a session's browsing; an LRU if it shows
        if (Object.keys(painted).length > 30)
            painted = {};
        lines = painted[at] ?? Code.plain(capped.text);
        if (!painted[at] && bat) {
            let out = "";
            // A file's lines past what was read are left out; a run that says too much is stopped
            const shown = file ? capped.lines : -1;
            let over = false;
            let run = null;
            // A file with no path (ui/peek/TextPeek.qml's pretty JSON, a log's end) reaches bat on stdin, as a copied text does
            const piped = !file || (file.path ?? "") === "";
            run = tools.spawn(!piped ? Peek.batArgv(lang.lang, file.path) : lang.lang ? Code.batArgv(lang.lang) : Code.batArgv("").slice(0, -2), Object.assign(!piped ? {} : {
                "input": capped.text
            }, {
                "chunks": true,
                "stdout": chunk => {
                    out += chunk;
                    if (file && out.length > Peek.most.coloured && !over) {
                        over = true;
                        run?.kill();
                    }
                },
                // A killed run may still say 0: only the current ticket's answer is kept
                "exit": code => {
                    if (code !== 0 || over || ticket !== mine)
                        return;
                    const coloured = Code.ansi(out, Code.inks(Theme.accents, at.endsWith("|l"), Theme.surfaceVariantText));
                    painted[at] = shown < 0 ? coloured : coloured.slice(0, shown);
                    lines = painted[at];
                }
            }));
            runs.push(run);
        }
        if (lang.lang !== "yaml" || told)
            return;
        if (checked[at] !== undefined)
            return yaml = checked[at];
        if (!tools.has("python3"))
            return;
        let said = "";
        runs.push(tools.spawn(Code.yamlArgv("check"), {
            "input": text,
            "chunks": true,
            "stdout": chunk => said += chunk,
            "exit": code => {
                if (ticket !== mine)
                    return;
                checked[at] = code === 0 ? Code.yamlAnswer(said) : null;
                yaml = checked[at];
            }
        }));
    }

    // A Timer, not Qt.callLater: a call queued while the face closes would land on a destroyed view
    Timer {
        id: repaint

        interval: 0
        onTriggered: view.paint()
    }
    onAtChanged: repaint.restart()
    onBatChanged: repaint.restart()
    Component.onDestruction: stop()

    component Pill: Rectangle {
        property string word
        property color tone: Theme.surfaceVariantText
        // A plain word in the same line height as the pills beside it
        property bool bare: false

        width: label.implicitWidth + (bare ? 0 : Theme.spacingM * 2)
        height: label.implicitHeight + Theme.spacingXS * 2
        radius: Math.min(height / 2, Theme.cornerRadiusFull)
        color: bare ? "transparent" : Theme.withAlpha(tone, 0.18)

        StyledText {
            id: label

            anchors.centerIn: parent
            text: parent.word
            font.pixelSize: Theme.fontSizeSmall
            font.weight: parent.bare ? Font.Normal : Font.Medium
            color: parent.tone
        }
    }

    // On the pane's own surface, where theme colours read in both themes
    Item {
        id: head

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(facts.height, format.visible ? format.height : 0)

        Flow {
            id: facts

            readonly property var indent: view.figures?.indent ?? { "kind": "", "size": 0, "mixed": false }

            anchors.left: parent.left
            anchors.right: format.visible ? format.left : parent.right
            anchors.rightMargin: format.visible ? Theme.spacingS : 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS

            Pill {
                visible: !view.wide && word !== ""
                word: view.lang?.label ?? ""
                tone: view.face.accent
            }

            Pill {
                visible: !view.wide
                bare: true
                word: !view.figures ? "" : (view.figures.lines === 1 ? I18n.trFor("shelf", "1 line") : I18n.trFor("shelf", "%1 lines").arg(view.figures.lines)) + " · " + (view.figures.chars === 1 ? I18n.trFor("shelf", "1 character") : I18n.trFor("shelf", "%1 characters").arg(view.figures.chars))
            }

            Pill {
                visible: facts.indent.mixed
                word: I18n.trFor("shelf", "Tabs and spaces mixed")
                tone: Theme.warning
            }

            Pill {
                visible: !facts.indent.mixed && facts.indent.kind !== ""
                bare: true
                word: facts.indent.kind === "tabs" ? I18n.trFor("shelf", "Tabs") : facts.indent.size === 1 ? I18n.trFor("shelf", "1 space") : I18n.trFor("shelf", "%1 spaces").arg(facts.indent.size)
            }

            Pill {
                readonly property bool json: view.lang?.lang === "json"
                readonly property bool good: json ? view.broken === null : view.yaml?.ok === true
                readonly property var bad: json ? view.broken : view.yaml

                visible: !view.told && (json || view.yaml !== null)
                bare: true
                tone: good ? Theme.success : Theme.error
                word: good ? (json ? I18n.trFor("shelf", "Valid JSON") : I18n.trFor("shelf", "Valid YAML")) : !bad ? "" : bad.line > 0 ? I18n.trFor("shelf", "Line %1: %2").arg(bad.line).arg(json ? I18n.trFor("shelf", bad.error) : bad.error) : bad.error
            }

            Pill {
                visible: view.capped?.cut ?? false
                bare: true
                word: I18n.trFor("shelf", "First %1 lines").arg(view.capped?.lines ?? 0)
            }
        }

        // The tidy copy lands at the top of the history, as the action row's results do
        DActionButton {
            id: format

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: view.action !== null
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSize - 4
            iconName: view.action?.icon ?? ""
            iconColor: Theme.surfaceText
            tooltipText: I18n.trFor("shelf", "Format")
            enabled: !view.face.busy
            onClicked: view.face.daemon.run(view.face.items, view.current, view.action, "")
        }
    }

    // On the theme's surface; Code.inks picks bat's inks from the theme for a light or a dark one
    Rectangle {
        id: sheet

        readonly property color ink: Theme.surfaceText

        anchors.top: head.bottom
        anchors.topMargin: head.height > 0 ? Theme.spacingS : 0
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        radius: view.wide ? 0 : Theme.cornerRadiusM
        color: Theme.surface
        clip: true
        // A faint accent edge under the pointer says a click edits it
        border.width: Theme.outlineWidth
        border.color: view.editable && hover.hovered ? Theme.withAlpha(view.face.accent, 0.4) : "transparent"

        HoverHandler {
            id: hover

            enabled: view.editable
            cursorShape: Qt.IBeamCursor
        }

        EdgeFade {
            id: cardEdges

            target: card
        }

        DFlickable {
            fadeEdges: false
            id: card
            objectName: "sourceCard"
            // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
            layer.enabled: cardEdges.needed
            layer.effect: cardEdges.effect

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            contentWidth: body.width
            contentHeight: body.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            // A click (not a drag, which scrolls) anywhere on the card; inside the Flickable, which lets it through
            MouseArea {
                objectName: "sourceEdit"
                width: Math.max(card.width, body.width)
                height: Math.max(card.height, body.height)
                enabled: view.editable
                onClicked: mouse => view.asked(Qt.point(mouse.x, mouse.y))
            }

            Row {
                id: body

                spacing: Theme.spacingM

                component Lines: StyledText {
                    isMonospace: true
                    textFormat: Text.RichText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideNone
                    font.pixelSize: Theme.fontSizeSmall
                }

                // The numbers go through the same rich text as the code, so their lines keep in step
                // A log's end counts from its real first line (file.first); 0 when it could not be counted
                Lines {
                    readonly property int first: view.file?.first ?? 1
                    readonly property int digits: String(first + view.lines.length - 1).length

                    visible: first > 0
                    color: Theme.withAlpha(sheet.ink, 0.45)
                    text: "<div style=\"white-space:pre\">" + view.lines.map((line, i) => String(i + first).padStart(digits)).join("\n") + "</div>"
                }

                Lines {
                    color: sheet.ink
                    text: "<div style=\"white-space:pre\">" + view.lines.join("\n") + "</div>"
                }
            }
        }

        // Lines longer than the card fade out at its right edge: the rest is a scroll away
        Rectangle {
            anchors.top: card.top
            anchors.bottom: card.bottom
            anchors.right: card.right
            width: Theme.spacingXL
            visible: !card.atXEnd
            gradient: Gradient {
                orientation: Gradient.Horizontal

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
    }
}
