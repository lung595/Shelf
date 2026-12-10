import QtQuick
import qs.Common
import qs.DCommon.Widgets
import ".." as Ui

// The music card's buttons (ui/peek/AudioPeek.qml): shuffle, previous, Play/Pause, next,
// repeat and the volume. Play is M3 Expressive's: a filled circle in the song's colour that
// becomes a rounded square while it plays. The volume always shows, at the row's right end;
// where that end would run into the buttons it stands right after them. A card too narrow
// for all six (a Finder column) keeps previous, Play, next and the volume; shuffle and repeat
// stay in DMS's media widget. It only says what was pressed: the card talks to the player.
Item {
    id: bar

    property bool playing: false
    // The card drives the player (its song is the one that plays): else only Play is live
    property bool live: false
    property bool shuffle: false
    property string repeat: "off"
    property real volume: 100
    property bool muted: false
    property color accent: Theme.primary
    property bool moving: true
    // The five buttons, Play in the middle, with the volume at the right end: closer together
    // before shuffle and repeat give way
    readonly property real five: Theme.buttonHeightS * 4 + Theme.buttonHeightM
    readonly property bool airy: width >= five + Theme.spacingS * 4 + loudness.width * 2
    readonly property bool roomy: width >= five + Theme.spacingXS * 4 + loudness.width
    // Too narrow for the volume at the end of a centred row: the two stand together
    readonly property bool joined: width < row.width + loudness.width * 2

    signal toggled
    signal previous
    signal next
    signal shuffled(bool on)
    signal repeated
    signal loud(real volume)

    implicitHeight: Theme.buttonHeightM

    // Black or white, whichever reads on the song's colour
    readonly property color ink: Theme.isLightColor(accent, 0.6) ? Theme.contrastDark : Theme.contrastLight

    component Side: DActionButton {
        property bool on: false

        anchors.verticalCenter: parent.verticalCenter
        buttonSize: Theme.buttonHeightS
        iconSize: Theme.iconSize
        iconColor: !enabled ? Theme.onSurface_38 : on ? bar.accent : Theme.surfaceText
        enabled: bar.live
    }

    Row {
        id: row

        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, (parent.width - width - (bar.joined ? loudness.width : 0)) / 2)
        spacing: bar.airy ? Theme.spacingS : Theme.spacingXS

        Side {
            visible: bar.roomy
            iconName: bar.shuffle ? "shuffle_on" : "shuffle"
            on: bar.shuffle
            tooltipText: I18n.trFor("shelf", "Shuffle")
            onClicked: bar.shuffled(!bar.shuffle)
        }

        Side {
            iconName: "skip_previous"
            iconSize: Theme.iconSize + 4
            tooltipText: I18n.trFor("shelf", "Previous")
            onClicked: bar.previous()
        }

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.buttonHeightM
            height: width

            Rectangle {
                anchors.fill: parent
                // A circle at rest, a rounded square while it plays
                radius: bar.playing ? Theme.cornerRadiusL : width / 2
                color: bar.accent
                scale: play.pressed ? 0.92 : 1

                Behavior on radius {
                    enabled: bar.moving
                    Ui.Motion.Spatial {}
                }
                Behavior on scale {
                    enabled: bar.moving
                    Ui.Motion.Spatial {}
                }
                Behavior on color {
                    enabled: bar.moving
                    Ui.Motion.Tint {}
                }
            }

            DActionButton {
                id: play

                anchors.centerIn: parent
                buttonSize: parent.width
                iconSize: Theme.iconSizeLarge
                iconName: bar.playing ? "pause" : "play_arrow"
                iconColor: bar.ink
                tooltipText: bar.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
                onClicked: bar.toggled()
            }
        }

        Side {
            iconName: "skip_next"
            iconSize: Theme.iconSize + 4
            tooltipText: I18n.trFor("shelf", "Next")
            onClicked: bar.next()
        }

        Side {
            visible: bar.roomy
            iconName: bar.repeat === "one" ? "repeat_one_on" : bar.repeat === "all" ? "repeat_on" : "repeat"
            on: bar.repeat !== "off"
            tooltipText: bar.repeat === "one" ? I18n.trFor("shelf", "Repeat one") : bar.repeat === "all" ? I18n.trFor("shelf", "Repeat all") : I18n.trFor("shelf", "Repeat")
            onClicked: bar.repeated()
        }
    }

    // The volume: its button opens a short slider, over the buttons beside it; the wheel over
    // either moves it by 5
    Rectangle {
        anchors.fill: slider
        visible: slide.width > 0
        radius: height / 2
        color: Theme.surfaceContainerHighest
    }

    Row {
        id: slider

        objectName: "volume"
        x: (bar.joined ? row.x + row.width + loudness.width : parent.width) - width
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Item {
            id: slide

            property bool open: false

            anchors.verticalCenter: parent.verticalCenter
            // A short slider, two buttons wide
            readonly property real reach: Theme.buttonHeightS + Theme.buttonHeightXS

            width: open ? reach : 0
            height: Theme.buttonHeightS
            clip: true

            Behavior on width {
                enabled: bar.moving
                Ui.Motion.Spatial {}
            }

            Rectangle {
                id: groove

                anchors.verticalCenter: parent.verticalCenter
                x: Theme.spacingXS
                width: parent.reach - Theme.spacingS
                height: Theme.spacingXS
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, 0.2)

                Rectangle {
                    width: parent.width * bar.volume / 100
                    height: parent.height
                    radius: height / 2
                    color: bar.accent
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: bar.live
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => bar.loud(Math.round((mouse.x - groove.x) / groove.width * 100))
                onPositionChanged: mouse => pressed && bar.loud(Math.round((mouse.x - groove.x) / groove.width * 100))
            }
        }

        DActionButton {
            id: loudness

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize - 2
            iconName: bar.muted || bar.volume === 0 ? "volume_off" : bar.volume < 50 ? "volume_down" : "volume_up"
            iconColor: enabled ? Theme.surfaceVariantText : Theme.onSurface_38
            enabled: bar.live
            tooltipText: I18n.trFor("shelf", "Volume")
            onClicked: slide.open = !slide.open
        }

        WheelHandler {
            enabled: bar.live
            onWheel: event => bar.loud(bar.volume + (event.angleDelta.y > 0 ? 5 : -5))
        }
    }
}
