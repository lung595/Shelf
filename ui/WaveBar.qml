import QtQuick
import qs.Common
import qs.DCommon.Widgets

// A job's share done on DMS's wave bar, for "Format…": in its sheet, on the drive's tile and in
// the drive's own view. With a share (a zero-fill tells one) the line fills to it, a playhead
// at its end; without one (a file system being made) the whole line waves, as DMS's software
// update does. Its track always shows, in the fill's own colour laid on its ground: DMS's default
// track is all but invisible on a tinted glass, where a 7 % fill read as a tiny bar. The item has
// no size of its own: give it a width where it is used.
// DMS stops the wave itself with animations off; then an unknown share is the bare track, as a
// full still line would read as done.
M3WaveProgress {
    id: bar

    // 0 to 1, below 0 when the job tells none
    property real progress: -1
    property color tone: Theme.primary
    // What the bar lies on. DMS's shader takes its colours premultiplied and multiplies by their
    // alpha again, so a see-through track comes out darker than the ground and all but vanishes
    // on a dark card: the track is the tone already laid on the ground, opaque.
    property color ground: Theme.surfaceContainerHigh
    readonly property bool known: progress >= 0
    // DMS lets things move: animation speed above 0 and Reduce motion off (as ShelfFace.moving)
    readonly property bool moving: Theme.currentAnimationBaseDuration > 0 && !(typeof SettingsData !== "undefined" && SettingsData.reduceMotion)

    height: Theme.spacingM
    lineWidth: 1.5
    value: known ? Math.min(1, progress) : moving ? 1 : 0
    isPlaying: visible && moving
    fillColor: tone
    playheadColor: known ? tone : "transparent"
    trackColor: Qt.tint(Qt.rgba(ground.r, ground.g, ground.b, 1), Theme.withAlpha(tone, 0.24))
}
