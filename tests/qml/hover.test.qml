import QtQuick
import qs.Common
import "ui"

// The hover's motions (ShelfFace's fx switches). The tab aims at once at the row the pointer
// is on and follows a sweep while the pane's row waits for the rest; a rest scrolls the list only
// to bring a cut row whole, once; the tab leans to a moving pointer and is its row's again at rest, and a
// key goes row to row; the tab stretches on its way, 2.4 rows at most, and ends as
// the row, with no light on its edge; the old preview fades out over the new one, and a picture
// stays until the next is read. Each switch off gives back what was before, and with motion
// off or Reduce motion on everything is there at once. The rows crossed on a quick trip to the
// pane are not chosen, the one the pointer stops on is. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function ev(k) {
        return {
            "key": k,
            "modifiers": Qt.NoModifier,
            "accepted": false
        };
    }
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
    function id(i) {
        return daemon.shelfItems.get(i).id;
    }

    // The pointer goes from row 1 in three samples 30 ms apart, the last one at t: across the
    // list by `wide` of 0.3 of its width each time, down by `tall` rows, entering each row it is on
    function cross(wide, tall, t) {
        for (let i = 0; i < 3; i++) {
            const y = row * (1.5 + i * tall);
            face.aim(list.width * (0.2 + 0.3 * wide * i), y, t - 30 * (2 - i));
            if (i > 0)
                face.rest(Math.floor(y / row));
        }
    }

    property var body: null
    property var list: null
    property var pane: null
    property var ghost: null
    property var hero: null
    // The longest the tab was since it was last reset
    property real longest: 0
    property bool stopped: false
    // How many times a step asked to look again later
    property int waits: 0
    readonly property real row: Theme.listItemHeight
    // A picture of one pixel, to follow the made-up wallpaper
    readonly property string dot: "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }
    Connections {
        target: h.body

        // The edge set last in a frame of the spring: both are of that frame
        function onE1Changed() {
            h.longest = Math.max(h.longest, h.body.span[1] - h.body.span[0]);
        }
        function onLiveChanged() {
            if (!h.body.live)
                h.stopped = true;
        }
    }
    Zoomable {
        id: stage

        width: 200
        height: 200
        visible: false
        hold: true
        moving: false
        source: "file://" + Theme.wallpaperPath
    }
    Image {
        id: again
    }

    // Each step runs, then waits for the face's motion (500 ms at the stub's speed) to settle
    readonly property var steps: [() => {
            h.body = find(face, o => o.objectName === "body");
            h.list = find(face, o => o.positionViewAtIndex !== undefined);
            h.pane = find(face, o => o.freshen !== undefined);
            h.ghost = find(face, o => o.objectName === "ghost");
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined);
            tally.check("every motion is on, and the tab starts on the first row", [face.fxShapeFirst, face.fxSpring, face.fxLiquid, face.fxFollow, face.fxGlide, body.tab, body.tabEnd, body.live], [true, true, true, true, true, 0, row, false]);

            // --- the shape at once, the content at rest
            face.rest(3);
            const first = [face.lead, body.aimed.at, body.goal, face.it.id];
            face.rest(4);
            tally.check("a sweep: the tab aims at each row at once, the pane's row waits", [first, face.lead, body.aimed.at, body.goal, face.it.id, body.live], [[3, 3, row * 3, id(0)], 4, 4, row * 4, id(0), true]);
            face.key(h.ev(Qt.Key_Space));
            tally.check("meanwhile a key acts on the row the pane shows", [face.previewing, face.it.id], [true, id(0)]);
            face.key(h.ev(Qt.Key_Space));
            h.longest = 0;
        }, () => {
            // The spring comes to rest in about 750 ms, more on a loaded machine: wait for it, 3.5 s at most
            if (body.live && ++h.waits < 5)
                return "wait";
            tally.check("at rest the pane shows that row and the tab is exactly on it", [face.lead, face.it.id, body.tab, body.tabEnd, body.live], [-1, id(4), row * 4, row * 5, false]);
            tally.check("on its way the tab was longer than a row, 2.4 rows at most", [h.longest > row + 4, h.longest <= row * 2.4 + 0.01], [true, true]);
            face.rest(2);
            face.rest(4);
        }, () => {
            tally.check("back on the pane's row before the wait ended: the row left is forgotten", [face.lead, face.it.id, body.tab], [-1, id(4), row * 4]);

            // --- a rest never scrolls the list, a click does
            h.height = 330;
        }, () => {
            const cut = Math.floor(list.height / row);
            tally.check("a short list: a row is cut by its edge", cut < 5 && list.height < (cut + 1) * row, true);
            face.show(0);
            face.rest(cut);
            h.stopped = false;
        }, () => {
            const cut = Math.floor(list.height / row);
            tally.check("resting on the cut row makes it current and brings it whole, its tab with it", [face.it.id, list.contentY > 0, body.tabEnd, face.settled], [id(cut), true, body.height, true]);
            face.rest(0);
            tally.check("the row that slid under the still pointer is not chosen", face.lead, -1);
            // As the pointer's next move does
            face.settled = false;
            face.select(cut);
            tally.check("a click shows it whole, and the tab went with the list at once", [list.contentY > 0, body.tabEnd, body.live], [true, body.height, false]);
            face.pinned = false;
            list.contentY = 0;
            face.rest(cut - 1);
        }, () => {
            const cut = Math.floor(list.height / row);
            face.rest(cut);
        }, () => {
            tally.check("rested on again: it comes whole again", list.contentY > 0, true);
            face.settled = false;
            face.key(h.ev(Qt.Key_Up));
            face.key(h.ev(Qt.Key_Down));
        }, () => {
            tally.check("a key has the list follow the current row again", list.contentY > 0, true);
            h.height = 550;
            face.show(1);
        }, () => {
            // --- the pointer leads the tab while it moves
            list.contentY = 0;
            face.rest(2);
        }, () => {
            const t = Date.now();
            face.follow(row * 2 + 4, t - 30);
            face.follow(row * 2 + 14, t - 20);
            face.follow(row * 2 + 24, t - 10);
            const slow = [face.pointerSpeed > 0.5, body.goal < row * 2, body.goal >= row * 1.5];
            face.follow(row * 2 + 50, t);
            tally.check("a moving pointer: the tab leans to it, half a row at most", [slow, body.goal > row * 2, body.goal <= row * 2.5], [[true, true, true], true, true]);
        }, () => {
            tally.check("the pointer rests: the tab is its row's again", [face.pointerSpeed, body.goal, body.tab, body.live], [0, row * 2, row * 2, false]);
            face.key(h.ev(Qt.Key_Down));
            tally.check("a key goes row to row", [body.goal, face.it.id], [row * 3, id(3)]);
        }, () => {
            // --- the preview
            face.show(1);
            tally.check("another row: the old preview stays over the new one, which waits to come in", [ghost.it?.id, ghost.visible, pane.fresh, pane.way, hero.scale], [id(3), true, 0, -1, 1]);
        }, () => {
            tally.check("then the new one is there and the copy of the old one is let go", [ghost.it, ghost.visible, pane.fresh, pane.off], [null, false, 1, 0]);
            ghost.it = {
                "kind": "image",
                "src": ""
            };
            const plain = ghost.form;
            ghost.small = h.dot;
            tally.check("a copied picture not read yet shows its small copy, not its kind's shape", [plain, ghost.form, ghost.src === h.dot], ["shape", "picture", true]);
            ghost.small = "";
            ghost.it = null;
            again.source = stage.source;
            tally.check("a picture on show is there at once for a second look (the old preview's copy)", [stage.pending, stage.photo.status === Image.Ready, again.status === Image.Ready], [false, true, true]);
            stage.source = h.dot;
            tally.check("a new picture: the old one stays while it is read", [stage.pending, String(stage.photo.source).endsWith("wallpaper.png")], [true, true]);
        }, () => {
            tally.check("read: it took the front, the old one went", [stage.pending, String(stage.photo.source) === h.dot, String(stage.back.source)], [false, true, ""]);
            stage.source = "file:///d/none.png";
        }, () => {
            tally.check("a picture that cannot be read does not keep the old one for ever", [stage.pending, stage.photo.status === Image.Error], [false, true]);

            // --- each switch off: as before
            face.fxShapeFirst = false;
            face.show(0);
            face.rest(2);
            tally.check("fxShapeFirst off: the tab waits for the rest with the pane", [body.aimed.at, body.goal], [0, 0]);
        }, () => {
            tally.check("…and goes with it", [face.it.id, Math.round(body.tab)], [id(2), row * 2]);
            face.fxShapeFirst = true;
            face.fxLiquid = false;
            h.longest = 0;
            face.show(5);
        }, () => {
            tally.check("fxLiquid off: the tab keeps the row's height all the way", [Math.round(h.longest), body.tab], [row, row * 5]);
            face.fxSpring = false;
            face.show(1);
            tally.check("fxSpring off: the curve carries the tab, no spring runs", [body.live, body.quick, body.e0 !== body.goal], [false, null, true]);
        }, () => {
            tally.check("…to the same place", [body.tab, body.tabEnd], [row, row * 2]);
            face.fxSpring = true;
            face.fxLiquid = true;
            face.fxFollow = false;
            const t = Date.now();
            face.follow(row + 4, t - 10);
            face.follow(row + 40, t);
            tally.check("fxFollow off: a moving pointer leaves the tab on its row", [face.pointerSpeed, body.goal], [0, row]);
            face.fxFollow = true;
            face.fxGlide = false;
            face.show(4);
            tally.check("fxGlide off: no copy of the old preview, the new one pops in", [ghost.it, pane.fresh, hero.scale < 1], [null, 1, true]);
        }, () => {
            face.fxGlide = true;

            // --- nothing may move: everything is there at once
            Theme.currentAnimationBaseDuration = 0;
            face.rest(1);
            tally.check("motion off: the tab is on the pointer's row at once, the pane's row still waits", [body.tab, body.tabEnd, body.live, face.it.id], [row, row * 2, false, id(4)]);
        }, () => {
            face.show(2);
            tally.check("…and a new row lands whole: no spring, no old preview", [face.it.id, body.tab, body.tabEnd, body.live, ghost.it, pane.fresh, pane.off], [id(2), row * 2, row * 3, false, null, 1, 0]);
            Theme.currentAnimationBaseDuration = 500;
        }, () => {
            SettingsData.reduceMotion = true;
            face.show(5);
            const t = Date.now();
            face.follow(4, t - 10);
            face.follow(40, t);
            tally.check("Reduce motion: the same", [body.tab, body.live, face.pointerSpeed, ghost.it, pane.fresh], [row * 5, false, 0, null, 1]);
            SettingsData.reduceMotion = false;

            // --- the trip to the pane: the rows crossed on the way are not chosen
            face.show(1);
            h.cross(1, 1, Date.now());
            tally.check("a quick diagonal to the pane: the rows it crosses take neither the tab nor the pane", [face.trail[3], face.lead, body.aimed.at, face.it.id], [true, -1, 1, id(1)]);
        }, () => {
            tally.check("the pointer stopped on a crossed row: it is chosen after all", [face.lead, face.it.id], [-1, id(3)]);
            face.show(1);
            h.cross(1, 1, Date.now());
            face.leave();
        }, () => {
            tally.check("the pointer reached the pane: its row is still the one", [face.lead, face.it.id], [-1, id(1)]);
            h.cross(0.02, 1, Date.now());
            tally.check("down the list, as fast: no trip, the tab is on the row at once", [face.trail[3], face.lead, face.it.id], [false, 3, id(1)]);
        }, () => {
            tally.check("…and the pane after the usual rest", [face.lead, face.it.id], [-1, id(3)]);
            face.show(1);
            h.cross(0.05, 0.4, Date.now());
            tally.check("a slow move to the right is no trip either", [face.trail[3], face.lead], [false, 2]);
        }, () => {
            tally.check("…its row is chosen", face.it.id, id(2));
            face.show(1);
            h.cross(1, 1, Date.now());
            face.select(2);
            tally.check("a click on a crossed row chooses it at once", [face.it.id, face.pinned], [id(2), true]);
            face.leave();
        }, () => {
            tally.check("…and it stays", [face.it.id, face.pinned], [id(2), false]);
        }]

    // Armed again once a step is done: a repeating Timer catches up after a slow step and fires
    // the next one before the spring it checks came to rest
    Timer {
        property int step: 0
        interval: 700
        running: true
        // A step that says "wait" runs again at the next tick
        onTriggered: step < h.steps.length ? (h.steps[step]() !== "wait" && step++, restart()) : tally.finish()
    }
}
