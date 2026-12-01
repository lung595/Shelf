import QtQuick
import qs.Common
import qs.DCommon.Widgets

// The tile that was pressed, on its way to the header where it is the breadcrumb's first
// pill, and that pill on its way back to its tile when the place closes: one shape that
// changes size, corner and colour on the way (t from 0 to 1, a little past 1 at the end of
// the spatial curve). The pill is hidden meanwhile; near its tile the shape fades into the
// tile itself, which has a badge and a line the shape has not. Never with motion off.
Rectangle {
    id: hop

    // The row of places (ui/Places.qml) and the header's breadcrumb (ui/Crumbs.qml)
    required property var strip
    required property var crumbs

    property rect from
    property rect to
    property bool up: true
    property real t: 0
    // How much of a header pill it is now: 0 a tile, 1 the pill
    readonly property real pill: Math.max(0, Math.min(1, up ? t : 1 - t))
    property string icon: ""
    property string label: ""
    // The tile was filled when it left (the keys were on it)
    property bool lit: false
    // The first third of the way from the tile is a fade between the two
    readonly property real solid: Math.min(1, pill * 3)

    function mix(a, b, by) {
        return Qt.rgba(a.r + (b.r - a.r) * by, a.g + (b.g - a.g) * by, a.b + (b.b - a.b) * by, 1);
    }

    function go(from, to, up, icon, label, tile, lit) {
        hop.lit = lit;
        hop.from = from;
        hop.to = to;
        hop.up = up;
        hop.icon = icon;
        hop.label = label;
        hop.strip.away = tile;
        hop.crumbs.rootShown = !up;
        t = 0;
        visible = true;
        leap.restart();
    }

    visible: false
    x: from.x + (to.x - from.x) * t
    y: from.y + (to.y - from.y) * t
    width: Math.max(height, from.width + (to.width - from.width) * t)
    height: Math.max(Theme.spacingL, from.height + (to.height - from.height) * t)
    radius: Theme.cornerRadiusM + (height / 2 - Theme.cornerRadiusM) * pill
    color: lit ? Theme.primary : mix(Theme.surfaceContainerHigh, Theme.primary, pill)
    opacity: solid

    Binding {
        target: hop.strip
        property: "awayShown"
        value: 1 - hop.solid
    }

    // Its icon and its name start where the tile has them, and end in the middle as in a tab
    Row {
        readonly property real inset: (hop.strip.badge - glyph.size) / 2

        x: hop.strip.pad + inset + ((hop.width - width) / 2 - hop.strip.pad - inset) * hop.pill
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingS + inset * (1 - hop.pill)

        DIcon {
            id: glyph

            anchors.verticalCenter: parent.verticalCenter
            name: hop.icon
            size: Theme.fontSizeLarge + 2
            color: hop.lit ? Theme.primaryText : hop.mix(Theme.primary, Theme.primaryText, hop.pill)
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: hop.label
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Medium
            color: hop.lit ? Theme.primaryText : hop.mix(Theme.surfaceText, Theme.primaryText, hop.pill)
        }
    }

    Motion.Spatial {
        id: leap

        target: hop
        property: "t"
        from: 0
        to: 1
        onFinished: {
            hop.visible = false;
            hop.strip.away = -1;
            hop.crumbs.rootShown = true;
        }
    }
}

