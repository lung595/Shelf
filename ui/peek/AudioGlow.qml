import QtQuick
import QtQuick.Shapes
import qs.Common
import ".." as Ui

// The glow of the music card (ui/peek/AudioPeek.qml): a soft light in the cover's own colour
// behind the whole card, around the cover, that breathes with the music's loudness. It fills
// the card and lies under everything, so nothing cuts it but the card itself; and it is gone
// before any edge of the card: where the cover stands near one, the glow reaches only that
// far on that side and further on the other, so it leans inward. One radial gradient,
// never a blur: the pulse only changes its opacity and scale.
Item {
    id: glow

    // The cover's middle in the card, its side, and its colour (AudioCover's ink)
    property real cx: 0
    property real cy: 0
    property real side: 0
    property color ink: Theme.primary
    property bool playing: false
    // The loudness now, 0 to 1, already smoothed (Audio.breathe); motion on in DMS
    property real level: 0
    property bool moving: true
    // Lit while the song plays; the card smooths the level itself, a frame at a time
    property real lit: playing ? 1 : 0
    // How far it reaches from the cover's middle at its fullest: past the cover, and far
    // enough to show around a small one; never past an edge of the card. Near an edge its
    // middle moves inward, but stays behind the cover: a halo around it, not a spot beside it
    readonly property real reach: Math.max(side * 1.05, 120)
    readonly property real dx: lean(cx, width)
    readonly property real dy: lean(cy, height)
    readonly property real rx: Math.max(0, Math.min(reach, cx, width - cx) + Math.abs(dx))
    readonly property real ry: Math.max(0, Math.min(reach, cy, height - cy) + Math.abs(dy))
    function lean(at, size) {
        const low = Math.min(reach, at);
        const high = Math.min(reach, size - at);
        return Math.max(-side * 0.2, Math.min(side * 0.2, (high - low) / 2));
    }
    // Stronger on light glass, where a faint tint is lost
    readonly property real rest: Theme.isLightMode ? 0.65 : 0.55
    readonly property real swing: Theme.isLightMode ? 0.3 : 0.4
    // The gradient's alpha from the middle out: it eases out of the middle and into nothing
    // (a smooth step), so neither a spot nor a ring shows
    readonly property var fall: [0.85, 0.81, 0.72, 0.58, 0.425, 0.27, 0.13, 0.037, 0]

    Behavior on lit {
        enabled: glow.moving
        Ui.Motion.Effect {}
    }

    Shape {
        // A circle of 100 a side, stretched to the reach of each way
        x: glow.cx + glow.dx - 50
        y: glow.cy + glow.dy - 50
        width: 100
        height: 100
        visible: glow.rx > 0 && glow.ry > 0
        opacity: glow.rest * (0.7 + 0.3 * glow.lit) + glow.swing * glow.level
        preferredRendererType: Shape.CurveRenderer

        transform: Scale {
            readonly property real breath: 0.9 + 0.05 * glow.lit + 0.05 * glow.level

            origin.x: 50
            origin.y: 50
            xScale: glow.rx / 50 * breath
            yScale: glow.ry / 50 * breath
        }

        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: 50
                centerY: 50
                focalX: 50
                focalY: 50
                centerRadius: 50

                GradientStop {
                    position: 0
                    color: Theme.withAlpha(glow.ink, glow.fall[0])
                }
                GradientStop {
                    position: 0.125
                    color: Theme.withAlpha(glow.ink, glow.fall[1])
                }
                GradientStop {
                    position: 0.25
                    color: Theme.withAlpha(glow.ink, glow.fall[2])
                }
                GradientStop {
                    position: 0.375
                    color: Theme.withAlpha(glow.ink, glow.fall[3])
                }
                GradientStop {
                    position: 0.5
                    color: Theme.withAlpha(glow.ink, glow.fall[4])
                }
                GradientStop {
                    position: 0.625
                    color: Theme.withAlpha(glow.ink, glow.fall[5])
                }
                GradientStop {
                    position: 0.75
                    color: Theme.withAlpha(glow.ink, glow.fall[6])
                }
                GradientStop {
                    position: 0.875
                    color: Theme.withAlpha(glow.ink, glow.fall[7])
                }
                GradientStop {
                    position: 1
                    color: Theme.withAlpha(glow.ink, glow.fall[8])
                }
            }

            PathRectangle {
                width: 100
                height: 100
            }
        }
    }
}
