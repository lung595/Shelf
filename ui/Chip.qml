import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A small pill with one word: a code's language and its figures over the terminal card
// (ui/Source.qml), a language's code on a clipboard row and over the translation card.
// tone is its ink, laid faintly under the word as its ground; bare leaves the word alone, in
// the same line height as the pills beside it; hollow draws its outline only, for what is not
// there yet.
Rectangle {
    id: chip

    property string word
    property color tone: Theme.surfaceVariantText
    property bool bare: false
    property bool hollow: false
    // The room on each side of the word; a row's chip takes less
    property real pad: Theme.spacingM

    width: label.implicitWidth + (bare ? 0 : pad * 2)
    height: label.implicitHeight + Theme.spacingXS * 2
    radius: Math.min(height / 2, Theme.cornerRadiusFull)
    color: bare || hollow ? "transparent" : Theme.withAlpha(tone, 0.18)
    border.width: hollow ? Theme.outlineWidth : 0
    border.color: Theme.withAlpha(tone, 0.5)

    StyledText {
        id: label

        anchors.centerIn: parent
        text: chip.word
        font.pixelSize: Theme.fontSizeSmall
        font.weight: chip.bare ? Theme.fontWeight : Theme.fontWeightMedium
        color: chip.tone
    }
}
