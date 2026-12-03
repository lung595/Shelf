import QtQuick
import qs.DCommon.Widgets

// DMS's circular wavy progress at Shelf's 2 px line, for every ring in the plugin. DMS's track
// (4 px), wave (1.6 px) and gap (4 px) are sized for a 4 px line on 48 px: under a 2 px line the
// track spills out of the box and is cut flat, and the wave towers over the line and sticks out.
// Here they keep M3's ratios (track as thick as the line, wave 0.4 of it, gap as wide as it), so
// the whole ring, track included, stays inside the item.
DCircularWavyProgress {
    strokeWidth: 2
    trackStrokeWidth: strokeWidth
    maxWaveAmplitude: strokeWidth * 0.4
    gapSize: strokeWidth
}
