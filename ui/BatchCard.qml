import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Batch.js" as Batch

// The pane's card for a batch (daemon.batch, core/Batch.js): one action over several files. Its
// action on top, "3 of 8" and the file being worked on, one wavy bar for the whole batch and
// Cancel; once over, what it says and Close. Failed files are named under a Details fold, closed
// at first, as on the action card (ui/ActionCard.qml). Shown on the batch's files, and on any
// shelf item while it runs.
Column {
    id: card

    objectName: "batchCard"

    required property var face
    readonly property var batch: card.face.daemon.batch
    readonly property bool running: batch !== null && !Batch.over(batch)
    readonly property var failed: batch !== null ? Batch.failures(batch) : []
    property bool open: false
    // When the batch began: a new one closes Details
    readonly property double started: batch?.started ?? 0

    visible: batch !== null && card.face.onShelf && card.face.it !== null && (running || batch.files.some(f => f.id === card.face.it.id))
    spacing: Theme.spacingXS
    onStartedChanged: open = false

    StyledText {
        objectName: "batchTitle"
        width: parent.width
        elide: Text.ElideRight
        text: card.batch?.label ?? ""
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }

    // "3 of 8" and the file being worked on
    StyledText {
        objectName: "batchCounter"
        width: parent.width
        visible: card.running
        elide: Text.ElideMiddle
        text: {
            if (!card.running)
                return "";
            const [line, n, total] = Batch.counter(card.batch);
            const name = Batch.current(card.batch);
            return I18n.trFor("shelf", line).arg(n).arg(total) + (name !== "" ? "  ·  " + name : "");
        }
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }

    M3WaveProgress {
        lineWidth: 1.5
        width: parent.width
        height: Theme.spacingM
        value: card.batch !== null ? Batch.progress(card.batch) : 0
        isPlaying: card.running && card.visible
        fillColor: card.face.accent
        playheadColor: card.face.accent
    }

    // Over: how it went, in one line
    StyledText {
        objectName: "batchSaid"
        width: parent.width
        visible: !card.running && text !== ""
        wrapMode: Text.Wrap
        text: card.batch?.said ?? ""
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Theme.fontWeightMedium
        color: card.batch?.ok ?? true ? Theme.success : Theme.error
    }

    Row {
        spacing: Theme.spacingS

        DButton {
            objectName: "batchCancel"
            visible: card.running
            variant: "tonal"
            iconName: "close"
            text: I18n.trFor("shelf", "Cancel")
            tooltipText: I18n.trFor("shelf", "Files already done stay on the shelf")
            onClicked: card.face.daemon.batchCancel()
        }

        DButton {
            objectName: "batchClose"
            visible: !card.running
            variant: "tonal"
            iconName: "check"
            text: I18n.trFor("shelf", "Close")
            onClicked: card.face.daemon.batchClose()
        }

        DButton {
            objectName: "batchFold"
            visible: card.failed.length > 0
            variant: "text"
            iconName: card.open ? "expand_less" : "expand_more"
            text: I18n.trFor("shelf", "Details")
            onClicked: card.open = !card.open
        }
    }

    // The files that failed, by name; each one's own record says why on its row's action card
    Column {
        objectName: "batchDetails"
        width: parent.width
        visible: card.open && card.failed.length > 0
        spacing: Theme.spacingXS

        StyledText {
            text: I18n.trFor("shelf", "Failed")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        Repeater {
            model: card.failed

            StyledText {
                required property string modelData

                width: parent.width
                elide: Text.ElideMiddle
                text: modelData
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }
        }
    }
}
