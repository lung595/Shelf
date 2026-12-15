import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import ".." as Ui
import "../../core/Catalogue.js" as Catalogue
import "../../core/Peek.js" as Peek
import "../../core/Parse.js" as Parse
import "../../core/peek/Audio.js" as Audio
import "../../core/peek/Media.js" as Media

// The Audio family's preview (core/Peek.js loaded): a music card on the pane's glass. From the
// top: the cover (AudioCover) on a glow of its own colour (AudioGlow), the title and "artist — album ·
// year", M3's wave bar with the time on both sides (it waves while the song plays; a click or
// a drag seeks), the buttons (AudioTransport), the lyrics scrolling with the song
// (AudioLyrics), and a chip that opens the technical sheet (AudioSheet). Without lyrics the
// cover takes their room. Wide (Space), the
// lyrics take a column of their own, the cover large and centred in the player's.
//
// The sound is the daemon's (run/Player.qml, mpv): Play queues the file's folder and the music
// plays on when the face closes. Selecting another file never touches it: the card then shows
// that file with a Play button and a "Now playing" line. While the card shows the song that
// plays it follows the album from track to track. Without mpv the tags, cover and lyrics
// still show, with an Install in the buttons' place.
//
// ffprobe reads the tags, ffmpeg draws the cover into the row's cache folder (Peek.pagesDir),
// which goes with the row, and listens to the song once for the glow's pulse. Every program
// goes through Runs. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    property bool covers: false
    // Wide, room for the cover's column and a dozen lines of lyrics
    property real natural: wide && covers ? 640 : 0
    property string fault: ""

    readonly property var tools: host?.tools ?? null
    readonly property var player: host?.daemon.player ?? null
    readonly property var finder: host?.daemon.lyrics ?? null
    // The selected file: none until ffprobe is known to be there (FilePreview may load this view
    // for a moment before its Install replaces it, or before the tools were probed)
    readonly property string picked: host && host.tools.has(Peek.needs.audio) ? host.path : ""
    // The card follows the song that plays, from track to track: set when the selected file is
    // the one playing, dropped when the selection moves to another
    property bool linked: false
    // The file the card shows: the playing one while linked, else the selected one
    readonly property string shown: linked && (player?.path ?? "") !== "" ? player.path : picked
    // The card's song is the one in the player: its buttons drive it
    readonly property bool mine: shown !== "" && shown === (player?.path ?? "")
    readonly property bool playing: mine && player.playing
    readonly property bool wide: host?.face.previewing ?? false
    readonly property bool moving: host?.face.moving ?? false
    // Audio.facts of the file, null until ffprobe answered
    property var info: null
    // file:// of the drawn cover and the studio's pictures, "" until drawn
    property string cover: ""
    property string wave: ""
    property string spectrum: ""
    property bool waving: false
    // The song's loudness, ten values a second (Audio.levels), [] until heard; its level now
    property var levels: []
    property real pulse: 0
    // Seen: the panel is on screen. Hidden, nothing ticks; the music plays on
    readonly property bool seen: visible && Window.visibility !== Window.Hidden
    // Where the playhead is, in seconds: the player's, unless a drag on the bar picks one
    property real at: 0
    readonly property real duration: mine && player.duration > 0 ? player.duration : info?.duration ?? 0
    // The song's lyrics as run/Lyrics.qml found them, undefined before they were asked for
    readonly property var words: finder?.found[shown]
    // What the player could not do, said under the buttons
    readonly property string said: player?.fault ?? ""
    readonly property bool watching: seen && mine

    // Four layouts: a narrow column (a Finder column), the full column, two columns (Space, at
    // any of Shelf's sizes: the wide preview never puts the cover aside), and, only where the
    // pane is too short for a centred cover of a fair size, the cover beside the title. A
    // pane that is short but not that short keeps the centred cover and gives up lyric lines
    readonly property bool tiny: width < 260
    readonly property bool two: width >= (wide ? 400 : 720)
    // Two columns with room to spare: larger lyrics, a wider gutter
    readonly property bool roomy: two && width >= 720
    // A short pane (the Island's default sizes) gives every line it can to the cover: the
    // times stand at the wave's two ends, the sheet's chip becomes a button in the card's
    // corner, and the cover stands closer to what is around it
    readonly property bool compact: !two && height < 420
    // Under 280 no centred cover worth the name fits over the bar, the buttons and a sung
    // line (the Island's smallest size: the cover beside the names leaves three lines). The open
    // sheet takes the lyrics' place and wants all the rows it can show: the cover steps
    // aside for it, as small as it goes
    readonly property bool flat: !two && (height < 280 || sheet.open)
    // The sheet open where the buttons' line would cost it too many rows: the line leaves,
    // and Play stays, small, at the names' right, with the bar under it
    readonly property bool covered: flat && sheet.open && height < 480
    // No lyrics, stacked: their room is the cover's, and the card stands in the pane's middle
    readonly property bool lyricless: !two && !sheet.open && lyric.none
    readonly property real pad: tiny ? Theme.spacingS : Theme.spacingM
    // Under the lyrics; less in a short pane, which has the pane's own margin under it
    readonly property real foot: compact ? Theme.spacingXS : pad
    // Between the names, the bar and the buttons
    readonly property real gap: tiny || compact ? Theme.spacingXS : Theme.spacingS
    // Whole pixels: type that starts between two is drawn soft
    readonly property real column: Math.round(!two ? width - pad * 2 : roomy ? Math.min(420, width * 0.4) : width * 0.48)
    // Two columns stand apart by this much
    readonly property real gutter: roomy ? Theme.spacingXL * 2 : Theme.spacingXL
    // What stands under the cover in the player's column: the names, the bar, the buttons and
    // the lines under them. Summed by hand: asked of the column itself, its height would loop
    readonly property real under: names.height + bar.height + Theme.buttonHeightM + (note.visible ? note.height + gap : 0) + (now.visible ? now.height + gap : 0) + Theme.spacingS * (compact ? 2 : 3) + gap * 2
    // Stacked, what the column leaves for the cover and the lyrics
    readonly property real room: height - pad - foot - under + Theme.spacingS - Theme.spacingXS
    // The cover takes what the column leaves: in two columns all of it, stacked all but three
    // lines of lyrics (the sung one and those beside it, lyric.trio), and all but their "none"
    // line where there are none. Where three lines would leave it under 96 the lyrics give
    // way first, down to the sung line on its two rows (lyric.pair), then that line too; then
    // the cover shrinks. Beside the names it leaves the three lines their room where it can,
    // and is as small as it goes with the sheet open
    readonly property real side: Math.round(flat ? (sheet.open ? (covered ? 40 : 56) : Math.max(56, Math.min(88, column * 0.4, room + names.height - lyric.trio)))
                                                 : Math.max(64, Math.min(320, column - (tiny ? 0 : Theme.spacingL * 2),
                                                                         two ? Math.min(height * 0.42, height - pad * 2 - under)
                                                                             : lyricless ? room - lyric.noneHeight
                                                                                         : room - lyric.trio >= 96 ? Math.min(height * 0.34, room - lyric.trio)
                                                                                                                   : room - lyric.pair >= 64 ? Math.min(140, room - lyric.pair) : Math.min(96, room))))
    readonly property color accent: art.accent

    clip: true

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    // The row's folder and this file's name in it: per file, so two files of a folder row differ
    function base() {
        return Peek.pagesDir(host.store.cacheRoot, host.it.id) + "/" + Peek.hash(shown);
    }

    function load() {
        runs.stop();
        info = null;
        cover = "";
        wave = "";
        spectrum = "";
        waving = false;
        hearing = false;
        levels = [];
        pulse = 0;
        covers = false;
        fault = "";
        tick();
        if (shown === "")
            return;
        const path = shown;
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
                // The "Now playing" line of another card names the song by its tags
                player.titles[path] = [read.title, read.artist].filter(s => s !== "").join(" — ");
                ask();
                draw(read.picture);
                hear();
            }
        });
    }

    // The lyrics, asked once the tags are read: the daemon keeps them for both cards
    function ask() {
        if (info !== null && shown !== "")
            finder.want({
                "path": shown,
                "title": info.title,
                "artist": info.artist,
                "album": info.album,
                "duration": info.duration,
                "lyrics": info.lyrics
            });
    }

    // The cover (picture: asked once, by load), and for the open sheet of the wide preview the
    // waveform, once the row's folder is there.
    // shortcut: both are drawn again each time the file is selected, cheap but not free on a long
    // file; keep them by mtime (stat, as FilePreview does for PDF pages) if that shows
    function draw(picture) {
        const waveform = wide && sheet.open && wave === "" && !waving;
        if (!host.tools.has("ffmpeg") || !picture && !waveform)
            return;
        waving = waveform;
        const file = base();
        const path = shown;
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

    // The song's loudness for the glow's pulse: heard once, by ffmpeg, only for the song that
    // plays here and with motion on; the daemon keeps the last ones. A very long sound is not
    // heard: its glow holds still
    property bool hearing: false
    function hear() {
        if (!mine || !moving || info === null || levels.length > 0 || hearing || !host.tools.has("ffmpeg") || info.duration > Audio.longest)
            return;
        const kept = Peek.get(player.envelopes, shown);
        if (kept !== undefined)
            return levels = kept;
        const path = shown;
        let out = "";
        hearing = true;
        runs.start(Audio.envelopeArgv(path), {
            "stdout": line => out += line + "\n",
            "exit": code => {
                hearing = false;
                if (code !== 0)
                    return;
                levels = Audio.levels(out);
                Peek.put(player.envelopes, path, levels);
            }
        });
    }

    // The playhead and the glow's level, read from the player's clock; dt: the frame's seconds
    function tick(dt) {
        if (!bar.dragging)
            at = mine ? player.clock() : 0;
        pulse = playing && moving ? Audio.breathe(pulse, Audio.level(levels, at), dt ?? 0) : 0;
    }

    // Play here: this file in place of whatever played, its folder queued around it. Its own
    // song: play or pause. true: Shift+Space was taken (ShelfFace's keys), as MediaPeek's
    function toggle() {
        mine ? player.toggle() : player.play(shown);
        return true;
    }

    // key() takes the song's keys once its tags are read and mpv is there (the foot names them)
    readonly property bool keyed: info !== null && (tools?.has("mpv") ?? false)

    // A key of the wide song (ShelfFace.key, through FilePreview: the whole event), as the video's
    // (MediaPeek.key, Media.press) where a song has the same: K, J, L, Shift+← →, 1 to 9 seek or
    // play, M and ↑ ↓ are mpv's mute and volume. A song has no frames, and mpv's speed is left
    // alone: , . < > do nothing, as every other plain printable key, so a habit does not type a
    // search that would close the song. / (search) and F (close) stay the face's. Only the
    // card's own song seeks. False when it is not the song's
    function key(event) {
        if (!keyed || (host.face.searching ?? false))
            return false;
        const name = Media.named(event, Qt);
        if (name === "" || name === "/" || name === "f")
            return false;
        // Held, K and M would flip play or the mute at the key repeat's rate
        if (event.isAutoRepeat && (name === "k" || name === "m"))
            return true;
        const r = Media.press(name, {
            "position": at,
            "duration": duration,
            "level": player.volume,
            "muted": player.muted,
            "rate": 1,
            "fps": 0
        });
        if (r === null || r.pause || r.rate !== undefined)
            return true;
        if (r.toggle)
            toggle();
        if (r.level !== undefined)
            player.setVolume(r.level);
        if (r.muted !== undefined && r.muted !== player.muted)
            player.setMute(r.muted);
        if (r.seek !== undefined)
            seek(r.seek);
        return true;
    }

    // The technical sheet, opened and closed by its chip or, in a short pane, its corner button
    function detail() {
        sheet.open = !sheet.open;
        // Wide, the studio's pictures are drawn when the sheet first opens
        if (sheet.open && info !== null)
            draw(false);
    }

    // A click or a drag let go on the bar, the studio or a lyric line: only the card's own song moves
    function seek(t) {
        if (!mine)
            return;
        player.seek(t);
        tick();
    }

    // Read once the bindings on the host have settled: the runner is one of them
    onShownChanged: {
        Qt.callLater(load);
        art.nudge();
    }
    // Another file selected: the card shows it, unless it is the one that plays
    onPickedChanged: linked = picked !== "" && picked === (player?.path ?? "")
    onMineChanged: {
        tick();
        hear();
    }
    onMovingChanged: hear()
    onWideChanged: wide && info !== null && draw(false)
    onWatchingChanged: watching ? player.watch() : player.unwatch()
    Component.onDestruction: watching && player.unwatch()

    Connections {
        target: view.player

        // The selected file started to play: from now on the card follows the album
        function onPathChanged() {
            if (view.player.path !== "" && view.player.path === view.picked)
                view.linked = true;
        }
        function onMpvChanged() {
            view.tick(0.001);
        }
    }

    Connections {
        target: view.finder

        // The "Online lyrics" setting changed: what was found is forgotten, and asked again
        function onOnlineChanged() {
            Qt.callLater(view.ask);
        }
    }

    // The clock between two answers of mpv: every frame while the song plays here and is seen;
    // with DMS's motion off, twice a second, enough for the times and the lyrics' line
    FrameAnimation {
        running: view.seen && view.playing && view.moving
        onTriggered: view.tick(frameTime)
    }

    Timer {
        interval: 500
        repeat: true
        running: view.seen && view.playing && !view.moving
        onTriggered: view.tick()
    }

    // Everything but the sheet
    Item {
        id: body

        anchors.fill: parent
        visible: view.covers

        // Wide, the preview's stage is dark in both themes: the card brings its own surface,
        // as the other cards do, so the theme's ink reads on it
        Rectangle {
            anchors.fill: parent
            visible: view.wide
            radius: Theme.cornerRadiusM
            color: Theme.surface
        }

        // Behind everything, around the cover
        AudioGlow {
            anchors.fill: parent
            cx: col.x + art.x + art.width / 2
            cy: col.y + art.y + art.height / 2
            side: view.side
            ink: art.ink
            playing: view.playing
            level: view.pulse
            moving: view.moving
        }

        Column {
            id: col

            x: view.pad
            // Two columns: the player stands in the middle of its own; with no lyrics under
            // it, in the middle of the pane
            y: view.two ? Math.max(view.pad, (view.height - height) / 2) : view.lyricless ? Math.max(view.pad, (view.height - height - Theme.spacingXS - lyric.noneHeight) / 2) : view.pad
            width: view.column
            spacing: view.gap

            // The cover, then the title and "artist — album · year" under it; beside it in a
            // short pane. A tag may say anything: plain text
            Item {
                width: parent.width
                height: view.side + Theme.spacingS + (view.flat ? 0 : names.height + (view.compact ? 0 : Theme.spacingS))

                AudioCover {
                    id: art

                    x: view.flat ? Theme.spacingXS : (parent.width - width) / 2
                    y: view.compact && !view.flat ? 0 : Theme.spacingXS
                    width: view.side
                    height: view.side
                    cover: view.cover
                    title: view.info === null ? "" : view.info.title || (view.host?.it.name ?? "")
                    playing: view.playing
                    moving: view.moving
                    tones: view.player?.tones ?? null
                }

                Column {
                    id: names

                    x: view.flat ? view.side + Theme.spacingM + Theme.spacingXS : 0
                    y: view.flat ? (parent.height - height) / 2 : view.side + Theme.spacingS * (view.compact ? 1 : 2)
                    // Beside the cover, clear of the small Play
                    width: parent.width - x - (quick.visible ? quick.width + Theme.spacingS : 0)
                    spacing: Theme.spacingXXS

                    // With no tag, the file's name. Beside the cover it is the one line level
                    // with the corner's buttons, and stops short of them
                    StyledText {
                        width: parent.width - (view.flat && corner.visible ? corner.width : 0)
                        horizontalAlignment: view.flat ? Text.AlignLeft : Text.AlignHCenter
                        text: view.info === null ? "" : view.info.title || Catalogue.stem(view.shown)
                        textFormat: Text.PlainText
                        font.pixelSize: view.tiny ? Theme.fontSizeMedium : Theme.fontSizeXLarge
                        font.weight: Theme.fontWeightBold
                        color: Theme.surfaceText
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }

                    Repeater {
                        // One line under a large cover and beside the smallest; the artist then
                        // the album beside a small one
                        model: view.info === null ? [] : (view.flat && !view.covered ? [view.info.artist, [view.info.album, view.info.year].filter(s => s !== "").join(" · ")]
                                                                    : [[view.info.artist, [view.info.album, view.info.year].filter(s => s !== "").join(" · ")].filter(s => s !== "").join(" — ")]).filter(s => s !== "")

                        StyledText {
                            required property string modelData

                            width: names.width
                            horizontalAlignment: view.flat ? Text.AlignLeft : Text.AlignHCenter
                            text: modelData
                            textFormat: Text.PlainText
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                    }
                }

                // The sheet lies where the buttons were: Play stays in reach, in the song's colour
                Rectangle {
                    id: quick

                    anchors.right: parent.right
                    anchors.verticalCenter: art.verticalCenter
                    visible: view.covered && (view.tools?.has("mpv") ?? false)
                    width: Theme.buttonHeightS
                    height: width
                    radius: view.playing ? Theme.cornerRadius : width / 2
                    color: view.accent

                    Behavior on radius {
                        enabled: view.moving
                        Ui.Motion.Spatial {}
                    }

                    DActionButton {
                        anchors.centerIn: parent
                        buttonSize: parent.width
                        iconSize: Theme.iconSize
                        iconName: view.playing ? "pause" : "play_arrow"
                        iconColor: transport.ink
                        tooltipText: view.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
                        onClicked: view.toggle()
                    }
                }
            }

            // M3's wave bar, the time played under its left end, the song's length under its
            // right; in a short pane, at its two ends, on its line
            Item {
                id: bar

                readonly property bool dragging: barArea.pressed
                readonly property real share: Audio.share(view.at, view.duration)
                // What a time takes at each end of the wave
                readonly property real ends: view.compact ? Math.max(played.implicitWidth, whole.implicitWidth) + Theme.spacingS : 0

                width: parent.width
                height: view.compact ? Theme.spacingL : Theme.spacingL + chip.height

                // M3E's seek handle (thinner under a press) on an opaque track; the handle is
                // taller than the bar's line and stands over it, centred on it
                M3WaveProgress {
                    id: wavy

                    objectName: "track"
                    x: bar.ends
                    y: (Theme.spacingL - height) / 2
                    width: parent.width - bar.ends * 2
                    height: Theme.sliderHandleHeight
                    value: bar.share
                    isPlaying: view.playing && view.moving
                    fillColor: view.accent
                    playheadColor: view.accent
                    trackColor: Theme.secondaryContainer
                    showHandle: true
                    handleWidth: barArea.pressed ? Theme.sliderHandleWidthPressed : Theme.sliderHandleWidth
                    handleHeight: Theme.sliderHandleHeight
                    handleGap: Theme.spacingXS
                    handleColor: view.accent

                    MouseArea {
                        id: barArea

                        anchors.fill: parent
                        anchors.margins: -Theme.spacingXS
                        enabled: view.mine && view.duration > 0
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        // While dragging the times follow the pointer; mpv is asked once, on release
                        onPositionChanged: mouse => pressed && (view.at = Audio.share(mouse.x, width) * view.duration)
                        onReleased: mouse => view.seek(Audio.share(mouse.x, width) * view.duration)
                    }
                }

                StyledText {
                    id: played

                    anchors.left: parent.left
                    anchors.verticalCenter: view.compact ? wavy.verticalCenter : chip.verticalCenter
                    text: Parse.duration(view.at)
                    font.pixelSize: Theme.fontSizeSmall
                    font.features: ({ "tnum": 1 })
                    color: Theme.surfaceVariantText
                }

                StyledText {
                    id: whole

                    anchors.right: parent.right
                    anchors.verticalCenter: view.compact ? wavy.verticalCenter : chip.verticalCenter
                    text: view.duration > 0 ? Parse.duration(view.duration) : ""
                    font.pixelSize: Theme.fontSizeSmall
                    font.features: ({ "tnum": 1 })
                    color: Theme.surfaceVariantText
                }

            // Between the two times: what the sound is, in three words; a click opens the technical sheet
            Rectangle {
                id: chip

                readonly property real room: bar.width - (Math.max(played.implicitWidth, whole.implicitWidth) + Theme.spacingS) * 2

                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                visible: !view.compact && label.text !== "" && room >= 96
                width: Math.min(room, chipRow.implicitWidth + Theme.spacingM * 2)
                height: Theme.buttonHeightXS - Theme.spacingXS
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, chipArea.containsMouse || sheet.open ? 0.12 : 0.06)

                Row {
                    id: chipRow

                    anchors.centerIn: parent
                    spacing: Theme.spacingXXS

                    StyledText {
                        id: label

                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, chip.room - Theme.iconSizeSmall - Theme.spacingM * 2)
                        text: view.info === null ? "" : [view.info.codec.toUpperCase(), view.info.rate > 0 ? I18n.trFor("shelf", "%1 kHz").arg(view.info.rate / 1000) : "",
                                                         view.info.bits > 0 ? I18n.trFor("shelf", "%1 bit").arg(view.info.bits) : view.info.bitrate > 0 ? I18n.trFor("shelf", "%1 kb/s").arg(view.info.bitrate) : ""].filter(s => s !== "").join(" · ")
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                    }

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: sheet.open ? "expand_more" : "expand_less"
                        size: Theme.iconSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }

                MouseArea {
                    id: chipArea

                    objectName: "sheetChip"
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.detail()
                }
            }
            }

            AudioTransport {
                id: transport

                width: parent.width
                visible: (view.tools?.has("mpv") ?? false) && !view.covered
                playing: view.playing
                live: view.mine
                shuffle: view.player?.shuffle ?? false
                repeat: view.player?.repeat ?? "off"
                volume: view.player?.volume ?? 100
                muted: view.player?.muted ?? false
                accent: view.accent
                moving: view.moving
                onToggled: view.toggle()
                onPrevious: view.player.previous()
                onNext: view.player.next()
                onShuffled: on => view.player.setShuffle(on)
                onRepeated: view.player.turnRepeat()
                onLoud: volume => view.player.setVolume(volume)
            }

            // No mpv: its Install in the buttons' place, which brings mpv-mpris in the same prompt
            DButton {
                readonly property string pkg: Catalogue.pkgs.mpv
                readonly property bool fetching: view.tools?.installing === pkg

                anchors.horizontalCenter: parent.horizontalCenter
                visible: view.tools !== null && !view.tools.has("mpv")
                maximumWidth: parent.width
                iconName: fetching ? "downloading" : "download"
                enabled: visible && view.tools.can(pkg) && !fetching && !view.host.face.busy
                // The card's only action here must read whole: where "to play" would not fit, without it
                text: !visible ? "" : !view.tools.can(pkg) ? I18n.trFor("shelf", "Install %1 with your package manager").arg(pkg) : fetching ? I18n.trFor("shelf", "Installing %1…").arg(view.tools.nameOf(pkg)) : longer.fits ? longer.text : I18n.trFor("shelf", "Install %1").arg(view.tools.nameOf(pkg))
                onClicked: view.tools.install(pkg)

                // The long label, measured as the button draws it
                StyledText {
                    id: longer

                    readonly property bool fits: implicitWidth + parent.horizontalPadding * 2 + Theme.iconSize + Theme.spacingM <= col.width

                    visible: false
                    text: view.tools === null ? "" : I18n.trFor("shelf", "Install %1 to play").arg(view.tools.nameOf(parent.pkg))
                    font.weight: Theme.fontWeightMedium
                }
            }

            // What the player could not do
            StyledText {
                id: note

                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: !view.tiny && view.said !== ""
                text: view.said
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.error
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
            }

            // Another song plays while this file is looked at: its name, a pause, and a click
            // that brings the card back to it. One line whatever the name's length: all of it
            // in DMS's tooltip while the pointer rests on a name cut short
            Rectangle {
                id: now

                readonly property string other: view.mine ? "" : view.player?.path ?? ""

                objectName: "now"
                anchors.horizontalCenter: parent.horizontalCenter
                visible: other !== ""
                width: Math.min(parent.width, nowRow.implicitWidth + Theme.spacingM * 2)
                height: Theme.buttonHeightXS
                radius: height / 2
                color: Theme.withAlpha(Theme.surfaceText, nowArea.containsMouse ? 0.12 : 0.07)

                MouseArea {
                    id: nowArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: containsMouse && nowText.truncated ? nowTip.schedule() : nowTip.dismiss()
                    onClicked: view.linked = true
                }

                DTooltipHost {
                    id: nowTip

                    text: nowText.text
                    multiline: true
                    target: now
                }

                Row {
                    id: nowRow

                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DActionButton {
                        anchors.verticalCenter: parent.verticalCenter
                        buttonSize: Theme.buttonHeightXS
                        iconSize: Theme.iconSizeMedium
                        iconName: view.player?.playing ? "pause" : "play_arrow"
                        iconColor: Theme.surfaceText
                        tooltipText: view.player?.playing ? I18n.trFor("shelf", "Pause") : I18n.trFor("shelf", "Play")
                        onClicked: view.player.toggle()
                    }

                    StyledText {
                        id: nowText

                        objectName: "nowText"
                        anchors.verticalCenter: parent.verticalCenter
                        // What the pill leaves beside its button, its spacing and its two ends
                        width: Math.min(implicitWidth, col.width - Theme.buttonHeightXS - Theme.spacingM * 2)
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        text: now.other === "" ? "" : I18n.trFor("shelf", "Now playing: %1").arg(view.player.titles[now.other] || Catalogue.stem(now.other))
                        textFormat: Text.PlainText
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                        elide: Text.ElideRight
                    }
                }
            }
        }

        AudioLyrics {
            id: lyric

            x: view.two ? view.pad + view.column + view.gutter : view.pad
            y: view.two ? view.pad : col.y + col.height + Theme.spacingXS
            width: view.two ? view.width - x - view.pad : view.column
            height: view.lyricless ? noneHeight : Math.max(0, view.height - view.foot - y)
            visible: view.lyricless || height >= one
            // The sheet lies on the lyrics: the words leave, its rows read
            opacity: 1 - sheet.slid
            found: view.words
            live: view.mine
            at: view.at
            moving: view.moving
            big: view.roomy
            // Smaller type where the lines have little room: a short pane, a narrow second column
            small: view.tiny || (view.two ? !view.roomy : view.height < 480)
            online: view.finder?.online ?? true
            onSeek: t => {
                // A click on a line of a paused song plays from there
                if (view.mine && !view.playing)
                    view.player.toggle();
                view.seek(t);
            }
        }

        // The card's corner, which costs it no line: a warning while mpv plays without
        // mpv-mpris (DMS's media widget and the media keys do not see the song; a click
        // installs it), and in a short pane the sheet's chip, which has no line of its own there
        Row {
            id: corner

            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Theme.spacingXS
            visible: !sheet.open

            DActionButton {
                readonly property string pkg: Catalogue.pkgs["mpv-mpris"]
                readonly property bool fetching: view.tools?.installing === pkg

                objectName: "bridge"
                // Not over the cover of a narrow column, which fills it
                visible: view.tools !== null && view.tools.has("mpv") && !view.player.mpris && (!view.tiny || view.flat)
                buttonSize: Theme.buttonHeightXS
                iconSize: Theme.iconSizeMedium
                iconName: fetching ? "downloading" : "warning"
                iconColor: Theme.warning
                tooltipText: !visible ? "" : view.tools.can(pkg) ? I18n.trFor("shelf", "Media keys are off: click to install %1").arg(pkg) : I18n.trFor("shelf", "Media keys are off: mpv-mpris is missing")
                onClicked: view.tools.can(pkg) && view.tools.installing === "" && !view.host.face.busy && view.tools.install(pkg)
            }

            DActionButton {
                // Wherever the chip has no line of its own. Not over the cover of a narrow
                // column, which fills it
                visible: view.info !== null && !chip.visible && (!view.tiny || view.flat)
                buttonSize: Theme.buttonHeightXS
                iconSize: Theme.iconSizeMedium
                iconName: "info"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Technical details")
                onClicked: view.detail()
            }
        }
    }

    // Over the lyrics, down to the card's foot, so the cover, the bar and Play stay in reach,
    // and all the buttons where the pane has the room
    Item {
        x: view.two ? view.pad + view.column + view.gutter - Theme.spacingM : Theme.spacingS
        y: view.two ? Theme.spacingS : lyric.y
        width: view.width - x - Theme.spacingS
        height: Math.max(0, view.height - Theme.spacingS - y)
        clip: true

        AudioSheet {
            id: sheet

            width: parent.width
            most: parent.height
            card: view
            onCopied: path => view.host.daemon.feed.put(path, () => ToastService.showInfo(I18n.trFor("shelf", "Path copied")))
        }
    }
}
