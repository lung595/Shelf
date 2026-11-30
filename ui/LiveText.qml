import QtQuick
import qs.Common
import "../core/Ocr.js" as Ocr

// The text tesseract read in a picture (run/Ocr.qml), laid over it where each word is drawn.
// While tesseract reads, a band of light sweeps down the picture; when its words arrive, the
// lines light up one after the other in reading order (once per picture), then stay faintly
// tinted, so what was found shows (no sweep and no cascade when DMS's motion is off). A link,
// an e-mail address or a phone number is underlined: a click takes it alone, and the line under
// the picture (ui/LiveTextLine.qml) offers to open or copy it. The words the face's search
// finds are tinted more than anything else. A click
// on a word takes its block, a click on a block already taken takes all the text, a click
// beside the text lets it go; the block under the pointer is tinted more. A drag still selects
// from letter to letter in reading order (a word's letters are taken as equally wide), and
// Shift with a click stretches the selection. A double
// click is the preview's (it zooms there) and leaves the selection as it was. Fills
// the picture as drawn; it also finds the picture inside a wider item (PreserveAspectFit).
Item {
    id: text

    // The reader (run/Ocr.qml), null where there is none (a made-up row)
    required property var live
    // This picture's key there: its words show only while the reader holds them
    required property string liveKey
    required property bool moving

    readonly property var scan: live && live.done && live.done.key === liveKey ? live.done.scan : null
    readonly property bool has: scan !== null && scan.words.length > 0
    // Where the page sits in this item
    readonly property var box: Ocr.fit(scan?.width ?? 0, scan?.height ?? 0, width, height)
    // The selection, [first, last] word, null for none
    readonly property var pick: has ? Ocr.range(scan, live.anchor, live.head) : null
    // The theme's own hue at a middle lightness: a picture may be light or dark whatever the
    // theme is, and this reads on both
    readonly property color tone: Theme.primary
    readonly property color ink: Qt.hsla(tone.hslHue, Math.max(0.6, tone.hslSaturation), 0.55, 1)
    // The cascade, 0 to 1: each line lights up and fades in its turn as beat runs
    property real beat: 0
    // The reader waits or runs for this picture: nothing found yet, nothing failed
    readonly property bool seeking: live !== null && live.target !== null && live.target.key === liveKey && live.done === null && !live.failed
    // The block under the pointer, [first, last] word, null for none
    property var hot: null

    // The picture is zoomed in (ui/Preview.qml): a press beside the words is left to what lies
    // under, which moves the picture
    property bool zoomed: false
    // The loupe is out: it draws its own pointer
    property bool blank: false
    // A double click, where: the preview zooms there. The pointer moved without a button, with
    // these keys held: the preview's loupe follows it.
    signal twice(real x, real y)
    signal hovered(real x, real y, int modifiers)
    // The wheel turned over the words, so many notches: the preview zooms about that point
    signal wheeled(real x, real y, real notches)
    // When and what the last press found, for a double click to give the selection back
    property real last: 0
    property bool second: false
    property var before: [-1, -1, 0, 0]
    // Where in the text a drag began
    property var origin: null

    // The preview harness and the tests find it by this name
    objectName: "liveText"
    visible: has || seeking

    // The search: a line of light with a soft halo going down the picture and back up, as a
    // scanner's does, for as long as the picture is read (20 s at most, run/Ocr.qml), only while
    // the face moves. The picture dims a little under it; all of it fades in and out.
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

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.12)
        }

        Item {
            id: band

            // 0 at the top edge, 1 at the bottom one
            property real pos: 0

            width: parent.width
            height: Math.max(Theme.spacingXL * 2, parent.height * 0.36)
            y: parent.height * pos - height / 2

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Theme.withAlpha(text.ink, 0)
                    }
                    GradientStop {
                        position: 0.5
                        color: Theme.withAlpha(text.ink, 0.3)
                    }
                    GradientStop {
                        position: 1
                        color: Theme.withAlpha(text.ink, 0)
                    }
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 2
                radius: 1
                color: Theme.withAlpha(Qt.lighter(text.ink, 1.5), 0.95)
            }

            SequentialAnimation on pos {
                running: text.seeking && text.moving
                loops: Animation.Infinite

                NumberAnimation {
                    from: 0
                    to: 1
                    duration: Theme.expressiveDurations.expressiveSlowEffects * 4
                    easing.type: Easing.InOutCubic
                }
                NumberAnimation {
                    from: 1
                    to: 0
                    duration: Theme.expressiveDurations.expressiveSlowEffects * 4
                    easing.type: Easing.InOutCubic
                }
            }
        }
    }

    onScanChanged: {
        glint.stop();
        beat = 0;
        hot = null;
        // Once per picture, however often its row is shown again
        if (!scan || scan.words.length === 0 || scan.hinted)
            return;
        scan.hinted = true;
        if (moving)
            glint.restart();
    }

    Motion.Effect {
        id: glint

        target: text
        property: "beat"
        from: 0
        to: 1
        duration: Theme.expressiveDurations.expressiveSlowEffects * 4
    }

    // One box per line: the selected part of it, or the whole line, faint (more under the
    // pointer's block, and for a moment when the cascade reaches it)
    Repeater {
        model: text.has ? text.scan.lines : []

        Rectangle {
            required property var modelData
            required property int index
            readonly property var cut: text.pick ? Ocr.mark(text.scan, modelData, text.pick[0], text.pick[1], text.live.lead, text.live.trail) : null
            readonly property var at: Ocr.place(cut ?? modelData, text.box)
            readonly property bool hot: text.hot !== null && modelData.from >= text.hot[0] && modelData.to <= text.hot[1]
            readonly property real wave: Math.sin(Math.PI * Math.max(0, Math.min(1, text.beat * 2 - index / (text.scan?.lines.length ?? 1))))

            x: at.x - Theme.spacingXS / 2
            y: at.y - Theme.spacingXS / 2
            width: at.w + Theme.spacingXS
            height: at.h + Theme.spacingXS
            radius: Math.min(height / 4, Theme.cornerRadiusS)
            color: Theme.withAlpha(text.ink, cut ? 0.4 : (hot ? 0.24 : 0.1) + 0.3 * wave)
        }
    }

    readonly property var none: ({ "x": 0, "y": 0, "w": 0, "h": 0 })

    // The words the search finds, each tinted more than a selection
    Repeater {
        model: text.has ? text.live.hits : []

        Rectangle {
            required property int modelData
            readonly property int hit: modelData
            // The words may leave before this box does
            readonly property var at: Ocr.place(text.scan?.words[modelData] ?? text.none, text.box)

            x: at.x - Theme.spacingXS / 2
            y: at.y - Theme.spacingXS / 2
            width: at.w + Theme.spacingXS
            height: at.h + Theme.spacingXS
            radius: Math.min(height / 4, Theme.cornerRadiusS)
            color: Theme.withAlpha(text.ink, 0.6)
        }
    }

    // A link, an address or a phone number: a line under its words
    Repeater {
        model: text.has ? text.live.entities : []

        Rectangle {
            required property var modelData
            readonly property var entity: modelData
            readonly property var first: text.scan?.words[modelData.from]
            readonly property var at: Ocr.place(first ? Ocr.mark(text.scan, text.scan.lines[first.line], modelData.from, modelData.to) : text.none, text.box)

            x: at.x
            y: at.y + at.h
            width: at.w
            height: Math.max(1, Theme.spacingXS / 2)
            color: text.ink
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
        return Ocr.wordAt(scan, p.x, p.y, Theme.spacingXS / box.scale);
    }

    function nearest(x, y) {
        const p = Ocr.toPage(x, y, box);
        return Ocr.near(scan, p.x, p.y);
    }

    // The pointer's moves, as functions so tests play them without a pointer. A press selects
    // nothing yet: it may be the start of a drag
    function press(x, y, shift) {
        const now = Date.now();
        second = now - last < Qt.styleHints.mouseDoubleClickInterval && Math.abs(x - from.x) + Math.abs(y - from.y) < Qt.styleHints.startDragDistance;
        last = second ? 0 : now;
        if (!second)
            before = [live.anchor, live.head, live.lead, live.trail];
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
        if (!held)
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
        // From letter to letter: a word is cut where the pointer is
        const s = Ocr.span(scan, origin, caretAt(x, y));
        // Not one letter between the two ends yet: nothing is selected
        if (Ocr.text(scan, s.lo, s.hi, s.lead, s.trail) === "")
            return live.clear();
        live.anchor = s.lo;
        live.head = s.hi;
        live.lead = s.lead;
        live.trail = s.trail;
    }

    // A click (a release that was no drag): the link, address or number the word is part of,
    // else the word's block, all the text when that block is what is selected already, nothing
    // beside the text
    function release(x, y) {
        const dragged = dragging;
        dragging = false;
        if (dragged || stretch)
            return;
        // A double click zooms and selects nothing: what its first click took is given back
        if (second) {
            live.take(before[0], before[1]);
            live.lead = before[2];
            live.trail = before[3];
            return twice(x, y);
        }
        const on = wordAt(x, y);
        if (on < 0)
            return live.clear();
        const block = Ocr.blockOf(scan, on);
        const same = to => pick !== null && pick[0] === to[0] && pick[1] === to[1];
        if (same(block))
            return live.selectAll();
        // A link, an address or a number is taken alone first; a click on it again takes its
        // block, as a click on any word does
        const item = Ocr.entityAt(live.entities, on);
        const take = item !== null && !same([item.from, item.to]) ? [item.from, item.to] : block;
        live.take(take[0], take[1]);
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        enabled: text.has
        cursorShape: text.blank ? Qt.BlankCursor : text.dragging ? Qt.IBeamCursor : text.over ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => {
            if (text.zoomed && text.wordAt(mouse.x, mouse.y) < 0)
                mouse.accepted = false;
            else
                text.press(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0);
        }
        onPositionChanged: mouse => {
            text.move(mouse.x, mouse.y, pressed);
            if (!pressed)
                text.hovered(mouse.x, mouse.y, mouse.modifiers);
        }
        onReleased: mouse => text.release(mouse.x, mouse.y)
        onCanceled: text.dragging = false
        onWheel: wheel => text.wheeled(wheel.x, wheel.y, wheel.angleDelta.y / 120)
        onExited: {
            text.over = false;
            text.hot = null;
        }
    }
}
