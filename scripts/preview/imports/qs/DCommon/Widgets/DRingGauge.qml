import QtQuick
import QtQuick.Shapes
import qs.Common

// Stands in for DMS's DRingGauge offscreen: a track and the arc of the value (0..1; -1 shows none)
Item {
    id: gauge
    property real value: -1
    property real strokeWidth: 4
    property color ringColor: Theme.primary
    readonly property real radius: Math.max(0, Math.min(width, height) / 2 - strokeWidth / 2)

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.withAlpha(Theme.surfaceText, 0.12)
            strokeWidth: gauge.strokeWidth
            fillColor: "transparent"
            PathAngleArc {
                centerX: gauge.width / 2
                centerY: gauge.height / 2
                radiusX: gauge.radius
                radiusY: gauge.radius
                startAngle: -90
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: gauge.ringColor
            strokeWidth: gauge.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: gauge.width / 2
                centerY: gauge.height / 2
                radiusX: gauge.radius
                radiusY: gauge.radius
                startAngle: -90
                sweepAngle: Math.max(0, Math.min(1, gauge.value)) * 360
            }
        }
    }
}
