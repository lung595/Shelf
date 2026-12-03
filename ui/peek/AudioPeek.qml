import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../../core/Peek.js" as Peek
import "../../core/Parse.js" as Parse
import "../../core/peek/Audio.js" as Audio

// The Audio family's preview (core/Peek.js loaded): its tags and facts (ffprobe), its cover when
// it holds one, and wide (Space) its waveform with a playhead, Play/Pause and a click to seek.
// The cover and the waveform are drawn by ffmpeg into the row's cache folder (Peek.pagesDir),
// which goes with the row. One ffplay plays, without a window; it stops when the selection
// moves, the wide preview closes or this view goes. Every program goes through Runs, its path
// read as core/peek/Audio.js builds it. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    property bool covers: false
    property real natural: wide && covers ? body.height + Theme.spacingM * 2 : 0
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
    property bool waving: false
    // Where the playhead is, in seconds; while playing, where the player started and when (ms)
    property real at: 0
    property real from: 0
    property real began: 0
    readonly property bool playing: began > 0

    clip: true

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    // The player alone: a seek restarts it without killing a waveform still being drawn
    Runs {
        id: player

        tools: view.host ? view.host.tools : null
    }

    // The row's folder and this file's name in it: per file, so two files of a folder row differ
    function base() {
        return Peek.pagesDir(host.store.cacheRoot, host.it.id) + "/" + Peek.hash(path);
    }

    function load() {
        runs.stop();
        player.stop();
        began = 0;
        at = 0;
        info = null;
        cover = "";
        wave = "";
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
                        }
                    });
            }
        });
    }

    // From where the playhead is; from the start again once it reached the end
    function play() {
        if (info === null || !host.tools.has("ffplay"))
            return;
        player.stop();
        from = at >= info.duration - 0.1 ? 0 : at;
        at = from;
        began = Date.now();
        player.start(Audio.playArgv(path, from), {
            "exit": code => {
                began = 0;
                if (code === 0)
                    at = 0;
                else
                    fault = I18n.trFor("shelf", "ffplay cannot play this file");
            }
        });
    }

    function pause() {
        if (playing)
            at = Math.min(info.duration, from + (Date.now() - began) / 1000);
        player.stop();
        began = 0;
    }

    // A click on the waveform: the playhead goes there, and the sound with it when playing
    function seek(t) {
        at = t;
        if (playing)
            play();
    }

    onPathChanged: load()
    // Wide, the waveform is drawn; closed, the sound stops
    onWideChanged: wide ? info !== null && draw(false) : pause()

    Timer {
        interval: 200
        running: view.playing
        repeat: true
        onTriggered: view.at = Math.min(view.info.duration, view.from + (Date.now() - view.began) / 1000)
    }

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

        // The whole sound, the playhead over it; a click seeks
        Item {
            width: parent.width
            // What the tags and the play row leave of the view, 32 to 96 px: a card under the
            // preview (a checksum's) never hides the play row
            height: Math.max(32, Math.min(96, view.height - Theme.spacingM * 2 - head.height - (controls.visible ? controls.height + body.spacing : 0) - body.spacing))
            visible: view.wide && view.wave !== ""

            Image {
                anchors.fill: parent
                source: parent.visible ? view.wave : ""
                cache: false
                asynchronous: true
                fillMode: Image.Stretch
            }

            Rectangle {
                x: Audio.share(view.at, view.info?.duration ?? 0) * (parent.width - width)
                width: 2
                height: parent.height
                color: Theme.surfaceText
                visible: view.playing || view.at > 0
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => view.seek(Audio.share(mouse.x, width) * view.info.duration)
            }
        }

        Row {
            id: controls

            visible: view.wide && (view.host?.tools.has("ffplay") ?? false)
            spacing: Theme.spacingS

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: view.playing ? "pause" : "play_arrow"
                iconColor: Theme.surfaceText
                tooltipText: view.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
                onClicked: view.playing ? view.pause() : view.play()
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: view.info === null ? "" : Parse.duration(view.at) + " / " + Parse.duration(view.info.duration)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }
}
