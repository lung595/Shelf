import QtQuick
import qs.Common

// Stands in for DMS's DIcon offscreen: a Material Symbols ligature, filled or not.
// Adapted from orbitBluetooth/scripts/preview/imports/qs/Widgets/DankIcon.qml (the shell's icon widget, older name) (same author).
Text {
    property string name: ""
    // DMS's: an alias of its text's pixel size, the medium font size by default
    property real size: Theme.fontSizeMedium
    property bool filled: false
    property int weight: filled ? 500 : 400
    // DMS ships the icon font under DCommon/; an installed copy is used as is
    readonly property string installed: "DCommon Material Symbols Rounded"
    readonly property bool hasInstalled: Qt.fontFamilies().indexOf(installed) >= 0
    FontLoader {
        id: fl
        source: parent.hasInstalled ? "" : "file:///usr/share/quickshell/dms/DCommon/assets/fonts/material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf"
    }
    text: name
    font.family: hasInstalled ? installed : fl.name
    font.pixelSize: size
    font.weight: weight
    font.variableAxes: ({
            "FILL": filled ? 1 : 0
        })
    width: size
    height: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
