import QtQuick
import qs.Common
import qs.DCommon.Widgets
import ".." as Ui
import "../../core/Parse.js" as Parse
import "../../core/peek/Audio.js" as Audio

// The technical sheet of the music card (ui/peek/AudioPeek.qml): a panel that slides up over
// the card's lyrics, its name and its way out at its top, and lists what the file is, a label
// and its value a row, as tall as those rows. Where they do not all fit it takes all the room
// the card has (`most`), its rows a little further apart so that a whole number of them fills
// it, the last one fading, and scrolls. Its surface hides what is under it: frosted
// glass let the lyrics show through the rows. A click
// on the path copies it. Wide (Space), the studio's view sits at its foot: the waveform a lane
// per channel, the spectrogram, a ruler of time and the playhead across them; a click or a
// drag there seeks. It is filled only while open, so a closed sheet costs nothing.
Item {
    id: sheet

    // The card (its info, path, wave and spectrum pictures, clock and seek)
    required property var card
    property bool open: false
    readonly property real shown: open ? 1 : 0
    property real slid: shown

    signal copied(string path)

    // The room the card has for it
    property real most: 0
    // What stands around the rows: the title's line over them, the margin under them
    readonly property real frame: shut.height + Theme.spacingXS + Theme.spacingM
    // A row at its least: one line of type and a little air
    readonly property real least: probe.implicitHeight + Theme.spacingXS
    // The height that shows every row (with the studio at the foot, the list as it stands)
    readonly property real fit: frame + (studio.visible ? list.height : rows.length * (least + list.spacing) - list.spacing)
    // More rows than the room shows; the studio is no row and scrolls as it is
    readonly property bool tight: !studio.visible && rows.length > 0 && fit > most
    // The rows seen then, and their height: stretched so that they fill the room to its
    // foot, on whole pixels. No row is cut through its letters and no band stays empty under them
    readonly property int seen: Math.max(1, Math.floor((most - frame + list.spacing) / (least + list.spacing)))
    readonly property real tall: tight ? Math.max(least, Math.floor((most - frame + list.spacing) / seen) - list.spacing) : least
    // From one row's top to the next one's; 0 with the studio at the foot
    readonly property real pitch: studio.visible ? 0 : tall + list.spacing

    height: Math.min(most, fit)

    // One line of a row's type, never shown: its height is every row's
    StyledText {
        id: probe

        visible: false
        text: "0"
        font.pixelSize: Theme.fontSizeSmall
    }

    // A path cut short: all of it in DMS's tooltip while the pointer rests on it (as ui/Row.qml)
    function hint(text) {
        if (text !== null && text.truncated) {
            tip.aim = text;
            tip.active = true;
            tip.item.schedule();
        } else {
            tip.item?.dismiss();
        }
    }

    Loader {
        id: tip

        property Item aim: null

        active: false
        sourceComponent: DTooltipHost {
            readonly property bool idle: !shown && !presenting

            text: tip.aim?.text ?? ""
            multiline: true
            target: tip.aim
            onIdleChanged: idle ? letGo.restart() : letGo.stop()
        }
    }

    Timer {
        id: letGo

        interval: Theme.shorterDuration
        onTriggered: tip.active = false
    }

    visible: slid > 0.001
    // From under its place, whatever its own height
    y: (1 - slid) * (parent.height + Theme.spacingM)

    Behavior on slid {
        enabled: sheet.card.moving
        Ui.Motion.Spatial {}
    }

    // The rows' labels, by the ids core/peek/Audio.js sheet gives
    readonly property var labels: ({
            // Not "Format": that word is already the code tidier's, a verb in French
            "format": I18n.trFor("shelf", "File format"),
            "codec": I18n.trFor("shelf", "Codec"),
            "bitrate": I18n.trFor("shelf", "Bitrate"),
            "rate": I18n.trFor("shelf", "Sample rate"),
            "bits": I18n.trFor("shelf", "Bit depth"),
            "channels": I18n.trFor("shelf", "Channels"),
            "length": I18n.trFor("shelf", "Length"),
            "track": I18n.trFor("shelf", "Track"),
            "disc": I18n.trFor("shelf", "Disc"),
            "genre": I18n.trFor("shelf", "Genre"),
            "year": I18n.trFor("shelf", "Year"),
            "gain": I18n.trFor("shelf", "ReplayGain"),
            "size": I18n.trFor("shelf", "Size"),
            "lyrics": I18n.trFor("shelf", "Lyrics"),
            "path": I18n.trFor("shelf", "Path")
        })
    readonly property var sources: ({
            "tag": I18n.trFor("shelf", "From the file"),
            "file": I18n.trFor("shelf", "From a .lrc file"),
            "lrclib": I18n.trFor("shelf", "From LRCLIB")
        })
    readonly property var rows: {
        if (!visible || card.info === null)
            return [];
        const list = Audio.sheet(card.info, card.shown, pattern => I18n.trFor("shelf", pattern));
        const from = sources[card.words?.source ?? ""];
        if (from)
            list.splice(list.length - 1, 0, ["lyrics", from]);
        return list;
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadiusL
        color: Theme.withAlpha(Theme.surfaceContainer, 0.96)
    }

    // A click on the sheet never reaches the card under it
    MouseArea {
        anchors.fill: parent
    }

    StyledText {
        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.right: shut.left
        anchors.verticalCenter: shut.verticalCenter
        text: I18n.trFor("shelf", "Technical details")
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
        elide: Text.ElideRight
    }

    // Its own way out, at its top, beside the chip that opened it
    DActionButton {
        id: shut

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.spacingXS
        buttonSize: Theme.buttonHeightXS
        iconSize: Theme.iconSizeMedium
        iconName: "expand_more"
        iconColor: Theme.surfaceVariantText
        tooltipText: I18n.trFor("shelf", "Close")
        onClicked: sheet.open = false
    }

    DFlickable {
        id: flick

        objectName: "sheetRows"
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: shut.height + Theme.spacingXS
        // Whole rows; the pixels the rounding left over stay under them
        height: sheet.tight ? sheet.seen * sheet.pitch - list.spacing : sheet.height - sheet.frame
        contentWidth: width
        contentHeight: list.height
        clip: true

        Column {
            id: list

            // More rows than fit: the scrollbar keeps a lane of its own, clear of the values
            width: flick.width - (flick.contentHeight > flick.height ? Theme.spacingXS + Theme.spacingS : 0)
            spacing: Theme.spacingXS

            Repeater {
                model: sheet.rows

                Item {
                    id: entry

                    required property var modelData
                    readonly property bool path: modelData[0] === "path"

                    width: list.width
                    height: sheet.tall

                    StyledText {
                        id: label

                        anchors.verticalCenter: parent.verticalCenter
                        text: sheet.labels[entry.modelData[0]] ?? ""
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    StyledText {
                        id: value

                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: parent.right
                        width: parent.width - label.implicitWidth - Theme.spacingL
                        horizontalAlignment: Text.AlignRight
                        text: entry.modelData[1]
                        // A tag may say anything: never read as rich text
                        textFormat: Text.PlainText
                        // One line a row: the rows are all one height, and a long path keeps
                        // its two ends
                        wrapMode: Text.NoWrap
                        elide: entry.path ? Text.ElideMiddle : Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        font.features: ({ "tnum": 1 })
                        color: Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: entry.path
                        hoverEnabled: entry.path
                        cursorShape: entry.path ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onContainsMouseChanged: sheet.hint(containsMouse ? value : null)
                        onClicked: sheet.copied(entry.modelData[1])
                    }
                }
            }

            // Wide, a studio's view: a ruler of time, the waveform a lane per channel, the
            // spectrogram, the playhead across them and the time under the pointer
            Item {
                id: studio

                readonly property real lanes: height - ruler.height
                readonly property real duration: sheet.card.info?.duration ?? 0

                width: parent.width
                height: 240
                visible: sheet.card.wide && sheet.card.wave !== ""

                Item {
                    id: ruler

                    width: parent.width
                    height: Theme.fontSizeSmall + Theme.spacingS

                    Repeater {
                        model: studio.visible ? Audio.ticks(studio.duration, Math.max(1, Math.floor(studio.width / 72))) : []

                        Item {
                            required property real modelData

                            x: Audio.share(modelData, studio.duration) * studio.width
                            height: ruler.height

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: 1
                                height: Theme.spacingXS
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                x: 3
                                text: Parse.duration(parent.modelData)
                                font.pixelSize: Theme.fontSizeXSmall
                                color: Theme.surfaceVariantText
                                visible: x + parent.x + implicitWidth <= studio.width
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: lanes
                    radius: Theme.cornerRadius
                    color: Theme.withAlpha(Theme.surfaceText, 0.04)
                }

                Column {
                    id: lanes

                    anchors.top: ruler.bottom
                    width: parent.width

                    Image {
                        width: parent.width
                        height: studio.lanes * (sheet.card.spectrum !== "" ? 0.58 : 1)
                        source: studio.visible ? sheet.card.wave : ""
                        cache: false
                        asynchronous: true
                        fillMode: Image.Stretch
                    }

                    Image {
                        width: parent.width
                        height: studio.lanes * 0.42
                        visible: sheet.card.spectrum !== ""
                        source: studio.visible ? sheet.card.spectrum : ""
                        cache: false
                        asynchronous: true
                        fillMode: Image.Stretch
                        opacity: 0.9
                    }
                }

                // The playhead, across ruler and lanes
                Rectangle {
                    x: Audio.share(sheet.card.at, studio.duration) * (parent.width - width)
                    width: 2
                    height: parent.height
                    color: Theme.surfaceText
                    visible: sheet.card.mine
                }

                // Under the pointer: a thin line and its time
                Rectangle {
                    x: aim.mouseX
                    width: 1
                    height: parent.height
                    color: Theme.withAlpha(Theme.surfaceText, 0.5)
                    visible: aim.containsMouse

                    StyledText {
                        x: parent.x + implicitWidth + Theme.spacingS > studio.width ? -implicitWidth - Theme.spacingXS : Theme.spacingXS
                        y: ruler.height
                        text: Parse.duration(Audio.share(aim.mouseX, studio.width) * studio.duration)
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                    }
                }

                MouseArea {
                    id: aim

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: sheet.card.mine
                    cursorShape: Qt.PointingHandCursor
                    onReleased: mouse => sheet.card.seek(Audio.share(mouse.x, width) * studio.duration)
                }
            }
        }
    }

    // More rows under the last one seen: it fades into the sheet's own colour
    Rectangle {
        anchors.left: flick.left
        anchors.right: flick.right
        anchors.bottom: flick.bottom
        height: sheet.pitch
        visible: sheet.pitch > 0 && flick.contentHeight > flick.height && !flick.atYEnd
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.withAlpha(Theme.surfaceContainer, 0)
            }
            GradientStop {
                position: 1
                color: Theme.withAlpha(Theme.surfaceContainer, 0.8)
            }
        }
    }
}
