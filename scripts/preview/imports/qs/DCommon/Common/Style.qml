pragma Singleton
import QtQuick
import qs.Common

// Preview stand-in for DMS's Style, read only by the real wavy ring and Material shapes that
// demo.sh borrows from the installed DMS: their tokens, with DMS's defaults, the colours and
// curves from the stub Theme. Unused by face.sh, whose flat stand-ins need no Style.
QtObject {
    enum AnimationSpeed {
        None,
        Short,
        Medium,
        Long
    }

    readonly property color primary: Theme.primary
    // What the row menu reads for its own measures (DMS's DContextMenu rows)
    readonly property real menuRowHeight: Theme.menuItemHeight
    readonly property real fontSizeMedium: Theme.fontSizeMedium
    readonly property real menuItemIconSize: Theme.iconSizeMedium
    // What the real M3WaveProgress reads (the music card's bar, borrowed by demo.sh)
    readonly property color surfaceVariant: Theme.surfaceContainerHighest
    readonly property color onSurface_38: Theme.onSurface_38
    readonly property int currentAnimationSpeed: Theme.currentAnimationBaseDuration > 0 ? Style.AnimationSpeed.Medium : Style.AnimationSpeed.None
    readonly property bool reduceMotion: false

    function withAlpha(c, a) {
        return Theme.withAlpha(c, a);
    }
    readonly property real shapeScale: 1
    readonly property real iconButtonSize: 40
    readonly property var expressiveCurves: ({
            "standard": [0.2, 0, 0, 1, 1, 1],
            "emphasizedAccel": [0.3, 0, 0.8, 0.15, 1, 1]
        })
    readonly property color circularWavyProgressColor: Theme.primary
    readonly property color circularWavyProgressTrackColor: Theme.secondaryContainer
    readonly property real circularWavyProgressSize: 48
    readonly property real circularWavyProgressStrokeWidth: 4
    readonly property real circularWavyProgressTrackStrokeWidth: 4
    readonly property real circularWavyProgressGapSize: 4
    readonly property real circularWavyProgressWavelength: 15
    readonly property real circularWavyProgressWaveAmplitude: 1.6
    readonly property real circularWavyProgressStartAngle: -90
    readonly property real circularWavyProgressAmplitudeRampStart: 0.1
    readonly property real circularWavyProgressAmplitudeRampEnd: 0.95
    readonly property int circularWavyProgressAmplitudeDuration: 500
    readonly property real circularWavyProgressIndeterminateMinProgress: 0.1
    readonly property real circularWavyProgressIndeterminateMaxProgress: 0.87
    readonly property int circularWavyProgressIndeterminateCycleDuration: 6000
    readonly property real circularWavyProgressGlobalRotationTarget: 1080
    readonly property int circularWavyProgressRotationStepDuration: 300
    readonly property int circularWavyProgressRotationStepDelay: 1500
}
