import QtQuick
import qs.Common
import "../core/Ocr.js" as Ocr

// The text tesseract read in a picture (run/Ocr.qml), laid over it where each word is drawn:
// nothing is painted but the selection, the picture itself shows the words. Drag selects from
// word to word in reading order, a double click takes a word, a triple click its line, Shift
// and a click stretch the selection, a plain click lets it go. The pointer turns into a text
// cursor over a word. The first time a picture's words arrive, its lines glow once, then all
// is calm (no glow when DMS's motion is off). Fills the picture as drawn; it also finds the
// picture inside a wider item (PreserveAspectFit).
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
    // The one glow, 0 to 1 and back to 0 as beat runs
    property real beat: 0
    readonly property real glow: Math.sin(Math.PI * beat)

    // The preview harness and the tests find it by this name
    objectName: "liveText"
    visible: has

    onScanChanged: {
        glint.stop();
        beat = 0;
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

    // One box per line: the selected part of it, or the whole line while the glow passes
    Repeater {
        model: text.has ? text.scan.lines : []

        Rectangle {
            required property var modelData
            readonly property var cut: text.pick ? Ocr.mark(text.scan, modelData, text.pick[0], text.pick[1]) : null
            readonly property var at: Ocr.place(cut ?? modelData, text.box)

            x: at.x - Theme.spacingXS / 2
            y: at.y - Theme.spacingXS / 2
            width: at.w + Theme.spacingXS
            height: at.h + Theme.spacingXS
            radius: Math.min(height / 4, Theme.cornerRadiusS)
            visible: cut !== null || text.glow > 0
            color: Theme.withAlpha(text.ink, cut ? 0.4 : 0.3 * text.glow)
        }
    }

    // Where the last press was, and whether the pointer moved far enough from it to select
    property point from: Qt.point(0, 0)
    property bool dragging: false
    // 1, 2 or 3: presses in a row at the same place
    property int clicks: 0
    property real last: 0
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

    // The pointer's three moves, as functions so tests play them without a pointer
    function press(x, y, shift) {
        const now = Date.now();
        const again = now - last < Qt.styleHints.mouseDoubleClickInterval && Math.abs(x - from.x) + Math.abs(y - from.y) < Qt.styleHints.startDragDistance;
        clicks = again ? clicks % 3 + 1 : 1;
        last = now;
        from = Qt.point(x, y);
        dragging = false;
        const on = wordAt(x, y);
        if (shift && pick !== null) {
            live.head = nearest(x, y);
        } else if (clicks === 2 && on >= 0) {
            live.anchor = live.head = on;
        } else if (clicks === 3 && on >= 0) {
            const line = Ocr.lineOf(scan, on);
            live.anchor = line[0];
            live.head = line[1];
        } else {
            live.clear();
        }
    }

    function move(x, y, held) {
        over = wordAt(x, y) >= 0;
        if (!held)
            return;
        if (!dragging) {
            if (Math.abs(x - from.x) + Math.abs(y - from.y) < Qt.styleHints.startDragDistance)
                return;
            dragging = true;
            // A drag starts at the word nearest to the press; after a double or triple click,
            // or with Shift, it stretches what is selected
            if (pick === null)
                live.anchor = nearest(from.x, from.y);
        }
        live.head = nearest(x, y);
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: text.over || text.dragging ? Qt.IBeamCursor : Qt.ArrowCursor
        onPressed: mouse => text.press(mouse.x, mouse.y, (mouse.modifiers & Qt.ShiftModifier) !== 0)
        onPositionChanged: mouse => text.move(mouse.x, mouse.y, pressed)
        onReleased: text.dragging = false
        onCanceled: text.dragging = false
        onExited: text.over = false
    }
}
