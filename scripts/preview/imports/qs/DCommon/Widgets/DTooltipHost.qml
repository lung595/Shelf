import QtQuick
import qs.Common

// Stand-in for DMS's DTooltipHost: the same API (text, target, multiline, side, shown,
// presenting, schedule, showNow, dismiss), shown at once under its target in the window,
// so the tests can read it and the pictures show it.
Item {
    id: root

    property var text: null
    property bool multiline: false
    property Item target: null
    property MouseArea hoverArea: null
    property string side: "bottom"
    property bool shown: false
    readonly property bool presenting: shown

    function schedule() {
        present();
    }
    function showNow() {
        present();
    }
    function refresh() {
        if (shown)
            present();
    }
    function dismiss() {
        shown = false;
    }
    function present() {
        if (!enabled || !text || !target?.visible)
            return;
        const top = target.Window.window?.contentItem ?? null;
        if (top) {
            const at = target.mapToItem(top, 0, target.height + 4);
            bubble.parent = top;
            bubble.x = Math.max(4, Math.min(top.width - bubble.width - 4, at.x));
            bubble.y = at.y;
        }
        shown = true;
    }

    onTextChanged: text ? refresh() : dismiss()

    Rectangle {
        id: bubble

        visible: root.shown
        z: 1000
        width: Math.min(words.implicitWidth, 320) + Theme.spacingXL
        height: words.height + Theme.spacingM
        radius: Theme.cornerRadiusXS
        color: "#e6e1e5"

        Text {
            id: words

            x: 12
            y: 6
            width: Math.min(implicitWidth, 320)
            text: root.text ?? ""
            textFormat: Text.PlainText
            wrapMode: root.multiline ? Text.WrapAnywhere : Text.NoWrap
            font.pixelSize: 12
            color: "#1c1b1f"
        }
    }
}
