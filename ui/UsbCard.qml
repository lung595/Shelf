import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets as Shell
import "../core/Files.js" as Files
import "../core/Parse.js" as Parse

// A USB drive just plugged, as the Island shows it: the Island opens a little on this card
// (ShelfDaemon.qml showUsb lends it the power menu's sheet, the one that takes its size from
// its content). The drive's label, its make and size, how it stands (unknown, trusted, not
// supported, mounted) and what a click does: Mount read-only, Trust and mount, Ignore; once
// mounted the same card turns to Open and Eject. A drive on USB also has "Format…", last and
// quiet, which opens the format sheet (and its confirmation). The buttons are one connected
// group as wide as the card (ui/ActionGroup.qml), so nothing is left empty beside them under a
// long label. The label and the make come from the stick:
// plain text, never markup. Its parts come in one after the other once the sheet opens; the
// daemon folds the Island after a rest, and Escape does at once.
// A new file's card (ui/NewCard.qml) is this one with other words: what differs is a property
// here. It also turns on what only a file has: its name renamed in place, its badge dragged
// into another app, and a notice in the buttons' place ("Moved to Trash", with Undo).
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
    // A click on the name, or rename(), turns it into a field (a new file's card)
    property bool editable: false
    property bool renaming: false
    // Why the typed name cannot be, said in the detail's place; "" while it can
    property string trouble: ""
    // The typed name's trouble at once, "" for none; and Enter: done(trouble) once tried
    property var check: text => ""
    property var apply: (text, done) => done("")
    // The rename asked for is running on the disk
    property bool applying: false
    // The card was clicked, so it has the keys from then on (F2, Delete, Escape), a rename
    // started so included; never by itself, and no more once another file takes it
    property bool chosen: false
    // The pointer moved over the card and is on it still: it has the keys meanwhile, as if
    // clicked, and gives them back a moment after it leaves. Never for a card that only opened
    // under a pointer at rest: what is being typed in the app under it goes on.
    property bool pointed: false
    // A card's own reason to keep the keys once the pointer left (a new file's open menu)
    property bool kept: false
    // rename() was asked while the sheet still opened: the field opens once it has
    property bool wanted: false
    // A card's own keys, asked first: true once it took the key (a new file's open menu)
    property var keys: event => false
    // The badge can be dragged out, into another app
    property bool carry: false
    // Said in the buttons' place, with its one button: { icon, words, id, button, ms (how long
    // it lasts, drawn draining), paused }; null for none
    property var notice: null
    readonly property bool mounted: says?.kind === "mounted"
    // The buttons on screen: the choices, a moment late when they change (swap)
    property var shown: []
    readonly property string choiceKey: choices.map(c => c.id + c.words).join("|")
    // The button whose mount is running
    property string picked: ""
    // The sheet opened: the parts come in
    property bool on: false
    readonly property bool still: Theme.currentAnimationBaseDuration <= 0 || SettingsData.reduceMotion

    readonly property real pad: Theme.spacingXL
    readonly property real badge: Theme.buttonHeightM
    // The cross: its glyph ends where the buttons do, on the name's line
    readonly property real crossSize: Theme.buttonHeightS - Theme.spacingXS
    readonly property real crossIcon: Theme.iconSize - 6
    readonly property real crossRoom: closable ? crossIcon + Theme.spacingM : 0
    // The widest the buttons may ask the card to be so that they are equal parts; a long name
    // may still ask for more (the Island keeps the sheet within the screen)
    readonly property real most: 560 - pad * 2
    // The narrowest the card is: a new file's is wider, so that one file after another, or
    // another language, does not move its edges
    property real least: 340
    // What the Island's sheet is asked to be: as wide as its longest line, the buttons' most often
    // shortcut: the buttons stay on one line, their words cut where the Island is narrower than they are; wrap them when a screen that narrow shows up
    readonly property real wantWidth: Math.max(least, Math.max(badge + head.gap + words.natural, actions.want(most)) + pad * 2)
    // The name, the detail and the state can be taller than the badge: the taller of the two,
    // so the padding is the same above and below
    readonly property real headHeight: Math.max(badge, words.implicitHeight)
    readonly property real wantHeight: pad + headHeight + Theme.spacingL + Theme.buttonHeightS + pad

    // The badge pressed, dragged away (with its picture, a grab's url), let go without a drag
    signal lifted
    signal carried(url picture)
    signal dropped

    function focusFace() {
        // The card, never a button: a key already on its way mounts nothing
        if (renaming)
            namer.forceActiveFocus();
        else
            card.forceActiveFocus();
        return true;
    }

    function report() {
        controller?.setPowerMenuContentWidth(wantWidth);
        controller?.setDestinationContentHeight("powermenu", wantHeight);
    }

    // The Island's keyboard for a moment (the name's field, the card once clicked or while the
    // pointer is on it): its sheet is open already, so the request only asks for the keys. Given
    // back as soon as it is over, so what is typed goes to the app again. On the way DMS hands
    // its own scope the focus, then calls focusFace() on the card, before the surface gets the
    // keyboard: the card (or its field) is what has the focus once it does.
    function takeKeys() {
        try {
            controller?.requestActivity("powermenu", true, true);
        } catch (e) {} // an internal went missing (a DMS update): the field still shows
    }
    function giveKeys() {
        if (keyed)
            return;
        // (a pointer back now has to take them again)
        grace.stop();
        try {
            if (controller)
                controller.keyboardDismissRequested = false;
        } catch (e) {}
    }
    // The keys go back to the app once nothing holds them: no click, no pointer on the card, no
    // name being typed, nothing of the card's own
    function release() {
        if (!chosen && !pointed && !renaming && !kept)
            giveKeys();
    }
    // The pointer moved over a file's card: it takes the keys, as a click would. Not while the
    // sheet opens or folds, nor while its badge is held for a drag, nor in Do Not Disturb.
    function pointedAt() {
        if (pointed || keyed || !editable || !on || carryArea.pressed || SessionData.doNotDisturb === true)
            return;
        pointed = true;
        grace.stop();
        if (chosen || renaming)
            return;
        // Back before the grace ran out, or its menu just closed: the Island has the keys still,
        // and asking again would flip the keyboard
        if (controller?.keyboardDismissRequested !== true)
            takeKeys();
        card.forceActiveFocus();
    }

    // The name becomes a field, all but its extension selected
    function rename() {
        // (asked as the sheet opens, by a key of the user's: once it is open)
        wanted = editable && !renaming && !on;
        if (!editable || renaming || !on)
            return;
        trouble = "";
        namer.text = title;
        renaming = true;
        settling.restart();
        takeKeys();
        namer.forceActiveFocus();
        namer.select(0, Files.stem(title, false));
    }
    // Enter: a name that cannot be stays in the field with its reason; so does one the disk refused
    function submit() {
        if (applying || !renaming)
            return;
        trouble = check(namer.text);
        if (trouble !== "")
            return;
        applying = true;
        apply(namer.text, said => {
            applying = false;
            trouble = said;
            if (said === "")
                endRename();
            else
                namer.forceActiveFocus();
        });
    }
    // Escape, the keys gone elsewhere, or renamed: the name is a line of text again
    function endRename() {
        if (!renaming)
            return;
        renaming = false;
        trouble = "";
        // (or the hidden field would get the keys back with the card: Delete would be its own)
        namer.focus = false;
        // A card that was clicked, or has the pointer, keeps the keys: Delete or F2 again need
        // no second click
        if (chosen || pointed)
            card.forceActiveFocus();
        else
            release();
    }

    implicitWidth: wantWidth
    implicitHeight: wantHeight
    clip: true
    Accessible.role: Accessible.AlertMessage
    Accessible.name: title + ", " + (says?.words ?? "")
    // (Qt gives Escape to this handler alone, never to the one under it)
    Keys.onEscapePressed: event => {
        if (!keys(event))
            daemon.hideUsb();
    }
    // Only once the card was clicked, or while the pointer is on it: it never has the keys otherwise
    Keys.onPressed: event => {
        if (keys(event))
            return event.accepted = true;
        if (!chosen && !pointed || renaming)
            return;
        if (event.key === Qt.Key_F2)
            rename();
        else if (event.key === Qt.Key_Delete && !notice && choices.some(c => c.id === "trash"))
            act("trash");
        else
            return;
        event.accepted = true;
    }

    // Another file took the card (never its own rename, which runs until the disk answered):
    // the name being typed was the other's, and is let go
    onLiveChanged: {
        // Folding: the Island let the keys go, and only a new move of the pointer takes them again
        if (!live) {
            grace.stop();
            return pointed = false;
        }
        if (drive && live.path !== drive.path && !applying) {
            // (the click that chose the card, or the pointer's move, was for the other file)
            const had = chosen || pointed;
            chosen = false;
            pointed = false;
            endRename();
            if (had)
                giveKeys();
        }
        drive = live;
    }
    onOnChanged: if (on && wanted)
        rename()
    onWantWidthChanged: report()
    onWantHeightChanged: report()
    onChoiceKeyChanged: on && shown.length > 0 ? swap.restart() : shown = choices
    // The file went to the Trash, or the card is another file's: no name is being typed
    onEditableChanged: if (!editable)
        endRename()
    // (its menu closed: the pointer on the card comes back to it once the menu's layer is gone)
    onKeptChanged: if (!kept)
        grace.restart()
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

    // The name's field just opened: the keys are still on their way to the Island
    Timer {
        id: settling

        interval: 400
    }

    // The pointer just left, or the menu just closed: the keys stay a moment, so a pointer back
    // at once (an edge crossed back, the menu's layer gone from over the card) keeps them
    // shortcut: what is typed in that moment is the card's, not the app's; add a dwell before taking them if a passing pointer still steals keys
    Timer {
        id: grace

        interval: 150
        onTriggered: card.release()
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

    // The pointer on a file's card takes the keys once it moved there, and gives them back a
    // moment after it leaves (pointedAt, grace). A move counts only while the card stayed where it was in its
    // window: a sheet that opens, grows or is lifted to the whole screen under a pointer at rest
    // moves the card, never the pointer over it.
    HoverHandler {
        // The pointer on the card and the card in its window, at the last event
        property var last: null

        enabled: !card.keyed
        onHoveredChanged: {
            last = null;
            // Back while the grace runs: no move is needed, the pointer was on the card a moment ago
            if (hovered && grace.running)
                card.pointedAt();
            // (only the keys the pointer took: a click's or the field's stay)
            else if (!hovered && card.pointed) {
                card.pointed = false;
                grace.restart();
            }
        }
        onPointChanged: {
            const at = card.mapToItem(null, 0, 0);
            const was = last;
            last = {
                "x": point.position.x,
                "y": point.position.y,
                "cardX": at.x,
                "cardY": at.y
            };
            if (hovered && was && was.cardX === at.x && was.cardY === at.y && (was.x !== last.x || was.y !== last.y))
                card.pointedAt();
        }
    }

    // A click on the card itself, where a file's card can do something with the keys: it takes
    // them from then on (F2 renames, Delete moves to the Trash, Escape folds). Under everything
    // else, so a button's click is the button's.
    MouseArea {
        anchors.fill: parent
        enabled: card.editable && !card.keyed && !card.renaming
        onClicked: {
            card.takeKeys();
            card.chosen = true;
            card.forceActiveFocus();
        }
    }

    Item {
        id: head

        readonly property real gap: Theme.spacingL

        x: card.pad
        y: card.pad
        width: card.width - card.pad * 2
        height: card.headHeight
        // The file is in the Trash: its badge and its lines step back together
        opacity: card.notice ? 0.5 : 1

        Behavior on opacity {
            Motion.Effect {}
        }

        // The drive: a cookie that turns into a clover, in the primary colour, once mounted
        Item {
            id: mark

            property real lift: carryArea.containsMouse && !card.still ? 1.06 : 1

            anchors.verticalCenter: parent.verticalCenter
            width: card.badge
            height: card.badge
            opacity: 0
            scale: 0.6
            transform: [markRise.shift, raised]

            Behavior on lift {
                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }

            // Under the pointer where it can be dragged: it comes up a little
            Scale {
                id: raised

                origin.x: mark.width / 2
                origin.y: mark.height / 2
                xScale: mark.lift
                yScale: mark.lift
            }

            Motion.Rise {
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

            Item {
                id: face

                anchors.fill: parent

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

                // A picture just made, in the badge's place once it is read: rounded as the
                // cookie is, so it sits with the buttons (and leaves so, the drag grabs the badge)
                ClippingRectangle {
                    objectName: "usbFrame"
                    anchors.fill: parent
                    visible: thumb.status === Image.Ready
                    radius: Theme.cornerRadius
                    color: "transparent"

                    Image {
                        id: thumb

                        objectName: "usbPicture"
                        anchors.fill: parent
                        source: card.picture
                        sourceSize: Qt.size(card.badge * 2, card.badge * 2)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
            }

            // The file leaves for another app from its badge. The press hands it to the portal,
            // since the drag's data is fixed when it starts (as a chip of ui/Arrivals.qml)
            Item {
                id: ghost
            }
            MouseArea {
                id: carryArea

                property bool dragged: false
                // The badge as it looks, for the drag to carry
                property var shot: null

                objectName: "usbCarry"
                anchors.fill: parent
                enabled: card.carry
                visible: card.carry
                hoverEnabled: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: ghost
                onPressed: {
                    dragged = false;
                    mark.grabToImage(result => carryArea.shot = result);
                    card.lifted();
                }
                onReleased: {
                    if (!dragged)
                        card.dropped();
                }
                drag.onActiveChanged: {
                    if (!carryArea.drag.active) {
                        ghost.x = 0;
                        ghost.y = 0;
                        return;
                    }
                    dragged = true;
                    card.carried(shot?.url ?? "");
                }
            }
            Loader {
                active: card.carry
                sourceComponent: DTooltipHost {
                    text: I18n.trFor("shelf", "Drag into an app")
                    target: mark
                    hoverArea: carryArea
                }
            }
        }

        Column {
            id: words

            readonly property real room: head.width - card.badge - head.gap - card.crossRoom
            // What its lines would take uncut: the sheet is asked for that much
            readonly property real natural: Math.max(name.implicitWidth, make.implicitWidth, Theme.iconSizeSmall + stand.spacing + standing.implicitWidth) + card.crossRoom

            x: card.badge + head.gap
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXXS
            opacity: 0
            transform: wordsRise.shift

            Motion.Rise {
                id: wordsRise

                item: words
                go: card.on
                order: 1
            }

            // The name and, over it, its field: the lines under them never move
            Item {
                id: slot

                width: name.width
                height: name.implicitHeight

                StyledText {
                    id: name

                    objectName: "usbName"
                    visible: !card.renaming
                    width: Math.min(implicitWidth, words.room)
                    text: card.title
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    color: Theme.surfaceText
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightMedium
                    font.underline: nameArea.containsMouse

                    // A click on a file's name renames it there
                    MouseArea {
                        id: nameArea

                        anchors.fill: parent
                        enabled: card.editable
                        visible: card.editable
                        hoverEnabled: true
                        cursorShape: Qt.IBeamCursor
                        onClicked: card.rename()
                    }
                }

                // The name being typed, in the name's own letters and where they were: the
                // field stands out of the line by its padding, on the left and a little above
                // and below. Enter and Escape stay here, or the card would fold on Escape.
                DTextField {
                    id: namer

                    objectName: "usbNamer"
                    visible: card.renaming
                    x: -leftPadding
                    anchors.verticalCenter: parent.verticalCenter
                    width: words.room + leftPadding
                    fieldHeight: slot.height + Theme.spacingXXS * 2
                    topPadding: 0
                    bottomPadding: 0
                    isError: card.trouble !== ""
                    font.pixelSize: name.font.pixelSize
                    font.weight: name.font.weight
                    onTextEdited: card.trouble = card.check(text)
                    // The keyboard went elsewhere (a click outside): nothing is renamed, and
                    // the card is chosen no more. Not in the field's first moment: the Island
                    // is only then given the keys, and the focus may come and go once on the way
                    onInputFocusedChanged: {
                        if (inputFocused || !card.renaming || card.applying)
                            return;
                        if (settling.running)
                            return Qt.callLater(() => card.renaming && namer.forceActiveFocus());
                        card.chosen = false;
                        card.endRename();
                    }
                    Keys.onPressed: event => {
                        const k = event.key;
                        if (k === Qt.Key_Escape)
                            card.endRename();
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                            card.submit();
                        else if (![Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab, Qt.Key_Backtab].includes(k))
                            return;
                        event.accepted = true;
                    }
                }
            }

            StyledText {
                id: make

                objectName: "usbMake"
                width: Math.min(implicitWidth, words.room)
                // Why the typed name cannot be, in the detail's place
                text: card.trouble !== "" ? card.trouble : card.detail
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                color: card.trouble !== "" ? Theme.error : Theme.surfaceVariantText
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

    // The buttons, as wide as the card's text: they give way to a notice and come back
    Item {
        id: tray

        x: card.pad
        y: card.height - card.pad - Theme.buttonHeightS
        width: card.width - card.pad * 2
        height: Theme.buttonHeightS
        opacity: card.notice ? 0 : 1
        visible: opacity > 0
        // (no click reaches a button on its way out)
        enabled: !card.notice

        Behavior on opacity {
            Motion.Effect {}
        }

        ActionGroup {
            id: actions

            objectName: "usbActions"
            width: parent.width
            model: card.shown
            on: card.on
            busy: card.daemon.usbBusy ? card.picked : ""
            onPicked: id => {
                card.picked = id;
                card.act(id);
            }
        }
    }

    // What was just done, in the buttons' place, with the one button that takes it back. A
    // line along its foot drains while it lasts, and stays whole while the pointer holds it.
    Rectangle {
        id: note

        property real share: 1
        readonly property bool draining: card.notice !== null && card.notice.paused !== true && !card.still

        objectName: "usbNotice"
        x: tray.x
        y: tray.y
        width: tray.width
        height: tray.height
        radius: height / 2
        color: Theme.surfaceContainerHigh
        opacity: card.notice ? 1 : 0
        visible: opacity > 0
        onDrainingChanged: {
            drain.stop();
            share = 1;
            if (draining)
                drain.start();
        }

        Behavior on opacity {
            Motion.Effect {}
        }

        NumberAnimation {
            id: drain

            target: note
            property: "share"
            from: 1
            to: 0
            duration: card.notice?.ms ?? 0
        }

        // (between the round ends, where the foot is straight)
        Rectangle {
            objectName: "usbDrain"
            visible: !card.still
            x: note.radius
            y: parent.height - height
            width: (parent.width - note.radius * 2) * note.share
            height: Theme.spacingXXS
            radius: height / 2
            color: Theme.primary
        }

        Row {
            x: Theme.spacingL
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: card.notice?.icon ?? ""
                size: Theme.iconSize - 4
                color: Theme.surfaceVariantText
            }
            StyledText {
                objectName: "usbNoticeWords"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, note.width - undo.width - Theme.spacingL * 2 - Theme.iconSize)
                text: card.notice?.words ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeMedium
            }
        }

        Rectangle {
            id: undo

            // The tests click it as a button
            signal clicked

            objectName: card.notice ? "usb-" + card.notice.id : ""
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter
            width: undoWords.implicitWidth + Theme.spacingL * 2
            height: parent.height - Theme.spacingXS * 2
            radius: height / 2
            color: Theme.withAlpha(Theme.primary, undoArea.pressed ? Theme.stateLayerPressed : undoArea.containsMouse ? Theme.stateLayerHover : 0)
            Accessible.role: Accessible.Button
            Accessible.name: undoWords.text
            Accessible.onPressAction: clicked()
            onClicked: {
                if (card.notice)
                    card.act(card.notice.id);
            }

            StyledText {
                id: undoWords

                anchors.centerIn: parent
                text: card.notice?.button ?? ""
                textFormat: Text.PlainText
                color: Theme.primary
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
            }
            MouseArea {
                id: undoArea

                anchors.fill: parent
                enabled: card.notice !== null
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: undo.clicked()
            }
        }
    }

    DActionButton {
        id: cross

        objectName: "card-dismiss"
        // Its glyph's right edge on the buttons' right edge, its middle on the name's line
        x: card.width - card.pad - (card.crossSize + card.crossIcon) / 2
        y: head.y + words.y + slot.y + slot.height / 2 - height / 2
        visible: card.closable
        buttonSize: card.crossSize
        iconSize: card.crossIcon
        iconName: "close"
        iconColor: Theme.surfaceVariantText
        tooltipText: I18n.trFor("shelf", "Dismiss")
        onClicked: card.act("dismiss")
    }
}
