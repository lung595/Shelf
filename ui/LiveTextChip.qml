import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Ocr.js" as Ocr

// What a QR code of a picture holds (run/Ocr.qml reads it with zbarimg), on a small pill
// beside the code and never on it, a margin inside the picture's edges, where it covers no
// text and not the Text button (core/Ocr.js beside: under the code's frame first, then above
// it, then left or right of it): what kind of thing it is, the payload (a link by its host
// and path, core/Ocr.js codeLabel) cut at its end where the place is narrower than it, a
// button to open it (a link, a mailto: or a tel: address only) and one to copy it. A link's
// host is never cut, being what to check before opening it: a narrow place drops the copy
// button first, then the open one, and a click on the pill then does what the missing
// button did (opens; copies what cannot be opened).
// A Wi-Fi password, a
// sign-in key or anything that reads as a secret is named, never shown, and only copied. It
// shows while the pointer is on the code or on the pill itself, and in text mode; a code
// zbarimg gave no place for is listed above the Text button (under it when it stands in a
// top corner), in text mode. ui/Zoomable.qml
// builds one per code, over the picture and never zoomed with it.
Rectangle {
    id: chip

    required property Item stage
    // The code (core/Ocr.js codes) and its index among the picture's
    required property var code
    required property int index
    // The code's box on the stage's frame, null when zbarimg gave none; where chips may float
    required property var box
    required property var room
    // What the chip must not cover, on the stage's frame: the text's blocks, the Text button
    required property var avoid
    // Where a code without a place is listed from: the Text button's box, and whether it
    // stands in a top corner (the list then hangs under it)
    required property rect dock
    required property bool hung
    // The pointer is on the code (ui/LiveText.qml hotCode)
    required property bool aimed

    readonly property var live: stage.live
    // The pointer went from the code to the chip: it stays for the time that takes
    property bool kept: false
    readonly property bool shows: live !== null && (live.shown || box !== null && (aimed || kept || hover.hovered))
    // The picture less a margin: a chip on its very edge reads as half out of it
    readonly property var inner: ({ "x": room.x + Theme.spacingS, "y": room.y + Theme.spacingS, "w": room.w - Theme.spacingS * 2, "h": room.h - Theme.spacingS * 2 })
    // What the pill holds beside its buttons and its words, across, and one button's share
    readonly property real base: Theme.spacingS * 2 + glyph.width + row.spacing
    readonly property real each: Theme.buttonHeightXS - Theme.spacingXS + row.spacing
    readonly property bool opens: live !== null && live.canOpen(code)
    // The words it never cuts: a link's host; of anything else, a few letters
    readonly property real host: hostSize.text !== "" ? Math.min(label.implicitWidth, Math.ceil(hostSize.advanceWidth) + 1) : Math.min(label.implicitWidth, Theme.spacingXL + Theme.spacingM)
    // The chip with all its words and buttons, and with the host alone
    readonly property real full: base + label.implicitWidth + (opens ? 2 : 1) * each
    readonly property real least: base + host
    // The frame drawn around the code (ui/LiveText.qml): the chip stands clear of its line
    // and the frame's hairline border
    readonly property real rim: Theme.spacingS + Theme.outlineWidth
    readonly property var at: box !== null ? Ocr.beside({ "x": box.x - rim, "y": box.y - rim, "w": box.w + rim * 2, "h": box.h + rim * 2 }, { "w": full, "h": height, "least": least }, inner, Theme.spacingXS, avoid)
                                           : { "w": Math.min(full, inner.w), "x": Math.max(inner.x, Math.min(inner.x + inner.w - Math.min(full, inner.w), dock.x + dock.width - Math.min(full, inner.w))), "y": hung ? dock.y + dock.height + Theme.spacingXS + index * (height + Theme.spacingXS) : dock.y - (index + 1) * (height + Theme.spacingXS), "below": hung }
    readonly property var kinds: ({
            "link": ["link", I18n.trFor("shelf", "Link")],
            "email": ["mail", I18n.trFor("shelf", "E-mail address")],
            "phone": ["call", I18n.trFor("shelf", "Phone number")],
            "wifi": ["wifi", I18n.trFor("shelf", "Wi-Fi network")],
            "otp": ["key", I18n.trFor("shelf", "Sign-in key")],
            "contact": ["contact_page", I18n.trFor("shelf", "Contact")],
            "text": ["qr_code_2", I18n.trFor("shelf", "Text")]
        })
    readonly property var kind: kinds[code.kind] ?? kinds.text

    objectName: "liveChip"
    x: at.x
    y: at.y
    width: at.w
    height: Theme.buttonHeightXS
    radius: height / 2
    color: Theme.surfaceContainerHigh
    border.width: 1
    border.color: Theme.withAlpha(Theme.surfaceText, 0.12)
    visible: shows || opacity > 0
    opacity: shows ? 1 : 0
    scale: shows ? 1 : 0.85
    transformOrigin: at.below ? Item.Top : Item.Bottom

    onAimedChanged: {
        kept = !aimed;
        if (!aimed)
            leave.restart();
    }

    Timer {
        id: leave

        interval: 500
        onTriggered: chip.kept = false
    }

    Behavior on opacity {
        enabled: chip.stage.moving
        Motion.Effect {}
    }
    Behavior on scale {
        enabled: chip.stage.moving
        Motion.Spatial {}
    }

    HoverHandler {
        id: hover
    }
    TextMetrics {
        id: hostSize

        font: label.font
        text: chip.code.hidden ? "" : Ocr.codeHost(chip.code)
    }
    // A click on the pill is not one on the picture under it; it does what a button the
    // place had no room for would
    MouseArea {
        readonly property bool acts: chip.opens ? !opener.visible : !copier.visible

        objectName: "liveChipBody"
        anchors.fill: parent
        cursorShape: acts ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (acts)
                chip.opens ? chip.live.openCode(chip.code) : chip.live.copyCode(chip.code);
        }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.spacingXS

        DIcon {
            id: glyph

            anchors.verticalCenter: parent.verticalCenter
            name: chip.kind[0]
            size: Theme.iconSizeSmall + 2
            color: Theme.primary
        }
        StyledText {
            id: label

            objectName: "liveChipText"
            anchors.verticalCenter: parent.verticalCenter
            // What the chip's place leaves it (core/Ocr.js beside)
            width: Math.max(0, chip.width - chip.base - (opener.visible ? chip.each : 0) - (copier.visible ? chip.each : 0))
            // A hidden payload is never put in the text, cut or not
            text: chip.code.hidden ? chip.kind[1] : Ocr.codeLabel(chip.code)
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }
        DActionButton {
            id: opener

            objectName: "liveChipOpen"
            anchors.verticalCenter: parent.verticalCenter
            // Kept for as long as the host shows whole beside it
            visible: chip.opens && chip.width >= chip.base + chip.host + chip.each - 0.5
            buttonSize: Theme.buttonHeightXS - Theme.spacingXS
            iconSize: Theme.iconSizeSmall + 2
            iconName: chip.code.kind === "email" ? "mail" : chip.code.kind === "phone" ? "call" : "open_in_new"
            iconColor: Theme.surfaceText
            focusPolicy: Qt.TabFocus
            tooltipText: chip.code.kind === "email" ? I18n.trFor("shelf", "Write to this address") : chip.code.kind === "phone" ? I18n.trFor("shelf", "Call this number") : I18n.trFor("shelf", "Open the link")
            onClicked: chip.live.openCode(chip.code)
        }
        DActionButton {
            id: copier

            objectName: "liveChipCopy"
            anchors.verticalCenter: parent.verticalCenter
            // The first to go where the place is narrow
            visible: chip.width >= chip.base + chip.host + (chip.opens ? 2 : 1) * chip.each - 0.5
            buttonSize: Theme.buttonHeightXS - Theme.spacingXS
            iconSize: Theme.iconSizeSmall + 2
            iconName: "content_copy"
            iconColor: Theme.surfaceText
            focusPolicy: Qt.TabFocus
            tooltipText: I18n.trFor("shelf", "Copy")
            onClicked: chip.live.copyCode(chip.code)
        }
    }
}
