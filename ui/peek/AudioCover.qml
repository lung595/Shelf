import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import ".." as Ui
import "../../core/peek/Audio.js" as Audio

// The picture of a song in the music card (ui/peek/AudioPeek.qml): its cover in a rounded
// shape that grows and rounds more while the song plays and steps back when it pauses. It
// reads the cover's own colour, which the card's glow (ui/peek/AudioGlow.qml), bar and Play
// button wear. A song with no cover gets a wash of two of the theme's accent hues picked from
// its title, always the same for one title.
Item {
    id: art

    // file:// of the drawn cover, "" for none; the title the wash is made from
    property string cover: ""
    property string title: ""
    property bool playing: false
    // Motion on in DMS
    property bool moving: true
    // cover file -> its glow colour, kept by the daemon so a cover is sampled once
    property var tones: null
    // The colour worth a glow: the cover's, the wash's first slot, else the theme's
    readonly property color accent: {
        const t = cover !== "" ? tone : null;
        // The cover's own hue, a colour of the picture and not of the UI: the glow matches the art
        if (t)
            return Qt.hsla(t.h / 360, t.s, t.l, 1);
        // The slot worn as the theme wears primary: its light fill on dark glass, its deep ink on
        // light glass, where a pale tint washes out
        const slot = cover === "" ? Theme.accents?.[wash[0]] : null;
        return slot ? (Theme.isLightMode ? slot.onContainer : slot.container) : Theme.primary;
    }
    property var tone: null
    // The glow's own colour glides from one song's to the next's
    property color ink: accent

    Behavior on ink {
        enabled: art.moving
        Ui.Motion.Tint {}
    }
    readonly property var wash: Audio.wash(title)

    // The cover's colours are read once per file; a cover seen before asks nothing
    onCoverChanged: {
        const key = cover + "|" + Theme.isLightMode;
        tone = tones?.[key] ?? null;
        eye.source = cover !== "" && tone === null ? cover : "";
    }

    ColorQuantizer {
        id: eye

        depth: 3
        rescaleSize: 64
        onColorsChanged: {
            if (colors.length === 0 || String(source) === "")
                return;
            const found = Audio.tone(Array.from(colors).map(c => ({ "r": c.r, "g": c.g, "b": c.b })), !Theme.isLightMode);
            art.tone = found;
            if (art.tones && found)
                art.tones[art.cover + "|" + Theme.isLightMode] = found;
        }
    }

    // A short dip when the song changes, so the change reads without a jump
    function nudge() {
        if (moving)
            dip.restart();
    }

    SequentialAnimation {
        id: dip

        NumberAnimation {
            target: frame
            property: "dipped"
            to: 0.94
            duration: Theme.shorterDuration
        }
        Ui.Motion.Spatial {
            target: frame
            property: "dipped"
            to: 1
        }
    }

    ClippingRectangle {
        id: frame

        property real dipped: 1
        // Playing it stands whole; paused it steps back, as a record lifted off
        property real grown: art.playing ? 1 : 0.86

        anchors.fill: parent
        scale: grown * dipped
        radius: width * (art.playing ? 0.2 : 0.12)
        color: "transparent"

        Behavior on grown {
            enabled: art.moving
            Ui.Motion.Spatial {}
        }
        Behavior on radius {
            enabled: art.moving
            Ui.Motion.Spatial {}
        }

        // No cover: two hues from the title, and a note
        Rectangle {
            anchors.fill: parent
            visible: art.cover === ""
            gradient: Gradient {
                orientation: Gradient.Vertical

                GradientStop {
                    position: 0
                    color: Theme.accents?.[art.wash[0]]?.container ?? Theme.primary
                }
                GradientStop {
                    position: 1
                    color: Theme.accents?.[art.wash[1]]?.container ?? Theme.secondary
                }
            }

            DIcon {
                anchors.centerIn: parent
                name: "music_note"
                size: Math.round(art.width * 0.42)
                // The slot's own ink, made to read on its fill (both fills share one lightness)
                color: Theme.accents?.[art.wash[0]]?.onContainer ?? Theme.surfaceText
            }
        }

        Image {
            anchors.fill: parent
            visible: art.cover !== ""
            source: art.cover
            sourceSize.width: 512
            sourceSize.height: 512
            cache: false
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
        }
    }
}
