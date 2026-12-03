import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions

// A system's logo on the Material shape an image wears in the pane (Actions.shape), small: the
// row of an ISO, the head of Flash to USB and of Format…, their cards. Without a logo for that
// system in the icon theme, the glyph on the same shape.
Item {
    id: badge

    property alias os: logo.os
    property alias hint: logo.hint
    property alias like: logo.like
    property alias glyph: logo.glyph
    property alias drawn: logo.drawn
    property real size: Theme.buttonHeightS
    property color color: Theme.primary
    property string shape: Actions.shape.iso

    width: size
    height: size

    DMaterialShape {
        anchors.fill: parent
        shape: badge.shape
        color: Theme.withAlpha(badge.color, 0.16)
    }

    OsLogo {
        id: logo

        anchors.centerIn: parent
        size: Math.round(badge.size * 0.54)
        color: badge.color
    }
}
