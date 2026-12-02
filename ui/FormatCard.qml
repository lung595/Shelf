import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Format.js" as Format

// The drive's own view while it is formatted (the face reopened inside it, the sheet closed): its
// files are going, so a card at the top takes the list's place, with the step on a wave bar and
// the sheet's Cancel (run/Format.qml cancel: a zero-fill stops, a file system being made runs to
// its end).
Rectangle {
    id: card

    required property var face
    readonly property var run: card.face.daemon.formatter

    objectName: "placeFormatCard"
    visible: card.face.formatting
    height: column.implicitHeight + Theme.spacingL * 2
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainerHigh

    Column {
        id: column

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Theme.spacingL
        spacing: Theme.spacingS

        Row {
            width: parent.width
            spacing: Theme.spacingM

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: "usb"
                size: Theme.iconSize
                color: Theme.primary
            }

            StyledText {
                objectName: "placeFormatStep"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Theme.iconSize - parent.spacing
                elide: Text.ElideRight
                text: Format.said(I18n.trFor("shelf", Format.steps[card.run.step] ?? Format.steps.format), card.run.progress)
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }
        }

        // The card's width, its track too
        WaveBar {
            objectName: "placeFormatBar"
            width: parent.width
            progress: card.run.progress
        }

        Item {
            width: parent.width
            height: Math.max(hint.implicitHeight, cancel.height)

            StyledText {
                id: hint

                anchors.left: parent.left
                anchors.right: cancel.left
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
                text: I18n.trFor("shelf", "Leave the drive plugged in until it is done.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            DButton {
                id: cancel

                objectName: "placeFormatCancel"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                variant: "text"
                text: I18n.trFor("shelf", "Cancel")
                onClicked: card.run.cancel()
            }
        }
    }
}
