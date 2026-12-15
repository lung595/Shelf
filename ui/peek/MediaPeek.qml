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
// poster frame by ffmpeg, which zooms too, and a bar that scrubs it (wide, the keys seek the video itself: key()),
// each frame drawn once into the row's cache folder (Peek.pagesDir), which goes with the row.
// Play plays it right here, sound and picture, by Qt's own player (ui/peek/Player.qml), on M3's
// wave bar; it stops when the selection moves or the panel hides. The round button on the
// picture plays it too (a click on the picture pauses, Shift+Space does either: toggle()), and
// stands down while it plays. A stream the decoder here refuses for its level alone is drawn,
// then played, with that level relabelled (Media.relabels). What cannot be drawn is said in a
// chip on the stage, over nothing. Every program goes through Runs, its path read as
// core/peek/Media.js builds it. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    // A video hides the plain preview from the start: its stage, its Play and its bar are all
    // drawn here. An image's is already the picture
    readonly property bool covers: video
    // It says its own fault, on its stage: FilePreview's line would run over the bar
    readonly property bool says: video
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
    // The speed it plays at (< and >): each file starts at 1, as in mpv
    property real rate: 1
    // What frames are drawn from: the file's mtime and the row, "" until stat answered
    property string stamp: ""
    // stat's byte count: the row's own size may be a formatted string
    property real bytes: 0
    property string row: ""
    // Frames being drawn, { step, run }, oldest first
    property var flying: []
    // ffmpeg refused the stream as it is and drew it with its level relabelled (Media.relabels):
    // every frame is asked so from then on, and Play plays a relabelled copy, since Qt's player
    // has the same decoder. copy: that copy's path once made, "" before; copying: it is being made
    property bool relabelled: false
    property string copy: ""
    property bool copying: false
    // Its zooming stage while a frame or the video shows (ui/Zoomable.qml), null otherwise: the pane's stage
    readonly property Item stage: screen.visible ? screen : null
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

    // key() takes the video's keys: not before ffprobe read its facts
    readonly property bool keyed: video && info !== null

    // A key of the wide video (ShelfFace.key, through FilePreview: the whole event), as
    // Media.press reads it: K, J, L, M, ↑ ↓, , . < > and 1 to 9, Shift+← →. Characters come from
    // event.text, so a French keyboard's < . and digits work. Every other plain printable key is
    // taken too, doing nothing: a habit from another player must not type a search, which would
    // close the video. / (search), F (close), the zoom's + - = 0 à and Space stay the face's.
    // Before the first Play a seek cues the player (cue()). False when it is not the video's
    function key(event) {
        // The search opened (/, Ctrl+F): what is typed is a search
        if (!video || info === null || (host.face.searching ?? false))
            return false;
        const mods = event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier);
        const text = (event.text ?? "").toLowerCase();
        const name = mods === Qt.ShiftModifier && event.key === Qt.Key_Left ? "shift+left"
                     : mods === Qt.ShiftModifier && event.key === Qt.Key_Right ? "shift+right"
                     : mods === 0 && event.key === Qt.Key_Up ? "up"
                     : mods === 0 && event.key === Qt.Key_Down ? "down"
                     : (mods & ~Qt.ShiftModifier) === 0 && text.length === 1 && text > " " && text !== "\x7f" ? text : "";
        if (name === "" || ["/", "f", "+", "-", "=", "0", "à"].includes(name))
            return false;
        // Held, K and M would flip play or the mute at the key repeat's rate
        if (event.isAutoRepeat && (name === "k" || name === "m"))
            return true;
        const daemon = host.daemon;
        const position = film?.position ?? (scrubbing ? Media.at(step, info.duration) : 0);
        const r = Media.press(name, {
            "position": position,
            "duration": info.duration,
            "level": daemon.videoLevel,
            "muted": daemon.videoMuted,
            "rate": rate,
            "fps": info.fps
        });
        if (r === null)
            return true;
        if (r.toggle)
            toggle();
        if (r.level !== undefined)
            daemon.videoLevel = r.level;
        if (r.muted !== undefined)
            daemon.videoMuted = r.muted;
        if (r.rate !== undefined)
            rate = r.rate;
        // A held , or . asks the next frame only once the last one is drawn
        if (r.pause && event.isAutoRepeat && (film?.stepping ?? false))
            return true;
        tell(name, r, position);
        if (r.seek === undefined)
            return true;
        if (film === null)
            cue(r.seek);
        else if (r.pause)
            film.frame(r.seek);
        else
            film.seek(r.seek);
        return true;
    }

    // What a key did, said on the picture as YouTube does (the badge): a seek by how far, J and
    // L presses in a row adding up, in the third it goes to; the volume, the mute, the speed, a
    // tenth's time, a frame's to the hundredth. K's play or pause is said by toggle()
    function tell(name, r, position) {
        const daemon = host.daemon;
        if (r.level !== undefined || r.muted !== undefined) {
            const off = daemon.videoMuted || daemon.videoLevel === 0;
            return say(off ? "volume_off" : daemon.videoLevel < 50 ? "volume_down" : "volume_up", daemon.videoMuted ? I18n.trFor("shelf", "Muted") : daemon.videoLevel + " %", 0, daemon.videoMuted ? -1 : daemon.videoLevel);
        }
        if (r.rate !== undefined)
            return say("speed", r.rate + "×", 0);
        if (r.pause)
            return say(name === "." ? "chevron_right" : "chevron_left", Parse.duration(r.seek) + "." + String(Math.floor(r.seek * 100) % 100).padStart(2, "0"), 0);
        if (/^[1-9]$/.test(name) && r.seek !== undefined)
            return say("", name + "0 % · " + Parse.duration(r.seek), 0);
        if (r.seek === undefined)
            return;
        // The way is the key's: J at 0:00 moves nothing, and still says back
        const way = name === "j" || name === "shift+left" ? -1 : 1;
        const moved = r.seek - position;
        const sum = badge.telling && badge.side === way ? badge.sum + moved : moved;
        say(way < 0 ? "fast_rewind" : "fast_forward", Math.round(Math.abs(sum)) + " s", way);
        badge.sum = sum;
    }

    // The badge says icon and text for a moment, side -1 or 1 in the left or right third; level
    // (0 to 100) draws a thin bar under them, -1 none
    function say(icon, text, side, level) {
        badge.icon = icon;
        badge.text = text;
        badge.side = side;
        badge.level = level ?? -1;
        badge.sum = 0;
        badge.telling = true;
        hush.restart();
    }

    // The player opened paused at at seconds, before any Play, its frame drawn: the keys seek in
    // the video itself, not in the poster's steps
    function cue(at) {
        // The decoder refused the stream as it is (frame): Qt's player would show it blank
        if (relabelled && copy === "")
            return;
        reel.active = true;
        film.cue(at);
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
        bytes = 0;
        flying = [];
        relabelled = false;
        copy = "";
        copying = false;
        step = 0;
        rate = 1;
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
                                bytes = st.size;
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
        while (flying.length >= Media.most.flying) {
            const old = flying.shift();
            old.dropped = true;
            old.run.kill();
        }
        const file = Media.frameFile(host.store.cacheRoot, row, path, stamp, wanted);
        // relabelled: how this run asked it, as another frame's failure may relabel the rest meanwhile
        const one = { "step": wanted, "run": null, "dropped": false, "relabelled": relabelled };
        flying = flying.concat([one]);
        // Once the relabelled copy is made, frames come from it as they are: an ffmpeg older than
        // 7.1 cannot relabel its input, only an output (playArgv)
        one.run = runs.start(Media.frameArgv(copy || path, Media.at(wanted, info.duration), file, relabelled && copy === ""), {
            "exit": code => {
                flying = flying.filter(f => f !== one);
                // Killed for a newer frame: it says nothing of the video
                if (one.dropped)
                    return;
                if (code !== 0 && !one.relabelled && Media.relabels(info)) {
                    relabelled = true;
                    return frame(wanted);
                }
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
    // frame starts fitted. The video plays over it, in the same place, and zooms with it: the
    // video's own pixels, not the smaller poster's, set its fit and its %
    Zoomable {
        id: screen

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: view.wide ? parent.bottom : controls.top
        anchors.bottomMargin: view.wide ? 0 : Theme.spacingS
        visible: view.video && (view.shot !== "" || view.film !== null)
        source: view.video ? view.shot : ""
        pixels: view.pixels
        moving: view.host?.face.moving ?? false
        cache: false
        hold: true
        // A click on the video pauses or plays on. The stage's, not a handler on the video: one
        // there takes the press, and the stage could no longer be dragged or double clicked
        onClicked: view.film !== null && view.toggle()

        over: Loader {
            id: reel

            anchors.fill: parent
            active: false
            // Qt draws a video smoothed whatever smooth says: crisp, it is drawn at its own
            // pixels into a layer that is magnified square, as the poster is
            layer.enabled: screen.crisp && item !== null
            layer.smooth: false
            layer.textureSize: view.pixels
            sourceComponent: Player {
                path: view.copy !== "" ? view.copy : view.path
                video: true
                rate: view.rate
                // The session's level and mute (ShelfDaemon), kept from one video to the next
                volume: Media.gain(view.host?.daemon.videoLevel ?? 100)
                muted: view.host?.daemon.videoMuted ?? false
                onErrorChanged: error !== "" && view.failed()
            }
        }
    }

    // The badge a key leaves on the picture (tell(), say()), M3 Expressive: a pill of the dark
    // glass the wide bars wear, an icon and a few words, fading in and out with the face's
    // motion (at once with DMS's animations off or reduced motion)
    Rectangle {
        id: badge

        property string icon: ""
        property string text: ""
        property int side: 0
        property int level: -1
        // J or L pressed again while it shows: the seconds add up
        property real sum: 0
        property bool telling: false

        objectName: "badge"
        anchors.centerIn: screen
        anchors.horizontalCenterOffset: side * screen.width / 3
        visible: view.video && opacity > 0
        opacity: telling ? 1 : 0
        width: Math.max(height, says.implicitWidth + Theme.spacingL * 2)
        height: says.implicitHeight + Theme.spacingM * 2
        radius: height / 2
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.9)

        Behavior on opacity {
            enabled: view.host?.face.moving ?? false
            Motion.Effect {}
        }

        Column {
            id: says

            anchors.centerIn: parent
            spacing: Theme.spacingXS

            // A Grid of one row: ui/Row.qml is the shelf's row
            Grid {
                anchors.horizontalCenter: parent.horizontalCenter
                rows: 1
                columnSpacing: Theme.spacingS
                verticalItemAlignment: Grid.AlignVCenter

                DIcon {
                    visible: badge.icon !== ""
                    name: badge.icon
                    size: Theme.iconSizeLarge
                    filled: true
                    color: Theme.surfaceText
                }

                StyledText {
                    visible: text !== ""
                    text: badge.text
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }
            }

            // The volume's level
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: badge.level >= 0
                width: Theme.iconSizeLarge * 3
                height: Theme.spacingXS
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, 0.2)

                Rectangle {
                    width: parent.width * badge.level / 100
                    height: parent.height
                    radius: height / 2
                    color: view.host?.face.accent ?? Theme.primary
                }
            }
        }
    }

    // How long the badge stays: a moment, whatever the animation speed
    Timer {
        id: hush

        interval: 700
        onTriggered: badge.telling = false
    }

    // No frame yet, or none that can be drawn: a quiet card in the video's shape keeps its place
    Rectangle {
        objectName: "blank"
        readonly property real ratio: view.pixels.width > 0 ? view.pixels.width / view.pixels.height : 16 / 9

        anchors.centerIn: screen
        width: Math.min(screen.width, screen.height * ratio)
        height: width / ratio
        visible: view.video && view.shot === "" && !(view.film?.shows ?? false)
        radius: Theme.cornerRadiusL
        color: Theme.withAlpha(Theme.surface, 0.7)
    }

    // From the frame scrubbed to the first time, then from where it is
    function play() {
        // A video's sound in place of the music's: Shelf's player pauses (run/Player.qml)
        view.host?.daemon.player.pause();
        if (reel.active)
            return film.play();
        // The decoder refused the stream as it is (frame): Qt's player would play it blank
        if (relabelled && copy === "")
            return recopy();
        reel.active = true;
        film.play(scrubbing ? Media.at(step, info.duration) : 0);
    }

    // Shift+Space (ShelfFace's keys), the round button and a click on the picture; false when
    // there is no video to play
    function toggle() {
        if (!video || info === null)
            return false;
        // view.play: the bar's button is named play too
        const was = playing;
        was ? film.pause() : view.play();
        say(was ? "pause" : "play_arrow", "", 0);
        return true;
    }

    // Qt's player gave up, or played on without a picture: a stream only its level stops is
    // played from a relabelled copy, anything else is said
    function failed() {
        reel.active = false;
        if (copy === "" && Media.relabels(info))
            return recopy();
        fault = I18n.trFor("shelf", "This video cannot be played");
    }

    // The relabelled copy (Media.playArgv), made into the row's folder, where it goes with the
    // row, then played. Kept by the file's mtime, so it is made once: written as <copy>.part, then
    // it takes its name, so one killed half way is never played
    function recopy() {
        if (copying)
            return;
        if (stamp === "" || !host.tools.has("ffmpeg"))
            return fault = I18n.trFor("shelf", "This video cannot be played");
        relabelled = true;
        copying = true;
        const file = Media.playFile(host.store.cacheRoot, row, path, stamp);
        const part = file + ".part";
        const done = code => {
            copying = false;
            if (code !== 0)
                return fault = I18n.trFor("shelf", "This video cannot be played");
            copy = file;
            view.play();
        };
        runs.start(Peek.statArgv(file), {
            "exit": code => {
                if (code === 0)
                    return done(0);
                // A copy takes about a second per GiB
                if (bytes > Media.most.copy)
                    return done(1);
                runs.start(Media.playArgv(path, part), {
                    "exit": code => code !== 0 ? done(code) : runs.start(["mv", "-T", "--", part, file], {
                        "exit": done
                    })
                });
            }
        });
    }

    onSeenChanged: seen || film?.pause()

    // The play button, on the picture: it stands down while the video plays, and comes back
    // paused. DMS's own button: its hover and pressed states, its shape that gives under a press
    DActionButton {
        id: big

        objectName: "bigPlay"
        readonly property bool shown: view.video && view.info !== null && !view.playing

        anchors.centerIn: screen
        visible: opacity > 0
        enabled: shown && !view.copying
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.8
        buttonSize: Theme.buttonHeightM
        iconSize: Math.round(Theme.iconSize * 1.4)
        iconName: "play_arrow"
        iconFilled: true
        iconColor: Theme.surface
        backgroundColor: view.host?.face.accent ?? Theme.primary
        tooltipText: I18n.trFor("shelf", "Play")
        tooltipSide: "top"
        onClicked: view.play()

        Behavior on opacity {
            enabled: view.host?.face.moving ?? false
            Motion.Effect {}
        }
        Behavior on scale {
            enabled: view.host?.face.moving ?? false
            Motion.Spatial {}
        }
    }

    // The facts, laid over the picture's corner; plain text, as a file's tags may say anything
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        // Wide, the bar of glass covers the card's top: the whole bar, not only what the picture
        // tucks under it
        anchors.topMargin: (view.wide ? (view.video ? screen.barTop : Theme.buttonHeightS) : 0) + Theme.spacingS
        anchors.leftMargin: Theme.spacingS
        // Beside a folder's list the panel's head already says a picture's pixels and size (ui/Columns.qml).
        // It stands down while some of the picture's text is selected: the selection's bubble
        // (ui/LiveTextBubble.qml) may float over this corner, and is built under this card
        readonly property bool shown: view.lines.length > 0 && (view.video || !(view.host?.face.headed ?? false)) && !(view.host?.daemon?.ocr?.picked ?? false)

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

                // A narrow pane cuts a long line short: it never runs past the card
                StyledText {
                    required property string modelData

                    width: Math.min(implicitWidth, view.width - Theme.spacingS * 4)
                    text: modelData
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }
            }
        }
    }

    // What cannot be drawn or played, said quietly at the stage's foot: over the picture's
    // place, never over the bar, the time or the figures under them. Wide with no frame drawn,
    // in the middle of the plain preview's film frame, which stays centred as the drop pane's
    // cards shrink it
    Rectangle {
        objectName: "faultChip"
        anchors.bottom: view.wide && !screen.visible ? undefined : controls.top
        anchors.verticalCenter: view.wide && !screen.visible ? parent.verticalCenter : undefined
        anchors.bottomMargin: Theme.spacingS * (view.wide ? 1 : 2)
        anchors.horizontalCenter: parent.horizontalCenter
        // Not where the frame got too short to hold it
        visible: view.video && view.fault !== "" && (!anchors.verticalCenter || parent.height >= height + Theme.spacingS * 2)
        width: Math.min(parent.width - Theme.spacingS * 2, said.implicitWidth + Theme.spacingS * 2)
        height: said.implicitHeight + Theme.spacingXS * 2
        radius: Theme.cornerRadiusS
        color: Theme.withAlpha(Theme.surface, 0.8)

        StyledText {
            id: said

            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - Theme.spacingS * 2)
            text: view.fault
            elide: Text.ElideRight
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    // Play, where the scrubbed frame is and the bar; wide, over the picture above the bottom bar
    Rectangle {
        id: controls

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: view.wide ? Theme.spacingM : 0
        anchors.bottomMargin: view.wide ? screen.barBottom + Theme.spacingS : 0
        visible: view.video && view.info !== null
        height: Theme.buttonHeightS
        radius: Theme.cornerRadiusM
        color: view.wide ? Theme.withAlpha(Theme.surface, 0.8) : "transparent"

        DActionButton {
            id: play

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSizeMedium
            iconName: view.playing ? "pause" : "play_arrow"
            iconColor: Theme.surfaceText
            enabled: !view.copying
            tooltipText: view.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
            // Above: under the bar are the pane's figures
            tooltipSide: "top"
            onClicked: view.toggle()
        }

        StyledText {
            id: time

            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            visible: view.scrubbing || view.film !== null
            // Another speed than the file's own is said beside the time
            text: (view.film ? Parse.duration(view.film.position) + " / " + Parse.duration(view.film.duration)
                   : view.scrubbing ? Parse.duration(Media.at(view.step, view.info.duration)) + " / " + Parse.duration(view.info.duration) : "")
                  + (view.rate !== 1 ? " · " + view.rate + "×" : "")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        // The video's sound, as the music card's: a click mutes or unmutes, the wheel sets the
        // volume by 5 (M, ↑ and ↓ too); kept for the session (ShelfDaemon.videoLevel)
        DActionButton {
            id: loud

            readonly property var daemon: view.host?.daemon ?? null

            objectName: "videoVolume"
            anchors.right: time.left
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSizeMedium
            iconName: !daemon || daemon.videoMuted || daemon.videoLevel === 0 ? "volume_off" : daemon.videoLevel < 50 ? "volume_down" : "volume_up"
            iconColor: Theme.surfaceText
            tooltipText: I18n.trFor("shelf", "Volume")
            tooltipSide: "top"
            onClicked: daemon && (daemon.videoMuted = !daemon.videoMuted)

            WheelHandler {
                onWheel: event => {
                    if (!loud.daemon)
                        return;
                    loud.daemon.videoLevel = Math.max(0, Math.min(100, loud.daemon.videoLevel + (event.angleDelta.y > 0 ? 5 : -5)));
                    loud.daemon.videoMuted = false;
                }
            }
        }

        // The bar: a press or a drag picks the time
        Item {
            id: bar

            anchors.left: play.right
            anchors.right: loud.left
            anchors.margins: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            height: parent.height
            visible: view.scrubbing && view.film === null

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 4
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, 0.2)

                Rectangle {
                    width: parent.width * (view.step + 0.5) / Media.most.steps
                    height: parent.height
                    radius: height / 2
                    color: Theme.primary
                }
            }

            Rectangle {
                x: bar.width * (view.step + 0.5) / Media.most.steps - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                radius: width / 2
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
            radius: height / 2
            color: Theme.withAlpha(Theme.surfaceText, 0.2)
            visible: view.film !== null
        }

        M3WaveProgress {
            id: wave

            anchors.left: play.right
            anchors.right: loud.left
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
