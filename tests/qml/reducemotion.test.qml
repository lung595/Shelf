import QtQuick
import qs.Common
import "ui"

// DMS's Reduce motion, at a normal animation speed: what moves lands at once (Motion.Spatial at
// 0 ms, no list transitions), the rings neither turn nor wave, and nothing loops on the face.
// Turned off again, all of it comes back. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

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
    Motion.Spatial {
        id: spatial
    }

    function all(o, test, out) {
        if (test(o))
            out.push(o);
        for (const child of o.data ?? [])
            all(child, test, out);
        return out;
    }
    // DMS's rings inside WavyRing: the stand-in takes waveSpeed, as the real one does
    function rings() {
        return all(face, o => o.waveSpeed !== undefined && o.visible, []);
    }
    // A FrameAnimation, or an animation that loops for ever, running
    function looping() {
        return all(face, o => o.running === true && ("frameTime" in o || o.loops === Animation.Infinite), []).length;
    }
    function list() {
        return all(face, o => o.displaced !== undefined && o.contentItem !== undefined, [])[0];
    }

    Component.onCompleted: SettingsData.reduceMotion = true
    readonly property var steps: [() => {
            // The made-up rows are there by now
            daemon.shelfItems.setProperty(0, "op", "Copy");
            daemon.shelfItems.setProperty(0, "progress", -1);
        }, () => {
            const shown = h.rings();
            tally.check("a running row shows its ring", shown.length > 0, true);
            tally.check("Reduce motion: the ring is a still arc, no wave", shown.map(r => [r.indeterminate, r.waveSpeed]), shown.map(r => [false, 0]));
            tally.check("Reduce motion: nothing loops on the face", h.looping(), 0);
            const l = h.list();
            tally.check("Reduce motion: no list transitions", [l.add, l.remove, l.displaced], [null, null, null]);
            tally.check("Reduce motion: a spatial motion takes no time", spatial.duration, 0);
            SettingsData.reduceMotion = false;
        }, () => {
            const shown = h.rings();
            tally.check("motion back: the ring turns and waves", shown.map(r => [r.indeterminate, r.waveSpeed > 0]), shown.map(r => [true, true]));
            const l = h.list();
            tally.check("motion back: the list transitions too", [l.add !== null, l.remove !== null, l.displaced !== null], [true, true, true]);
            tally.check("motion back: a spatial motion takes the spatial time", spatial.duration, Theme.expressiveDurations.expressiveDefaultSpatial);
            daemon.shelfItems.setProperty(0, "op", "");
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
