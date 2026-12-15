import QtQuick
import qs.Common
import qs.DCommon.Widgets

// DMS's circular wavy progress at Shelf's 2 px line, for every ring in the plugin. DMS's track
// (4 px), wave (1.6 px) and gap (4 px) are sized for a 4 px line on 48 px: under a 2 px line the
// track spills out of the box and is cut flat, and the wave towers over the line and sticks out.
// Here they keep M3's ratios (track as thick as the line, wave 0.4 of it, gap as wide as it), so
// the whole ring, track included, stays inside the item.
// DMS's ring turns and waves while shown, whatever the animation speed or reduced motion: with
// either, this one holds still, an indeterminate one as a fixed three-quarter arc.
Item {
    id: ring

    property bool indeterminate: false
    property real progress: 0
    property color color: Theme.primary
    readonly property bool moving: Theme.currentAnimationBaseDuration > 0 && !SettingsData.reduceMotion
    readonly property alias strokeWidth: wave.strokeWidth
    readonly property alias trackStrokeWidth: wave.trackStrokeWidth
    readonly property alias maxWaveAmplitude: wave.maxWaveAmplitude

    DCircularWavyProgress {
        id: wave

        anchors.fill: parent
        indeterminate: ring.indeterminate && ring.moving
        progress: ring.indeterminate ? 0.75 : ring.progress
        waveSpeed: ring.moving ? wavelength : 0
        color: ring.color
        strokeWidth: 2
        trackStrokeWidth: strokeWidth
        maxWaveAmplitude: strokeWidth * 0.4
        gapSize: strokeWidth
    }
}
