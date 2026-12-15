import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Zoom.js" as Zoom

// The wide preview's foot (Space), on glass flush on the bottom of the preview's card: a PDF's
// ‹ n / N ›, how large a picture or a page is shown (a click goes from the fit to its own pixels
// and back), then the row's size and age in small type, all on one slim line. The zoom's own pill stands down meanwhile. A PDF's page fills the card's width,
// starts under the top bar and scrolls under both; a picture fits whole between them, running
// half under each translucent bar (roomTop, roomBottom: what each bar covers of the stage).
Glass {
    id: bar

    // The shown picture's zooming stage (ui/Zoomable.qml), the file preview whose PDF pages turn
    // (ui/FilePreview.qml), the row's figures in one line; null or "" for none
    property Item stage: null
    property Item pager: null
    property string facts: ""
    property real roomTop: 0
    property real roomBottom: 0
    // How far a picture runs under each bar: half of it, the bar being glass
    readonly property real tuck: bar.stage?.paged ? 0 : height / 2
    readonly property bool paged: pager !== null && pager.paged
    // The picture's fitted width in the stage, as Zoomable fits it
    readonly property real fitted: stage?.fitFrame.width ?? 0
    readonly property real fittedHeight: stage?.fitFrame.height ?? 0

    // A PDF's page fills the width and scrolls; a picture fits whole, never blown up
    Binding {
        target: bar.stage
        property: "pill"
        value: false
        when: bar.stage !== null && bar.visible
    }
    Binding {
        target: bar.stage
        property: "fill"
        value: bar.stage?.paged ?? false
        when: bar.stage !== null && bar.visible
    }
    Binding {
        target: bar.stage
        property: "upscale"
        value: bar.stage?.paged ?? true
        when: bar.stage !== null && bar.visible
    }
    Binding {
        target: bar.stage
        property: "roomTop"
        value: Math.max(0, bar.roomTop - bar.tuck)
        when: bar.stage !== null && bar.visible
    }
    Binding {
        target: bar.stage
        property: "roomBottom"
        value: Math.max(0, bar.roomBottom - bar.tuck)
        when: bar.stage !== null && bar.visible
    }
    // The whole of each bar: the picture's Text button, bubble and chips stay out from under them
    Binding {
        target: bar.stage
        property: "barTop"
        value: bar.roomTop
        when: bar.stage !== null && bar.visible
    }
    Binding {
        target: bar.stage
        property: "barBottom"
        value: bar.roomBottom
        when: bar.stage !== null && bar.visible
    }

    Row {
        id: lead

        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingXS
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.paged
            buttonSize: Theme.buttonHeightXS
            iconSize: Theme.iconSizeMedium
            iconName: "chevron_left"
            iconColor: enabled ? bar.ink : Theme.withAlpha(bar.ink, 0.38)
            tooltipText: I18n.trFor("shelf", "Previous page")
            enabled: bar.paged && bar.pager.page > 1
            onClicked: bar.pager.page -= 1
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.paged
            text: !bar.paged ? "" : bar.pager.done.pages > 0 ? bar.pager.done.page + " / " + bar.pager.done.pages : String(bar.pager.done.page)
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Theme.fontWeightMedium
            color: bar.ink
        }

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.paged
            buttonSize: Theme.buttonHeightXS
            iconSize: Theme.iconSizeMedium
            iconName: "chevron_right"
            iconColor: enabled ? bar.ink : Theme.withAlpha(bar.ink, 0.38)
            tooltipText: I18n.trFor("shelf", "Next page")
            enabled: bar.paged && (bar.pager.done.pages === 0 || bar.pager.page < bar.pager.done.pages)
            onClicked: bar.pager.page += 1
        }

        // How large it is shown; a click: its own pixels, or the fit again
        Rectangle {
            objectName: "zoomButton"
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.stage !== null && bar.fitted > 0
            width: percent.implicitWidth + Theme.spacingM * 2
            height: Theme.buttonHeightXS
            radius: height / 2
            color: Theme.withAlpha(bar.ink, 0.1)

            // M3E's state layer over the pill
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.withAlpha(bar.ink, zoomTap.pressed ? Theme.stateLayerPressed : zoomHover.hovered ? Theme.stateLayerHover : 0)
            }

            StyledText {
                id: percent

                anchors.centerIn: parent
                text: !bar.stage ? "" : I18n.trFor("shelf", "%1 %").arg(Zoom.percent(bar.stage.zoom, bar.stage.pixels.width, bar.fitted))
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightMedium
                color: bar.ink
            }
            HoverHandler {
                id: zoomHover

                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                id: zoomTap

                onTapped: bar.stage.zoomed ? bar.stage.fit() : bar.stage.toggleAt(bar.fitted / 2, bar.fittedHeight / 2)
            }
        }
    }

    StyledText {
        id: said

        readonly property real room: bar.width - lead.width - Theme.spacingXS - Theme.spacingS - Theme.spacingM

        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, Math.min(implicitWidth, room))
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideLeft
        wrapMode: Text.NoWrap
        maximumLineCount: 1
        text: bar.facts
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.withAlpha(bar.ink, 0.8)
    }
}
