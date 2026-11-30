import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Code.js" as Code
import "../core/Detect.js" as Detect

// The pane's preview of a copied text that is code: a header with its language, its figures,
// its indentation and, for JSON and YAML, whether it holds together; under it a dark card with
// numbered lines that bat colours. bat starts only while this view shows an entry, once per
// entry (its answer is kept), with the text on stdin, and stops when the selection moves on.
// A secret, a 2FA code or a held row never gets here: its pane stays as it was and no program
// sees it. Without bat the same card shows the text uncoloured.
Item {
    id: view

    required property var face
    // The current row's index in the face's list, for the Format button
    required property int current

    readonly property var it: face.it
    readonly property var tools: face.daemon.tools
    readonly property bool bat: tools.has("bat")
    readonly property string text: !it ? "" : face.remote ? face.full : it.title ?? ""
    // The drop shelf and every masked row keep the plain preview; a one-line command stays one
    readonly property bool open: it !== null && !face.onShelf && (it.id ?? 0) >= 0
                                 && (it.kind === "text" || it.kind === "json" || it.kind === "command" && text.includes("\n"))
    readonly property var lang: open && text !== "" && Detect.secret(text) === null ? Code.detect(text) : null
    readonly property bool shows: lang !== null
    readonly property var capped: shows ? Code.cap(text) : null
    readonly property var figures: shows ? Code.stats(text) : null
    // JSON: null when it parses, else { line, column, error }
    readonly property var broken: lang?.lang === "json" ? Code.validJson(text) : null
    // YAML: PyYAML's { ok, line, error } once it answered, null before or without it
    property var yaml: null
    readonly property var action: !shows ? null : lang.lang === "json" && broken === null ? Code.formats.json : lang.lang === "yaml" && yaml?.ok ? Code.formats.yaml : null
    // The entry and language this view paints; a run that answers for another one is dropped
    readonly property string at: shows ? (face.remote ? "r" : "m") + it.id + "|" + lang.lang : ""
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
            runs.push(tools.spawn(Code.batArgv(lang.lang), {
                "input": capped.text,
                "chunks": true,
                "stdout": chunk => out += chunk,
                // A killed run may still say 0: only the current ticket's answer is kept
                "exit": code => {
                    if (code !== 0 || ticket !== mine)
                        return;
                    painted[at] = Code.ansi(out);
                    lines = painted[at];
                }
            }));
        }
        if (lang.lang !== "yaml")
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

    onAtChanged: Qt.callLater(paint)
    onBatChanged: Qt.callLater(paint)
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
                word: view.lang?.label ?? ""
                tone: view.face.accent
            }

            Pill {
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

                visible: json || view.yaml !== null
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

    // Dark in both themes, as a terminal is; bat's ANSI palette (Code.palette) is made for it
    Rectangle {
        id: sheet

        readonly property color ink: Theme.isLightMode ? Theme.surface : Theme.surfaceText

        anchors.top: head.bottom
        anchors.topMargin: Theme.spacingS
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        radius: Theme.cornerRadiusM
        color: Theme.isLightMode ? Theme.surfaceText : Theme.surface
        clip: true

        Flickable {
            id: card

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            contentWidth: body.width
            contentHeight: body.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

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
                Lines {
                    readonly property int digits: String(view.lines.length).length

                    color: Theme.withAlpha(sheet.ink, 0.45)
                    text: "<div style=\"white-space:pre\">" + view.lines.map((line, i) => String(i + 1).padStart(digits)).join("\n") + "</div>"
                }

                Lines {
                    color: sheet.ink
                    text: "<div style=\"white-space:pre\">" + view.lines.join("\n") + "</div>"
                }
            }
        }
    }
}
