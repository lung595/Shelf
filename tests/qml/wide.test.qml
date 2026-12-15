import QtQuick
import QtTest
import qs.Common
import "ui"

// The wide preview (Space): a portrait page fills the stage's width and scrolls under the bars,
// then turns at its end; a picture fits whole between the bars, never past its own pixels; the
// face's header folds away and the bars come, typing brings the header back; the face asks its
// host to grow to the page (ShelfFace.regrow). Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // A portrait page (an A4 sheet as pdftoppm draws one at 96 dpi) and a small picture
    readonly property string sheet: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='794' height='1123'><rect width='794' height='1123' fill='white'/></svg>"
    readonly property string small: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='160' height='100'><rect width='160' height='100' fill='red'/></svg>"
    property int turns: 0

    function wheel(dy) {
        return {
            "angleDelta": Qt.point(0, dy),
            "pixelDelta": Qt.point(0, 0),
            "phase": Qt.NoScrollPhase,
            "inverted": false,
            "modifiers": Qt.NoModifier
        };
    }

    Zoomable {
        id: page

        width: 400
        height: 300
        moving: false
        paged: true
        fill: true
        roomTop: 56
        roomBottom: 56
        source: h.sheet
        onTurnPage: h.turns++
    }
    Zoomable {
        id: picture

        x: 400
        width: 250
        height: 300
        moving: false
        upscale: false
        roomTop: 56
        roomBottom: 56
        source: h.small
    }

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face

        y: 300
        width: 650
        height: 550
        daemon: daemon
    }
    TestCase {
        id: qt

        name: "wide"
        when: false
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            tally.check("a portrait page: tall, the stage's width, its top under the top bar", [page.photo.status === Image.Ready, page.tall, page.fitFrame.width, page.sy], [true, true, 400, -56]);
            tally.check("its height at that width", Math.round(page.pageHeight), Math.round(400 * 1123 / 794));
            // A notch of the wheel down (120) scrolls 60 px
            page.scroll(h.wheel(-120), 200, 150);
        }, () => {
            tally.check("the wheel scrolls the page, it does not turn", [page.sy, h.turns], [4, 0]);
            for (let i = 0; i < 6; i++)
                page.scroll(h.wheel(-120), 200, 150);
        }, () => {
            tally.check("at its foot it stops over the bottom bar", [Math.round(page.sy), h.turns], [Math.round(page.pageHeight - 300 + 56), 0]);
            page.scroll(h.wheel(-120), 200, 150);
        }, () => {
            tally.check("there, the wheel turns it", h.turns, 1);
            page.source = h.sheet + " ";
        }, () => {
            tally.check("the next page starts at its top", page.sy, -56);
            // Zoomed, what is seen runs between the bars (56 to 244), of the page's window at sy
            page.zoomTo(1.5, 200, 150, false);
            page.drag(0, 10000);
            tally.check("zoomed, a tall page's top stops under the top bar", Math.round(page.oy + 56 * 1.5), 56);
            page.drag(0, -10000);
            tally.check("…and its window's foot over the bottom bar", Math.round(page.oy + 300 * 1.5), 244);
            page.pan(0, -100);
            page.trail = [];
            page.release(200, 150);
            tally.check("pulled on past it: no page turns, the rest of the page is below", h.turns, 1);
            page.drag(0, 10000);
            page.pan(0, 100);
            page.trail = [];
            page.release(200, 150);
            tally.check("pulled past its top, scrolled to its top: the page before", h.turns, 2);
            page.fit();
            page.sy = page.syMax;
            page.zoomTo(1.5, 200, 150, false);
            page.drag(0, -10000);
            tally.check("scrolled to its foot and zoomed, the page's foot stops over the bottom bar", Math.round(page.oy + (page.pageHeight - page.sy) * 1.5), 244);
            page.pan(0, -100);
            page.trail = [];
            page.release(200, 150);
            tally.check("…pulled on past it: the next page", h.turns, 3);
            page.fit();
            tally.check("a small picture fits between the bars at its own pixels", [picture.tall, picture.fitFrame.width, picture.fitFrame.y], [false, 160, 56 + (300 - 112 - 100) / 2]);
            picture.upscale = true;
        }, () => {
            tally.check("blown up when allowed: the stage's width", picture.fitFrame.width, 250);
            face.search.forceActiveFocus();
            face.previewing = true;
        }, () => {
            const stage = face.paneOn.shown.stage;
            const bar = h.find(face, o => o.objectName === "zoomButton");
            let head = face.search;
            while (head.parent !== face)
                head = head.parent;
            // The bars float over the stage: the picture fits whole in what room the pane leaves them
            const f = stage?.fitFrame;
            const fits = f !== null && f !== undefined && f.width > 0 && f.width <= stage.width + 0.5 && f.y >= stage.roomTop - 0.5 && f.y + f.height <= stage.height - stage.roomBottom + 0.5;
            tally.check("the header folds, the bars show, the picture fits whole under them", [head.height, stage !== null && !stage.fill && !stage.upscale && !stage.pill && fits, bar !== null && bar.visible], [0, true, true]);
            // The bars lie over the preview: a zoomed picture never covers them nor takes their clicks
            let pane = stage;
            while (pane.parent !== null && pane.objectName !== "paneBack" && !pane.children.some(c => c.objectName === "paneBack"))
                pane = pane.parent;
            let under = stage;
            while (under.parent !== pane)
                under = under.parent;
            let over = bar;
            while (over.parent !== pane)
                over = over.parent;
            tally.check("the bars are drawn over the preview", over.z > under.z, true);
            face.wantWidth = face.wantHeight = 0;
            face.regrow();
            tally.check("a picture wider than the room asks for no more height", face.wantHeight, 0);
            qt.keyClick(Qt.Key_A);
        }, () => {
            tally.check("typing brings the search back and closes the wide preview", [face.previewing, face.search.text], [false, "a"]);
            tally.check("closed, the face asks for nothing", [face.wantWidth, face.wantHeight], [0, 0]);
        }]

    function find(o, test) {
        if (test(o))
            return o;
        for (const child of o.data ?? []) {
            const hit = find(child, test);
            if (hit)
                return hit;
        }
        return null;
    }

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
