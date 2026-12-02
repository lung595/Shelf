import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Diff.js" as Diff

// Two ticked texts compared (ShelfDaemon.compare, core/Diff.js), drawn over the pane as GitHub
// shows a diff: a header with "−N +M lines" and a close button, then the lines, removed ones on
// red, added ones on green, their old and new numbers in the gutter and the changed words marked.
// One column in the pane; in the wide view (Space) the old text beside the new one. A ListView,
// so only the lines on screen are built, whatever the texts' length. Long runs of unchanged lines
// fold into a "⋯ N unchanged lines" row (Diff.fold), opened by a click, in both layouts.
Item {
    id: view

    required property var face
    readonly property var diff: face.daemon.diff
    readonly property bool ready: diff !== null && diff.busy !== true
    readonly property bool wide: face.previewing
    // The gutter holds this many digits per number
    readonly property int digits: ready ? String(Math.max(1, diff.unified.length)).length : 1
    readonly property string removed: Diff.argb(Theme.error, 0.35)
    readonly property string added: Diff.argb(Theme.success, 0.35)
    // The folds opened by a click, by key (Diff.fold); a new comparison starts all folded
    property var opened: ({})

    // The first change shows first, in either layout
    function place() {
        if (!ready)
            return;
        const at = list.model.findIndex(r => r.type ? r.type === "del" || r.type === "add" : r.left?.type !== "same");
        list.positionViewAtIndex(Math.max(0, at), ListView.Beginning);
    }

    // Opens the fold at this row; a new model scrolls back to the top, so the opened lines are
    // put back where the fold row was
    function unfold(index, key) {
        const was = list.itemAtIndex(index);
        const dy = was ? was.y - list.contentY : 0;
        opened = Object.assign({}, opened, {
            [key]: true
        });
        list.positionViewAtIndex(index, ListView.Beginning);
        list.contentY -= dy;
        list.returnToBounds();
    }

    visible: diff !== null
    clip: true
    onDiffChanged: opened = ({})
    onReadyChanged: Qt.callLater(place)
    onWideChanged: Qt.callLater(place)

    // Keeps clicks away from the list while the diff covers it
    MouseArea {
        anchors.fill: parent
    }

    StyledText {
        id: summary

        anchors.left: parent.left
        anchors.leftMargin: view.wide ? Theme.spacingS : Theme.spacingM
        anchors.right: close.left
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: close.verticalCenter
        textFormat: Text.StyledText
        elide: Text.ElideRight
        font.weight: Font.Medium
        color: Theme.surfaceText
        text: {
            if (!view.ready)
                return I18n.trFor("shelf", "Comparing…");
            const said = view.diff.identical ? [I18n.trFor("shelf", "Identical")].concat(view.diff.endings ? [I18n.trFor("shelf", "Only the line endings differ")] : []) : [I18n.trFor("shelf", "%1 %2 lines").arg("<font color=\"" + Diff.argb(Theme.error, 1) + "\">−" + view.diff.removed + "</font>").arg("<font color=\"" + Diff.argb(Theme.success, 1) + "\">+" + view.diff.added + "</font>")];
            return said.concat(view.diff.cut ? [I18n.trFor("shelf", "First 1 MB only")] : []).join(" · ");
        }
    }

    DActionButton {
        id: close

        anchors.top: parent.top
        anchors.topMargin: (view.face.rowHeight - height) / 2
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        buttonSize: Theme.buttonHeightS
        iconSize: Theme.iconSize
        iconName: "close"
        iconColor: Theme.surfaceText
        tooltipText: I18n.trFor("shelf", "Close the comparison")
        onClicked: view.face.daemon.diff = null
    }

    // One side of a line: its number(s) and sign, then its text, wrapped, on the colour of its change
    component Line: Rectangle {
        // { type, text, spans } and the gutter's words; null leaves the side empty
        property var line: null
        property string numbers: ""

        implicitHeight: Math.max(gutter.implicitHeight, words.implicitHeight)
        // A light card's tint greys a thin green: added lines tint the plain surface instead
        color: line?.type === "del" ? Theme.withAlpha(Theme.error, 0.15) : line?.type === "add" ? (Theme.isLightMode ? Qt.tint(Theme.surface, Theme.withAlpha(Theme.success, 0.3)) : Theme.withAlpha(Theme.success, 0.15)) : "transparent"

        StyledText {
            id: gutter

            x: Theme.spacingXS
            isMonospace: true
            textFormat: Text.PlainText
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.withAlpha(Theme.surfaceText, 0.45)
            text: parent.line ? parent.numbers + " " + (parent.line.type === "del" ? "−" : parent.line.type === "add" ? "+" : " ") : ""
        }

        StyledText {
            id: words

            anchors.left: gutter.right
            anchors.leftMargin: Theme.spacingXS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingXS
            isMonospace: true
            textFormat: Text.RichText
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            elide: Text.ElideNone
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
            // An empty line keeps a line's height
            text: parent.line ? "<div style=\"white-space:pre-wrap\">" + (Diff.html(parent.line.text, parent.line.spans, parent.line.type === "del" ? view.removed : view.added) || " ") + "</div>" : ""
        }
    }

    EdgeFade {
        id: listEdges

        target: list
    }

    DListView {
        fadeEdges: false
        id: list
        // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
        layer.enabled: listEdges.needed
        layer.effect: listEdges.effect

        anchors.top: parent.top
        anchors.topMargin: view.face.rowHeight
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingS
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // view.diff too: on close this binding can run before "ready" has caught up
        model: !view.ready || !view.diff ? [] : Diff.fold(view.wide ? view.diff.split : view.diff.unified, view.opened)

        // A unified row is one line with both numbers; a side-by-side row ({ left, right }) is two;
        // a fold row is the count of the unchanged lines it hides
        delegate: Item {
            id: row

            required property var modelData
            required property int index
            readonly property bool folded: modelData.type === "fold"
            readonly property bool pair: modelData.type === undefined
            readonly property real half: (width - Theme.spacingXS) / 2

            width: ListView.view.width
            height: folded ? fold.implicitHeight + Theme.spacingXS * 2 : Math.max(one.implicitHeight, two.visible ? two.implicitHeight : 0)

            Rectangle {
                visible: row.folded
                anchors.fill: parent
                color: Theme.withAlpha(Theme.primary, unfold.containsMouse ? 0.16 : 0.08)

                StyledText {
                    id: fold

                    anchors.centerIn: parent
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primary
                    text: row.folded ? I18n.trFor("shelf", "⋯ %1 unchanged lines").arg(row.modelData.count) : ""
                }

                MouseArea {
                    id: unfold

                    anchors.fill: parent
                    enabled: row.folded
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.unfold(row.index, row.modelData.key)
                }
            }

            Line {
                id: one

                width: row.pair ? row.half : row.width
                height: row.height
                line: row.folded ? null : row.pair ? row.modelData.left : row.modelData
                numbers: !line ? "" : row.pair ? String(line.n).padStart(view.digits) : [line.old, line.new].map(n => String(n || "").padStart(view.digits)).join(" ")
            }

            Line {
                id: two

                x: row.half + Theme.spacingXS
                visible: row.pair
                width: row.half
                height: row.height
                line: row.pair ? row.modelData.right : null
                numbers: line ? String(line.n).padStart(view.digits) : ""
            }
        }
    }
}
