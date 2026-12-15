import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Details.js" as Details

// The pane's action card: the last action on the current shelf item, or on the item it made.
// One rounded surface, every row on one left edge. Its head: a round badge that says how it
// stands (tinted while it runs, a ring when it runs blind; filled once it ended: a check, a
// cross, a mark; grey after the user's own Cancel), the action and its choice in small above
// what happened (how far and how long still, the outcome, or what went wrong in plain words).
// An outcome that says it all ("Verified", "Converted to WebP") stands alone, the share a file
// lost or gained in a pill at its end.
// Under it: DMS's wavy bar while it runs, a checksum's hash in a well with its copy, then every
// figure on one grid, one column of words for the whole card: the pane's own (the size), the
// drive written to, an ISO's label, what changed in the file. Its foot: what to do next on the
// left, the tool and its time, the fold of the Details on the right, always with its word; where
// the buttons leave it no room, the fold takes a line of its own under them. The Details, closed
// at first: the commands and the last stderr lines in wells, broken between arguments, which
// scroll past the room the pane has. The record comes from the daemon's map (core/Details.js),
// in memory only.
// A "Flash to USB" names its drive and speed and can be cancelled while it runs; once written
// it offers Verify, and Flash again after a failure, a cancel or a stick found different. A
// stick found the same has nothing left to do: reading it again waits in the hash's well.
// In a short pane (tight) the card keeps to its head, its hash, one line for the drive and its
// foot, its buttons without their icons, so the preview above keeps a place: the rest waits
// under Details, and the drive too after a failure or under two lines of foot.
Item {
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
    // A checksum compared with another: the one outcome said loud
    readonly property bool judged: checksum && rec.verdict !== ""
    // The user's own Cancel is no failure: said in grey, not in red
    readonly property bool stopped: rec !== null && !running && rec.cancelled === true
    readonly property bool failed: rec !== null && !running && !stopped && (!rec.ok || rec.verdict === "different")
    readonly property color tone: running ? card.face.accent : stopped ? Theme.surfaceVariantText : failed ? Theme.error : Theme.success
    // A short pane (the face's smaller sizes): one line for the drive, the other figures under
    // Details, so the preview above keeps a place
    property bool tight: false
    // The pane's figures of this item, [value, word] each (ui/Pane.qml): on the card's grid
    // while the card shows, so every figure starts on one line
    property var stats: []
    // The height the pane can give the whole card: the Details scroll past it
    property real room: Infinity
    readonly property real pad: Theme.spacingM
    readonly property real badge: Theme.buttonHeightS - Theme.spacingXS
    // What `file` and the volume descriptor tell of an ISO image
    readonly property var isoFacts: rec?.iso ? [[I18n.trFor("shelf", "Volume label"), rec.iso.label], [I18n.trFor("shelf", "Created"), rec.iso.date], [I18n.trFor("shelf", "Bootable"), rec.iso.bootable ? I18n.trFor("shelf", "Yes") : I18n.trFor("shelf", "No")]].filter(f => f[1] !== "") : []
    // Before and after, only what is known
    readonly property var changeFacts: rec && rec.ok && !running ? Details.changes(rec.before, rec.after) : []
    // The pane's figures the card's own lines do not tell already (a converted file's size),
    // their word with a capital as the grid's other words
    readonly property var figures: stats.filter(s => !changeFacts.some(c => c[0].toLowerCase() === s[1].toLowerCase())).map(s => {
        const word = I18n.trFor("shelf", s[1]);
        return [word.charAt(0).toUpperCase() + word.slice(1), s[0]];
    })
    // What comes next on a USB drive. Flash again: after a write that failed or was cancelled,
    // or a stick found different. Verify: once written, and again after any Verify.
    readonly property bool redo: usb && !running && (rec.choiceId === "flash" ? !rec.ok : rec.ok && rec.verdict === "different")
    readonly property bool check: usb && !running && (rec.choiceId === "verify" || rec.ok) && !same
    // A stick found the same: nothing to do next, Verify again in the hash's well
    readonly property bool same: usb && judged && rec.verdict !== "different"
    // An outcome in words of its own needs no action named above it; "Done" does
    readonly property bool plain: rec !== null && !running && rec.ok && Details.said(rec)[0] !== "Done"
    // How much smaller or larger the file came out: said once, at the head's end
    readonly property string gain: changeFacts.find(c => c[3] !== "")?.[3] ?? ""
    // The drive as its name, then its size and device: [name, the rest]; whole in the name when
    // the record does not tell them apart
    readonly property var drive: {
        const whole = usb ? rec.flash.drive ?? "" : "";
        const name = usb ? rec.flash.name ?? "" : "";
        return name !== "" && whole.startsWith(name + " · ") ? [name, whole.slice(name.length + 3)] : [parts(whole), ""];
    }
    // One column of words for every line of facts of the card, the Details' too: as wide as the
    // longest shown, and never narrower than a drive's own words, so the grid keeps its place
    // from a write to its Verify
    readonly property real keys: Math.min(sheet.width * 0.5, Math.max(widest(vocabulary.children), widest(facts.children), widest(detailFacts.children)))
    // A short pane with a failure to tell or two lines of foot: the drive waits under Details
    readonly property bool spare: tight && !running && (foot.split || !rec?.ok)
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

    // The longest word of a column of facts
    function widest(lines) {
        let most = 0;
        for (let i = 0; i < lines.length; i++)
            most = Math.max(most, lines[i].natural ?? 0);
        return most;
    }

    // A value and its unit stay on one line: no-break spaces
    function whole(words) {
        return words.replace(/ /g, "\u00a0");
    }

    // A path never breaks after one of its slashes: a word joiner
    function path(words) {
        return words.replace(/\//g, "/\u2060");
    }

    // "SanDisk Ultra · 29 GiB · /dev/sda" never breaks inside its size, inside its path or
    // before a dot, which ends a line and never starts one; a long name may still wrap
    function parts(line) {
        return line.split(" · ").map((part, i) => i === 0 ? part : path(whole(part))).join("\u00a0· ");
    }

    // A command or a log line breaks at its spaces, then after a slash, an equals sign or a
    // comma (a zero-width space), and inside a word only when nothing else is left
    function breakable(line) {
        return line.replace(/([\/=,])(?=\S)/g, "$1\u200b");
    }

    // Flash again: the drives listed anew in the pane (ui/FlashPicker.qml), nothing written yet
    function reflash() {
        const at = card.face.daemon.store.indexOf(card.face.it.id);
        if (at >= 0)
            card.face.daemon.flashPick(at);
    }

    visible: rec !== null
    implicitHeight: sheet.implicitHeight + pad * 2
    height: implicitHeight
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

    Item {
        id: vocabulary

        visible: false

        Repeater {
            model: [I18n.trFor("shelf", "Size"), I18n.trFor("shelf", "Drive"), I18n.trFor("shelf", "Speed")]

            StyledText {
                required property string modelData
                readonly property real natural: Math.ceil(implicitWidth) + 1

                text: modelData
                wrapMode: Text.NoWrap
                font.pixelSize: Theme.fontSizeSmall
            }
        }
    }

    Rectangle {
        id: surface

        objectName: "cardSurface"
        anchors.fill: parent
        // The panel surface's own corner (ShelfFace.bend), so the card nests in it
        radius: card.face.bend ?? Theme.cornerRadiusL
        color: Theme.surfaceContainerHighest
    }

    Column {
        id: sheet

        x: card.pad
        y: card.pad
        width: card.width - card.pad * 2
        spacing: Theme.spacingS

        Row {
            id: head

            width: parent.width
            spacing: Theme.spacingS

            // How it stands, at a glance: tinted while it runs or after a Cancel, filled for
            // every outcome, good or bad
            Rectangle {
                objectName: "cardBadge"
                // Beside a few lines, at their middle; beside a long failure, at its first lines
                y: words.height > height + Theme.spacingM ? 0 : (head.height - height) / 2
                width: card.badge
                height: width
                radius: width / 2
                color: card.running || card.stopped ? Theme.withAlpha(card.tone, 0.16) : card.tone

                // DMS's look for a share it cannot tell
                WavyRing {
                    id: spin

                    objectName: "cardSpin"
                    anchors.centerIn: parent
                    visible: card.running && card.progress < 0
                    width: Theme.iconSizeMedium
                    height: width
                    indeterminate: true
                    color: card.face.accent
                }

                DIcon {
                    objectName: "cardVerdict"
                    anchors.centerIn: parent
                    visible: !spin.visible && !system.visible
                    name: card.running ? (card.usb ? "usb" : "hourglass_top") : card.stopped ? "block" : card.failed ? (card.judged ? "close" : "priority_high") : "check"
                    size: Theme.iconSizeMedium
                    color: card.running || card.stopped ? card.tone : Theme.surface
                }

                // A flash or a verify running: the logo of the system being written, when the
                // icon theme has one, in the drive's place
                OsLogo {
                    id: system

                    objectName: "cardOs"
                    anchors.centerIn: parent
                    visible: drawn && !spin.visible
                    os: card.running && card.usb ? card.face.daemon.os?.of(card.face.it?.path ?? "") ?? "" : ""
                    size: Theme.iconSizeMedium
                    color: card.tone
                }
            }

            Column {
                id: words

                // Nothing to say under the action yet: it stands alone, as the line that counts
                readonly property bool alone: card.running && card.progress < 0

                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - card.badge - parent.spacing - (dismiss.visible ? dismiss.width + parent.spacing : 0)

                Item {
                    width: parent.width
                    height: title.height
                    visible: !card.plain

                    StyledText {
                        id: title

                        objectName: "cardTitle"
                        width: parent.width - (pace.visible ? pace.width + Theme.spacingS : 0)
                        elide: Text.ElideRight
                        // Alone, it may take the second line the outcome would
                        wrapMode: Text.Wrap
                        maximumLineCount: words.alone ? 2 : 1
                        text: card.rec ? card.heading(card.rec) : ""
                        font.pixelSize: words.alone ? Theme.fontSizeMedium : Theme.fontSizeSmall
                        font.weight: words.alone ? Theme.fontWeightMedium : Theme.fontWeight
                        color: words.alone ? Theme.surfaceText : Theme.surfaceVariantText
                    }

                    // A short pane has no line for the speed: it rides here, whole, at the
                    // head's right end
                    StyledText {
                        id: pace

                        objectName: "cardPace"
                        anchors.right: parent.right
                        anchors.baseline: title.baseline
                        visible: text !== ""
                        wrapMode: Text.NoWrap
                        text: card.tight && card.running && card.usb ? card.rec.flash.speed : ""
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }

                // Running with a known share: how much, how long still
                StyledText {
                    objectName: "cardProgress"
                    width: parent.width
                    visible: card.running && card.progress >= 0
                    wrapMode: Text.Wrap
                    text: !visible ? "" : Math.round(card.progress * 100) + " %" + (card.remaining < 0 ? "" : " · " + I18n.trFor("shelf", "%1 left").arg(Details.took(card.remaining * 1000)))
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }

                // Done: the outcome, a checksum's verdict large and in its colour
                Item {
                    width: parent.width
                    height: outcome.height
                    visible: card.rec !== null && !card.running && card.rec.ok

                    StyledText {
                        id: outcome

                        objectName: "cardDone"
                        width: parent.width - (share.visible ? share.width + Theme.spacingS : 0)
                        wrapMode: Text.Wrap
                        // A long drive name is whole in the facts below
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: card.rec && card.rec.ok ? card.said(card.rec) : ""
                        font.pixelSize: card.judged ? Theme.fontSizeLarge : Theme.fontSizeMedium
                        // A long verdict shrinks to the other outcomes' size before it wraps
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Theme.fontSizeMedium
                        font.weight: card.judged ? Theme.fontWeightBold : Theme.fontWeightMedium
                        color: card.judged ? card.tone : Theme.surfaceText
                    }

                    // "−75 %": what the action won, in green; a file that grew, in grey
                    Rectangle {
                        id: share

                        readonly property color ink: card.gain.startsWith("−") ? Theme.success : Theme.surfaceVariantText

                        objectName: "cardGain"
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: card.gain !== ""
                        width: won.implicitWidth + Theme.spacingS * 2
                        height: won.implicitHeight + Theme.spacingXS
                        radius: height / 2
                        color: Theme.withAlpha(ink, 0.16)

                        StyledText {
                            id: won

                            anchors.centerIn: parent
                            wrapMode: Text.NoWrap
                            text: card.whole(card.gain)
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Theme.fontWeightMedium
                            color: share.ink
                        }
                    }
                }

                // A failure in plain words, six lines at most: cut, it is whole under
                // Details, where the tool's own lines wait too
                StyledText {
                    id: wrong

                    objectName: "cardError"
                    width: parent.width
                    visible: card.rec !== null && !card.running && !card.rec.ok
                    wrapMode: Text.Wrap
                    maximumLineCount: 6
                    elide: Text.ElideRight
                    text: visible ? card.path(card.rec.error) : ""
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: card.stopped ? Theme.surfaceText : Theme.error
                }
            }

            // Done with it: the card goes until the next action on this item
            DActionButton {
                id: dismiss

                objectName: "cardDismiss"
                anchors.top: parent.top
                visible: !card.running
                buttonSize: Theme.buttonHeightXS
                iconSize: Theme.iconSizeSmall
                iconName: "close"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Dismiss")
                onClicked: card.face.daemon.forget(card.face.it.id)
            }
        }

        // Running with a known share: DMS's wavy bar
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

        // The hash in a well, as much of both ends as the width shows, and its copy through
        // DMS's clipboard
        Rectangle {
            width: parent.width
            height: Theme.buttonHeightXS
            visible: card.checksum
            radius: height / 2
            color: Theme.surfaceContainer

            StyledText {
                objectName: "cardHash"
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.right: reread.visible ? reread.left : copy.left
                anchors.verticalCenter: parent.verticalCenter
                text: card.checksum ? card.rec.hash : ""
                wrapMode: Text.NoWrap
                maximumLineCount: 1
                elide: Text.ElideMiddle
                isMonospace: true
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }

            // A stick found the same may be read again: no button asks for it, this does
            DActionButton {
                id: reread

                objectName: "cardReread"
                anchors.right: copy.left
                anchors.verticalCenter: parent.verticalCenter
                visible: card.same
                buttonSize: parent.height
                iconSize: Theme.iconSizeSmall
                iconName: "refresh"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Verify again")
                onClicked: card.face.daemon.flashVerify(card.face.it.id)
            }

            DActionButton {
                id: copy

                objectName: "cardCopy"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: parent.height
                iconSize: Theme.iconSizeSmall
                iconName: "content_copy"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Copy")
                onClicked: card.face.daemon.copyHash(card.face.it.id)
            }
        }

        Column {
            id: facts

            width: parent.width
            // From what it holds, not from its height: a hidden column's lines are hidden too
            visible: card.usb && !card.spare || card.changeFacts.length > 0 || !card.tight && (card.figures.length > 0 || card.isoFacts.length > 0)
            spacing: Theme.spacingXS

            // The pane's figures first: the size
            Repeater {
                model: card.tight ? [] : card.figures

                Fact {
                    required property var modelData

                    label: modelData[0]
                    value: modelData[1]
                }
            }

            // The drive written to, and how fast while it runs: its name, then its size and
            // device, dimmer, beside it or on the next line. In a short pane, one line: its name
            // and its device, which stays in sight when the name is cut (whole under Details)
            Fact {
                objectName: "cardDrive"
                label: I18n.trFor("shelf", "Drive")
                value: card.usb ? card.rec?.flash?.drive ?? "" : ""
                text: card.drive[0]
                tail: card.tight && card.drive[1] !== "" && card.rec?.flash?.path ? card.rec.flash.path : card.drive[1]
                oneLine: card.tight
                visible: value !== "" && !card.spare
            }

            Fact {
                objectName: "cardSpeed"
                label: I18n.trFor("shelf", "Speed")
                value: card.usb && card.running && !card.tight ? card.rec.flash.speed : ""
            }

            Repeater {
                model: card.tight ? [] : card.isoFacts

                Fact {
                    required property var modelData

                    label: modelData[0]
                    value: modelData[1]
                }
            }

            Repeater {
                model: card.changeFacts

                Fact {
                    required property var modelData

                    label: I18n.trFor("shelf", modelData[0])
                    // The share it changed by is at the head's end
                    value: modelData[1] !== "" && modelData[2] !== "" ? modelData[1] + "  →  " + modelData[2] : modelData[1] || modelData[2]
                    // "2 MiB  →  512 KiB" breaks around its arrow
                    text: value.split("  ").map(card.whole).join("  ")
                }
            }
        }

        // The card's foot. On the left, what to do next on a USB drive, the first filled: Cancel
        // while it is written or read; Verify once written; Flash again after a failure, a
        // cancel or a stick found different. Then the tool and the time it took, and on the
        // right the fold of the Details, the same in every state. Buttons that leave the fold
        // no room keep the line to themselves, and the fold goes under them with the tool; a
        // line too short for their icons, or a short pane, drops them all, and wraps before it
        // cuts a word.
        Item {
            id: foot

            readonly property var deeds: [cancel, again, verify].filter(b => b.visible)
            // What DMS's button adds around its label, and its icon
            readonly property real chrome: Theme.spacingM * 2
            readonly property real glyph: Theme.iconSizeMedium + Theme.spacingXS
            readonly property real bare: deeds.reduce((sum, b) => sum + b.asks + chrome, 0) + Theme.spacingS * Math.max(0, deeds.length - 1)
            readonly property real full: bare + glyph * deeds.length
            // A short pane is a narrow one: its buttons go bare, all of them, in every state
            readonly property bool icons: !card.tight && full <= width
            readonly property bool split: deeds.length > 0 && (icons ? full : bare) + Theme.spacingS + fold.width > width

            objectName: "cardFoot"
            width: parent.width
            height: split ? row.height + Theme.spacingS + Theme.buttonHeightXS : Theme.buttonHeightXS

            Measure {
                id: cancelAsks

                text: I18n.trFor("shelf", "Cancel")
            }
            Measure {
                id: againAsks

                text: I18n.trFor("shelf", "Flash again")
            }
            Measure {
                id: verifyAsks

                // After a Verify that could not end, the same again
                text: card.rec?.choiceId === "verify" && !card.rec.ok ? I18n.trFor("shelf", "Retry") : I18n.trFor("shelf", "Verify")
            }

            Flow {
                id: row

                objectName: "cardDeeds"
                width: parent.width
                spacing: Theme.spacingS

                DButton {
                    id: cancel

                    readonly property real asks: cancelAsks.implicitWidth

                    objectName: "cardCancel"
                    visible: card.usb && card.running
                    buttonHeight: Theme.buttonHeightXS
                    maximumWidth: foot.width
                    variant: "outlined"
                    iconName: foot.icons ? "close" : ""
                    text: cancelAsks.text
                    tooltipText: card.rec?.choiceId === "flash" ? I18n.trFor("shelf", "The stick is unusable until it is flashed again.") : null
                    onClicked: card.face.daemon.flashCancel(card.face.it.id)
                }

                DButton {
                    id: again

                    readonly property real asks: againAsks.implicitWidth

                    objectName: "cardAgain"
                    visible: card.redo
                    buttonHeight: Theme.buttonHeightXS
                    maximumWidth: foot.width
                    iconName: foot.icons ? "usb" : ""
                    text: againAsks.text
                    tooltipText: I18n.trFor("shelf", "Choose the drive and write the image again")
                    onClicked: card.reflash()
                }

                DButton {
                    id: verify

                    readonly property real asks: verifyAsks.implicitWidth

                    objectName: "cardVerify"
                    visible: card.check
                    buttonHeight: Theme.buttonHeightXS
                    maximumWidth: foot.width
                    // The next thing to do after a write, or after a Verify that could not end
                    variant: card.redo ? "outlined" : "filled"
                    iconName: !foot.icons ? "" : card.rec?.choiceId === "verify" && !card.rec.ok ? "refresh" : "verified"
                    text: verifyAsks.text
                    tooltipText: I18n.trFor("shelf", "Read the stick back and compare it with the image")
                    onClicked: card.face.daemon.flashVerify(card.face.it.id)
                }
            }

            // Beside the fold where no button shares its line, and only whole: else it is the
            // Details' first line
            StyledText {
                id: tool

                readonly property bool whole: text !== "" && (foot.split || foot.deeds.length === 0) && Math.ceil(implicitWidth) <= width

                objectName: "cardTool"
                anchors.left: parent.left
                anchors.right: fold.left
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: fold.verticalCenter
                visible: whole
                wrapMode: Text.NoWrap
                text: !card.rec ? "" : [card.rec.tool, card.rec.ended > 0 ? Details.took(card.rec.ended - card.rec.started) : ""].filter(s => s !== "").join(" · ")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            DButton {
                id: fold

                objectName: "cardFold"
                anchors.right: parent.right
                // Its label ends on the card's right edge, as the hash's copy does
                anchors.rightMargin: -Theme.spacingXS
                anchors.bottom: parent.bottom
                buttonHeight: Theme.buttonHeightXS
                variant: "text"
                textColor: Theme.surfaceVariantText
                iconName: card.open ? "expand_less" : "expand_more"
                text: I18n.trFor("shelf", "Details")
                onClicked: card.open = !card.open
            }
        }

        Column {
            id: more

            objectName: "cardDetails"
            width: parent.width
            visible: card.open
            spacing: Theme.spacingS

            Rectangle {
                width: parent.width
                height: Theme.dividerWidth
                color: Theme.withAlpha(Theme.outline, 0.2)
            }

            // As tall as its lines, up to what the pane has left: a long log scrolls in place,
            // under DMS's own scrollbar, and never pushes the card over the pane's buttons
            Item {
                id: reel

                width: parent.width
                height: scroll.height

                DFlickable {
                    id: scroll

                    fadeEdges: false
                    width: parent.width
                    height: Math.min(told.implicitHeight, Math.max(Theme.buttonHeightS * 3, card.room - card.pad * 2 - more.y - parent.y))
                    contentHeight: told.implicitHeight
                    clip: true

                    Column {
                        id: told

                        width: scroll.width
                        spacing: Theme.spacingS

                        // The tool and its time, where the foot had no line to say them
                        StyledText {
                            objectName: "cardToolMore"
                            width: parent.width
                            visible: !tool.whole && text !== ""
                            wrapMode: Text.Wrap
                            text: tool.text
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }

                        Column {
                            id: detailFacts

                            width: parent.width
                            // From what it holds: an empty column would still ask for its gap
                            visible: card.widest(children) > 0
                            spacing: Theme.spacingXS

                            // What went wrong, whole, when the head had to cut it
                            Fact {
                                value: wrong.visible && wrong.truncated ? card.rec.error : ""
                                text: card.path(value)
                            }

                            // What a short pane keeps off the card
                            Repeater {
                                model: card.tight ? card.figures : []

                                Fact {
                                    required property var modelData

                                    label: modelData[0]
                                    value: modelData[1]
                                }
                            }

                            Fact {
                                label: I18n.trFor("shelf", "Drive")
                                value: card.usb && card.tight ? card.rec.flash.drive : ""
                                text: card.drive[0]
                                tail: card.drive[1]
                            }

                            Repeater {
                                model: card.tight ? card.isoFacts : []

                                Fact {
                                    required property var modelData

                                    label: modelData[0]
                                    value: modelData[1]
                                }
                            }

                        }

                        // Each command as the list of its arguments, as it was run: no shell between
                        Well {
                            label: I18n.trFor("shelf", "Command")
                            lines: (card.rec?.commands ?? []).map(c => "[" + c.map(a => JSON.stringify(String(a))).join(", ") + "]")
                        }

                        Well {
                            label: I18n.trFor("shelf", "Log")
                            lines: card.rec?.log ?? []
                        }
                    }
                }
            }
        }
    }

    // A button's label measured apart, as DMS's button writes it: what the foot's row would ask
    component Measure: StyledText {
        visible: false
        wrapMode: Text.NoWrap
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
    }

    // What was run or printed, as written: a small word over a well of fixed-width lines, each
    // on the card's whole width and broken between its words
    component Well: Column {
        id: well

        property string label
        property var lines: []

        width: parent.width
        visible: lines.length > 0
        spacing: Theme.spacingXS

        StyledText {
            text: well.label
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        Rectangle {
            width: parent.width
            height: typed.implicitHeight + Theme.spacingS * 2
            radius: Theme.cornerRadiusS
            color: Theme.surfaceContainer

            Column {
                id: typed

                x: Theme.spacingS
                y: Theme.spacingS
                width: parent.width - Theme.spacingS * 2
                spacing: Theme.spacingXS

                Repeater {
                    model: well.lines

                    StyledText {
                        required property string modelData
                        required property int index
                        // As a line of facts tells it: the well's word once, then each line
                        readonly property string label: index === 0 ? well.label : ""
                        readonly property string value: modelData

                        width: parent.width
                        text: card.breakable(modelData)
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        elide: Text.ElideNone
                        isMonospace: true
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                    }
                }
            }
        }
    }

    // One line of facts: a small word in the card's one column, then its value
    component Fact: Row {
        id: fact

        property string label
        property string value
        // What is drawn for the value, when it is not the value as it is
        property string text: value
        // What follows it, dimmer: beside it where both fit, else on the next line
        property string tail: ""
        // Kept to one line: the text cut at its end before its tail, in its middle without one
        property bool oneLine: false
        // The room its word asks for, measured apart: the word's own width follows the column's,
        // which follows this
        readonly property real natural: value !== "" ? Math.ceil(measure.advanceWidth) + 1 : 0
        readonly property real room: Math.max(0, width - card.keys - spacing)
        // Measured apart, as the word: a cut text's own width follows the room it is given
        readonly property real asked: Math.ceil(own.advanceWidth) + 1
        readonly property real trailing: Math.ceil(after.advanceWidth) + 1
        readonly property real dot: Math.ceil(sep.advanceWidth)
        readonly property bool abreast: tail !== "" && (oneLine || asked + dot + trailing <= room)

        width: parent.width
        visible: value !== ""
        spacing: Theme.spacingM

        TextMetrics {
            id: measure

            font: word.font
            text: word.text
        }

        TextMetrics {
            id: own

            font: main.font
            text: fact.text
        }

        TextMetrics {
            id: after

            font: rest.font
            text: fact.tail
        }

        TextMetrics {
            id: sep

            font: rest.font
            text: " · "
        }

        StyledText {
            id: word

            width: card.keys
            text: fact.label
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        Flow {
            width: fact.room

            StyledText {
                id: main

                width: fact.abreast ? Math.min(fact.asked, parent.width - rest.width) : parent.width
                text: fact.text
                wrapMode: fact.oneLine ? Text.NoWrap : Text.Wrap
                maximumLineCount: fact.oneLine ? 1 : fact.tail !== "" ? 2 : 100
                elide: fact.oneLine && fact.tail === "" ? Text.ElideMiddle : Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceText
            }

            StyledText {
                id: rest

                width: Math.min(fact.trailing + (fact.abreast ? fact.dot : 0), parent.width)
                visible: fact.tail !== ""
                // The dot only beside the text: a line never starts with one
                text: (fact.abreast ? " · " : "") + fact.tail
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
