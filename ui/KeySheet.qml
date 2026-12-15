import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Help.js" as Help

// F1: every key of the panel (core/Help.js), over the list and the pane until F1, Esc or its close
// button. The face's key() scrolls it with the arrows; nothing under it takes a click meanwhile.
Rectangle {
    id: sheet

    required property var face

    // One row's height per arrow press, kept inside the list
    function scroll(by) {
        keys.contentY = Math.max(keys.originY, Math.min(keys.originY + Math.max(0, keys.contentHeight - keys.height), keys.contentY + by * Theme.buttonHeightS));
    }

    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainerHigh
    opacity: sheet.face.keysShown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        id: fade

        Motion.Fade {
            out: fade.targetValue === 0
        }
    }

    // Keeps clicks and the wheel away from the rows under it
    MouseArea {
        anchors.fill: parent
        onWheel: wheel => wheel.accepted = true
    }

    StyledText {
        id: title

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.margins: Theme.spacingM
        height: Theme.buttonHeightS
        verticalAlignment: Text.AlignVCenter
        text: I18n.trFor("shelf", "Keys")
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    DActionButton {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.spacingS
        buttonSize: Theme.buttonHeightS
        iconSize: Theme.iconSize
        iconName: "close"
        iconColor: Theme.surfaceText
        tooltipText: I18n.trFor("shelf", "Close")
        onClicked: sheet.face.keysShown = false
    }

    EdgeFade {
        id: keysEdges

        target: keys
    }

    DListView {
        id: keys
        objectName: "keySheetList"
        // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
        fadeEdges: false

        // The keycaps' column; the widest pair (Menu, Shift+F10) fits at the narrowest panel
        readonly property real column: Math.round(sheet.width * 0.34)

        anchors.top: title.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: Theme.spacingS
        clip: true
        spacing: Theme.spacingS
        model: sheet.visible ? Help.sheet(s => I18n.trFor("shelf", s)) : []

        delegate: Item {
            id: entry

            required property var modelData

            width: keys.width
            height: Math.max(caps.height, what.height)

            Row {
                id: caps

                spacing: Theme.spacingXS

                Repeater {
                    model: entry.modelData[0]

                    DKeycap {
                        required property string modelData

                        text: modelData
                    }
                }
            }

            StyledText {
                id: what

                x: keys.column + Theme.spacingS
                width: entry.width - x
                height: Math.max(caps.height, implicitHeight)
                verticalAlignment: Text.AlignVCenter
                text: entry.modelData[1]
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
