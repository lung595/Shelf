import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell
import "../core/Parse.js" as Parse

// A USB drive just plugged, as the Island shows it: the Island opens a little on this card
// (ShelfDaemon.qml showUsb lends it the power menu's sheet, the one that takes its size from
// its content). The drive's label, its make and size, how it stands (unknown, trusted, not
// supported, mounted) and what a click does: Mount read-only, Trust and mount, Ignore; once
// mounted the same card turns to Open and Eject. A drive on USB also has "Format…", last and
// quiet, which opens the format sheet (and its confirmation). The label and the make come from the stick:
// plain text, never markup. Its parts come in one after the other once the sheet opens; the
// daemon folds the Island after a rest, and Escape does at once.
// A new file's card (ui/NewCard.qml) is this one with other words: what differs is a property here.
FocusScope {
    id: card

    required property var daemon
    // The Island's controller; none in a preview or a test
    property var controller: null

    // The drive shown: the daemon's, kept while the sheet folds (the daemon's is gone by then)
    property var drive: null
    property var live: daemon.usbCard
    property var says: drive ? daemon.usbState(drive) : null
    property var choices: drive ? daemon.usbCardChoices(drive) : []
    // Its two lines, its glyph, and a picture to show in its place ("" for none)
    property string title: drive?.name ?? ""
    property string detail: drive ? drive.make + " · " + Parse.size(drive.size) : ""
    property string glyph: "usb"
    property string picture: ""
    // A click on a button
    property var act: id => daemon.usbAct(id, drive)
    // A cross in its corner, which acts as "dismiss"
    property bool closable: false
    // The card takes the keys once its sheet opens (Escape closes it)
    property bool keyed: true
    readonly property bool mounted: says?.kind === "mounted"
    // The buttons on screen: the choices, a moment late when they change (swap)
    property var shown: []
    readonly property string choiceKey: choices.map(c => c.id + c.words).join("|")
    // The button whose mount is running
    property string picked: ""
    // The sheet opened: the parts come in
    property bool on: false

    readonly property real pad: Theme.spacingXL
    readonly property real badge: Theme.buttonHeightM
    // What the Island's sheet is asked to be: as wide as its longest line, the buttons' most
    // often (the Island keeps it within the screen)
    // shortcut: the buttons stay on one line, cut where the Island is narrower than they are; wrap them when a screen that narrow shows up
    readonly property real wantWidth: Math.max(340, Math.max(badge + head.spacing + words.natural, actions.implicitWidth) + pad * 2)
    readonly property real wantHeight: pad * 2 + badge + Theme.spacingL + Theme.buttonHeightS

    function focusFace() {
        // The card, never a button: a key already on its way mounts nothing
        card.forceActiveFocus();
        return true;
    }

    function report() {
        controller?.setPowerMenuContentWidth(wantWidth);
        controller?.setDestinationContentHeight("powermenu", wantHeight);
    }

    implicitWidth: wantWidth
    implicitHeight: wantHeight
    clip: true
    Accessible.role: Accessible.AlertMessage
    Accessible.name: title + ", " + (says?.words ?? "")
    Keys.onEscapePressed: daemon.hideUsb()

    onLiveChanged: if (live)
        drive = live
    onWantWidthChanged: report()
    onWantHeightChanged: report()
    onChoiceKeyChanged: on && shown.length > 0 ? swap.restart() : shown = choices
    Component.onCompleted: {
        drive = live;
        report();
        controller?.markVisualsReady("powermenu");
        // No Island (a preview), or its sheet is open already
        if (!controller || controller.expanded && controller.activeActivity === "powermenu")
            on = true;
    }
    Component.onDestruction: controller?.setVisualsReady("powermenu", false)

    Connections {
        target: card.controller

        function onSessionStarted(activityId) {
            if (activityId !== "powermenu")
                return;
            card.on = true;
            if (card.keyed)
                card.focusFace();
        }
    }

    // One part of the card coming in: it fades in and rises into place, `order` beats after
    // the sheet opened. The part starts at opacity 0 and wears `shift` as its transform.
    component Rise: SequentialAnimation {
        id: rise

        required property Item item
        property bool go: false
        property int order: 0
        readonly property Translate shift: Translate {
            y: Theme.spacingM
        }

        running: go

        PauseAnimation {
            duration: rise.order * Theme.expressiveDurations.expressiveFastEffects / 3
        }
        ParallelAnimation {
            Motion.Effect {
                target: rise.item
                property: "opacity"
                to: 1
            }
            Motion.Spatial {
                target: rise.shift
                property: "y"
                to: 0
            }
        }
    }

    // The choices change (mounted: Open and Eject): the old buttons fade out, the new come in
    SequentialAnimation {
        id: swap

        Motion.Effect {
            target: actions
            property: "opacity"
            to: 0
        }
        ScriptAction {
            script: {
                card.shown = card.choices;
                actions.opacity = 1;
            }
        }
    }

    Row {
        id: head

        x: card.pad
        y: card.pad
        width: card.width - card.pad * 2
        spacing: Theme.spacingL

        // The drive: a cookie that turns into a clover, in the primary colour, once mounted
        Item {
            id: mark

            width: card.badge
            height: card.badge
            opacity: 0
            scale: 0.6
            transform: markRise.shift

            Rise {
                id: markRise

                item: mark
                go: card.on
            }
            Motion.Spatial {
                target: mark
                property: "scale"
                to: 1
                running: card.on
            }

            Shell.MorphShape {
                objectName: "usbShape"
                anchors.fill: parent
                visible: thumb.status !== Image.Ready
                fromShape: "cookie9"
                toShape: "clover4"
                progress: card.mounted ? 1 : 0
                rotation: card.mounted ? 90 : 0
                color: card.says?.kind === "unsupported" ? Theme.errorContainer : card.says?.kind === "unknown" ? Theme.secondaryContainer : Theme.primary

                Behavior on progress {
                    Motion.Spatial {}
                }
                Behavior on rotation {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }
            }

            DIcon {
                anchors.centerIn: parent
                name: card.glyph
                visible: thumb.status !== Image.Ready
                size: Theme.iconSize
                color: card.says?.kind === "unsupported" ? Theme.onErrorContainer : card.says?.kind === "unknown" ? Theme.onSecondaryContainer : Theme.primaryText

                Behavior on color {
                    Motion.Tint {}
                }
            }

            // A picture just made, in the badge's place once it is read
            Image {
                id: thumb

                objectName: "usbPicture"
                anchors.fill: parent
                visible: status === Image.Ready
                source: card.picture
                sourceSize: Qt.size(card.badge * 2, card.badge * 2)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        Column {
            id: words

            readonly property real room: head.width - card.badge - head.spacing - (card.closable ? cross.width : 0)
            // What its lines would take uncut: the sheet is asked for that much
            readonly property real natural: Math.max(name.implicitWidth, make.implicitWidth, Theme.iconSizeSmall + stand.spacing + standing.implicitWidth) + (card.closable ? cross.width : 0)

            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS
            opacity: 0
            transform: wordsRise.shift

            Rise {
                id: wordsRise

                item: words
                go: card.on
                order: 1
            }

            StyledText {
                id: name

                objectName: "usbName"
                width: Math.min(implicitWidth, words.room)
                text: card.title
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Theme.fontWeightMedium
            }

            StyledText {
                id: make

                objectName: "usbMake"
                width: Math.min(implicitWidth, words.room)
                text: card.detail
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                color: Theme.surfaceVariantText
                font.pixelSize: Theme.fontSizeSmall
            }

            Row {
                id: stand

                property color tone: card.says?.kind === "unsupported" ? Theme.error : card.says?.kind === "unknown" ? Theme.surfaceVariantText : Theme.primary

                spacing: Theme.spacingXS

                Behavior on tone {
                    Motion.Tint {}
                }

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: card.says?.icon ?? ""
                    size: Theme.iconSizeSmall
                    color: stand.tone
                }

                StyledText {
                    id: standing

                    objectName: "usbState"
                    width: Math.min(implicitWidth, words.room - Theme.iconSizeSmall - stand.spacing)
                    text: card.says?.words ?? ""
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    color: stand.tone
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                }
            }
        }
    }

    Row {
        id: actions

        x: card.pad
        y: card.height - card.pad - Theme.buttonHeightS
        spacing: Theme.spacingS

        Repeater {
            model: card.shown

            DButton {
                id: button

                required property var modelData
                required property int index

                objectName: "usb-" + modelData.id
                text: modelData.words
                iconName: modelData.icon
                // The first is the one most wanted; Ignore stays quiet beside a Mount, Format… always
                variant: modelData.id === "format" ? "text" : modelData.id === "ignore" ? (index === 0 ? "tonal" : "text") : index === 0 ? "filled" : "tonal"
                busy: card.daemon.usbBusy && card.picked === modelData.id
                enabled: busy || !card.daemon.usbBusy
                opacity: 0
                transform: buttonRise.shift
                onClicked: {
                    card.picked = modelData.id;
                    card.act(modelData.id);
                }

                Rise {
                    id: buttonRise

                    item: button
                    go: card.on
                    order: 2 + button.index
                }
            }
        }
    }

    DActionButton {
        id: cross

        objectName: "card-dismiss"
        x: card.width - width - Theme.spacingS
        y: Theme.spacingS
        visible: card.closable
        buttonSize: Theme.buttonHeightS - Theme.spacingXS
        iconSize: Theme.iconSize - 6
        iconName: "close"
        iconColor: Theme.surfaceVariantText
        tooltipText: I18n.trFor("shelf", "Dismiss")
        onClicked: card.act("dismiss")
    }
}
