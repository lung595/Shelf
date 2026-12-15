import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions

// The face's ongoing motions (the glow, a running row's) stop when the face is hidden, when its window is hidden and when
// DMS's animation speed is 0: no Timer or FrameAnimation of the face runs then.
// A control first proves the walk finds them while they run. Then a fade (Motion.Fade) leaves on
// the fast time and comes in on the slower one. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // Every running Timer or FrameAnimation in the face's object tree
    function running(o) {
        let n = 0;
        if (("triggeredOnStart" in o || "frameTime" in o) && o.running)
            n++;
        for (const child of o.data ?? [])
            n += running(child);
        return n;
    }

    // The same check in the three still cases, then everything back as it was
    function stillWhenHidden(what) {
        tally.check(what + ": motions run while shown", running(face) >= 1, true);
        face.visible = false;
        tally.check(what + ": none runs while the face is hidden", running(face), 0);
        face.visible = true;
        h.Window.window.visible = false;
        tally.check(what + ": none runs while its window is hidden", running(face), 0);
        h.Window.window.visible = true;
        Theme.currentAnimationBaseDuration = 0;
        tally.check(what + ": none runs with motion at 0", running(face), 0);
        Theme.currentAnimationBaseDuration = 500;
        tally.check(what + ": motions run again", running(face) >= 1, true);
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
    Ambient {
        id: ambient
        on: true
    }
    // Fires once the fast fade is over and the slower one is not
    Timer {
        id: probe
        property var then
        onTriggered: then()
    }

    // Each step waits past the drop pane's 550 ms hold, so no one-shot timer is still pending
    readonly property var steps: [() => {
            daemon.dragKind = daemon.shelfItems.get(0).kind;
            daemon.dragging = true;
        }, () => {
            const p = face.dropPane.spot(0, -1);
            face.dragAt(p.x, p.y);
        }, () => {
            stillWhenHidden("the drop pane aimed");
            daemon.dragging = false;
            const tile = Actions.tiles(daemon.shelfItems.get(0).kind)[0];
            daemon.run(daemon.shelfItems, 0, tile, tile.choices[0] ?? "", true);
        }, () => {
            stillWhenHidden("an action running");
            walker.stop();
            // Long enough that the timers' jitter stays well inside the gap between the two times
            Theme.currentAnimationBaseDuration = 2000;
            probe.interval = Theme.expressiveDurations.expressiveFastEffects + 100;
            ambient.on = false;
            probe.then = () => {
                tally.check("a fade out is over on the fast time", ambient.opacity, 0);
                ambient.on = true;
                probe.then = () => {
                    tally.check("a fade in is not over on the fast time", ambient.opacity < 1, true);
                    Theme.currentAnimationBaseDuration = 500;
                    tally.finish();
                };
                probe.restart();
            };
            probe.restart();
        }]

    Timer {
        id: walker
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
