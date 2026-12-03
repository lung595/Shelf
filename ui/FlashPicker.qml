import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Flash.js" as Rules

// "Flash to USB…": the drives this ISO may be written to, where the pane's preview was. Only
// what run/Flash.qml found (core/Flash.js decides): each USB stick with its name, size and
// device, a warning on a large one, and its "Flash…", which asks first (the daemon's
// confirmation). The USB drives it may not write to stay listed, greyed, with why, so a
// missing stick is never a mystery. Refresh looks again; the cross closes it.
Rectangle {
    id: picker

    required property var face
    readonly property var flash: face.daemon.usb
    readonly property var found: flash.found
    readonly property bool shows: face.onShelf && flash.picking !== "" && flash.picking === (face.it?.id ?? "")
    readonly property real button: Theme.buttonHeightS - Theme.spacingXS

    radius: Theme.cornerRadiusM
    color: Theme.surfaceContainerHigh

    // Clicks stay on the card
    MouseArea {
        anchors.fill: parent
    }

    Row {
        id: head

        x: Theme.spacingM
        y: Theme.spacingS
        width: parent.width - Theme.spacingM - Theme.spacingS
        height: picker.button
        spacing: Theme.spacingS

        // The system the image holds, when its logo is known (ui/OsBadge.qml)
        OsBadge {
            objectName: "flashOs"
            anchors.verticalCenter: parent.verticalCenter
            size: picker.button
            color: picker.face.accent
            glyph: "usb"
            os: picker.shows ? picker.face.daemon.os?.of(picker.face.it?.path ?? "") ?? "" : ""
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - picker.button * 3 - parent.spacing * 3
            elide: Text.ElideRight
            text: I18n.trFor("shelf", "Flash to USB")
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Medium
            color: Theme.surfaceText
        }

        DActionButton {
            objectName: "flashRefresh"
            anchors.verticalCenter: parent.verticalCenter
            enabled: !picker.flash.scanning
            buttonSize: picker.button
            iconSize: Theme.iconSize - 4
            iconName: "refresh"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Look again")
            onClicked: picker.flash.refresh(picker.face.it.path)
        }

        DActionButton {
            objectName: "flashClose"
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: picker.button
            iconSize: Theme.iconSize - 4
            iconName: "close"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Close")
            onClicked: picker.flash.close()
        }
    }

    EdgeFade {
        id: scrollerEdges

        target: scroller
    }

    DFlickable {
        fadeEdges: false
        id: scroller

        anchors.top: head.bottom
        // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
        layer.enabled: scrollerEdges.needed
        layer.effect: scrollerEdges.effect
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: Theme.spacingS
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: body

            width: parent.width
            spacing: Theme.spacingS

            StyledText {
                width: parent.width
                wrapMode: Text.Wrap
                text: I18n.trFor("shelf", "Everything on the drive you choose will be erased.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            Row {
                visible: picker.flash.scanning
                spacing: Theme.spacingS

                WavyRing {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.iconSize - 4
                    height: width
                    indeterminate: true
                    color: picker.face.accent
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.trFor("shelf", "Looking for USB drives…")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            StyledText {
                objectName: "flashError"
                width: parent.width
                visible: !picker.flash.scanning && (picker.found?.error ?? "") !== ""
                wrapMode: Text.Wrap
                text: picker.found?.error ?? ""
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.error
            }

            StyledText {
                objectName: "flashNone"
                width: parent.width
                visible: !picker.flash.scanning && picker.found !== null && picker.found.error === "" && picker.found.drives.length === 0
                wrapMode: Text.Wrap
                text: I18n.trFor("shelf", "No USB stick to write to. Plug one in, then look again.")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }

            Repeater {
                model: picker.flash.scanning ? [] : picker.found?.drives ?? []

                Rectangle {
                    required property var modelData

                    objectName: "flashDrive"
                    width: body.width
                    height: line.implicitHeight + Theme.spacingS * 2
                    radius: Theme.cornerRadiusS
                    color: Theme.surfaceContainerHighest

                    Row {
                        id: line

                        x: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - Theme.spacingS * 2
                        spacing: Theme.spacingS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "usb"
                            size: Theme.iconSize
                            color: Theme.surfaceText
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Theme.iconSize - go.width - parent.spacing * 2

                            StyledText {
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.name
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }

                            StyledText {
                                width: parent.width
                                elide: Text.ElideRight
                                text: Rules.size(modelData.size) + "  ·  " + modelData.path
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                width: parent.width
                                visible: modelData.large
                                wrapMode: Text.Wrap
                                text: I18n.trFor("shelf", "This is a large drive — make sure it is the USB stick.")
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.warning
                            }
                        }

                        DButton {
                            id: go

                            objectName: "flashGo"
                            anchors.verticalCenter: parent.verticalCenter
                            variant: "tonal"
                            text: I18n.trFor("shelf", "Flash…")
                            onClicked: picker.face.daemon.flashAsk(picker.flash.picking, modelData)
                        }
                    }
                }
            }

            // The USB drives it will not write to, and why
            Repeater {
                model: picker.flash.scanning ? [] : picker.found?.skipped ?? []

                StyledText {
                    required property var modelData

                    objectName: "flashSkipped"
                    width: body.width
                    wrapMode: Text.Wrap
                    text: modelData.drive.name + " · " + Rules.size(modelData.drive.size) + " — " + I18n.trFor("shelf", modelData.why)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }
}
