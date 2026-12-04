import QtQuick
import QtQuick.Window
import qs.Common
import "../.."
import "../../ui"
import "../../ui/peek"
import "../preview"

// What perf-measure.sh runs, offscreen on the stand-ins of scripts/preview/imports: the real
// ShelfDaemon on FakePlaces.qml's made-up files, as face.qml, but left running so its CPU can be
// sampled. Usage: qml -I ../preview/imports perf.qml -- <mode> [clip.mp4|count] [pics=DIR]
// hidden: the daemon alone, no face (the Island closed); shown: the face open on the made-up
// rows, the daemon's tick unhooked by nothing; video: the same with ui/peek/Player.qml playing
// the clip over it, looped; open N: the face built and thrown away N times, each build's time
// to the next frame printed as "PERF open <ms>". Every face built is printed as "PERF face".
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string mode: args[0] ?? "hidden"
    property var face: null
    property real built: 0
    property int opens: 0

    function build() {
        built = Date.now();
        face = faceKind.createObject(sheet, {
            "daemon": daemon
        });
    }

    width: 650
    height: 550
    visible: true
    color: Theme.surface

    Component.onCompleted: {
        // "pics=DIR": the made-up home pictures.sh drew, as face.sh passes it
        const pics = args.find(a => a.startsWith("pics="));
        if (pics)
            fake.root = pics.slice(5);
        fake.wire(daemon);
        daemon.places.glance(true);
        if (mode !== "hidden")
            build();
        if (mode === "video")
            player.play();
    }

    // The first frame after a build: the face is on screen
    onFrameSwapped: {
        if (built === 0)
            return;
        console.warn("PERF open " + (Date.now() - built));
        built = 0;
        if (mode === "open")
            again.start();
    }

    ShelfDaemon {
        id: daemon
    }

    FakePlaces {
        id: fake
    }

    Component {
        id: faceKind

        ShelfFace {
            anchors.fill: parent
        }
    }

    Rectangle {
        id: sheet

        anchors.fill: parent
        color: Theme.surface
    }

    Player {
        id: player

        anchors.fill: parent
        path: win.mode === "video" ? win.args[1] : ""
        video: true
        onEnded: play(0)
        onErrorChanged: error !== "" && console.warn("PERF video-error " + error)
    }

    // open mode: throws the face away, then builds the next after the scene settled
    Timer {
        id: again

        interval: 400
        onTriggered: {
            win.face.destroy();
            if (++win.opens >= Number(win.args[1] || 5))
                return Qt.exit(0);
            Qt.callLater(win.build);
        }
    }
}
