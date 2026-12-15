import QtQuick
import QtTest
import qs.Common
import "ui/peek"

// The music card's volume (ui/peek/AudioTransport.qml) on DMS's slider: a click sets it, a
// change from elsewhere (the player, the wheel, a mute) still moves it after the click (DSlider's
// commit assigns its value), and the wheel moves it once, by 5. Real mouse events (TestEvent).
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 400
    height: 100

    property int louds: 0
    AudioTransport {
        id: bar
        width: 400
        anchors.verticalCenter: parent.verticalCenter
        live: true
        moving: false
        volume: 50
        onLoud: v => {
            h.louds++;
            volume = v;
        }
    }
    TestEvent {
        id: ev
    }
    Tally {
        id: tally
    }
    function slider(item) {
        for (const c of item.children) {
            const s = "isDragging" in c ? c : slider(c);
            if (s)
                return s;
        }
        return null;
    }
    property Item sl: null

    readonly property var steps: [() => {
            h.sl = h.slider(bar);
            h.sl.parent.open = true;
        }, () => {
            tally.check("the slider shows the volume", h.sl.value, 50);
            ev.mouseClick(h.sl, h.sl.width / 4, h.sl.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click sets the volume", [h.louds > 0, bar.volume === h.sl.value, h.sl.value < 50], [true, true, true]);
            bar.volume = 80;
        }, () => {
            tally.check("after the click, the player's volume still moves the slider", h.sl.value, 80);
            h.louds = 0;
            ev.mouseWheel(h.sl, h.sl.width / 2, h.sl.height / 2, Qt.NoButton, Qt.NoModifier, 0, 120, 0);
        }, () => {
            tally.check("the wheel moves it once, by 5", [h.louds, bar.volume, h.sl.value], [1, 85, 85]);
        }]

    Timer {
        property int step: 0
        interval: 300
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
