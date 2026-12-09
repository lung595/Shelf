import QtQuick
import qs.Common

// Stands in for DMS's DFlickable offscreen: a plain Flickable (no wheel physics), with a thumb
// where DMS's draws its scrollbar, so a picture tells that more waits
Flickable {
    id: flick

    property bool fadeEdges: true
    property bool showScrollBar: true
    property bool wheelEnabled: true
    // Scrolls along x, as DMS's does
    property bool horizontal: false

    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: horizontal ? Flickable.HorizontalFlick : Flickable.VerticalFlick

    Rectangle {
        parent: flick
        z: 1
        visible: flick.showScrollBar && !flick.horizontal && flick.contentHeight > flick.height
        x: flick.width - width
        y: flick.visibleArea.yPosition * flick.height
        width: Theme.spacingXS
        height: flick.visibleArea.heightRatio * flick.height
        radius: width / 2
        color: Theme.withAlpha(Theme.surfaceVariantText, 0.5)
    }
}
