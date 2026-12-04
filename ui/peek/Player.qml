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
    readonly property real position: media.position / 1000
    readonly property real duration: media.duration / 1000
    // A video's picture is shown once it played: until then the poster stays
    readonly property bool shows: video && media.hasVideo && media.playbackState !== MediaPlayer.StoppedState
    // What the player could not do, "" when it could
    property string error: ""

    signal ended

    // From at seconds when given, else from where it is
    function play(at) {
        const url = Outgoing.uri(path);
        if (String(media.source) !== url)
            media.source = url;
        if (at !== undefined)
            media.position = Math.round(at * 1000);
        error = "";
        media.play();
    }

    function pause() {
        media.pause();
    }

    function seek(t) {
        media.position = Math.round(Math.max(0, t) * 1000);
    }

    // Another file: nothing stays open
    onPathChanged: {
        media.stop();
        media.source = "";
    }

    MediaPlayer {
        id: media

        audioOutput: AudioOutput {}
        videoOutput: player.video ? out : null
        onErrorOccurred: (code, text) => player.error = text
        onMediaStatusChanged: mediaStatus === MediaPlayer.EndOfMedia && player.ended()
    }

    VideoOutput {
        id: out

        anchors.fill: parent
        visible: player.shows
        fillMode: VideoOutput.PreserveAspectFit
    }
}
