import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Format.js" as Format

// The drive's own view while it is formatted (the face reopened inside it, the sheet closed): its
// files are going, so a card at the top takes the list's place, with the step on a wave bar and
// the sheet's Cancel (run/Format.qml cancel: a zero-fill stops, a file system being made runs to
// its end). Cancelled or failed, it stays with the sheet's sentence of what that left, and the
// two ways on: Format… again, or back to the shelf.
Rectangle {
    id: card

    required property var face
    readonly property var run: card.face.daemon.formatter

    objectName: "placeFormatCard"
    visible: card.face.formatting
    height: column.implicitHeight + Theme.spacingL * 2
    // The panel surface's own corner, as the action card's (ui/ActionCard.qml)
    radius: card.face.bend ?? Theme.cornerRadiusL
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

            OsLogo {
                objectName: "placeFormatOs"
                anchors.verticalCenter: parent.verticalCenter
                glyph: "usb"
                os: card.face.daemon.os?.host.id ?? ""
                hint: card.face.daemon.os?.host.logo ?? ""
                like: card.face.daemon.os?.host.like ?? []
                size: Theme.iconSize
                color: card.run.working ? Theme.primary : Theme.error
            }

            StyledText {
                objectName: "placeFormatStep"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Theme.iconSize - parent.spacing
                wrapMode: Text.Wrap
                text: card.run.working ? Format.said(I18n.trFor("shelf", Format.steps[card.run.step] ?? Format.steps.format), card.run.progress) : card.run.error
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: card.run.working ? Theme.surfaceText : Theme.error
            }
        }

        // The card's width, its track too
        WaveBar {
            objectName: "placeFormatBar"
            visible: card.run.working
            width: parent.width
            progress: card.run.progress
        }

        Item {
            width: parent.width
            height: Math.max(hint.visible ? hint.implicitHeight : 0, buttons.height)

            StyledText {
                id: hint

                visible: card.run.working
                width: parent.width - buttons.width - Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
                text: I18n.trFor("shelf", "Leave the drive plugged in until it is done.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            Row {
                id: buttons

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS

                DButton {
                    objectName: "placeFormatCancel"
                    visible: card.run.working
                    variant: "text"
                    text: I18n.trFor("shelf", "Cancel")
                    onClicked: card.run.cancel()
                }

                DButton {
                    objectName: "placeFormatBack"
                    visible: !card.run.working
                    variant: "text"
                    text: I18n.trFor("shelf", "Back")
                    onClicked: card.face.closePlace()
                }

                // The sheet again, on what is left of the drive (daemon.formatAsk)
                DButton {
                    objectName: "placeFormatAgain"
                    visible: !card.run.working
                    variant: "filled"
                    text: I18n.trFor("shelf", "Format…")
                    onClicked: card.face.daemon.formatAsk()
                }
            }
        }
    }
}
