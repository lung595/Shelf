import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Format.js" as Rules

// A format running, as the closed Island shows it: ShelfDaemon.qml formatPill lends it the
// clipboard's compact slot. A click on it opens the format's sheet, which shows the format running,
// not the shelf the slot leads to: the pill lies over the Island's own click, which would.
// A "Flash to USB" (or its Verify) running shows here too, when no format does: the job and the
// drive, the USB glyph, then its share. Its click is the Island's own: the shelf opens on the
// row, whose card has the Cancel (the format's pill has none either).
// The running system's logo (the drive's glyph without one), the step and its share, then the wave bar: it fills to the share, or the whole line
// waves while UDisks tells none (WaveBar, still with DMS's animations off). The Island sizes the
// pill from the length it is told, as DMS's own compact faces tell theirs. On a side edge the
// pill is as wide as the strip: the drive over the bar, no words.
Item {
    id: pill

    required property var daemon
    // That Island's controller; none in a test of the face alone
    property var controller: null
    readonly property var run: daemon.formatter
    // The flash shown, kept once it ends: the Island folds home with the pill still on it
    property var flashed: null
    readonly property bool flash: !run.working && flashed !== null
    readonly property real progress: flash ? flashed.progress : run.progress
    readonly property bool vertical: controller?.isVertical === true
    // The running system, whose logo leads the pill; no logo for it in the icon theme, the drive
    readonly property var host: !flash && daemon.os?.host ? daemon.os.host : ({
            "id": "",
            "logo": "",
            "like": []
        })
    readonly property string says: (flash ? flashed.label + (flashed.drive !== "" ? " · " + flashed.drive : "") : I18n.trFor("shelf", Rules.steps[run.step] ?? Rules.steps.format)) + (progress >= 0 ? "  " + Math.round(progress * 100) + " %" : "")

    function report() {
        controller?.setDestinationContentLength?.("clipboard", vertical ? column.implicitHeight : row.implicitWidth);
    }

    Accessible.role: Accessible.ProgressBar
    Accessible.name: says
    onVerticalChanged: report()
    onControllerChanged: report()
    Component.onCompleted: {
        flashed = daemon.flashing;
        report();
    }

    Connections {
        target: pill.daemon

        function onFlashingChanged() {
            if (pill.daemon.flashing)
                pill.flashed = pill.daemon.flashing;
        }
    }

    MouseArea {
        objectName: "pillClick"
        anchors.fill: parent
        enabled: !pill.flash
        cursorShape: Qt.PointingHandCursor
        onClicked: pill.daemon.formatSheet.open()
    }

    Row {
        id: row

        anchors.centerIn: parent
        visible: !pill.vertical
        spacing: Theme.spacingS
        onImplicitWidthChanged: pill.report()

        OsLogo {
            objectName: "pillOs"
            anchors.verticalCenter: parent.verticalCenter
            glyph: "usb"
            os: pill.host.id
            hint: pill.host.logo
            like: pill.host.like
            size: Theme.iconSizeSmall
        }

        StyledText {
            objectName: "pillStep"
            anchors.verticalCenter: parent.verticalCenter
            text: pill.says
            color: Theme.surfaceText
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
        }

        WaveBar {
            objectName: "pillBar"
            anchors.verticalCenter: parent.verticalCenter
            visible: !pill.vertical
            width: Theme.iconSize * 3
            progress: pill.progress
        }
    }

    Column {
        id: column

        anchors.centerIn: parent
        visible: pill.vertical
        spacing: Theme.spacingXS
        onImplicitHeightChanged: pill.report()

        OsLogo {
            anchors.horizontalCenter: parent.horizontalCenter
            glyph: "usb"
            os: pill.host.id
            hint: pill.host.logo
            like: pill.host.like
            size: Theme.iconSizeSmall
        }

        WaveBar {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: pill.vertical
            width: Theme.iconSizeSmall
            progress: pill.progress
        }
    }
}
