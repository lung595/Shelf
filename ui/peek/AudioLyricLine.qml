import QtQuick
import qs.Common
import qs.DCommon.Widgets
import ".." as Ui
import "../../core/Lyrics.js" as Lyrics
import "../../core/LyricsModel.js" as LyricsModel

// One line of the music card's lyrics (ui/peek/AudioLyrics.qml). At rest it is small and dim;
// sung, it stands at full size and its words light up one by one: each row is drawn twice,
// dim under and bright over, the bright one cut at the edge the clock has reached
// (LyricsModel.smoothEdge). A plain cut, no shader. A line too long for the card wraps into
// rows of about the same length (LyricsModel.balancedWidth).
//
// Adapted from the pureLyricsPlus plugin's lyrics/LyricsLine.qml (MIT, (c) 2026 lung595,
// itself from DankMaterialShell, MIT, (c) 2025 Avenge Media LLC; docs/licenses/), cut down to
// what the card needs: no singer chips, duet sides, romaji or depth blur.
Item {
    id: line

    // The line (core/Lyrics.js read, its words estimated when it has none)
    required property var group
    // It is the one sung now; the clock in seconds, read only by the sung line
    property bool sung: false
    property real at: 0
    property bool moving: true
    property bool centred: true
    property real size: Theme.fontSizeLarge
    // Its size at rest: the token one step under size
    property real restSize: Theme.fontSizeMedium
    property color ink: Theme.surfaceText
    // How dim it is at rest: the lines next to the sung one more present than those further
    property real rest: Lyrics.look.restAlpha
    // Less air between the lines of a short card
    property bool tight: false
    // Room on both sides: a bold glyph leans past the width its font declares
    readonly property real pad: Theme.spacingXS
    readonly property real air: tight ? Theme.spacingXS : Theme.spacingS

    signal picked

    readonly property var layouts: width <= pad * 2 ? [] : LyricsModel.partLayouts(group.parts, LyricsModel.balancedWidth(group.parts, width - pad * 2, measure), measure, measure, 0)
    readonly property var measure: ({
            "advanceWidth": text => metrics.advanceWidth(text),
            "lineHeight": metrics.lineSpacing,
            "font": metrics.font
        })

    // Whole pixels, so every line of the list starts on one
    implicitHeight: Math.ceil(LyricsModel.layoutsHeight(layouts, 0)) + air * 2

    FontMetrics {
        id: metrics

        font.family: Theme.fontFamily
        font.pixelSize: line.size
        font.weight: Theme.fontWeightBold
    }

    Item {
        id: body

        // How large its type is: size when sung, restSize at rest. The font itself is sized,
        // never the item scaled: scaled down, glyphs smear into a second picture of themselves
        property real grown: line.sung ? line.size : line.restSize
        // Its share of the full size, on a whole font size: a size between two is drawn as a
        // second picture too
        readonly property real shrink: Math.round(grown) / line.size

        anchors.fill: parent
        anchors.topMargin: line.air
        opacity: line.sung ? 1 : area.containsMouse ? 0.75 : line.rest

        Behavior on grown {
            enabled: line.moving
            Ui.Motion.Spatial {}
        }
        Behavior on opacity {
            enabled: line.moving
            Ui.Motion.Effect {}
        }

        Repeater {
            model: line.layouts.length > 0 ? line.layouts[0].rows : []

            // A row keeps the place of its full size; smaller, its words stand in its middle
            // (from its left in two columns)
            Item {
                id: row

                required property var modelData
                required property int index

                // On whole pixels: between two, the system's glyphs smear into a second picture
                x: Math.round(line.centred ? (line.width - width) / 2 : line.pad)
                y: Math.round(index * line.layouts[0].rowHeight)
                width: Math.round(modelData.width * body.shrink)
                height: Math.round(line.layouts[0].rowHeight)

                // The words not sung yet; the whole row while the line is at rest
                StyledText {
                    y: Math.round((row.height - height) / 2)
                    text: row.modelData.text
                    font.pixelSize: Math.round(body.grown)
                    font.weight: Theme.fontWeightBold
                    color: line.sung ? Theme.withAlpha(line.ink, 0.38) : line.ink
                }

                // The sung words, up to the clock's edge. The cut keeps the line's side room on
                // its left at every edge, and on its right once the edge is within a glyph's
                // lean of the row's end: a bold glyph draws past the width its font declares
                Item {
                    readonly property real edge: line.sung ? Math.max(0, LyricsModel.smoothEdge(row.modelData.segments, line.at, row.height * Lyrics.look.sweepLead * 0.25, line.moving ? Lyrics.look.sweepWindow : 0)) : 0
                    readonly property bool whole: edge >= row.modelData.width - line.size * 0.2

                    visible: line.sung
                    x: -line.pad
                    // On whole pixels, as the row is
                    width: whole ? row.width + line.pad * 2 : edge > 0 ? Math.round(edge * body.shrink) + line.pad : 0
                    height: row.height
                    clip: true

                    StyledText {
                        x: line.pad
                        y: Math.round((row.height - height) / 2)
                        text: row.modelData.text
                        font.pixelSize: Math.round(body.grown)
                        font.weight: Theme.fontWeightBold
                        color: line.ink
                    }
                }
            }
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: line.picked()
    }
}
