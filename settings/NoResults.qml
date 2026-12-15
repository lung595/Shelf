import QtQuick
import qs.Common
import qs.DCommon.Widgets

// What the content shows when a search matches nothing: one line to say so,
// one to say what to try. The rail stays usable.
// Copied from orbitBluetooth/components/settings/NoResults.qml (same author): its words go through I18n, the hint names Shelf's words.
Column {
    id: none

    required property string query

    spacing: Theme.spacingS
    topPadding: Theme.spacingXL

    DIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        name: "search_off"
        size: Theme.iconSizeLarge
        color: Theme.surfaceVariantText
    }
    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        text: I18n.trFor("shelf", "Nothing matches “%1”").arg(none.query.trim())
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: I18n.trFor("shelf", "Try one word: secret, size, cloud, install")
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }
}
