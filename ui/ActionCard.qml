import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Details.js" as Details

// The pane's action card: the last action on the current shelf item, or on the item it made.
// Its action and choice on top; while it runs, how far and how long still; once done, the outcome
// (a checksum's verdict and hash, what changed in the file, or what went wrong in plain words);
// under a Details fold, closed at first, the tool, its commands, the time taken and its last
// stderr lines. The record comes from the daemon's map (core/Details.js), in memory only.
// A "Flash to USB" names its drive and speed, can be cancelled while it runs, and offers Verify
// once written.
Column {
    id: card

    required property var face
    // A copy of the record, so each change of the daemon's map reaches every line here; null for
    // a clipboard row, a made-up one (mock on) or a shelf item no action ran on
    readonly property var rec: {
        const id = card.face.onShelf && card.face.it && !card.face.daemon.mock ? card.face.it.id : "";
        const found = id !== "" ? card.face.daemon.details?.[id] : undefined;
        return found ? Object.assign({}, found) : null;
    }
    readonly property bool running: rec !== null && rec.ended === 0
    // The row's own progress, -1 when the tool tells none
    readonly property real progress: running ? card.face.it?.progress ?? -1 : 1
    readonly property bool checksum: rec !== null && rec.ok && rec.hash !== ""
    // Seconds still to go, -1 while it cannot be told; a write's own from dd's pace (run/Flash.qml)
    readonly property int remaining: !running ? -1 : rec.choiceId === "flash" ? rec.flash?.left ?? -1 : Details.left(now - rec.started, progress)
    // A write to a USB drive, or its Verify (run/Flash.qml)
    readonly property bool usb: rec !== null && rec.flash !== undefined && rec.flash !== null
    property double now: Date.now()
    // The facts' small words share one column
    readonly property real labelWidth: Math.min(width / 3, Theme.fontSizeSmall * 8)
    // Details: closed for each new record
    property bool open: false
    property string shown: ""

    function said(r) {
        const line = Details.said(r);
        return line.length > 1 ? I18n.trFor("shelf", line[0]).arg(line[1]) : I18n.trFor("shelf", line[0]);
    }

    function heading(r) {
        const [action, choice] = Details.heading(r);
        const title = action !== "" ? I18n.trFor("shelf", action) : choice;
        return choice !== "" && action !== "" ? title + " · " + choice : title;
    }

    visible: rec !== null
    spacing: Theme.spacingXS
    onRecChanged: {
        if ((rec?.id ?? "") !== shown) {
            shown = rec?.id ?? "";
            open = false;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: card.running && card.visible
        onTriggered: card.now = Date.now()
    }

    Row {
        width: parent.width
        spacing: Theme.spacingS

        // DMS's look for a share it cannot tell
        DCircularWavyProgress {
            id: spin
            strokeWidth: 2

            objectName: "cardSpin"
            anchors.verticalCenter: parent.verticalCenter
            visible: card.running && card.progress < 0
            width: Theme.iconSize - 4
            height: width
            indeterminate: true
            color: card.face.accent
        }

        StyledText {
            objectName: "cardTitle"
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (spin.visible ? spin.width + parent.spacing : 0)
            elide: Text.ElideRight
            text: card.rec ? card.heading(card.rec) : ""
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Medium
            color: Theme.surfaceText
        }
    }

    // Running with a known share: how much, how long still, and DMS's wavy bar
    StyledText {
        objectName: "cardProgress"
        visible: card.running && card.progress >= 0
        text: !visible ? "" : Math.round(card.progress * 100) + " %" + (card.remaining < 0 ? "" : " · " + I18n.trFor("shelf", "%1 left").arg(Details.took(card.remaining * 1000)))
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }

    M3WaveProgress {
        lineWidth: 1.5
        visible: card.running && card.progress >= 0
        width: parent.width
        height: Theme.spacingM
        value: Math.max(0, card.progress)
        isPlaying: visible
        fillColor: card.face.accent
        playheadColor: card.face.accent
    }

    // Done: the outcome, a checksum's verdict with a large check or cross
    Row {
        width: parent.width
        visible: card.rec !== null && !card.running && card.rec.ok
        spacing: Theme.spacingS

        DIcon {
            id: mark

            objectName: "cardVerdict"
            anchors.verticalCenter: parent.verticalCenter
            visible: card.checksum && card.rec.verdict !== ""
            name: card.rec?.verdict === "identical" ? "check_circle" : "cancel"
            size: Theme.iconSize * 1.5
            filled: true
            color: card.rec?.verdict === "identical" ? Theme.success : Theme.error
        }

        StyledText {
            objectName: "cardDone"
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (mark.visible ? mark.size + parent.spacing : 0)
            wrapMode: Text.Wrap
            text: card.rec && card.rec.ok ? card.said(card.rec) : ""
            font.pixelSize: card.checksum && card.rec.verdict !== "" ? Theme.fontSizeLarge : Theme.fontSizeSmall
            font.weight: card.checksum && card.rec.verdict !== "" ? Font.Bold : Font.Medium
            color: card.rec?.verdict === "different" ? Theme.error : Theme.success
        }
    }

    // The hash, cut in the middle, and its copy through DMS's clipboard; Copy goes under it in a
    // narrow pane
    Flow {
        width: parent.width
        visible: card.checksum
        spacing: Theme.spacingS

        StyledText {
            objectName: "cardHash"
            height: copy.height
            verticalAlignment: Text.AlignVCenter
            text: card.checksum ? Details.middle(card.rec.hash) : ""
            isMonospace: true
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }

        DButton {
            id: copy

            objectName: "cardCopy"
            variant: "tonal"
            iconName: "content_copy"
            text: I18n.trFor("shelf", "Copy")
            onClicked: card.face.daemon.copyHash(card.face.it.id)
        }
    }

    // The drive written to, and how fast while it runs
    Fact {
        objectName: "cardDrive"
        label: I18n.trFor("shelf", "Drive")
        value: card.usb ? card.rec.flash.drive : ""
    }

    Fact {
        objectName: "cardSpeed"
        label: I18n.trFor("shelf", "Speed")
        value: card.usb && card.running ? card.rec.flash.speed : ""
    }

    // What `file` and the volume descriptor tell of an ISO image
    Repeater {
        model: card.rec?.iso ? [[I18n.trFor("shelf", "Volume label"), card.rec.iso.label], [I18n.trFor("shelf", "Created"), card.rec.iso.date], ["", card.rec.iso.bootable ? I18n.trFor("shelf", "Bootable") : I18n.trFor("shelf", "Not bootable")]].filter(f => f[1] !== "") : []

        Fact {
            required property var modelData

            label: modelData[0]
            value: modelData[1]
        }
    }

    // Before and after, only what is known
    Repeater {
        model: card.rec && card.rec.ok && !card.running ? Details.changes(card.rec.before, card.rec.after) : []

        Fact {
            required property var modelData

            label: I18n.trFor("shelf", modelData[0])
            value: modelData[1] !== "" && modelData[2] !== "" ? modelData[1] + "  →  " + modelData[2] + (modelData[3] !== "" ? "   " + modelData[3] : "") : modelData[1] || modelData[2]
        }
    }

    // A failure in plain words; the tool's own lines wait under Details
    StyledText {
        objectName: "cardError"
        width: parent.width
        visible: card.rec !== null && !card.running && !card.rec.ok
        wrapMode: Text.Wrap
        text: visible ? card.rec.error : ""
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: Theme.error
    }

    // Cancel while it runs; Verify once written, or again after a Verify
    Row {
        spacing: Theme.spacingS
        visible: card.usb && (card.running || card.rec.choiceId === "verify" || card.rec.ok)

        DButton {
            objectName: "cardCancel"
            visible: card.running
            variant: "tonal"
            iconName: "close"
            text: I18n.trFor("shelf", "Cancel")
            tooltipText: card.rec?.choiceId === "flash" ? I18n.trFor("shelf", "The stick is unusable until it is flashed again.") : null
            onClicked: card.face.daemon.flashCancel(card.face.it.id)
        }

        DButton {
            objectName: "cardVerify"
            visible: !card.running
            variant: "tonal"
            iconName: "verified"
            text: I18n.trFor("shelf", "Verify")
            tooltipText: I18n.trFor("shelf", "Read the stick back and compare it with the image")
            onClicked: card.face.daemon.flashVerify(card.face.it.id)
        }
    }

    DButton {
        objectName: "cardFold"
        variant: "text"
        iconName: card.open ? "expand_less" : "expand_more"
        text: I18n.trFor("shelf", "Details")
        onClicked: card.open = !card.open
    }

    Column {
        objectName: "cardDetails"
        width: parent.width
        visible: card.open
        spacing: Theme.spacingXS

        Fact {
            label: I18n.trFor("shelf", "Tool")
            value: card.rec?.tool ?? ""
        }

        Fact {
            label: I18n.trFor("shelf", "Time taken")
            value: card.rec && card.rec.ended > 0 ? Details.took(card.rec.ended - card.rec.started) : ""
        }

        Repeater {
            // Each command as the list of its arguments, as it was run: no shell between
            model: card.rec?.commands ?? []

            Fact {
                required property var modelData
                required property int index

                label: index === 0 ? I18n.trFor("shelf", "Command") : ""
                value: "[" + modelData.map(a => JSON.stringify(String(a))).join(", ") + "]"
                mono: true
            }
        }

        Repeater {
            model: card.rec?.log ?? []

            Fact {
                required property string modelData
                required property int index

                label: index === 0 ? I18n.trFor("shelf", "Log") : ""
                value: modelData
                mono: true
            }
        }
    }

    // One line of facts: a small word, then its value
    component Fact: Row {
        property string label
        property string value
        property bool mono: false

        width: card.width
        visible: value !== ""
        spacing: Theme.spacingS

        StyledText {
            width: card.labelWidth
            text: parent.label
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        StyledText {
            width: parent.width - parent.children[0].width - parent.spacing
            text: parent.value
            // A command or a log line may hold no space to break at
            wrapMode: parent.mono ? Text.WrapAnywhere : Text.Wrap
            isMonospace: parent.mono
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }
    }
}
