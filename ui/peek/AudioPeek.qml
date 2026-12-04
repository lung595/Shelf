import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../core/Peek.js" as Peek
import "../../core/Parse.js" as Parse
import "../../core/peek/Audio.js" as Audio

// The Audio family's preview (core/Peek.js loaded): its tags and facts (ffprobe), its cover when
// it holds one, and a player: Play/Pause on M3's wave bar, which waves while it plays, a click
// or a drag on it to seek. Wide (Space), a studio's view over it: the waveform a lane per
// channel, the spectrogram, a ruler of time, the playhead across them and the time under the
// pointer; a click or a drag there seeks too. The cover and the pictures are drawn by ffmpeg
// into the row's cache folder (Peek.pagesDir), which goes with the row. Qt's own player plays
// it in the panel (ui/peek/Player.qml); it stops when the selection moves, the panel hides or
// this view goes. Every program goes through Runs, its path
// read as core/peek/Audio.js builds it. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    property bool covers: false
    // Wide, room for the studio's lanes too
    property real natural: wide && covers ? head.height + controls.height + 480 + Theme.spacingM * 4 : 0
    property string fault: ""

    // The file to read: none until ffprobe is known to be there (FilePreview may load this view
    // for a moment before its Install replaces it, or before the tools were probed)
    readonly property string path: host && host.tools.has(Peek.needs.audio) ? host.path : ""
    readonly property bool wide: host?.face.previewing ?? false
    // Audio.facts of the file, null until ffprobe answered
    property var info: null
    // file:// of the drawn cover and waveform, "" until drawn
    property string cover: ""
    property string wave: ""
    property string spectrum: ""
    property bool waving: false
    // Seen: the panel is on screen. Hidden, the sound stops
    readonly property bool seen: visible && Window.visibility !== Window.Hidden
    // Where the playhead is, in seconds: the player's while it plays, unless a drag picks one
    property real at: 0
    // Qt's player, null until the first Play
    readonly property var player: sound.item
    readonly property bool playing: sound.item?.playing ?? false
    readonly property bool dragging: aim.pressed || barArea.pressed

    clip: true

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    // Made on the first Play, gone with the file
    Loader {
        id: sound

        active: false
        sourceComponent: Player {
            path: view.path
        }
    }

    Connections {
        target: sound.item

        function onPositionChanged() {
            if (!view.dragging)
                view.at = sound.item.position;
        }
        function onEnded() {
            view.at = 0;
        }
        function onErrorChanged() {
            if (sound.item.error !== "")
                view.fault = I18n.trFor("shelf", "This sound cannot be played");
        }
    }

    // The row's folder and this file's name in it: per file, so two files of a folder row differ
    function base() {
        return Peek.pagesDir(host.store.cacheRoot, host.it.id) + "/" + Peek.hash(path);
    }

    function load() {
        runs.stop();
        sound.active = false;
        at = 0;
        info = null;
        cover = "";
        wave = "";
        spectrum = "";
        waving = false;
        covers = false;
        fault = "";
        if (path === "")
            return;
        let out = "";
        let over = false;
        let run = null;
        run = runs.start(Audio.probeArgv(path), {
            "stdout": line => {
                out += line + "\n";
                if (!over && out.length > Audio.most.bytes) {
                    over = true;
                    run?.kill();
                }
            },
            "exit": code => {
                const read = code === 0 && !over ? Audio.facts(out) : null;
                if (read === null)
                    return fault = I18n.trFor("shelf", "ffprobe cannot read this file");
                info = read;
                covers = true;
                draw(read.picture);
            }
        });
    }

    // The cover (picture: asked once, by load), and wide the waveform, once the row's folder is there.
    // shortcut: both are drawn again each time the file is selected, cheap but not free on a long
    // file; keep them by mtime (stat, as FilePreview does for PDF pages) if that shows
    function draw(picture) {
        const waveform = wide && wave === "" && !waving;
        if (!host.tools.has("ffmpeg") || !picture && !waveform)
            return;
        waving = waveform;
        const file = base();
        runs.start(["mkdir", "-p", "-m", "700", "--", host.store.cacheRoot + "/preview", Peek.pagesDir(host.store.cacheRoot, host.it.id)], {
            "exit": code => {
                if (code !== 0)
                    return waving = false;
                if (picture)
                    runs.start(Audio.coverArgv(path, file + "-cover.png"), {
                        "exit": code => cover = code === 0 ? "file://" + file + "-cover.png" : ""
                    });
                if (waveform)
                    runs.start(Audio.waveArgv(path, String(Theme.primary), file + "-wave.png"), {
                        "exit": code => {
                            waving = false;
                            wave = code === 0 ? "file://" + file + "-wave.png" : "";
                            // The spectrogram after it: one ffmpeg decoding at a time
                            if (code === 0)
                                runs.start(Audio.spectrumArgv(path, file + "-spectrum.png"), {
                                    "exit": code => spectrum = code === 0 ? "file://" + file + "-spectrum.png" : ""
                                });
                        }
                    });
            }
        });
    }

    // From where the playhead is; from the start again once it reached the end
    function play() {
        if (info === null)
            return;
        sound.active = true;
        sound.item.play(at >= info.duration - 0.1 ? 0 : at);
    }

    function pause() {
        sound.item?.pause();
    }

    // A click or a drag let go on the bar or the studio: the playhead goes there, the sound too
    function seek(t) {
        at = t;
        sound.item?.seek(t);
    }

    onPathChanged: load()
    // Wide, the studio's pictures are drawn; the sound plays on in the narrow pane
    onWideChanged: wide && info !== null && draw(false)
    onSeenChanged: seen || pause()

    Column {
        id: body

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        visible: view.covers
        spacing: Theme.spacingM

        Row {
            id: head

            width: parent.width
            spacing: Theme.spacingM

            Image {
                id: art

                visible: view.cover !== ""
                width: visible ? Math.min(view.wide ? 160 : 96, body.width / 3) : 0
                height: width
                source: view.cover
                cache: false
                asynchronous: true
                fillMode: Image.PreserveAspectFit
            }

            Column {
                width: parent.width - (art.visible ? art.width + parent.spacing : 0)
                spacing: Theme.spacingXS

                StyledText {
                    width: parent.width
                    text: view.info === null ? "" : view.info.title || (view.host?.it.name ?? "")
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                // Artist, album and year; track; then what the sound is
                Repeater {
                    model: view.info === null ? [] : [[view.info.artist, view.info.album, view.info.year].filter(s => s !== "").join(" · "),
                                                      view.info.track !== "" ? I18n.trFor("shelf", "Track %1").arg(view.info.track) : "",
                                                      [view.info.codec.toUpperCase(), view.info.duration > 0 ? Parse.duration(view.info.duration) : "",
                                                       view.info.bitrate > 0 ? I18n.trFor("shelf", "%1 kb/s").arg(view.info.bitrate) : "",
                                                       view.info.rate > 0 ? I18n.trFor("shelf", "%1 kHz").arg(view.info.rate / 1000) : "", view.info.channels].filter(s => s !== "").join(" · ")].filter(s => s !== "")

                    StyledText {
                        required property string modelData

                        width: parent.width
                        text: modelData
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // Wide, a studio's view: a ruler of time, the waveform a lane per channel, the spectrogram,
        // the playhead across them and the time under the pointer; a click or a drag seeks
        Item {
            id: studio

            // What the tags and the player leave of the view: a card under the preview (a
            // checksum's) never hides the player
            readonly property real lanes: height - ruler.height
            readonly property real duration: view.info?.duration ?? 0

            width: parent.width
            height: Math.max(96, view.height - Theme.spacingM * 2 - head.height - (controls.visible ? controls.height + body.spacing : 0) - body.spacing)
            visible: view.wide && view.wave !== ""

            // Marks at a round step, their time beside them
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
                            font.pixelSize: Theme.fontSizeSmall - 2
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
                    height: studio.lanes * (view.spectrum !== "" ? 0.58 : 1)
                    source: studio.visible ? view.wave : ""
                    cache: false
                    asynchronous: true
                    fillMode: Image.Stretch
                }

                Image {
                    width: parent.width
                    height: studio.lanes * 0.42
                    visible: view.spectrum !== ""
                    source: studio.visible ? view.spectrum : ""
                    cache: false
                    asynchronous: true
                    fillMode: Image.Stretch
                    opacity: 0.9
                }
            }

            // The playhead, across ruler and lanes
            Rectangle {
                x: Audio.share(view.at, studio.duration) * (parent.width - width)
                width: 2
                height: parent.height
                color: Theme.surfaceText
                visible: view.playing || view.at > 0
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
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: mouse => pressed && (view.at = Audio.share(mouse.x, width) * studio.duration)
                onReleased: mouse => view.seek(Audio.share(mouse.x, width) * studio.duration)
            }
        }

        // The player: Play/Pause, M3's wave bar that waves while it plays, the time
        Item {
            id: controls

            width: parent.width
            height: Theme.buttonHeightS

            DActionButton {
                id: playing

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: view.playing ? "pause" : "play_arrow"
                iconColor: Theme.surfaceText
                tooltipText: view.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
                onClicked: view.playing ? view.pause() : view.play()
            }

            // The wave draws its track too faint to see at rest: a plain line under it says where to
            // click. From the playhead on only: under the played part it shows between the waves
            Rectangle {
                objectName: "track"
                x: bar.x + bar.width * bar.value
                width: bar.width * (1 - bar.value)
                anchors.verticalCenter: parent.verticalCenter
                height: 2
                radius: 1
                color: Theme.withAlpha(Theme.surfaceText, 0.2)
            }

            M3WaveProgress {
                id: bar

                anchors.left: playing.right
                anchors.right: clock.left
                anchors.leftMargin: Theme.spacingS
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.spacingL
                value: Audio.share(view.at, view.info?.duration ?? 0)
                isPlaying: view.playing && Theme.currentAnimationBaseDuration > 0
                fillColor: Theme.primary
                playheadColor: Theme.primary
                trackColor: Theme.withAlpha(Theme.primary, 0.24)

                MouseArea {
                    id: barArea

                    anchors.fill: parent
                    anchors.margins: -Theme.spacingS
                    cursorShape: Qt.PointingHandCursor
                    onPositionChanged: mouse => pressed && (view.at = Audio.share(mouse.x, width) * (view.info?.duration ?? 0))
                    onReleased: mouse => view.seek(Audio.share(mouse.x, width) * (view.info?.duration ?? 0))
                }
            }

            StyledText {
                id: clock

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: view.info === null ? "" : Parse.duration(view.at) + " / " + Parse.duration(view.info.duration)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
