import QtQuick
import QtQuick.Window
import Quickshell
import qs.Common
import qs.DCommon.Widgets
import "../core/Os.js" as Os

// A system's logo in one colour, from the icon theme only (nothing is bundled): the first of
// core/Os.js's names the theme draws (distributor-logo-fedora, fedora-logo…; os-release's LOGO=
// first for the running system). A theme's logo comes in its own colours, often on a plate: the
// canvas reads its pixels once, keeps the mark core/Os.js makes of them (Os.mark), fits it to the
// box and fills it with the colour, so it sits in the face's shapes as any DIcon does. A colour
// that changes only refills the mark. No logo in the theme, or none known: the glyph, as before.
Item {
    id: logo

    // An id as /etc/os-release writes one, "" for none
    property string os: ""
    // The running system's LOGO= and ID_LIKE, when os is the running one
    property string hint: ""
    property var like: []
    property real size: Theme.iconSize
    property color color: Theme.primary
    // What is drawn while there is no logo
    property string glyph: "album"

    readonly property string source: {
        for (const name of Os.icons(os, hint, like)) {
            const path = Quickshell.iconPath(name, true);
            if (path !== "")
                return path;
        }
        return "";
    }
    // The logo is on screen; false while the glyph stands in
    readonly property bool drawn: works.item?.mask != null
    // The pixels shown, and those read: twice as many, so a glyph freed from its plate is still
    // sharp once it fills the box
    readonly property int shown: Math.max(8, Math.min(256, Math.ceil(size * Screen.devicePixelRatio)))
    readonly property int grain: shown * 2

    width: size
    height: size

    DIcon {
        anchors.centerIn: parent
        visible: !logo.drawn
        name: logo.glyph
        size: logo.size
        color: logo.color
    }

    // Nothing is built for a system the theme has no logo of
    Loader {
        id: works

        anchors.centerIn: parent
        active: logo.source !== ""

        sourceComponent: Canvas {
            id: canvas

            // The mark: { cut, x, y, w, h }, cut being white with Os.mark's alpha, the rest where
            // it sits in the canvas (0..1). null until the logo is read
            property var mask: null
            // The grab of the theme's drawing (an ItemGrabResult, whose url lives as long as it
            // does), dropped once the mark is made
            property var grab: null
            property int asked: 0

            // The theme's drawing at the canvas's size, grabbed: a canvas loads an icon only at
            // the size the theme names (24 px for Quickshell's), a grab comes as sharp as asked
            function take() {
                const ask = ++asked;
                if (grab)
                    unloadImage(grab.url);
                grab = null;
                mask = null;
                requestPaint();
                if (raw.status !== Image.Ready || !Window.window)
                    return;
                raw.grabToImage(got => {
                    if (!canvas || ask !== canvas.asked)
                        return;
                    canvas.grab = got;
                    canvas.loadImage(got.url);
                    canvas.requestPaint();
                });
            }

            // The pixels of the logo as the theme draws it, then the mark cut to its own box and
            // laid over the whole canvas
            function read(c) {
                c.drawImage(grab.url, 0, 0, width, height);
                const alpha = Os.mark(c.getImageData(0, 0, width, height).data, width);
                let x0 = width, x1 = -1, y0 = height, y1 = -1;
                for (let i = 0; i < alpha.length; i++) {
                    if (alpha[i] < 24)
                        continue;
                    const x = i % width, y = (i - x) / width;
                    x0 = Math.min(x0, x);
                    x1 = Math.max(x1, x);
                    y0 = Math.min(y0, y);
                    y1 = Math.max(y1, y);
                }
                c.clearRect(0, 0, width, height);
                if (x1 < 0)
                    return null;
                const w = x1 - x0 + 1, h = y1 - y0 + 1, cut = c.createImageData(w, h), px = cut.data;
                for (let y = 0; y < h; y++) {
                    for (let x = 0; x < w; x++) {
                        const k = (y * w + x) * 4;
                        // White only feeds the mask: source-in paints it in the logo's colour
                        px[k] = px[k + 1] = px[k + 2] = 255;
                        px[k + 3] = alpha[(y + y0) * width + x + x0];
                    }
                }
                const fit = Math.min(1 / w, 1 / h);
                return {
                    cut,
                    "x": (1 - w * fit) / 2,
                    "y": (1 - h * fit) / 2,
                    "w": w * fit,
                    "h": h * fit
                };
            }

            // Read large, then drawn at the size shown: the mark is scaled down once, smoothly
            width: mask === null ? logo.grain : logo.shown
            height: width
            scale: logo.size / width
            // Never hidden: a hidden canvas is not painted
            opacity: mask !== null ? 1 : 0
            // Its new size makes the canvas anew: the mark is kept, only drawn again
            onAvailableChanged: mask === null ? take() : requestPaint()
            // Later: the size changes inside a paint, which drops a paint asked for meanwhile
            onWidthChanged: Qt.callLater(requestPaint)
            Window.onWindowChanged: mask === null ? take() : requestPaint()

            onPaint: {
                const c = getContext("2d");
                c.globalCompositeOperation = "source-over";
                c.clearRect(0, 0, width, height);
                if (mask === null) {
                    if (grab === null || !isImageLoaded(grab.url))
                        return;
                    // The canvas takes the size shown, which paints it again
                    mask = read(c);
                    unloadImage(grab.url);
                    grab = null;
                    return;
                }
                c.drawImage(mask.cut, mask.x * width, mask.y * height, mask.w * width, mask.h * height);
                c.globalCompositeOperation = "source-in";
                c.fillStyle = logo.color;
                c.fillRect(0, 0, width, height);
            }

            Connections {
                target: logo

                function onColorChanged() {
                    canvas.requestPaint();
                }
            }

            Image {
                id: raw

                visible: false
                width: logo.grain
                height: logo.grain
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                source: logo.source
                sourceSize: Qt.size(logo.grain, logo.grain)
                onStatusChanged: canvas.take()
            }
        }
    }
}
