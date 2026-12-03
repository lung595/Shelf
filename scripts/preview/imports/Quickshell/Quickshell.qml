pragma Singleton
import QtQuick

// Preview stand-in for Quickshell's singleton: the screens Qt knows (one when offscreen);
// a detached command is only written down in `detached`, never started; an icon comes from a
// folder of SVGs, when one is given
QtObject {
    readonly property var screens: Qt.application.screens
    property var detached: []

    // No icon theme offscreen: an icon is found only as an SVG of the folder given as
    // "icons=DIR" among the arguments (face.sh passes SHELF_ICONS), so a logo can be pictured
    readonly property string icons: (Qt.application.arguments.find(a => a.startsWith("icons=")) ?? "").slice(6)
    property var seen: ({})

    function iconPath(name, check) {
        if (icons === "")
            return "";
        if (seen[name] === undefined) {
            const url = "file://" + icons + "/" + name + ".svg", ask = new XMLHttpRequest();
            ask.open("GET", url, false);
            ask.send();
            seen[name] = ask.responseText !== "" ? url : "";
        }
        return seen[name];
    }

    function execDetached(argv) {
        detached = detached.concat([argv]);
    }
}
