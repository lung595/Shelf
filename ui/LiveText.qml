import QtQuick
import QtQuick.Shapes
import qs.Common
import "../core/Ocr.js" as Ocr

// The text tesseract read in a picture (run/Ocr.qml), laid over it where each word is drawn.
// At rest nothing is drawn: the picture stays clean, as in Apple's Live Text. While tesseract
// reads, a light sheen crosses the picture (no veil over it); when its words arrive, the
// paragraphs found light up in reading order, once per picture, then fade back to nothing (no
// sheen and no glint when DMS's motion is off). The pointer over a paragraph shows only that
// paragraph. With the Text button on (ui/LiveTextButton.qml, live.shown) every paragraph
// shows, each as one smooth shape hugging all its lines (core/Ocr.js shape and outline), the
// entries of a list each their own: a soft fill with no line
// around it and light enough for the letters to read through, a veil that lifts a dark
// picture under a tint of the theme's hue that shows on a light one. A thin line runs under each link, address, date
// or number and a frame around each QR code. The words the face's search finds are tinted whatever the mode. A click on a word
// takes its block, a click on a block already taken takes all the text, a click beside the
// text lets it go; a link, an address, a date or a number is taken alone first. A drag selects
// from letter to letter in reading order (a word's letters are taken as equally wide), Shift
// with a click stretches the selection, and a resting selection has a handle at each end to
// drag. What a selection offers floats over it (ui/LiveTextBubble.qml). Fills the picture as
// drawn; it also finds the picture inside a wider item (PreserveAspectFit).
Item {
    id: text

    // The reader (run/Ocr.qml), null where there is none (a made-up row)
    required property var live
    // This picture's key there: its words show only while the reader holds them
    required property string liveKey
    required property bool moving
    // How many times its fitted size the picture is drawn (ui/Zoomable.qml): the handles and
    // the lines keep their size on screen
    property real zoom: 1

    readonly property var scan: live && live.done && live.done.key === liveKey ? live.done.scan : null
    readonly property bool has: scan !== null && scan.words.length > 0
    readonly property var codes: scan?.codes ?? []
    // Text mode: the Text button is on
    readonly property bool shown: scan !== null && live.shown
    // Where the page sits in this item; turned: text in columns, read turned (core/Ocr.js turn)
    readonly property var box: Ocr.fit(scan?.width ?? 0, scan?.height ?? 0, width, height, scan?.turned === true)
    // The selection, [first, last] word, null for none
    readonly property var pick: has ? Ocr.range(scan, live.anchor, live.head) : null
    // Its rows on the page, one per line (core/Ocr.js rows), and its two carets
    readonly property var chosenRows: pick ? Ocr.rows(scan, pick[0], pick[1], live.lead, live.trail) : []
    readonly property var carets: pick ? Ocr.ends(scan, pick[0], pick[1], live.lead, live.trail) : null
    // The box around the selection on this item, null for none: its bubble floats beside it
    readonly property var chosenBox: chosenRows.length > 0 ? Ocr.place(Ocr.bounds(chosenRows), box) : null
    // The theme's own hue at a middle lightness: a picture may be light or dark whatever the
    // theme is, and this reads on both
    readonly property color tone: Theme.primary
    readonly property color ink: Qt.hsla(tone.hslHue, Math.max(0.6, tone.hslSaturation), 0.55, 1)
    // The handles' colour: the same hue, darker than the selection's fill in either theme. A
    // dark theme's primary is as light as that fill, and a stem drawn in it vanishes on it.
    readonly property color grip: Qt.hsla(tone.hslHue, Math.max(0.6, tone.hslSaturation), 0.42, 1)
    // An outline's margin around its words, in screen pixels whatever the zoom
    readonly property real pad: Theme.spacingXS / zoom
    // What fills a paragraph shown: white, which lifts a dark picture and leaves a light one
    // as it is, then the theme's hue made light, which tints a light one and never darkens
    // the pale letters of a dark one. No line around it: dozens of outlined labels on a
    // screenshot read as wireframes.
    readonly property color veil: Theme.withAlpha(Theme.contrastLight, 0.08)
    readonly property color tint: Qt.hsla(tone.hslHue, Math.max(0.6, tone.hslSaturation), 0.68, 0.18)
    // What text mode and the glint draw: each block's rows (core/Ocr.js shape)
    readonly property var parts: has ? (scan.blocks ?? []).map(b => b.rows) : []
    // The glint, 0 to 1: each wave of paragraphs lights up and fades in its turn as beat runs
    property real beat: 0
    readonly property real glintMs: 5 * 45 + Theme.expressiveDurations.expressiveFastEffects + Theme.expressiveDurations.expressiveEffects + Theme.expressiveDurations.expressiveSlowEffects
    // The reader waits or runs for this picture: nothing found yet, nothing failed
    readonly property bool seeking: live !== null && live.target !== null && live.target.key === liveKey && live.done === null && !live.failed
    // The block under the pointer, [first, last] word, null for none; the link, address, date
    // or number under it; the QR code under it (its index), -1 for none
    property var hot: null
    property var hotEntity: null
    property int hotCode: -1

    // The picture is zoomed in (ui/Preview.qml): a press beside the words is left to what lies
    // under, which moves the picture
    property bool zoomed: false
    // The loupe is out: it draws its own pointer
    property bool blank: false
    // The pointer moved without a button, with these keys held: the preview's loupe follows it
    signal hovered(real x, real y, int modifiers)
    // The wheel turned over the words (its event): the preview zooms or moves about that point
    signal wheeled(real x, real y, var wheel)
    // A click or tap beside the words: two make a double one, which zooms the preview in or
    // fits it again about that point
    signal tapped(real x, real y)
    // A finger pressed on a word: its drag selects, the zoomed preview does not move under it
    // (ui/Zoomable.qml); a second finger still pinches
    property bool held: false
    // Where in the text a drag began
    property var origin: null
    // A handle is being dragged: the caret of the other end, which stays; null otherwise
    property var pinned: null

    // The preview harness and the tests find it by this name
    objectName: "liveText"
    visible: has || seeking || codes.length > 0

    // An outline's margin around a line h tall on this item: never more than a third of the
    // line, so the shape of a small label stops short of the icon beside it
    function margin(h) {
        return Math.min(text.pad, h * 0.3);
    }
    // A selection's margin before its first letter and after its last: less than half the
    // space between two words, so neither its fill nor a handle's stem touches the word beside
    function edge(h) {
        return Math.min(text.pad, h * 0.12);
    }
    // Rows of the page as one outline on this item (core/Ocr.js outline), its corners rounded
    // by a share of a line's height
    // rise: its margin above and under, the same as on its sides when not given (0: a
    // selection, whose sides take the smaller margin of edge()). Columns are outlined as the
    // lines they are read as, then turned back (turnPath), so a paragraph stays one shape
    function trace(rows, rise) {
        const at = rows.map(r => Ocr.place(r, text.box, true));
        const d = Ocr.outline(at, rise === 0 ? text.edge(at[0]?.h ?? 0) : text.margin(at[0]?.h ?? 0), Math.min(Theme.cornerRadiusS / text.zoom, (at[0]?.h ?? 0) / 2.5), rise);
        return text.box.turned ? Ocr.turnPath(d, text.box) : d;
    }
    // The outline of the parts of one wave of six: part i is in wave floor(i * 6 / n), so a
    // dense screenshot costs six shapes, as a short note does
    function wave(k) {
        return text.parts.filter((p, i) => Math.floor(i * 6 / text.parts.length) === k).map(p => text.trace(p)).join("");
    }
    // How lit wave k is at this beat: up in a moment, held, then slowly down, each wave 45 ms
    // after the one before
    function lit(k) {
        const d = Theme.expressiveDurations, t = text.beat * text.glintMs - k * 45;
        const up = Math.max(1, d.expressiveFastEffects), hold = d.expressiveEffects;
        return text.beat <= 0 || t <= 0 ? 0 : t < up ? t / up : t < up + hold ? 1 : Math.max(0, 1 - (t - up - hold) / Math.max(1, d.expressiveSlowEffects));
    }

    // The search: a slanted sheen of the theme's hue crossing the picture from left to right
    // again and again for as long as it is read (20 s at most, run/Ocr.qml), only while the
    // face moves. Nothing dims the picture. It fades in, and fades out on its way once the
    // words are there, rather than stop dead.
    Item {
        id: search

        anchors.fill: parent
        objectName: "liveSweep"
        clip: true
        visible: opacity > 0
        opacity: text.seeking && text.moving ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveEffects
            }
        }

        Item {
            id: band

            // 0: wholly left of the picture; 1: wholly right of it
            property real pos: 0

            // The preview harness finds it by this name
            objectName: "liveSheen"

            width: Math.max(Theme.spacingXL * 3, parent.width * 0.3)
            // Taller than the picture, so its slanted ends stay out of sight
            height: parent.height * 1.6
            x: -width * 1.5 + (parent.width + width * 3) * pos
            y: -parent.height * 0.3
            rotation: 14

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: Theme.withAlpha(text.ink, 0)
                    }
                    GradientStop {
                        position: 0.85
                        color: Theme.withAlpha(Qt.lighter(text.ink, 1.3), 0.2)
                    }
                    GradientStop {
                        position: 1
                        color: Theme.withAlpha(text.ink, 0)
                    }
                }
            }
            // Its leading edge, brighter
            Rectangle {
                x: parent.width * 0.85
                width: 1.5
                height: parent.height
                color: Theme.withAlpha(Qt.lighter(text.ink, 1.6), 0.55)
            }

            SequentialAnimation {
                running: search.visible
                loops: Animation.Infinite

                NumberAnimation {
                    target: band
                    property: "pos"
                    from: 0
                    to: 1
                    duration: Theme.expressiveDurations.expressiveSlowEffects * 3
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Theme.expressiveCurves.emphasizedDecel
                }
                PauseAnimation {
                    duration: Theme.expressiveDurations.expressiveEffects
                }
            }
        }
    }

    onScanChanged: {
        glint.stop();
        beat = 0;
        hot = hotEntity = pinned = null;
        hotCode = -1;
        // Once per picture, however often its row is shown again
        if (!scan || scan.words.length === 0 && (scan.codes ?? []).length === 0 || scan.hinted)
            return;
        scan.hinted = true;
        if (moving)
            glint.restart();
    }

    NumberAnimation {
        id: glint

        target: text
        property: "beat"
        from: 0
        to: 1
        duration: text.glintMs
        // Over: nothing stays lit
        onFinished: text.beat = 0
    }

    // How much of every paragraph shows: all of it in text mode
    property real reveal: shown ? 1 : 0
    Behavior on reveal {
        enabled: text.moving
        Motion.Effect {}
    }

    // The paragraphs found, six waves of outlines: lit for a moment when the words arrive,
    // all shown in text mode, nothing at rest
    Repeater {
        model: text.has ? 6 : 0

        Shape {
            id: flock

            required property int index
            readonly property real glow: Math.max(text.reveal, text.lit(index))
            readonly property string outline: text.wave(index)

            objectName: "liveWave"
            anchors.fill: parent
            visible: glow > 0 && outline !== ""
            opacity: glow
            // It lands from a hair smaller, about the picture's middle
            scale: text.moving ? 0.985 + 0.015 * glow : 1
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: text.veil
                strokeColor: "transparent"
                PathSvg {
                    path: flock.outline
                }
            }
            ShapePath {
                fillColor: text.tint
                strokeColor: "transparent"
                PathSvg {
                    path: flock.outline
                }
            }
        }
    }

    // The paragraph under the pointer, alone: at rest and in text mode
    Shape {
        id: hover

        property string outline: ""
        readonly property bool on: text.hot !== null && text.pick === null && !text.dragging

        objectName: "liveHover"
        anchors.fill: parent
        visible: on || opacity > 0
        opacity: on ? 1 : 0
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            enabled: text.moving
            NumberAnimation {
                duration: Theme.expressiveDurations.expressiveFastEffects
            }
        }
        // Kept while it fades out: the pointer has left the block by then
        Connections {
            target: text
            function onHotChanged() {
                if (text.hot !== null && text.scan)
                    hover.outline = text.trace(text.scan.blocks?.[Number(text.scan.lines[text.scan.words[text.hot[0]].line].block)]?.rows ?? []);
            }
        }

        // Over a paragraph already shown (text mode) it only deepens it a little
        ShapePath {
            fillColor: text.shown ? "transparent" : Theme.withAlpha(Theme.contrastLight, 0.14)
            strokeColor: "transparent"
            PathSvg {
                path: hover.outline
            }
        }
        ShapePath {
            fillColor: Theme.withAlpha(text.ink, text.shown ? 0.12 : 0.2)
            strokeColor: "transparent"
            PathSvg {
                path: hover.outline
            }
        }
    }

    // A QR code: a frame around it, in text mode or under the pointer (its chip is
    // ui/LiveTextChip.qml), and for a moment with the last wave of the glint
    Repeater {
        model: text.box.scale > 0 ? text.codes : []

        Shape {
            id: code

            required property var modelData
            required property int index
            readonly property bool on: text.shown || text.hotCode === index || text.lit(5) > 0

            objectName: "liveCode"
            anchors.fill: parent
            visible: modelData.box !== null && (on || opacity > 0)
            opacity: on ? 1 : 0
            preferredRendererType: Shape.CurveRenderer

            Behavior on opacity {
                enabled: text.moving
                Motion.Effect {}
            }

            ShapePath {
                fillColor: Theme.withAlpha(text.ink, 0.1)
                strokeColor: text.ink
                strokeWidth: 2 / text.zoom
                PathSvg {
                    path: code.modelData.box ? Ocr.outline([Ocr.place(code.modelData.box, text.box)], text.pad * 2, Theme.cornerRadiusM / text.zoom) : ""
                }
            }
        }
    }

    readonly property var none: ({ "x": 0, "y": 0, "w": 0, "h": 0 })

    // The words the search finds, each tinted more than a selection, at rest too
    Repeater {
        model: text.has ? text.live.hits : []

        Rectangle {
            required property int modelData
            readonly property int hit: modelData
            // The words may leave before this box does
            readonly property var at: Ocr.place(text.scan?.words[modelData] ?? text.none, text.box)

            x: at.x - text.pad / 2
            y: at.y - text.pad / 2
            width: at.w + text.pad
            height: at.h + text.pad
            radius: Math.min(height / 4, Theme.cornerRadiusS / text.zoom)
            color: Theme.withAlpha(text.ink, 0.6)
        }
    }

    // A link, an address, a date or a phone number: a line under its words, on each line it
    // is written on, a pixel under the letters and no thicker than a fourteenth of their
    // height (1 to 2 pixels on screen): on the small text of a screenshot a thicker one
    // strikes through the words. In text mode, under the pointer, or when it is what is selected
    Repeater {
        model: {
            const out = [];
            for (const e of text.has ? text.live.entities : [])
                for (const m of e.to < text.scan.words.length ? Ocr.marks(text.scan, e.from, e.to) : [])
                    out.push({ "entity": e, "mark": m });
            return out;
        }

        Rectangle {
            required property var modelData
            readonly property var entity: modelData.entity
            readonly property var at: Ocr.place(modelData.mark ?? text.none, text.box)
            // Its thickness; in a column, the line runs down its left side
            readonly property real thick: Math.max(1, Math.min(2, (text.box.turned ? at.w : at.h) * text.zoom * 0.07)) / text.zoom

            x: text.box.turned ? at.x - 1 / text.zoom - thick : at.x
            y: text.box.turned ? at.y : at.y + at.h + 1 / text.zoom
            width: text.box.turned ? thick : at.w
            height: text.box.turned ? at.h : thick
            radius: height / 2
            color: Theme.withAlpha(text.ink, 0.7)
            // By its first word: the model holds a copy of the entity, not the entity itself
            visible: text.shown || text.hotEntity?.from === entity.from || text.live.entity?.from === entity.from
        }
    }

    // The selection: one outline around all it holds, filled and with no line around it,
    // and no margin above or under: on close lines either would cross the letters of the
    // line above, which then read as struck through
    Shape {
        id: mark

        // A click's selection lands from a hair smaller, about its own middle (pop)
        property real grown: 1

        objectName: "liveMark"
        anchors.fill: parent
        visible: text.pick !== null
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            readonly property var around: text.chosenBox ?? text.none

            origin.x: around.x + around.w / 2
            origin.y: around.y + around.h / 2
            xScale: mark.grown
            yScale: mark.grown
        }

        ShapePath {
            // Light enough for dark letters on a mid-tone page (a photographed sheet) to read through
            fillColor: Theme.withAlpha(text.ink, 0.3)
            strokeColor: "transparent"
            PathSvg {
                path: text.trace(text.chosenRows, 0)
            }
        }

        ParallelAnimation {
            id: pop

            Motion.Effect {
                target: mark
                property: "opacity"
                from: 0
                to: 1
            }
            Motion.Spatial {
                target: mark
                property: "grown"
                from: 0.97
                to: 1
            }
        }
    }

    // Where the last press was, and whether the pointer moved far enough from it to select
    property point from: Qt.point(0, 0)
    property bool dragging: false
    // The press came with Shift on a selection: it stretches it, and its release selects nothing
    property bool stretch: false
    // The pointer is on a word
    property bool over: false

    // The word under a point of this item, its box a little larger than drawn; -1 for none
    function wordAt(x, y) {
        const p = Ocr.toPage(x, y, box);
        return has ? Ocr.wordAt(scan, p.x, p.y, Theme.spacingXS / box.scale) : -1;
    }

    function nearest(x, y) {
        const p = Ocr.toPage(x, y, box);
        return Ocr.near(scan, p.x, p.y);
    }

    // The QR code under a point of this item, -1 for none
    function codeAt(x, y) {
        const p = Ocr.toPage(x, y, box);
        return codes.findIndex(c => c.box !== null && p.x >= c.box.x && p.x <= c.box.x + c.box.w && p.y >= c.box.y && p.y <= c.box.y + c.box.h);
    }

    // The pointer's moves, as functions so tests play them without a pointer. A press selects
    // nothing yet: it may be the start of a drag
    function press(x, y, shift) {
        from = Qt.point(x, y);
        dragging = false;
        stretch = shift && pick !== null;
        if (stretch)
            live.take(live.anchor, nearest(x, y));
    }

    function caretAt(x, y) {
        const p = Ocr.toPage(x, y, box);
        return Ocr.caret(scan, p.x, p.y);
    }

    function move(x, y, held) {
        const on = wordAt(x, y);
        over = on >= 0;
        hot = on >= 0 && !held ? Ocr.blockOf(scan, on) : null;
        hotEntity = on >= 0 && !held ? Ocr.entityAt(live.entities, on) : null;
        hotCode = held ? -1 : codeAt(x, y);
        if (!held || !has)
            return;
        if (!dragging) {
            if (Math.abs(x - from.x) + Math.abs(y - from.y) < Qt.styleHints.startDragDistance)
                return;
            dragging = true;
            // A drag starts in the word nearest to the press, at the letter under it; with
            // Shift it stretches what is selected, by whole words
            origin = stretch ? null : caretAt(from.x, from.y);
        }
        if (origin === null)
            return live.take(live.anchor, nearest(x, y));
        // From letter to letter: a word is cut where the pointer is. Not one letter between
        // the two ends yet: nothing is selected
        if (!live.stretch(origin, caretAt(x, y)))
            live.clear();
    }

    // A click (a release that was no drag): the link, address or number the word is part of,
    // else the word's block, all the text when that block is what is selected already, nothing
    // beside the text
    function release(x, y) {
        const dragged = dragging;
        dragging = false;
        if (dragged || stretch)
            return;
        const on = wordAt(x, y);
        if (on < 0)
            return live.clear();
        const block = Ocr.blockOf(scan, on);
        const same = to => pick !== null && pick[0] === to[0] && pick[1] === to[1];
        if (moving)
            pop.restart();
        if (same(block))
            return live.selectAll();
        // A link, an address or a number is taken alone first; a click on it again takes its
        // block, as a click on any word does
        const item = Ocr.entityAt(live.entities, on);
        const take = item !== null && !same([item.from, item.to]) ? [item.from, item.to] : block;
        live.take(take[0], take[1]);
    }

    // A handle's drag, as functions for the tests too: grab the start (0) or the end (1) of
    // the selection, pull it to a point of this item, let it go. The other end stays; pulled
    // past it, the two swap.
    function grab(end) {
        pinned = carets ? carets[1 - end] : null;
    }
    function pull(x, y) {
        if (pinned !== null)
            live.stretch(pinned, caretAt(x, y));
    }
    function drop() {
        pinned = null;
    }

    MouseArea {
        // A finger pressed, not the mouse: a second one may come and pinch, which takes it
        property bool touched: false

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: !touched
        enabled: text.has || text.codes.length > 0
        // An I-beam over the text, a hand over what opens, the arrow beside it
        cursorShape: text.blank ? Qt.BlankCursor : (text.hotEntity !== null || text.hotCode >= 0) && !text.dragging ? Qt.PointingHandCursor : text.dragging || text.over ? Qt.IBeamCursor : Qt.ArrowCursor
        onPressed: mouse => {
            touched = mouse.source !== Qt.MouseEventNotSynthesized;
            if (text.zoomed && text.wordAt(mouse.x, mouse.y) < 0)
                mouse.accepted = false;
            else
                text.press(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0);
            text.held = touched && mouse.accepted;
        }
        onPositionChanged: mouse => {
            text.move(mouse.x, mouse.y, pressed);
            if (!pressed)
                text.hovered(mouse.x, mouse.y, mouse.modifiers);
        }
        onReleased: mouse => {
            text.held = false;
            const beside = !text.dragging && !text.stretch && text.wordAt(mouse.x, mouse.y) < 0;
            text.release(mouse.x, mouse.y);
            if (beside)
                text.tapped(mouse.x, mouse.y);
        }
        onCanceled: text.dragging = text.held = false
        onWheel: wheel => text.wheeled(wheel.x, wheel.y, wheel)
        onExited: {
            text.over = false;
            text.hot = text.hotEntity = null;
            text.hotCode = -1;
        }
    }

    // The selection's two handles, once it rests: a thin stem as tall as its line, on the outer
    // edge of the selection's fill (a margin before the first letter, after the last), with a
    // round knob wholly above the first line and wholly under the last one, so neither covers
    // a letter. The knob is 12 pixels on screen whatever the zoom, the theme and the picture:
    // the theme's hue made dark (grip) in a white ring over a soft shadow, which reads on a
    // light picture, on a dark one and on the selection's own fill. A drag moves that end from letter to letter.
    Repeater {
        model: 2

        Item {
            id: handle

            required property int index
            readonly property bool last: index === 1
            readonly property var caret: text.carets ? Ocr.caretBox(text.scan, text.carets[index]) : null
            readonly property var at: Ocr.place(caret ? { "x": caret.x, "y": caret.y, "w": 0, "h": caret.h } : text.none, text.box)
            // In a column the handle lies across it, a quarter turned: its stem from the
            // column's right edge, the start's knob to its right, the end's to its left
            readonly property bool turned: text.box.turned
            // How thick its line is, on this item and on screen
            readonly property real thick: turned ? at.w : at.h
            readonly property real line: thick * text.zoom
            // The knob grows a little while it is held
            property real knob: (grip.pressed ? 14 : 12) / text.zoom
            readonly property bool on: text.pick !== null && (!text.dragging || text.pinned !== null)

            objectName: last ? "liveHandleEnd" : "liveHandleStart"
            x: turned ? at.x + at.w : at.x + (last ? 1 : -1) * text.edge(thick)
            y: turned ? at.y + (last ? 1 : -1) * text.edge(thick) : at.y
            height: thick
            transform: Rotation {
                angle: handle.turned ? 90 : 0
            }
            visible: on || scale > 0
            scale: on ? 1 : 0
            transformOrigin: last ? Item.Bottom : Item.Top

            Behavior on scale {
                enabled: text.moving
                Motion.Spatial {}
            }
            Behavior on knob {
                enabled: text.moving
                Motion.Spatial {}
            }

            // The stem runs from the line's far edge into the knob's middle, so the two read
            // as one shape, over a white halo a pixel wider that keeps it on a dark picture
            Rectangle {
                x: -width / 2
                y: stem.y
                width: stem.width + 2 / text.zoom
                height: stem.height
                radius: width / 2
                color: Theme.withAlpha(Theme.contrastLight, 0.8)
            }
            Rectangle {
                id: stem

                objectName: "liveStem"
                x: -width / 2
                y: handle.last ? 0 : -handle.knob / 2
                width: Math.max(1.5, Math.min(2, handle.line * 0.12)) / text.zoom
                height: parent.height + handle.knob / 2
                radius: width / 2
                color: text.grip
            }
            // The knob's shadow: a darker disc a pixel larger and a pixel lower
            Rectangle {
                x: -width / 2
                y: knob.y
                width: handle.knob + 2 / text.zoom
                height: width
                radius: width / 2
                color: Theme.withAlpha(Theme.contrastDark, 0.28)
            }
            Rectangle {
                id: knob

                objectName: "liveKnob"
                x: -width / 2
                y: handle.last ? parent.height : -height
                width: handle.knob
                height: handle.knob
                radius: width / 2
                color: text.grip
                border.width: 1.5 / text.zoom
                border.color: Theme.contrastLight
            }

            // A finger's width around the stem and its knob
            MouseArea {
                id: grip

                x: -width / 2
                y: handle.last ? 0 : -14 / text.zoom
                width: 28 / text.zoom
                height: parent.height + 14 / text.zoom
                // How far above or under the middle of its line the handle was taken: the knob
                // hangs under the line, and must not aim at the line below
                property real lift: 0

                preventStealing: true
                cursorShape: handle.turned ? Qt.SizeVerCursor : Qt.SizeHorCursor
                // Across a column: how far left or right of its middle
                onPressed: mouse => {
                    const p = mapToItem(text, mouse.x, mouse.y);
                    lift = handle.turned ? handle.x - handle.height / 2 - p.x : handle.y + handle.height / 2 - p.y;
                    text.grab(handle.index);
                }
                onPositionChanged: mouse => {
                    const p = mapToItem(text, mouse.x, mouse.y);
                    handle.turned ? text.pull(p.x + lift, p.y) : text.pull(p.x, p.y + lift);
                }
                onReleased: text.drop()
                onCanceled: text.drop()
            }
        }
    }
}
