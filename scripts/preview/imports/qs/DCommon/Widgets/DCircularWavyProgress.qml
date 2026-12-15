import QtQuick
import QtQuick.Shapes
import qs.Common

// Stands in for DMS's DCircularWavyProgress offscreen: a plain arc (no wave), from the top;
// three quarters of a turn, held still, when the progress is not known
Item {
    id: ring
    property bool indeterminate: false
    property real progress: 0
    property color color: Theme.primary
    property real strokeWidth: 4
    // Taken and not drawn: the stand-in has no track and no wave
    property real trackStrokeWidth: 4
    property real maxWaveAmplitude: 1.6
    property real gapSize: 4
    property real wavelength: 15
    property real waveSpeed: wavelength

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: ring.color
            strokeWidth: ring.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: Math.max(0, ring.width / 2 - ring.strokeWidth / 2)
                radiusY: Math.max(0, ring.height / 2 - ring.strokeWidth / 2)
                startAngle: -90
                sweepAngle: ring.indeterminate ? 270 : Math.max(0, Math.min(1, ring.progress)) * 360
            }
        }
    }
}
