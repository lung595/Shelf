import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Ocr.js" as Ocr
import "../core/Zoom.js" as Zoom

// A picture, fitted, that zooms where it is shown: a copied or shelved picture (ui/Preview.qml),
// a PDF's page (ui/FilePreview.qml) and a video's poster, the video playing over it (over,
// ui/peek/MediaPeek.qml). A pinch (touchpad or touchscreen), Ctrl and the wheel,
// or +, - and 0 in the wide preview zoom in and out about the fingers or the pointer, up to 800 %
// of the picture's own pixels, drawn crisp past 400 %; a double click or tap goes from the fit to
// those pixels and back. Zoomed in, two fingers or a drag move the picture (the middle button
// always, the left one beside its text), further the further in, until from twice the fit any
// point of it, its edges too, is in the middle (a page's height only to its edges); it glides
// on after the fingers and springs back past that, and a pill says how large it is
// shown: a click on it fits the picture again. Fitted, two fingers slide a PDF's
// page, which turns once they let go far enough (pulled on past a zoomed page's edge too), and
// leave a picture still. Over the picture, at their own size whatever the zoom: the Text
// button of its Live Text, the bubble of a selection and the chips of its QR codes
// (ui/LiveTextButton.qml, ui/LiveTextBubble.qml, ui/LiveTextChip.qml). With Alt held, a round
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
    // What tells the reader which picture this is (ui/LiveTextAim.qml), for the Text button:
    // whether tesseract is missing, what was found in figures, the daemon; none by default
    property var aim: null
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
    // The next change glides (the pill, the keys); the wheel and a drag do not. While it glides,
    // the zoom it goes to: a key pressed again steps on from there, not from midway
    property bool glide: false
    property real goal: 1
    // Its own pixels: the picture's, or what its owner says they are (a video's poster is drawn
    // smaller than the video, ui/peek/MediaPeek.qml): the fit, the zoom's % and its top count them
    property size pixels: photo.sourceSize
    readonly property real most: Zoom.most(pixels.width, frame.width)
    // Past 400 % its pixels are drawn square, as viewers do, not smoothed into a blur
    readonly property bool crisp: Zoom.crisp(zoom, pixels.width, frame.width)
    readonly property bool zoomed: zoom > 1
    // The loupe: out, where the real pointer was when it came out, and its own pointer
    property bool peering: false
    property point start: Qt.point(0, 0)
    property point eye: Qt.point(0, 0)
    // Two fingers turn the page when it is fitted (a PDF): the way, 1 the next one
    property bool paged: false
    // What its owner lays over the picture, the picture's size: it zooms and moves with it
    property alias over: overlay.data
    // Its own pill shows the zoom; the wide preview's bar (ui/WideBar.qml) says it instead
    property bool pill: true
    // The wide preview's fit (ui/WideBar.qml sets them): a page taller than the room between
    // its bars fills the stage's width and scrolls under them (sy, from -roomTop); a picture
    // fits whole between the bars, and is never blown up past its own pixels without upscale
    property bool fill: false
    property bool upscale: true
    property real roomTop: 0
    property real roomBottom: 0
    // What each bar hides of the stage: more than the room it takes where a picture runs half
    // under the glass (ui/WideBar.qml's tuck). What floats over the picture stays clear of it.
    property real barTop: roomTop
    property real barBottom: roomBottom
    property real sy: -roomTop
    // What the drop pane took of the stage's top (Pane.push): the fitted picture keeps its bottom
    // where it was, and shrinks only once the room above it runs out
    property real lift: 0
    readonly property real aspect: pixels.height / Math.max(1, pixels.width)
    readonly property bool tall: fill && pixels.width > 0 && width * aspect > height - roomTop - roomBottom + 1
    // The page's height at the stage's width, and how far it scrolls
    readonly property real pageHeight: tall ? width * aspect : frame.height
    readonly property real syMax: pageHeight - height + roomBottom
    // Where the picture is fitted (the wide preview's bar reads its size)
    readonly property Item fitFrame: frame
    // Each side of the frame for core/Zoom.js: zoomed in, the picture fills the whole stage. A
    // tall page is seen between the bars, only the part of it in the frame's window at sy; a
    // page's height stays covered, so a pull past its edge turns it
    readonly property var ax: ({
            "size": frame.width,
            "view": width,
            "at": frame.x
        })
    readonly property var ay: ({
            "size": frame.height,
            "view": height,
            "at": frame.y,
            "a": tall ? barTop : 0,
            "b": tall ? height - barBottom : frame.height,
            "start": tall ? Math.max(0, -sy) : 0,
            "end": tall ? Math.min(frame.height, pageHeight - sy) : frame.height,
            "free": !paged
        })
    signal turnPage(int way)
    // A click or tap that did not move the picture (a video pauses on it, ui/peek/MediaPeek.qml);
    // twice: the second of a double one, which zooms
    signal clicked(bool twice)
    // A gesture under way: where a pinch began, the offsets the fingers ask for (before the
    // rubber), the last steps of the move for its glide, the glide's speed, the page swipe
    property var from: null
    property real rx: 0
    property real ry: 0
    property var trail: []
    property real vx: 0
    property real vy: 0
    property point last: Qt.point(0, 0)
    // The last tap or click beside the words, { t, x, y }: the next one may make it double
    property var tapped: null
    // The wheel's turn toward the next page (a fine wheel sends a notch in eighths)
    property real notched: 0
    // The next glide lands on the fit: it eases in without overshoot, so the picture neither
    // dips under the fit off centre nor shows the pill for a blink past it
    property bool fitting: false

    function zoomTo(next, px, py, smooth) {
        stop();
        fitting = next === 1;
        const o = Zoom.about(zoom, next, px, py, ox, oy, ax, ay);
        glide = smooth && stage.moving;
        goal = next;
        zoom = next;
        ox = o.x;
        oy = o.y;
    }
    function zoomBy(notches, px, py, smooth) {
        zoomTo(Zoom.step(smooth && glide ? goal : zoom, notches, most), px, py, smooth === true);
    }
    function drag(dx, dy) {
        glide = false;
        ox = Zoom.hold(ox + dx, zoom, ax);
        oy = Zoom.hold(oy + dy, zoom, ay);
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

    // +, - and 0 (the face's keys in the wide preview): zoom about the middle, or fit
    function key(k) {
        if (k === Qt.Key_0 || k === Qt.Key_Agrave)
            return fit();
        zoomBy(k === Qt.Key_Minus ? -1 : 1, frame.width / 2, frame.height / 2, true);
    }
    // A tap or click beside the words at (px, py) of the frame: the second of a double one
    // toggles the zoom there. Counted here: Qt takes two taps of a finger a few px apart for two
    function tap(px, py) {
        const now = {
            "t": Date.now(),
            "x": px,
            "y": py
        };
        const twice = Zoom.twice(tapped, now, Qt.styleHints.mouseDoubleClickInterval);
        clicked(twice);
        if (!twice)
            return tapped = now;
        tapped = null;
        toggleAt(px, py);
    }
    // A double click or tap beside the words: fit, or the picture's own pixels about that point
    function toggleAt(px, py) {
        stop();
        zoomTo(Zoom.toggle(zoom, pixels.width / Math.max(1, frame.width), most), px, py, true);
    }
    // The wheel, or two fingers on a touchpad (a phase): Ctrl zooms; zoomed, they move the
    // picture; fitted, they slide a PDF's page (the wheel turns it). Always taken: the list
    // behind does not scroll.
    function scroll(w, px, py) {
        const gesture = w.phase !== Qt.NoScrollPhase;
        const precise = gesture || w.pixelDelta.x !== 0 || w.pixelDelta.y !== 0;
        // The end first, Ctrl held or not, so no gesture stays open
        if (w.phase === Qt.ScrollEnd)
            return release(px, py);
        if (gesture)
            lapse.restart();
        if (w.modifiers & Qt.ControlModifier) {
            const n = w.angleDelta.y / 120;
            return precise ? zoomTo(Zoom.scaled(zoom, Math.pow(Zoom.notch, n / 4), most), px, py, false) : zoomBy(n, px, py);
        }
        const dx = Zoom.wheelPan(w.angleDelta.x, precise, w.inverted), dy = Zoom.wheelPan(w.angleDelta.y, precise, w.inverted);
        // A tall page scrolls first; at its end the wheel or the fingers turn it as before
        if (!zoomed && tall && from === null && slide(dy))
            return;
        if (!zoomed && !gesture)
            return notch(w.angleDelta.y);
        if (!zoomed && !paged)
            return;
        // The system's own glide, where it sends one, in place of ours; a wheel without phases
        // has no end to spring back from
        if (w.phase === Qt.ScrollMomentum || !gesture) {
            stop();
            return drag(dx, dy);
        }
        pan(dx, dy);
    }
    // A tall page scrolled by d px (down: negative), within its ends; false at the end it goes to
    function slide(d) {
        const to = Math.max(-roomTop, Math.min(syMax, sy - d));
        if (Math.abs(to - sy) < 0.5)
            return false;
        sy = to;
        return true;
    }
    onSyMaxChanged: sy = Math.max(-roomTop, Math.min(syMax, sy))
    onTallChanged: sy = -roomTop
    onRoomTopChanged: sy = -roomTop
    // Fitted, the wheel turns the page once a notch (120), however finely it sends it
    function notch(angle) {
        if (!paged || angle === 0)
            return;
        notched += angle;
        if (Math.abs(notched) < 120)
            return;
        turnPage(notched < 0 ? 1 : -1);
        notched = 0;
    }
    // Two fingers on a touchpad move a zoomed picture, or slide a fitted page up and down, with
    // rubber past the edges
    function pan(dx, dy) {
        if (from === null) {
            stop();
            rx = ox;
            ry = oy;
            from = {
                "wheel": true,
                "x0": rx,
                "y0": ry
            };
            trail = [];
        }
        glide = false;
        rx += dx;
        ry += dy;
        ox = zoomed ? Zoom.give(rx, zoom, ax) : 0;
        oy = zoomed ? Zoom.give(ry, zoom, ay) : Zoom.swiped(ry, frame.height);
        trail = trail.concat([{
                "t": Date.now(),
                "dx": dx,
                "dy": dy
            }]).slice(-24);
    }
    // A pinch began (a touchpad's, or two fingers on a touchscreen) at the centroid (cx, cy)
    function pinchStart(cx, cy, pad) {
        stop();
        from = {
            "zoom": zoom,
            "ox": ox,
            "oy": oy,
            "cx": cx,
            "cy": cy,
            "dead": pad ? 0 : Zoom.dead,
            "x0": ox,
            "y0": oy
        };
        rx = ox;
        ry = oy;
        last = Qt.point(cx, cy);
        trail = [];
    }
    // The pinch now: its scale since it began, its centroid
    function pinchMove(scale, cx, cy) {
        // Its scale and its centroid both call: once a change
        if (from === null || from.wheel || scale === from.scale && cx === last.x && cy === last.y)
            return;
        from.scale = scale;
        const p = Zoom.pinched(from, scale, cx, cy, most, ax, ay, from.dead);
        glide = false;
        rx = p.rx;
        ry = p.ry;
        zoom = p.zoom;
        ox = p.x;
        // A fitted page slides up and down under the fingers
        oy = paged && p.zoom === 1 && from.zoom === 1 ? Zoom.swiped(p.ry, frame.height) : p.y;
        trail = trail.concat([{
                "t": Date.now(),
                "dx": cx - last.x,
                "dy": cy - last.y
            }]).slice(-24);
        last = Qt.point(cx, cy);
    }
    // The fingers lifted: a PDF page pulled far enough up or down past its edge turns (fitted,
    // any slide), a moving picture glides on, and everything springs back between the fit and
    // the top, inside the frame
    function release(px, py) {
        lapse.stop();
        if (from === null)
            return;
        const at = from.wheel ? Qt.point(px, py) : last;
        const v = Zoom.pace(trail, Date.now());
        // Fitted, how far this slide went (it may start while the last one springs back);
        // zoomed, how far past the edge. A pinch that zoomed turns nothing
        const fitted = zoom === 1 && (from.wheel || from.zoom === 1);
        const over = fitted ? ry - from.y0 : Zoom.past(ry, Zoom.bounds(zoom, ay));
        const across = fitted ? rx - from.x0 : Zoom.past(rx, Zoom.bounds(zoom, ax));
        const panned = from.wheel || Math.abs(zoom / from.zoom - 1) < 0.05;
        const pulled = paged && panned && zoom >= 1 && zoom <= most && Math.abs(over) > Math.abs(across) ? Zoom.pages(over, v.y, !fitted) : 0;
        // A zoomed tall page shows its window at sy: it turns only from that scroll's end
        const turns = fitted || !tall || (pulled > 0 ? sy >= syMax - 0.5 : sy <= -roomTop + 0.5) ? pulled : 0;
        from = null;
        trail = [];
        rx = ox;
        ry = oy;
        if (turns !== 0) {
            settle(at.x, at.y);
            for (let i = 0; i < Math.abs(turns); i++)
                turnPage(Math.sign(turns));
            return;
        }
        if (stage.moving && zoom > 1 && zoom <= most && Math.hypot(v.x, v.y) > Zoom.rest) {
            vx = v.x;
            vy = v.y;
            return coaster.start();
        }
        settle(at.x, at.y);
    }
    // The glide, a frame of dt seconds
    function coastStep(dt) {
        const bx = Zoom.bounds(zoom, ax), by = Zoom.bounds(zoom, ay);
        rx += vx * dt;
        ry += vy * dt;
        vx = Zoom.coast(vx, dt, rx < bx.lo || rx > bx.hi);
        vy = Zoom.coast(vy, dt, ry < by.lo || ry > by.hi);
        ox = Zoom.give(rx, zoom, ax);
        oy = Zoom.give(ry, zoom, ay);
        if (Math.hypot(vx, vy) < Zoom.rest) {
            coaster.stop();
            settle(frame.width / 2, frame.height / 2);
        }
    }
    // The glide stops; a two-finger move whose end never came is over, and springs back
    function stop() {
        coaster.stop();
        if (!from?.wheel)
            return;
        from = null;
        trail = [];
        settle(frame.width / 2, frame.height / 2);
    }
    // The fingers ask for no offset past an edge: nothing would move if their move ended now
    function inside() {
        return Zoom.past(rx, Zoom.bounds(zoom, ax)) === 0 && Zoom.past(ry, Zoom.bounds(zoom, ay)) === 0;
    }
    // Back between the fit and the top about (px, py), inside the frame, on a spring
    function settle(px, py) {
        const to = Zoom.settle(zoom, ox, oy, px, py, most, ax, ay);
        fitting = to.zoom === 1;
        glide = stage.moving;
        goal = to.zoom;
        zoom = to.zoom;
        ox = to.x;
        oy = to.y;
    }

    // A box of the words' item (ui/LiveText.qml), on the frame: the selection's bubble and the
    // QR codes' chips float there, over the picture and never zoomed with it
    function framed(box) {
        return box === null ? null : {
            "x": ox + (words.x + box.x) * zoom,
            "y": oy + (words.y + box.y) * zoom,
            "w": box.w * zoom,
            "h": box.h * zoom
        };
    }
    // Where they may float, on the frame: the picture as fitted (between the bars for a tall
    // page), the whole stage once it is zoomed in. A picture narrower than a bubble lends it
    // the stage's width, never its height: above the picture is what the pane says of it,
    // under it the pane's own lines.
    readonly property bool narrow: frame.width < Theme.spacingXL * 12
    // The whole stage between its bars
    readonly property var pane: ({
            "x": -frame.x,
            "y": barTop - frame.y,
            "w": width,
            "h": height - barTop - barBottom
        })
    // The part of the picture as fitted that no bar hides, top and bottom on the frame
    readonly property real clearTop: Math.max(0, pane.y)
    readonly property real clearBottom: Math.min(frame.height, pane.y + pane.h)
    readonly property var floor: zoomed ? pane : {
        "x": narrow ? -frame.x : 0,
        "y": clearTop,
        "w": narrow ? width : frame.width,
        "h": clearBottom - clearTop
    }
    // The text's blocks on the frame, each a little grown, as the picture is drawn now: a
    // code's chip stands clear of them.
    readonly property var marked: (words.scan?.blocks ?? []).map(b => Ocr.place(b, words.box))
    function grown(b) {
        return {
            "x": b.x - Theme.spacingXS,
            "y": b.y - Theme.spacingXS,
            "w": b.w + Theme.spacingXS * 2,
            "h": b.h + Theme.spacingXS * 2
        };
    }
    readonly property var taken: marked.map(b => grown(framed(b)))
    // What shows of the picture, on the frame: the frame between the bars as fitted; zoomed
    // in, the part of the stage the picture covers, which is larger than the frame. The Text
    // button and the zoom's pill stand in a corner of it, so they stay in a corner of what
    // is seen rather than float where the fitted picture's corner was.
    readonly property var seen: {
        const left = zoomed ? Math.max(pane.x, ox) : 0, right = zoomed ? Math.min(pane.x + pane.w, ox + frame.width * zoom) : frame.width;
        const top = zoomed && !tall ? Math.max(pane.y, oy) : clearTop, low = zoomed && !tall ? Math.min(pane.y + pane.h, oy + frame.height * zoom) : clearBottom;
        return {
            "x": left,
            "y": top,
            "w": right - left,
            "h": low - top
        };
    }
    // What the Text button keeps clear of: the text and the QR codes as they are drawn now
    // (a tall page scrolls under it, so it keeps the bottom right corner there). The list
    // rests while the picture moves under the fingers, so the button never hops from corner
    // to corner in the middle of a drag.
    readonly property var around: tall ? [] : taken.concat(words.codes.filter(c => c.box !== null).map(c => grown(framed(Ocr.place(c.box, words.box)))))
    property var clear: around
    onAroundChanged: {
        if (!busy)
            clear = around;
    }
    onBusyChanged: {
        if (!busy)
            clear = around;
    }
    readonly property var nook: Ocr.corner({
        "w": textButton.full,
        "h": textButton.rest
    }, seen, Theme.spacingS, clear, zoomPill.visible ? zoomPill.width + Theme.spacingXS : 0)
    // The picture moves under the fingers or glides on
    readonly property bool busy: from !== null || coaster.running

    FrameAnimation {
        id: coaster

        onTriggered: stage.coastStep(frameTime)
    }
    // Two fingers on a pad went quiet and no end came (it went elsewhere): they are done, unless
    // they hold the picture past an edge, or a page slid: resting there, they wait for the end.
    // shortcut: an end that never comes leaves that pull until the next wheel, key or press
    // (stop()); a hover exit could end it too if that ever shows up
    Timer {
        id: lapse

        interval: Zoom.lapse
        onTriggered: {
            if (stage.from?.wheel && stage.inside())
                stage.release(frame.width / 2, frame.height / 2);
        }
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
        stop();
        from = null;
        glide = peering = false;
        zoom = 1;
        ox = oy = 0;
        sy = -roomTop;
        load();
    }
    Component.onCompleted: load()

    Behavior on zoom {
        enabled: stage.glide
        Motion.Spatial {
            easing.bezierCurve: stage.fitting ? Theme.expressiveCurves.expressiveEffects : Theme.expressiveCurves.expressiveDefaultSpatial
        }
    }
    Behavior on ox {
        enabled: stage.glide
        Motion.Spatial {
            easing.bezierCurve: stage.fitting ? Theme.expressiveCurves.expressiveEffects : Theme.expressiveCurves.expressiveDefaultSpatial
        }
    }
    Behavior on oy {
        enabled: stage.glide
        Motion.Spatial {
            easing.bezierCurve: stage.fitting ? Theme.expressiveCurves.expressiveEffects : Theme.expressiveCurves.expressiveDefaultSpatial
        }
    }

    // Beside a picture narrower or flatter than the stage, the wheel and two fingers still reach it
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            const p = mapToItem(frame, wheel.x, wheel.y);
            stage.scroll(wheel, p.x, p.y);
        }
    }

    Item {
        id: frame

        // The room between the bars (all of the stage outside the wide preview)
        readonly property real room: parent.height - stage.roomTop - stage.roomBottom
        // The fitted picture's bottom as it was before the lift
        readonly property real low: stage.roomTop - stage.lift + (room + stage.lift + across(room + stage.lift) * stage.aspect) / 2
        // Its bottom now: where it was while it fits above that, else as low as the frame's own
        // bottom (which the lift never moves) lets it fit, so no empty band is left under it
        readonly property real base: Math.min(stage.roomTop + room, Math.max(low, stage.roomTop + across(room) * stage.aspect))

        // The fitted width in a room r high
        function across(r) {
            return Math.min(parent.width, r * stage.pixels.width / Math.max(1, stage.pixels.height), stage.upscale ? Infinity : stage.pixels.width);
        }

        x: (parent.width - width) / 2
        y: stage.tall ? 0 : base - height
        width: stage.tall ? parent.width : across(base - stage.roomTop)
        height: stage.tall ? parent.height : width * stage.aspect

        // Under the picture's text: what that text leaves. A drag moves a zoomed picture,
        // the pointer without a button leads the loupe.
        MouseArea {
            property point last: Qt.point(0, 0)
            property point down: Qt.point(0, 0)
            // The press moved past a finger's wobble: its release is no click
            property bool moved: false
            // A finger pressed, not the mouse: a second one may come and pinch, which takes it
            // (one finger's own move is the drag handler's, over the stage)
            property bool touched: false

            objectName: "stageBack"
            // Zoomed, the whole stage; its points are the frame's (+ x, y)
            x: clip.x
            y: clip.y
            width: clip.width
            height: clip.height
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            hoverEnabled: true
            preventStealing: stage.zoomed && !touched
            cursorShape: stage.peering ? Qt.BlankCursor : pressed && stage.zoomed ? Qt.ClosedHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
                stage.stop();
                last = down = Qt.point(mouse.x, mouse.y);
                moved = false;
                touched = mouse.source !== Qt.MouseEventNotSynthesized;
            }
            onPositionChanged: mouse => {
                if (!pressed)
                    return stage.hover(mouse.x + x, mouse.y + y, mouse.modifiers);
                moved = moved || Math.hypot(mouse.x - down.x, mouse.y - down.y) > Qt.styleHints.startDragDistance;
                // A finger's move is the drag handler's (over the stage)
                if (!touched)
                    stage.drag(mouse.x - last.x, mouse.y - last.y);
                last = Qt.point(mouse.x, mouse.y);
            }
            // A click beside the text of a zoomed picture lets the selection go, as it does fitted;
            // two make a double one (Qt's own double click is left unconnected so each counts)
            onClicked: mouse => {
                if (moved)
                    return;
                stage.live?.clear();
                stage.tap(mouse.x + x, mouse.y + y);
            }
            // The wheel is taken here and on the words above, as the shell's own areas take it: a
            // WheelHandler on the frame got nothing in the Island
            onWheel: wheel => stage.scroll(wheel, wheel.x + x, wheel.y + y)
            onExited: stage.peering = false
        }

        // The fitted picture is clipped to its frame; zoomed in, to the whole stage
        ClippingRectangle {
            id: clip

            objectName: "stageClip"
            x: stage.zoomed ? -frame.x : 0
            y: stage.zoomed ? -frame.y : 0
            width: stage.zoomed ? stage.width : frame.width
            height: stage.zoomed ? stage.height : frame.height
            radius: Theme.cornerRadiusL
            color: "transparent"

            Item {
                id: sheet

                x: stage.ox - clip.x
                y: stage.oy - clip.y
                width: frame.width
                height: frame.height
                scale: stage.zoom
                transformOrigin: Item.TopLeft

                Image {
                    id: first

                    // A tall page: all of it, scrolled to sy
                    y: stage.tall ? -stage.sy : 0
                    width: parent.width
                    height: stage.pageHeight
                    visible: stage.photo === first
                    fillMode: Image.PreserveAspectCrop
                    smooth: !stage.crisp
                    asynchronous: true
                    cache: stage.cache
                    onStatusChanged: stage.landed(first)
                }

                Image {
                    id: second

                    y: stage.tall ? -stage.sy : 0
                    width: parent.width
                    height: stage.pageHeight
                    visible: stage.photo === second
                    fillMode: Image.PreserveAspectCrop
                    smooth: !stage.crisp
                    asynchronous: true
                    cache: stage.cache
                    onStatusChanged: stage.landed(second)
                }

                // What its owner lays over the picture (a video playing over its poster): it zooms,
                // moves and is clipped with it, under its words
                Item {
                    id: overlay

                    anchors.fill: parent
                }

                // Its text, selectable where it is drawn: it zooms with the picture
                LiveText {
                    id: words

                    y: stage.tall ? -stage.sy : 0
                    width: parent.width
                    height: stage.pageHeight
                    live: stage.live
                    liveKey: stage.liveKey
                    moving: stage.moving
                    zoom: stage.zoom
                    zoomed: stage.zoomed
                    blank: stage.peering
                    onWheeled: (x, y, wheel) => {
                        const p = words.mapToItem(frame, x, y);
                        stage.scroll(wheel, p.x, p.y);
                    }
                    onTapped: (x, y) => {
                        const p = words.mapToItem(frame, x, y);
                        stage.tap(p.x, p.y);
                    }
                    onHovered: (x, y, modifiers) => {
                        const p = words.mapToItem(frame, x, y);
                        stage.hover(p.x, p.y, modifiers);
                    }
                }
            }
        }

        // A QR code's chip, the Text button and the selection's bubble: over the picture, at
        // their own size whatever the zoom. The bubble is over the other two, and the button
        // stands down while the bubble covers its corner.
        Repeater {
            model: words.codes

            LiveTextChip {
                required property var modelData

                // The frame's parent is the stage: here "stage" alone would be the chip's own property
                stage: frame.parent
                code: modelData
                box: modelData.box !== null && words.box.scale > 0 ? frame.parent.framed(Ocr.place(modelData.box, words.box)) : null
                room: frame.parent.floor
                // Clear of the text and of the Text button, at its widest
                avoid: frame.parent.taken.concat([{
                        "x": textButton.nook === 1 ? textButton.x : textButton.x + textButton.width - textButton.full,
                        "y": textButton.y,
                        "w": textButton.full,
                        "h": textButton.height
                    }])
                dock: Qt.rect(textButton.x, textButton.y, textButton.width, textButton.height)
                hung: frame.parent.nook.at === 2
                aimed: words.hotCode === index
            }
        }

        LiveTextButton {
            id: textButton

            stage: stage
            room: Math.min(frame.width, frame.height)
            // In the corner the text and the codes leave free (core/Ocr.js corner); it widens
            // towards the picture's middle
            nook: stage.nook.at
            x: nook === 1 ? stage.nook.x : stage.nook.x + full - width
            y: stage.nook.y
            covered: bubble.shows && Ocr.meet({
                "x": bubble.x,
                "y": bubble.y,
                "w": bubble.width,
                "h": bubble.height
            }, {
                "x": x,
                "y": y,
                "w": width,
                "h": height
            })
        }

        LiveTextBubble {
            id: bubble

            stage: stage
            box: stage.framed(words.chosenBox)
            room: stage.floor
            outer: stage.pane
            busy: stage.busy || words.dragging || words.pinned !== null
        }

        // How large the picture is shown, of its own pixels; a click fits it again
        Rectangle {
            id: zoomPill

            objectName: "zoomPill"
            // In the Text button's corner of what is seen (core/Ocr.js corner), on its outer side
            x: stage.nook.at === 1 ? stage.seen.x + Theme.spacingS : stage.seen.x + stage.seen.w - width - Theme.spacingS
            y: stage.nook.at === 2 ? stage.seen.y + Theme.spacingS : stage.seen.y + stage.seen.h - height - Theme.spacingS
            visible: stage.zoomed && stage.pill
            width: percent.implicitWidth + Theme.spacingM * 2
            height: Theme.buttonHeightS
            radius: height / 2
            color: Theme.withAlpha(Theme.surfaceContainerHighest, 0.92)

            StyledText {
                id: percent

                anchors.centerIn: parent
                text: I18n.trFor("shelf", "%1 %").arg(Zoom.percent(stage.zoom, stage.pixels.width, frame.width))
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightMedium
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
            border.width: Theme.outlineWidth
            border.color: Theme.withAlpha(Theme.surfaceText, 0.85)

            Image {
                x: loupe.size / 2 - loupe.looks.x * width
                // A tall page's point is sy further down it
                y: loupe.size / 2 - (loupe.looks.y * frame.height + (stage.tall ? stage.sy : 0)) * loupe.times
                width: frame.width * loupe.times
                height: stage.pageHeight * loupe.times
                source: loupe.visible ? stage.source : ""
                fillMode: Image.PreserveAspectCrop
                smooth: !Zoom.crisp(loupe.times, stage.photo.sourceSize.width, frame.width)
                cache: stage.cache
            }
            // Its rim, drawn inside the clip so it shows on a light picture and a dark one
            Rectangle {
                id: rim

                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: Theme.outlineWidthFocused
                border.color: Theme.withAlpha(Theme.surface, 0.9)
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: Theme.spacingXXS
                radius: width / 2
                color: "transparent"
                border.width: Theme.outlineWidth
                border.color: Theme.primary
            }
            // Its pointer: the middle of the loupe
            Rectangle {
                anchors.centerIn: parent
                width: 6
                height: 6
                radius: width / 2
                color: "transparent"
                border.width: Theme.outlineWidth
                border.color: Theme.primary
            }
        }
    }

    // Over the picture and its words, so a pinch is seen before they take the fingers: a
    // touchpad's (its centroid is the pointer, its translation bogus) or a touchscreen's,
    // whose centroid also moves the picture. One finger and the mouse go through, but for one
    // finger moving a zoomed picture. The whole stage, beside the picture too.
    Item {
        id: fingers

        anchors.fill: parent

        // One finger on a zoomed picture moves it as two do (rubber, glide): a handler, so the
        // list behind cannot steal it (a press that keeps its grab would keep it from the pinch
        // too), while a second finger still turns it into a pinch. A finger pressed on a word
        // selects instead (ui/LiveText.qml)
        DragHandler {
            property point was: Qt.point(0, 0)

            objectName: "stageDrag"
            target: null
            enabled: stage.zoomed && !words.held
            acceptedDevices: PointerDevice.TouchScreen
            maximumPointCount: 1
            onActiveChanged: {
                was = Qt.point(0, 0);
                if (!active)
                    stage.release(frame.width / 2, frame.height / 2);
            }
            onActiveTranslationChanged: {
                if (!active)
                    return;
                stage.pan(activeTranslation.x - was.x, activeTranslation.y - was.y);
                was = Qt.point(activeTranslation.x, activeTranslation.y);
            }
        }

        PinchHandler {
            objectName: "stagePinch"
            target: null
            // The centroid in the picture's frame
            function at() {
                return fingers.mapToItem(frame, centroid.position.x, centroid.position.y);
            }

            onActiveChanged: {
                const p = at();
                active ? stage.pinchStart(p.x, p.y, centroid.device?.type === PointerDevice.TouchPad) : stage.release(p.x, p.y);
            }
            onActiveScaleChanged: {
                if (active)
                    stage.pinchMove(activeScale, at().x, at().y);
            }
            onCentroidChanged: {
                if (active)
                    stage.pinchMove(activeScale, at().x, at().y);
            }
        }
    }
}
