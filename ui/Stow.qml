import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions

// A file dropped on the Cloud tile waits here for its folder, in a bar docked under the body
// while the drive is browsed (ShelfFace shortens its body by `dock`): the file's name, where
// "Put here" would send it (the folder shown), and that button (Ctrl+Enter). It stays usable
// while the drive's first listing is on its way: sending needs no listing. Offline, it says so
// and waits: nothing is queued for later.
Rectangle {
    id: bar

    required property var face
    readonly property var source: bar.face.daemon.places
    // Dropped first, not held: a held drag is let go on a folder instead
    readonly property bool docked: bar.face.placing && source.carry.held !== true
    readonly property real dock: Theme.buttonHeightM + Theme.spacingS
    // What waits, kept while the bar fades out
    property var files: []
    property string kind: "file"

    function sync() {
        if (!docked)
            return;
        files = source.carry.files;
        kind = source.carry.kind;
    }

    onDockedChanged: sync()
    Component.onCompleted: sync()

    objectName: "stow"
    height: Theme.buttonHeightM
    radius: height / 2
    color: Theme.surfaceContainerHigh
    opacity: docked ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        id: fade

        Motion.Fade {
            out: fade.targetValue === 0
        }
    }

    Rectangle {
        id: badge

        x: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.buttonHeightS
        height: width
        radius: width / 2
        color: Theme.withAlpha(Theme.primary, 0.16)

        DIcon {
            anchors.centerIn: parent
            name: bar.files.length > 1 ? "file_copy" : Actions.glyph[bar.kind] ?? "draft"
            size: Theme.iconSizeMedium
            color: Theme.primary
        }
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: Theme.spacingS
        anchors.right: put.left
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter

        StyledText {
            width: parent.width
            text: bar.files.length > 1 ? I18n.trFor("shelf", "%1 files").arg(bar.files.length) : bar.files[0]?.name ?? ""
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }

        StyledText {
            width: parent.width
            elide: Text.ElideRight
            text: bar.source.offline ? I18n.trFor("shelf", "Offline · Proton does not answer") : I18n.trFor("shelf", "to %1").arg([bar.source.names.proton].concat(bar.source.path).join(" › "))
            font.pixelSize: Theme.fontSizeSmall
            color: bar.source.offline ? Theme.warning : Theme.surfaceVariantText
        }
    }

    DButton {
        id: put

        objectName: "stowPut"
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        iconName: "cloud_upload"
        text: I18n.trFor("shelf", "Put here")
        enabled: bar.docked && !bar.source.offline
        onClicked: bar.source.put(bar.source.path)
    }
}
