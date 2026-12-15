import QtQuick
import qs.Common

// The face's M3 Expressive motion from DMS's tokens, shared by every ui/ file as
// Motion.Spatial, Motion.Effect, Motion.Tint and Motion.Rise: one for what moves or changes shape
// (it overshoots a little), one for colour and opacity. All follow the animation
// speed set in DMS; with DMS's reduced motion, what moves lands at once and only fades and
// tints stay. Never instantiated itself, only its components are.
QtObject {
    component Spatial: NumberAnimation {
        duration: SettingsData.reduceMotion ? 0 : Theme.expressiveDurations.expressiveDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
    }
    component Effect: NumberAnimation {
        duration: Theme.expressiveDurations.expressiveEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
    }
    // The host's size and the bars folding away for the wide preview (Space): no overshoot, so
    // a size capped at the screen's edge never passes it; none at all with DMS's reduced motion
    component Resize: NumberAnimation {
        duration: SettingsData.reduceMotion ? 0 : Theme.expressiveDurations.expressiveDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.emphasizedDecel
    }
    // One part of an Island card coming in (ui/UsbCard.qml, ui/ActionGroup.qml): it fades in
    // and rises into place, `order` beats after the sheet opened. The part starts at opacity 0
    // and wears `shift` as its transform.
    component Rise: SequentialAnimation {
        id: rise

        required property Item item
        property bool go: false
        property int order: 0
        readonly property Translate shift: Translate {
            y: Theme.spacingM
        }

        running: go

        PauseAnimation {
            duration: rise.order * Theme.expressiveDurations.expressiveFastEffects / 3
        }
        ParallelAnimation {
            Effect {
                target: rise.item
                property: "opacity"
                to: 1
            }
            Spatial {
                target: rise.shift
                property: "y"
                to: 0
            }
        }
    }
    // Something shown or hidden (M3E): it comes in on the effects time, decelerating, and goes
    // `out` sooner, accelerating away
    component Fade: NumberAnimation {
        property bool out: false

        duration: out ? Theme.expressiveDurations.expressiveFastEffects : Theme.expressiveDurations.expressiveEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: out ? Theme.expressiveCurves.emphasizedAccel : Theme.expressiveCurves.emphasizedDecel
    }
    component Tint: ColorAnimation {
        duration: Theme.expressiveDurations.expressiveSlowEffects
    }
}
