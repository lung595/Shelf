import QtQuick
import QtMultimedia
import "../../core/Drag.js" as Outgoing

// A video played inside the panel, by Qt's own player (QtMultimedia, as DMS's video
// wallpaper): its picture in this item for a video, its sound through the default output. The
// file is opened only once play() is asked, so a view that never plays opens nothing.
// ui/peek/MediaPeek.qml loads it on its first Play; music has its own player (run/Player.qml).
Item {
    id: player

    // The file to play, an absolute path
    property string path: ""
    property bool video: false
    readonly property bool playing: media.playbackState === MediaPlayer.PlayingState
    // In seconds
    // (where it was cued or sought to while the file is still being read)
    readonly property real position: (from >= 0 ? from : media.position) / 1000
    readonly property real duration: media.duration / 1000
    // A video's picture is shown once it played: until then the poster stays
    readonly property bool shows: video && media.hasVideo && media.playbackState !== MediaPlayer.StoppedState
    // What the player could not do, "" when it could
    property string error: ""
    // A picture was drawn since the file was opened. Qt plays on without one when its decoder
    // refuses the video (the clock runs, the sound too): that is said as an error, not left blank
    property bool drawn: false
    // Where Play was asked from, in ms, until the file is read: Qt takes no position before
    property real from: -1
    // Where it last started or was sought to, in ms: no picture two seconds on is a blank one
    property real base: 0
    // Speed (1 is as made, its pitch kept at others), loudness (0 to 1, as the ear hears it:
    // Media.gain) and mute, as the view sets them
    property real rate: 1
    property real volume: 1
    property bool muted: false
    // A frame step asked (frame()) and not drawn yet: a held key asks the next only then
    property bool stepping: false

    signal ended

    function open() {
        const url = Outgoing.uri(path);
        if (String(media.source) !== url) {
            drawn = false;
            media.source = url;
        }
    }

    // From at seconds when given, else from where it is
    function play(at) {
        open();
        if (at !== undefined)
            from = Math.round(at * 1000);
        base = from >= 0 ? from : media.position;
        error = "";
        media.play();
        start();
    }

    // Once the file is read (loaded, buffering or buffered): set while it loads, the position is dropped
    function start() {
        if (from < 0 || ![MediaPlayer.LoadedMedia, MediaPlayer.BufferingMedia, MediaPlayer.BufferedMedia].includes(media.mediaStatus))
            return;
        media.position = from;
        from = -1;
    }

    // Two seconds played, or the end reached, and still no picture
    function blank() {
        if (!video || drawn || !media.hasVideo || error !== "")
            return;
        media.pause();
        error = "no picture";
    }

    // Opened paused at at seconds, its frame drawn, so keys work before the first Play
    function cue(at) {
        open();
        from = base = Math.round(Math.max(0, at) * 1000);
        error = "";
        media.pause();
        start();
    }

    function pause() {
        media.pause();
    }

    // Before the file is read the time waits in from (start)
    function seek(t) {
        base = Math.round(Math.max(0, t) * 1000);
        if (from >= 0)
            from = base;
        else
            media.position = base;
    }

    // One frame on or back, paused: a seek to the frame's time (Media.frameAt)
    function frame(t) {
        media.pause();
        stepping = true;
        seek(t);
    }

    // Another file: nothing stays open
    onPathChanged: {
        media.stop();
        media.source = "";
    }

    MediaPlayer {
        id: media

        audioOutput: AudioOutput {
            volume: player.volume
            muted: player.muted
        }
        playbackRate: player.rate
        videoOutput: player.video ? out : null
        onErrorOccurred: (code, text) => player.error = text
        // pitchCompensation came with Qt 6.10: bound as a property, 6.8 and 6.9 would not load the player at all
        Component.onCompleted: if ("pitchCompensation" in media)
            media.pitchCompensation = true
        onPositionChanged: playbackState === MediaPlayer.PlayingState && player.from < 0 && media.position > player.base + 2000 && player.blank()
        onMediaStatusChanged: {
            player.start();
            if (mediaStatus !== MediaPlayer.EndOfMedia)
                return;
            player.blank();
            player.ended();
        }
    }

    // Only until the first picture, or the frame a step asked: a video has a hundred a second
    Connections {
        target: out.videoSink
        enabled: !player.drawn || player.stepping

        function onVideoFrameChanged() {
            player.drawn = true;
            player.stepping = false;
        }
    }

    VideoOutput {
        id: out

        anchors.fill: parent
        visible: player.shows
        fillMode: VideoOutput.PreserveAspectFit
    }
}
