import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions

// The face's ongoing motions (the glow, the aimed tile's sway, the running tile's
// sheen and liquid) stop when the face is hidden, when its window is hidden and when
// DMS's animation speed is 0: no Timer or FrameAnimation of the face runs then.
// A control first proves the walk finds them while they run. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property real bandY: Theme.spacingM + Theme.buttonHeightS + Theme.spacingS + Theme.buttonHeightM / 2

    // Every running Timer or FrameAnimation in the face's object tree
    function running(o) {
        let n = 0;
        if (("triggeredOnStart" in o || "frameTime" in o) && o.running)
            n++;
        for (const child of o.data ?? [])
            n += running(child);
        return n;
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

    // The same check in the three still cases, then everything back as it was
    function stillWhenHidden(what) {
        tally.check(what + ": motions run while shown", running(face) >= 2, true);
        face.visible = false;
        tally.check(what + ": none runs while the face is hidden", running(face), 0);
        face.visible = true;
        h.Window.window.visible = false;
        tally.check(what + ": none runs while its window is hidden", running(face), 0);
        h.Window.window.visible = true;
        Theme.currentAnimationBaseDuration = 0;
        tally.check(what + ": none runs with motion at 0", running(face), 0);
        Theme.currentAnimationBaseDuration = 500;
        tally.check(what + ": motions run again", running(face) >= 2, true);
    }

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

    // Each step waits past the tiles' 550 ms hold, so no one-shot timer is still pending
    readonly property var steps: [() => {
            daemon.dragKind = daemon.shelfItems.get(0).kind;
            daemon.dragging = true;
        }, () => {
            face.dragAt(Theme.spacingM + (width - Theme.spacingM * 2) / Actions.tiles(daemon.dragKind).length * 1.5, bandY);
        }, () => {
            stillWhenHidden("a tile aimed");
            daemon.dragging = false;
            const tile = Actions.tiles(daemon.shelfItems.get(0).kind)[0];
            daemon.run(daemon.shelfItems, 0, tile, tile.choices[0] ?? "", true);
        }, () => {
            stillWhenHidden("a tile running");
            // The running tile's fill follows DMS's speed: at 0 it jumps to the progress at once
            const live = find(face, o => typeof o.liquid === "function");
            Theme.currentAnimationBaseDuration = 0;
            daemon.actedProgress = 0.3;
            tally.check("motion at 0: the progress fill does not glide", live?.shown, 0.3);
            Theme.currentAnimationBaseDuration = 500;
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
