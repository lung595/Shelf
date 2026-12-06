import QtQuick
import qs.Common
import "ui"

// The zooming stage (ui/Zoomable.qml) wider than its fitted picture: fitted, the picture is
// clipped to its centred frame; zoomed in, to the whole stage, and it pans until any corner of
// it is in the middle of the stage.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 400
    height: 100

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

    // A 640x360 picture in a 400x100 stage: fitted 178 px wide, in the middle
    Zoomable {
        id: stage

        anchors.fill: parent
        moving: false
        source: "file://" + Theme.wallpaperPath
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            const clip = find(stage, o => o.objectName === "stageClip");
            const f = stage.fitFrame;
            tally.check("fitted: the picture is centred, clipped to its frame", [stage.photo.status === Image.Ready, Math.round(f.width), Math.round(f.x), Math.round(clip.width)], [true, 178, 111, 178]);
            stage.zoomTo(3, f.width / 2, f.height / 2, false);
            const at = clip.mapToItem(stage, 0, 0);
            tally.check("zoomed: the whole stage shows it, edge to edge", [Math.round(clip.width), Math.round(clip.height), Math.round(at.x), Math.round(at.y)], [400, 100, 0, 0]);
            stage.drag(10000, 10000);
            const left = stage.fitFrame.mapToItem(stage, stage.ox, stage.oy);
            tally.check("panned as far as it goes: its corner comes to the middle of the stage, no further", [Math.round(left.x), Math.round(left.y)], [200, 50]);
            stage.drag(-10000, -10000);
            const right = stage.fitFrame.mapToItem(stage, stage.ox + f.width * 3, stage.oy + f.height * 3);
            tally.check("and the far one", [Math.round(right.x), Math.round(right.y)], [200, 50]);
            stage.zoomTo(1.5, f.width / 2, f.height / 2, false);
            const mid = stage.fitFrame.mapToItem(stage, stage.ox + f.width * 1.5, stage.oy + f.height * 1.5);
            tally.check("zoomed out about the middle: the corner there stays there", [Math.round(mid.x), Math.round(mid.y)], [200, 50]);
            stage.fit();
            tally.check("fitted again: back in its frame", [stage.ox, stage.oy, Math.round(clip.width)], [0, 0, 178]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
