import QtQuick
import qs.Common

// The face's M3 Expressive motion from DMS's tokens, shared by every ui/ file as
// Motion.Spatial, Motion.Effect and Motion.Tint: one for what moves or changes shape
// (it overshoots a little), one for colour and opacity. All follow the animation
// speed set in DMS. Never instantiated itself, only its components are.
QtObject {
    component Spatial: NumberAnimation {
        duration: Theme.expressiveDurations.expressiveDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
    }
    component Effect: NumberAnimation {
        duration: Theme.expressiveDurations.expressiveEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
    }
    component Tint: ColorAnimation {
        duration: Theme.expressiveDurations.expressiveSlowEffects
    }
}
