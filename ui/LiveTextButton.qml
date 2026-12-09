import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Catalogue.js" as Catalogue
import "../core/Ocr.js" as Rules

// The Text button of a picture (ui/Zoomable.qml puts it in a corner of the picture that holds
// no text and no code, over it and never zoomed with it; it stands down while the selection's
// bubble covers that corner). It is all that shows of Live Text at rest: nothing while a picture
// has no text; a wavy ring while tesseract reads for more than a blink; a round button once
// text or a QR code is found, which widens to say "Text" under the pointer and turns the text
// mode on and off (run/Ocr.qml shown: every paragraph shows, then the clean picture again).
// Its tooltip says what was found, or how many words the face's search finds, with a small
// count on the button while a search is typed. Without tesseract it is greyed, and a click
// installs it; a picture tesseract cannot read says so. In text mode, a second small button
// offers zbar where QR codes cannot be read yet, and another the language pack a picture's
// text needs (run/Ocr.qml need: its script's, Vietnamese's, the script detection's); a picture
// that kept no word for want of one shows the button greyed, and a click installs the pack.
Item {
    id: button

    // The picture's stage (ui/Zoomable.qml): its reader, its key there, the pane's aim
    required property Item stage
    // The short side of the picture as drawn: a tiny picture gets a smaller button, then none
    required property real room
    // The corner it stands in (core/Ocr.js corner: 0 bottom right, 1 bottom left, 2 top
    // right): it widens and lands from there
    property int nook: 0
    // The selection's bubble is over it
    property bool covered: false
    // Its size at rest, and its width once it says its name
    readonly property real rest: small ? Theme.buttonHeightXXS : Theme.buttonHeightXS
    readonly property real full: small ? rest : rest + label.implicitWidth + Theme.spacingS

    readonly property var live: stage.live
    readonly property var aim: stage.aim
    readonly property var tools: aim?.tools ?? null
    readonly property bool mine: live !== null && stage.liveKey !== "" && live.target !== null && live.target.key === stage.liveKey
    readonly property var scan: live !== null && live.done && live.done.key === stage.liveKey ? live.done.scan : null
    readonly property bool found: scan !== null && scan.words.length > 0
    readonly property int codes: scan?.codes?.length ?? 0
    // tesseract is missing for the picture this stage shows; it is being installed
    readonly property bool lacking: aim !== null && aim.lacking && aim.key !== "" && aim.key === stage.liveKey && !found && codes === 0
    readonly property bool fetching: lacking && aim.fetching
    readonly property bool failed: mine && live.failed
    readonly property bool reading: mine && live.done === null && !live.failed
    // Reading for longer than a blink: a picture read at once never flashes the ring
    property bool late: false
    readonly property bool on: scan !== null && live.shown
    readonly property bool small: room < 96
    readonly property bool shows: room >= 64 && (found || codes > 0 || lacking || wanting || failed || reading && late)
    // The pointer is on it, or the keys: it says its name
    readonly property bool wide: !small && (found || codes > 0) && (on || hover.hovered || act.activeFocus)
    // zbarimg is missing and could be installed: offered in text mode only, so the rest stays clean
    readonly property string zbar: Catalogue.pkgs.zbarimg
    readonly property bool codeless: on && aim !== null && aim.page === null && tools !== null && tools.present !== null && !tools.has("zbarimg") && tools.can(zbar)
    // The language packs this picture's text needs, as tesseract's codes, when the manager can
    // bring them: [] for none. wanting: no word was kept for want of them; packing: they come
    readonly property var packs: tools !== null && (scan?.need?.packs ?? []).every(code => tools.can(Catalogue.langpack(code))) ? scan?.need?.packs ?? [] : []
    readonly property bool wanting: packs.length > 0 && !found && codes === 0
    readonly property bool packing: packs.length > 0 && tools.installing === Catalogue.langpack(packs[0])
    readonly property string packTip: {
        if (packs.length === 0)
            return "";
        const names = packs.map(code => tools.nameOf(Catalogue.langpack(code))).join(" ");
        if (packing)
            return I18n.trFor("shelf", "Installing %1…").arg(names);
        return scan.need.script === "" ? I18n.trFor("shelf", "Install %1 to tell each picture's language").arg(names) : I18n.trFor("shelf", "Install %1 to read %2").arg(names).arg(I18n.trFor("shelf", Rules.scriptName(scan.need.script)));
    }
    readonly property color ink: on ? Theme.onSecondaryContainer : lacking || wanting ? Theme.onSurface_38 : Theme.surfaceText

    objectName: "liveButton"
    width: pill.width
    height: pill.height
    visible: shows && !covered || opacity > 0
    opacity: shows && !covered ? 1 : 0
    scale: shows && !covered ? 1 : 0.6
    transformOrigin: nook === 2 ? Item.TopRight : nook === 1 ? Item.BottomLeft : Item.BottomRight

    onReadingChanged: {
        late = false;
        reading ? wait.restart() : wait.stop();
    }

    Timer {
        id: wait

        interval: 400
        onTriggered: button.late = true
    }

    Behavior on opacity {
        enabled: button.stage.moving
        Motion.Effect {}
    }
    Behavior on scale {
        enabled: button.stage.moving
        Motion.Spatial {}
    }

    function press() {
        if (lacking)
            return tools.install(live.pkg);
        if (wanting)
            return tools.installLangs(packs);
        if (found || codes > 0)
            live.toggle();
    }

    Rectangle {
        id: pill

        readonly property real size: button.rest

        height: size
        width: button.wide ? button.full : size
        // Round at rest; on, the squarer shape Material 3 Expressive gives what is selected
        radius: button.on ? Theme.cornerRadiusM : height / 2
        color: button.on ? Theme.secondaryContainer : Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)
        clip: true

        Behavior on width {
            enabled: button.stage.moving
            Motion.Spatial {}
        }
        Behavior on radius {
            enabled: button.stage.moving
            Motion.Spatial {}
        }
        Behavior on color {
            enabled: button.stage.moving
            Motion.Tint {}
        }

        HoverHandler {
            id: hover
        }

        DActionButton {
            id: act

            objectName: "liveButtonAct"
            buttonSize: pill.size
            iconSize: button.small ? Theme.iconSizeSmall : Theme.iconSizeMedium
            // Still when DMS's motion is off: an hourglass in place of the ring
            iconName: button.fetching || button.wanting && button.packing ? "downloading" : button.reading && !button.stage.moving ? "hourglass_top" : !button.found && button.codes > 0 ? "qr_code_scanner" : "document_scanner"
            iconColor: button.ink
            focusPolicy: Qt.TabFocus
            enabled: button.lacking ? button.tools.can(button.live.pkg) && !button.fetching && !(button.aim.face.busy ?? false) : button.wanting ? button.tools.installing === "" && !(button.aim.face.busy ?? false) : !button.reading && !button.failed
            tooltipText: {
                const live = button.live, aim = button.aim;
                if (button.lacking)
                    return I18n.trFor("shelf", "Text selection needs %1").arg(live.pkg) + " · " + (!button.tools.can(live.pkg) ? I18n.trFor("shelf", "Install %1 with your package manager").arg(live.pkg) : (button.fetching ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(button.tools.nameOf(live.pkg)));
                if (button.wanting)
                    return button.packTip;
                if (button.failed)
                    return aim?.page ? I18n.trFor("shelf", "pdftotext cannot read this page") : I18n.trFor("shelf", "tesseract cannot read this picture");
                if (button.reading)
                    return I18n.trFor("shelf", "Reading the text…");
                if (!button.found)
                    return button.on ? I18n.trFor("shelf", "Hide the QR code") : I18n.trFor("shelf", "Show the QR code");
                return (button.on ? I18n.trFor("shelf", "Hide text") : I18n.trFor("shelf", "Show text")) + ((aim?.hits || aim?.count) ? " · " + (aim.hits || aim.count) : "");
            }
            onClicked: button.press()
        }

        // Tesseract reads: DMS's wavy ring turns around the icon
        WavyRing {
            anchors.fill: act
            anchors.margins: Theme.spacingXXS
            visible: button.reading && button.stage.moving
            indeterminate: true
            color: Theme.primary
        }

        // A picture that cannot be read: a dot of the error colour on the icon
        Rectangle {
            x: act.width - width - Theme.spacingXS
            y: Theme.spacingXS
            width: 7
            height: 7
            radius: width / 2
            visible: button.failed
            color: Theme.error
        }

        StyledText {
            id: label

            objectName: "liveButtonLabel"
            x: pill.size - Theme.spacingXS / 2
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.trFor("shelf", "Text")
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: button.ink
            opacity: button.wide ? 1 : 0

            Behavior on opacity {
                enabled: button.stage.moving
                Motion.Effect {}
            }
        }
        // The name is the button too
        MouseArea {
            x: pill.size
            width: Math.max(0, pill.width - pill.size)
            height: parent.height
            cursorShape: Qt.PointingHandCursor
            onClicked: button.press()
        }
    }

    // How many words the search finds in this picture, while one is typed
    Rectangle {
        objectName: "liveButtonCount"
        x: pill.width - width * 0.6
        y: -height * 0.4
        visible: button.found && button.live.query.trim() !== "" && button.live.hits.length > 0
        width: Math.max(height, count.implicitWidth + Theme.spacingXS * 2)
        height: Theme.iconSizeSmall
        radius: height / 2
        color: Theme.primary

        StyledText {
            id: count

            anchors.centerIn: parent
            text: String(button.live?.hits.length ?? 0)
            font.pixelSize: Theme.fontSizeXSmall
            font.weight: Font.Bold
            color: Theme.primaryText
        }
    }

    // QR codes cannot be read yet: zbar, greyed as a missing program is, a click installs it
    Rectangle {
        objectName: "liveButtonZbar"
        // Towards the picture's middle
        x: button.nook === 1 ? pill.width + Theme.spacingXS : -width - Theme.spacingXS
        anchors.verticalCenter: pill.verticalCenter
        visible: button.codeless
        width: Theme.buttonHeightXXS
        height: Theme.buttonHeightXXS
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)

        DActionButton {
            buttonSize: parent.width
            iconSize: Theme.iconSizeSmall
            iconName: button.tools?.installing === button.zbar ? "downloading" : "qr_code_scanner"
            iconColor: Theme.onSurface_38
            focusPolicy: Qt.TabFocus
            enabled: button.codeless && button.tools.installing === "" && !(button.aim.face.busy ?? false)
            tooltipText: button.tools === null ? "" : (button.tools.installing === button.zbar ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1 to read QR codes")).arg(button.tools.nameOf(button.zbar))
            onClicked: button.tools.install(button.zbar)
        }
    }

    // The words were read without the language pack they need: greyed as zbar's, a click
    // installs it, and the picture is read again once it is there
    Rectangle {
        objectName: "liveButtonPack"
        // Towards the picture's middle, past zbar's
        readonly property real past: button.codeless ? width + Theme.spacingXS : 0
        x: button.nook === 1 ? pill.width + Theme.spacingXS + past : -width - Theme.spacingXS - past
        anchors.verticalCenter: pill.verticalCenter
        visible: button.on && button.packs.length > 0
        width: Theme.buttonHeightXXS
        height: Theme.buttonHeightXXS
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)

        DActionButton {
            objectName: "liveButtonPackAct"
            buttonSize: parent.width
            iconSize: Theme.iconSizeSmall
            iconName: button.packing ? "downloading" : "translate"
            iconColor: Theme.onSurface_38
            focusPolicy: Qt.TabFocus
            enabled: parent.visible && button.tools.installing === "" && !(button.aim.face.busy ?? false)
            tooltipText: button.packTip
            onClicked: button.tools.installLangs(button.packs)
        }
    }
}
