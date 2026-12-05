import QtQuick
import qs.Common
import qs.DCommon.Widgets
import ".."
import "../../core/Parse.js" as Parse
import "../../core/Peek.js" as Peek
import "../../core/peek/Media.js" as Media

// The Media family's preview (core/Peek.js loaded): images and videos. An image keeps the pane's
// own picture, which zooms as a copied one does (ui/Zoomable.qml): this view only lays its facts
// over it, its pixels and size, and wide (Space) what exiftool says of the shot (camera, lens,
// exposure, ISO, focal length, date, and whether a GPS position is there, never where); without
// exiftool its pixels come from the picture itself. A video is drawn here: ffprobe's facts, a
// poster frame by ffmpeg, which zooms too, and a bar that scrubs it, Shift+Left and Shift+Right too (key()),
// each frame drawn once into the row's cache folder (Peek.pagesDir), which goes with the row.
// Play plays it right here, sound and picture, by Qt's own player (ui/peek/Player.qml), on M3's
// wave bar; it stops when the selection moves or the panel hides. Every program goes through Runs, its path read as
// core/peek/Media.js builds it. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    // Only a video's poster hides the plain preview: an image's is already the picture
    readonly property bool covers: video && shot !== "" && !stage.pending && stage.photo.status === Image.Ready
    property real natural: 0
    property string fault: ""

    readonly property string path: host?.path ?? ""
    readonly property bool video: host?.form === "video"
    readonly property bool wide: host?.face.previewing ?? false
    // Seen: the panel is on screen. Hidden, the video stops
    readonly property bool seen: visible && Window.visibility !== Window.Hidden
    // Playing here: made on the first Play, gone with the file
    readonly property var film: reel.item
    readonly property bool playing: film?.playing ?? false
    // Media.probed (a video) or Media.exif (an image), null until its program answered
    property var info: null
    // The step of the video shown and asked for (Media.most.steps of them), the file:// of the
    // frame drawn, and the frames this file has drawn, by step
    property int step: 0
    property string shot: ""
    property var made: ({})
    // What frames are drawn from: the file's mtime and the row, "" until stat answered
    property string stamp: ""
    property string row: ""
    // Frames being drawn, { step, run }, oldest first
    property var flying: []
    readonly property bool scrubbing: video && stamp !== "" && (info?.duration ?? 0) > 0 && (host?.tools.has("ffmpeg") ?? false)
    // The pixels: exiftool's or ffprobe's, else the picture's own
    readonly property size pixels: (info?.width ?? 0) > 0 ? Qt.size(info.width, info.height) : sizer.sourceSize
    // The lines laid over the preview: the first always, the shot's only wide
    readonly property var lines: {
        const size = host?.it ? typeof host.it.size === "string" ? host.it.size : Parse.size(host.it.size) : "";
        const px = pixels.width > 0 ? pixels.width + " × " + pixels.height : "";
        if (video)
            return info === null ? [] : [[px, info.codec, info.fps > 0 ? I18n.trFor("shelf", "%1 fps").arg(info.fps) : "",
                                          info.duration > 0 ? Parse.duration(info.duration) : "", size].filter(s => s !== "").join(" · ")];
        const first = [px, size].filter(s => s !== "").join(" · ");
        if (!wide || info === null)
            return first !== "" ? [first] : [];
        return [first].concat([[I18n.trFor("shelf", "Camera"), info.camera], [I18n.trFor("shelf", "Lens"), info.lens],
                               [I18n.trFor("shelf", "Exposure"), info.exposure], [I18n.trFor("shelf", "ISO"), info.iso],
                               [I18n.trFor("shelf", "Focal length"), info.focal], [I18n.trFor("shelf", "Taken"), info.date],
                               [I18n.trFor("shelf", "GPS position"), info.gps ? I18n.trFor("shelf", "Yes") : I18n.trFor("shelf", "No")]]
                              .filter(l => l[1] !== "").map(l => l[0] + ": " + l[1]));
    }

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    // Shift+Left or Shift+Right in the wide preview (ShelfFace's keys; plain Left closes the
    // preview): a step back or on; false when there is nothing to scrub
    function key(k) {
        // Played: 5 s back or on, as a player does
        if (film && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            film.seek(film.position + (k === Qt.Key_Right ? 5 : -5));
            return true;
        }
        if (!scrubbing || k !== Qt.Key_Left && k !== Qt.Key_Right)
            return false;
        step = Math.max(0, Math.min(Media.most.steps - 1, step + (k === Qt.Key_Right ? 1 : -1)));
        return true;
    }

    // Everything for the file before is dropped; what this one needs is read once the tools are known
    function load() {
        // A load queued by callLater may land while the view is torn down, its Runs already gone
        if (gone)
            return;
        runs.stop();
        scrub.stop();
        reel.active = false;
        info = null;
        fault = "";
        shot = "";
        made = {};
        stamp = "";
        flying = [];
        step = 0;
        if (path === "" || host.tools.present === null)
            return;
        row = String(host.it.id);
        return video ? probe() : exif();
    }

    // Optional: without exiftool the picture says its own pixels (sizer)
    function exif() {
        if (!host.tools.has("exiftool"))
            return;
        let out = "";
        let over = false;
        let run = null;
        run = runs.start(Media.exifArgv(path), {
            "stdout": line => {
                out += line + "\n";
                if (!over && out.length > Media.most.exif) {
                    over = true;
                    run?.kill();
                }
            },
            "exit": code => info = code === 0 && !over ? Media.exif(out) : null
        });
    }

    // stat for the mtime the frames are named by, ffprobe for the facts, then the poster
    function probe() {
        const at = path;
        let said = "";
        runs.start(Peek.statArgv(at), {
            "stdout": line => said += line,
            "exit": code => {
                const st = code === 0 ? Peek.stamped(said) : null;
                let out = "";
                let over = false;
                let run = null;
                run = runs.start(Media.probeArgv(at), {
                    "stdout": line => {
                        out += line + "\n";
                        if (!over && out.length > Media.most.probe) {
                            over = true;
                            run?.kill();
                        }
                    },
                    "exit": code => {
                        const read = code === 0 && !over ? Media.probed(out) : null;
                        if (read === null || read.width === 0)
                            return fault = I18n.trFor("shelf", "ffprobe cannot read this file");
                        info = read;
                        if (st === null || !host.tools.has("ffmpeg"))
                            return;
                        runs.start(["mkdir", "-p", "-m", "700", "--", host.store.cacheRoot + "/preview", Peek.pagesDir(host.store.cacheRoot, row)], {
                            "exit": code => {
                                if (code !== 0)
                                    return;
                                stamp = st.stamp;
                                step = Media.poster(read.duration);
                                frame(step);
                            }
                        });
                    }
                });
            }
        });
    }

    // A step's frame: drawn once, then shown from the disk. At most Media.most.flying are drawn at
    // once: past that the oldest is killed, the bar has moved on from it
    function frame(wanted) {
        if (made[wanted] !== undefined)
            return shot = made[wanted];
        if (flying.some(f => f.step === wanted))
            return;
        while (flying.length >= Media.most.flying)
            flying.shift().run.kill();
        const file = Media.frameFile(host.store.cacheRoot, row, path, stamp, wanted);
        const one = { "step": wanted, "run": null };
        flying = flying.concat([one]);
        one.run = runs.start(Media.frameArgv(path, Media.at(wanted, info.duration), file), {
            "exit": code => {
                flying = flying.filter(f => f !== one);
                if (code !== 0)
                    return wanted === step && shot === "" ? fault = I18n.trFor("shelf", "ffmpeg cannot draw this video") : undefined;
                made[wanted] = "file://" + file;
                if (wanted === step)
                    shot = made[wanted];
            }
        });
    }

    // A frame already drawn shows at once; another waits until the bar rests a moment
    onStepChanged: {
        if (stamp === "")
            return;
        if (made[step] !== undefined)
            return shot = made[step];
        scrub.restart();
    }
    // The file before stops at once; the new one is read once its form is known too
    onPathChanged: {
        runs.stop();
        Qt.callLater(load);
    }
    onHostChanged: Qt.callLater(load)
    property bool gone: false
    Component.onDestruction: gone = true
    Connections {
        target: view.host?.tools ?? null

        function onPresentChanged() {
            Qt.callLater(view.load);
        }
    }

    Timer {
        id: scrub

        interval: 120
        onTriggered: view.frame(view.step)
    }

    // An image's pixels without exiftool: the pane's own picture, the same address, so Qt reads it once
    Image {
        id: sizer

        visible: false
        asynchronous: true
        source: view.host && !view.video && view.path !== "" && (view.info?.width ?? 0) === 0 ? view.host.it?.src ?? "" : ""
    }

    // The poster, or the frame scrubbed to; the last one stays until the next is drawn. Another
    // frame starts fitted
    Zoomable {
        id: stage

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: view.wide ? parent.bottom : controls.top
        anchors.bottomMargin: view.wide ? 0 : Theme.spacingS
        visible: view.video && view.shot !== ""
        source: view.video ? view.shot : ""
        moving: view.host?.face.moving ?? false
        cache: false
        hold: true
    }

    // The video played, over its poster, in the same place
    Loader {
        id: reel

        anchors.fill: stage
        active: false
        sourceComponent: Player {
            path: view.path
            video: true
            onErrorChanged: error !== "" && (view.fault = I18n.trFor("shelf", "This video cannot be played"))
        }
    }

    // From the frame scrubbed to the first time, then from where it is
    function play() {
        // A video's sound in place of the music's: Shelf's player pauses (run/Player.qml)
        view.host?.daemon.player.pause();
        if (!reel.active) {
            reel.active = true;
            film.play(scrubbing ? Media.at(step, info.duration) : 0);
        } else
            film.play();
    }

    onSeenChanged: seen || film?.pause()

    // The facts, laid over the picture's corner; plain text, as a file's tags may say anything
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        // Wide, the bar of glass covers the card's top
        anchors.topMargin: (view.wide ? (view.video ? stage.roomTop : Theme.buttonHeightS) : 0) + Theme.spacingS
        anchors.leftMargin: Theme.spacingS
        // Beside a folder's list the panel's head already says a picture's pixels and size (ui/Columns.qml).
        // It stands down while some of the picture's text is selected: the selection's bubble
        // (ui/LiveTextBubble.qml) may float over this corner, and is built under this card
        readonly property bool shown: view.lines.length > 0 && (view.video ? view.shot !== "" || view.fault !== "" : !(view.host?.face.headed ?? false)) && !(view.host?.daemon?.ocr?.picked ?? false)

        visible: shown || opacity > 0
        opacity: shown ? 1 : 0
        Behavior on opacity {
            enabled: view.host?.face.moving ?? false
            Motion.Effect {}
        }
        width: facts.width + Theme.spacingS * 2
        height: facts.height + Theme.spacingXS * 2
        radius: Theme.cornerRadiusS
        color: Theme.withAlpha(Theme.surface, 0.8)

        Column {
            id: facts

            anchors.centerIn: parent

            Repeater {
                model: view.lines

                StyledText {
                    required property string modelData

                    text: modelData
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }
            }
        }
    }

    // Play, where the scrubbed frame is and the bar; wide, over the picture above the bottom bar
    Rectangle {
        id: controls

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: view.wide ? Theme.spacingM : 0
        anchors.bottomMargin: view.wide ? stage.roomBottom + Theme.spacingS : 0
        visible: view.video && view.info !== null
        height: Theme.buttonHeightS
        radius: Theme.cornerRadiusM
        color: view.wide ? Theme.withAlpha(Theme.surface, 0.8) : "transparent"

        DActionButton {
            id: play

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSize - 4
            iconName: view.playing ? "pause" : "play_arrow"
            iconColor: Theme.surfaceText
            tooltipText: view.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
            onClicked: view.playing ? view.film.pause() : view.play()
        }

        StyledText {
            id: time

            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            visible: view.scrubbing || view.film !== null
            text: view.film ? Parse.duration(view.film.position) + " / " + Parse.duration(view.film.duration)
                  : view.scrubbing ? Parse.duration(Media.at(view.step, view.info.duration)) + " / " + Parse.duration(view.info.duration) : ""
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        // The bar: a press or a drag picks the time
        Item {
            id: bar

            anchors.left: play.right
            anchors.right: time.left
            anchors.margins: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            visible: view.scrubbing && view.film === null

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: 2
                color: Theme.withAlpha(Theme.surfaceText, 0.2)

                Rectangle {
                    width: parent.width * (view.step + 0.5) / Media.most.steps
                    height: parent.height
                    radius: 2
                    color: Theme.primary
                }
            }

            Rectangle {
                x: bar.width * (view.step + 0.5) / Media.most.steps - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: 6
                color: Theme.primary
            }

            MouseArea {
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => view.step = Media.stepAt(mouse.x / width)
                onPositionChanged: mouse => {
                    if (pressed)
                        view.step = Media.stepAt(mouse.x / width);
                }
            }
        }

        // Played: M3's wave bar, which waves while it plays; a press or a drag seeks
        // The wave draws its track too faint to see at rest: a plain line under it says where to
        // click. From the playhead on only: under the played part it shows between the waves
        Rectangle {
            objectName: "track"
            x: wave.x + wave.width * wave.value
            width: wave.width * (1 - wave.value)
            anchors.verticalCenter: parent.verticalCenter
            height: 2
            radius: 1
            color: Theme.withAlpha(Theme.surfaceText, 0.2)
            visible: view.film !== null
        }

        M3WaveProgress {
            id: wave

            anchors.left: play.right
            anchors.right: time.left
            anchors.margins: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.spacingL
            visible: view.film !== null
            value: view.film && view.film.duration > 0 ? Math.min(1, view.film.position / view.film.duration) : 0
            isPlaying: view.playing && Theme.currentAnimationBaseDuration > 0
            fillColor: Theme.primary
            playheadColor: Theme.primary
            trackColor: Theme.withAlpha(Theme.primary, 0.24)

            MouseArea {
                anchors.fill: parent
                anchors.margins: -Theme.spacingS
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => view.film.seek(mouse.x / width * view.film.duration)
                onPositionChanged: mouse => pressed && view.film.seek(Math.max(0, Math.min(1, mouse.x / width)) * view.film.duration)
            }
        }
    }
}
