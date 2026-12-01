import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Zoom.js" as Zoom

// A picture, fitted, that zooms where it is shown: a copied or shelved picture (ui/Preview.qml)
// and a PDF's page (ui/FilePreview.qml). The wheel (or two fingers) zooms in and out about the
// pointer, up to the picture's own pixels. Zoomed
// in, a drag moves the picture (the middle button always, the left one beside its text), and a
// pill says how large it is shown: a click on it fits the picture again. With Alt held, a round
// loupe shows twice as large what its own pointer is on, and that pointer goes half as far as
// the real one, so a small thing is easy to aim at. A new picture starts fitted.
Item {
    id: stage

    // What is shown, and whether the face moves (off: nothing glides)
    required property string source
    required property bool moving
    // What reads its text (run/Ocr.qml) and its key there; none by default
    property var live: null
    property string liveKey: ""
    // False for a picture not worth keeping decoded once it is left (a PDF page)
    property bool cache: true
    // The picture shown stays until the next one is read, in place of a blank while it loads
    // (the face's fxGlide): two pictures take turns, the new one is read behind and comes to
    // the front when ready, or when it cannot be read. False: one picture, as before.
    property bool hold: false
    // Which of the two is in front, and the one behind
    property bool turn: false
    readonly property Image photo: turn ? second : first
    readonly property Image back: turn ? first : second
    // The picture asked for is not the one shown yet
    property bool pending: hold && source !== ""

    // The tests and the preview harness find it by this name
    objectName: "stage"

    // How many times its fitted size the picture is drawn, and where its corner is
    property real zoom: 1
    property real ox: 0
    property real oy: 0
    // The next change glides (the pill); the wheel and a drag do not
    property bool glide: false
    readonly property real most: Zoom.most(stage.photo.sourceSize.width, frame.width)
    readonly property bool zoomed: zoom > 1
    // The loupe: out, where the real pointer was when it came out, and its own pointer
    property bool peering: false
    property point start: Qt.point(0, 0)
    property point eye: Qt.point(0, 0)

    function zoomTo(next, px, py, smooth) {
        const o = Zoom.about(zoom, next, px, py, ox, oy, frame.width, frame.height);
        glide = smooth && stage.moving;
        zoom = next;
        ox = o.x;
        oy = o.y;
    }
    function zoomBy(notches, px, py) {
        zoomTo(Zoom.step(zoom, notches, most), px, py, false);
    }
    function drag(dx, dy) {
        glide = false;
        ox = Zoom.hold(ox + dx, zoom, frame.width);
        oy = Zoom.hold(oy + dy, zoom, frame.height);
    }
    function fit() {
        zoomTo(1, frame.width / 2, frame.height / 2, true);
    }
    // The pointer at a point of the frame, with these keys held
    function hover(px, py, modifiers) {
        if (!(modifiers & Qt.AltModifier))
            return peering = false;
        if (!peering)
            start = Qt.point(px, py);
        peering = true;
        eye = Qt.point(Zoom.slow(start.x, px), Zoom.slow(start.y, py));
    }

    function load() {
        if (hold && source !== "" && photo.status === Image.Ready) {
            pending = true;
            back.source = source;
            // Read before: it is ready already
            return landed(back);
        }
        back.source = "";
        photo.source = source;
        pending = hold && photo.status === Image.Loading;
    }
    // A picture was read, or cannot be: the one behind takes the front and the old one goes
    function landed(image) {
        if (!pending || image.status !== Image.Ready && image.status !== Image.Error)
            return;
        if (image === back) {
            turn = !turn;
            back.source = "";
        }
        pending = false;
    }

    onSourceChanged: {
        glide = peering = false;
        zoom = 1;
        ox = oy = 0;
        load();
    }
    Component.onCompleted: load()

    Behavior on zoom {
        enabled: stage.glide
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.OutCubic
        }
    }
    Behavior on ox {
        enabled: stage.glide
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.OutCubic
        }
    }
    Behavior on oy {
        enabled: stage.glide
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveEffects
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: frame

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height * stage.photo.sourceSize.width / Math.max(1, stage.photo.sourceSize.height))
        height: Math.min(parent.height, parent.width * stage.photo.sourceSize.height / Math.max(1, stage.photo.sourceSize.width))

        // Under the picture's text: what that text leaves. A drag moves a zoomed picture,
        // the pointer without a button leads the loupe.
        MouseArea {
            property point last: Qt.point(0, 0)
            // The press moved the picture: its release is no click
            property bool moved: false

            objectName: "stageBack"
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            hoverEnabled: true
            preventStealing: stage.zoomed
            cursorShape: stage.peering ? Qt.BlankCursor : pressed && stage.zoomed ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
                last = Qt.point(mouse.x, mouse.y);
                moved = false;
            }
            onPositionChanged: mouse => {
                if (!pressed)
                    return stage.hover(mouse.x, mouse.y, mouse.modifiers);
                moved = true;
                stage.drag(mouse.x - last.x, mouse.y - last.y);
                last = Qt.point(mouse.x, mouse.y);
            }
            // A click beside the text of a zoomed picture lets the selection go, as it does fitted
            onClicked: {
                if (!moved && stage.live)
                    stage.live.clear();
            }
            // The wheel is taken here and on the words above, as the shell's own areas take it: a
            // WheelHandler on the frame got nothing in the Island
            onWheel: wheel => stage.zoomBy(wheel.angleDelta.y / 120, wheel.x, wheel.y)
            onExited: stage.peering = false
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: Theme.cornerRadiusL
            color: "transparent"

            Item {
                id: sheet

                x: stage.ox
                y: stage.oy
                width: frame.width
                height: frame.height
                scale: stage.zoom
                transformOrigin: Item.TopLeft

                Image {
                    id: first

                    anchors.fill: parent
                    visible: stage.photo === first
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: stage.cache
                    onStatusChanged: stage.landed(first)
                }

                Image {
                    id: second

                    anchors.fill: parent
                    visible: stage.photo === second
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: stage.cache
                    onStatusChanged: stage.landed(second)
                }

                // Its text, selectable where it is drawn: it zooms with the picture
                LiveText {
                    id: words

                    anchors.fill: parent
                    live: stage.live
                    liveKey: stage.liveKey
                    moving: stage.moving
                    zoomed: stage.zoomed
                    blank: stage.peering
                    onWheeled: (x, y, notches) => {
                        const p = words.mapToItem(frame, x, y);
                        stage.zoomBy(notches, p.x, p.y);
                    }
                    onHovered: (x, y, modifiers) => {
                        const p = words.mapToItem(frame, x, y);
                        stage.hover(p.x, p.y, modifiers);
                    }
                }
            }
        }

        // How large the picture is shown, of its own pixels; a click fits it again
        Rectangle {
            objectName: "zoomPill"
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spacingS
            visible: stage.zoomed
            width: percent.implicitWidth + Theme.spacingM * 2
            height: Theme.buttonHeightS
            radius: height / 2
            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)

            StyledText {
                id: percent

                anchors.centerIn: parent
                text: I18n.trFor("shelf", "%1 %").arg(Zoom.percent(stage.zoom, stage.photo.sourceSize.width, frame.width))
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: stage.fit()
            }
        }

        // The loupe, round, on its own slowed pointer; it may reach over the frame's edge
        ClippingRectangle {
            id: loupe

            readonly property real size: Math.round(Math.min(stage.width, stage.height) * 0.45)
            // How many times the fitted picture it draws, and the point it looks at
            readonly property real times: stage.zoom * Zoom.lens
            readonly property var looks: Zoom.under(stage.eye.x, stage.eye.y, stage.ox, stage.oy, stage.zoom, frame.width, frame.height)

            objectName: "loupe"
            visible: stage.peering
            x: stage.eye.x - size / 2
            y: stage.eye.y - size / 2
            width: size
            height: size
            radius: size / 2
            color: Theme.surface
            border.width: 1
            border.color: Theme.withAlpha(Theme.surfaceText, 0.85)

            Image {
                x: loupe.size / 2 - loupe.looks.x * width
                y: loupe.size / 2 - loupe.looks.y * height
                width: frame.width * loupe.times
                height: frame.height * loupe.times
                source: loupe.visible ? stage.source : ""
                fillMode: Image.PreserveAspectCrop
                cache: stage.cache
            }
            // Its rim, drawn inside the clip so it shows on a light picture and a dark one
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 2
                border.color: Theme.withAlpha(Theme.surface, 0.9)
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: Theme.primary
            }
            // Its pointer: the middle of the loupe
            Rectangle {
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: 3
                color: "transparent"
                border.width: 1
                border.color: Theme.primary
            }
        }
    }
}
