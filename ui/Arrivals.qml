import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Arrivals.js" as Rules

// "New files": one line above the shelf with the files just made (store/ArrivalWatch.qml), newest
// first, three at most. A click or Enter on one puts it on the shelf, where it is a row like
// any other (its preview, Space, its actions); Shift opens it instead; its cross, or Del, lets it
// go; it can be dragged straight into another app. The keys reach it with ↑ from the first row,
// before the row of places.
// The line follows the watch only while the pointer is still or away: rows never move under a
// pointer on its way to one. What the user does here shows at once.
Item {
    id: news

    // The tests find it by this name
    objectName: "arrivals"
    required property var face
    readonly property var daemon: face.daemon
    readonly property var source: daemon.arrivals.list
    // What the line shows: the source, as last taken
    property var items: []
    // The keys can go up to the line from where they are (the first row, no search): the face says
    property bool reachable: false
    // The offer the keys are on; -1 when the list has them
    property int at: -1
    // When the pointer last moved over the face (ms)
    property double stirredAt: 0
    property bool pointed: false
    readonly property var chips: items.slice(0, Rules.shownMax)
    readonly property bool shown: face.onShelf && !face.browsing && !face.previewing && !face.dropHot && chips.length > 0

    function stirred() {
        stirredAt = Date.now();
    }
    // Takes the source, unless the pointer is busy over the face: then once it rests
    function take(now) {
        if (!now && pointed && Date.now() - stirredAt < calm.interval)
            return calm.restart();
        items = source;
        at = Math.min(at, chips.length - 1);
    }
    function keep(path, open) {
        open ? daemon.launchPath(path) : daemon.keepNew(path);
        take(true);
    }
    function dismiss(path) {
        daemon.arrivals.drop(path);
        take(true);
    }

    // The line's keys: true when the key was its own. ← → choose, Enter or Space keeps (Shift+Enter
    // opens), Del or ⌫ lets go, ↓ or Esc gives the list the keys back, ↑ goes on to the places.
    function key(event) {
        const k = event.key;
        if (at < 0) {
            // ↓ from the row of places comes here first
            const down = k === Qt.Key_Down && face.tileFocus >= 0;
            if (!shown || !(down || k === Qt.Key_Up && reachable && face.tileFocus < 0))
                return false;
            face.tileFocus = -1;
            at = 0;
            return true;
        }
        const path = chips[at]?.path ?? "";
        if (k === Qt.Key_Left || k === Qt.Key_Right)
            at = (at + (k === Qt.Key_Right ? 1 : chips.length - 1)) % chips.length;
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
            keep(path, (event.modifiers & Qt.ShiftModifier) !== 0);
        else if (k === Qt.Key_Delete || k === Qt.Key_Backspace)
            dismiss(path);
        else if (k === Qt.Key_Down || k === Qt.Key_Escape)
            at = -1;
        else if ([Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Meta].includes(k))
            return false;
        else {
            // ↑ is the places' from here; any other key is the list's or the search's again
            at = -1;
            return false;
        }
        return true;
    }

    onSourceChanged: take(false)
    onShownChanged: {
        if (!shown)
            at = -1;
    }
    Component.onCompleted: take(true)

    // Its height once come or gone: the face lays its body out under that at once
    readonly property real room: shown ? Theme.buttonHeightS : 0

    height: room
    visible: height > 0
    opacity: shown ? 1 : 0
    clip: true

    Behavior on height {
        Motion.Spatial {}
    }
    Behavior on opacity {
        Motion.Effect {}
    }

    Timer {
        id: calm

        interval: 1200
        onTriggered: news.take(false)
    }

    // Moved by the drag area only, so it sees the drag start
    Item {
        id: ghost
    }

    Row {
        id: line

        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        StyledText {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            rightPadding: Theme.spacingXS
            text: I18n.trFor("shelf", "New")
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
        }

        Repeater {
            model: news.chips

            Row {
                id: chip

                required property var modelData
                required property int index

                objectName: "new-" + index
                anchors.verticalCenter: parent.verticalCenter

                DButton {
                    id: name

                    // The one the keys are on is filled, as an aimed tile of the places is
                    variant: chip.index === news.at ? "filled" : "tonal"
                    iconName: Actions.glyph[Actions.kindOf(chip.modelData.name)] ?? "draft"
                    text: chip.modelData.name
                    // Every chip an even share of the line at most, its cross beside it
                    maximumWidth: Math.max(Theme.buttonHeightS * 2, (news.width - title.width - (more.some ? more.implicitWidth : 0)) / news.chips.length - cross.width - line.spacing * 2)
                    tooltipText: I18n.trFor("shelf", "Put on the shelf · Shift: open · or drag it into an app")

                    // The press hands the file to the portal, since the drag's data is fixed when it starts
                    MouseArea {
                        id: carry

                        property bool dragged: false

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        drag.target: ghost
                        onPressed: {
                            dragged = false;
                            news.daemon.prepareNew(chip.modelData.path);
                        }
                        onReleased: mouse => {
                            if (dragged)
                                return;
                            news.daemon.unprepare();
                            news.keep(chip.modelData.path, (mouse.modifiers & Qt.ShiftModifier) !== 0);
                        }
                        drag.onActiveChanged: {
                            if (!carry.drag.active) {
                                ghost.x = 0;
                                ghost.y = 0;
                                return;
                            }
                            carry.dragged = true;
                            news.daemon.grabNew(chip.modelData.path);
                        }
                    }
                }

                DActionButton {
                    id: cross

                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Theme.buttonHeightS - Theme.spacingXS
                    iconSize: Theme.iconSize - 6
                    iconName: "close"
                    iconColor: Theme.surfaceVariantText
                    tooltipText: I18n.trFor("shelf", "Dismiss")
                    onClicked: news.dismiss(chip.modelData.path)
                }
            }
        }

        StyledText {
            id: more

            anchors.verticalCenter: parent.verticalCenter
            // Its width is its text's own: one bound to implicitWidth loops, a Text measures again once it has a width
            readonly property bool some: news.items.length > news.chips.length

            visible: some
            text: "+" + (news.items.length - news.chips.length)
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
