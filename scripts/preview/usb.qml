import QtQuick
import QtQuick.Window
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import "../.."
import "../../ui"

// Offscreen pictures of the USB card the Island opens on (ui/UsbCard.qml), on the real daemon
// and the stand-ins of imports/: no Island here, so a made-up sheet of the card's asked size
// stands under a made-up pill.
// Usage: qml -I imports usb.qml -- <state> <out.png> [light] [still] [fr]
// States: ask (an unknown drive: Mount read-only, Trust and mount, Ignore), trusted (Mount,
// Ignore), unsupported (no Mount), mounted (after a click on Mount read-only: Open, Eject),
// mounted-rw (a trusted one), long (a 40-character label),
// entering (the parts on their way in, 140 ms after the sheet opened), turning (140 ms after
// the mount: the old buttons going, the mark between its two shapes).
// A state named new-… is the new file's card instead (ui/NewCard.qml), on a made-up file:
// new-long (a recording with a long name), new-short (a.zip), new-image (a picture of
// pictures.sh in the badge, "pics=DIR" says where they are), new-pdf, new-shelved (a screenshot
// added by itself, two more with it), new-pressed (its second button held), new-trashed (Moved
// to Trash, with Undo), new-menu (the three dots open), new-rename (the name as a field),
// new-rename-error (a name with a slash), new-entering, new-verylong (a 90-character name, cut
// before the cross), new-menu-image (a picture's menu with no tesseract: its action greyed, its
// package offered), new-menu-image-ocr (with it), new-trash-failed (a Trash that refuses: the
// toast said, drawn under the card), new-rename-exists (a name another file has).
// Frames mode (newcard.sh): with "frames" among the arguments the state is new-clip and
// <out.png> a folder: the card lands, a button is pressed, the bin moves the file to the Trash,
// Undo brings it back, and its name is typed anew. Grabbed 30 times a second of the animation
// clock as 0000.png, 0001.png... (as face.qml's frames mode; QSG_FIXED_ANIMATION_STEP makes
// the clock step one frame at a time). The disk is made up: nothing runs.
// "light" and "still" are read by the stub Theme; "fr" shows translations/fr.json (read with
// QML_XHR_ALLOW_FILE_READ=1, which usb.sh sets).
Window {
    id: win

    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string scene: args[0] ?? ""
    readonly property string out: args[1] ?? ""
    readonly property var stick: ({
            "name": scene === "long" ? "A very long label, forty characters ok!" : "FWUPDATE",
            "make": "SanDisk Ultra Fit",
            "size": 30752636928,
            "mount": "",
            "dev": "/dev/sdz1",
            "disk": "/dev/sdz",
            "fstype": scene === "unsupported" ? "btrfs" : "exfat",
            "serial": "S1",
            "uuid": "U1",
            "tran": "usb"
        })
    readonly property var mountedStick: Object.assign({}, stick, {
        "mount": "/run/media/u/FWUPDATE"
    })
    readonly property bool fresh: scene.startsWith("new-")
    readonly property bool frames: args.indexOf("frames") >= 0
    // The animation clock in ms (frames mode): it moves with the frames, not the wall clock
    property real clock: 0
    property int shots: 0
    property int saving: 0
    // The made-up disk of the film: the paths that exist
    property var disk: ({})
    // The film's steps: [at, fn] once the clock reaches at, [end] where it ends
    readonly property var film: [[1500, () => press(1)], [1900, () => press(-1)], [2700, () => press(3)], [2950, () => {
                press(-1);
                part("usb-trash").clicked();
            }], [4700, () => part("usb-undo").clicked()], [5900, () => card.item.rename()]].concat("Démo du 4 décembre".split("").map((c, i) => [6500 + i * 70, () => {
                    const field = part("usbNamer");
                    field.text = (i === 0 ? "" : field.text.slice(0, -4)) + c + ".mp4";
                    field.textEdited();
                }]), [[8300, () => card.item.submit()], [9800]])

    function press(member) {
        const group = part("usbActions");
        group.touched = true;
        group.held = member;
    }
    // run/Files.qml's programs on the made-up disk: stat, mv -n, gio trash and its way back
    function fake(argv, done) {
        const last = argv[argv.length - 1];
        if (argv[0] === "stat")
            return disk[last] ? done(0, disk[last] + "\n") : done(1, "");
        if (argv[0] === "mv") {
            const from = argv[argv.length - 2];
            // -n: never over a file
            if (!disk[last]) {
                disk[last] = disk[from];
                delete disk[from];
            }
            return done(0, "");
        }
        if (argv[0] === "gio" && argv[2] === "--") {
            if (scene === "new-trash-failed")
                return done(1, "");
            delete disk[last];
            return done(0, "");
        }
        if (argv[0] === "gio" && argv[2] === "--list")
            return done(0, "trash:///clip\t" + file.path + "\n");
        if (argv[0] === "gio" && argv[2] === "--restore") {
            disk[file.path] = "1:7";
            return done(0, "");
        }
        done(1, "");
    }
    readonly property string pics: (args.find(a => a.startsWith("pics=")) ?? "pics=").slice(5)
    // The made-up file of each new-… state, under the daemon's home so its folder reads short
    readonly property var file: {
        const home = shelf.store.home;
        const at = (dir, name, size) => ({
                "path": home + "/" + dir + "/" + name,
                "name": name,
                "size": size,
                "more": 0
            });
        if (scene === "new-short")
            return at("Downloads", "a.zip", 48211);
        if (scene === "new-pdf")
            return at("Downloads", "Facture 2026-11.pdf", 348160);
        if (scene === "new-verylong")
            return at("Videos", "Enregistrement de la réunion de lancement du projet — équipe produit et design - 2026-12-04.mp4", 50331648);
        if (scene === "new-image" || scene.startsWith("new-menu-image"))
            return Object.assign(at("Pictures/Screenshots", "Capture du 2026-12-01 18-02-11.png", 2202009), {
                "path": pics + "/Pictures/Screenshots/Capture du 2026-12-01 18-02-11.png"
            });
        if (scene === "new-shelved")
            return Object.assign(at("Pictures/Screenshots", "Capture du 2026-12-01 17-03-11.png", 0), {
                "path": pics + "/Pictures/Screenshots/Capture du 2026-12-01 17-03-11.png",
                "shelved": true,
                "more": 2
            });
        return at("Videos", "YouTube — LibreWolf - 2026-12-04 12-48-08.mp4", 50331648);
    }
    // A part of the card, by its objectName
    function part(name) {
        const walk = item => item.objectName === name ? item : Array.from(item.children).map(walk).find(i => i) ?? null;
        return walk(card.item);
    }

    function shoot() {
        contentItem.grabToImage(r => {
            r.saveToFile(win.out);
            Qt.quit();
        });
    }

    // As wide as the card's widest state: four buttons, in French; as tall as the card's menu
    width: 760
    height: scene.startsWith("new-menu-image") ? 900 : scene === "new-menu" ? 640 : 260
    visible: true
    color: Theme.surfaceContainerHighest

    // The wallpaper's stand-in: the grab is of the content, which has no background of its own
    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceContainerHighest
    }

    ShelfDaemon {
        id: shelf
    }

    // The Island: its pill's width at the top, the sheet under it at the size the card asks for
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        // (within the screen, as the Island keeps it: a very long name is cut)
        width: Math.min(card.item?.wantWidth ?? 0, win.width - Theme.spacingXL * 2)
        height: card.item?.wantHeight ?? 0
        color: Theme.surface
        bottomLeftRadius: Theme.cornerRadiusXLIncreased
        bottomRightRadius: Theme.cornerRadiusXLIncreased

        Loader {
            id: card

            anchors.fill: parent
            active: false
            sourceComponent: win.fresh ? newCard : usbCard
        }
    }

    // The last toast, which DMS draws and this stand-in only keeps: what a refusal says
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.spacingM
        visible: ToastService.said.length > 0
        width: toast.implicitWidth + Theme.spacingL * 2
        height: Theme.buttonHeightXS
        radius: height / 2
        color: Theme.errorContainer

        StyledText {
            id: toast

            anchors.centerIn: parent
            text: (ToastService.said[ToastService.said.length - 1] ?? "").trim()
            color: Theme.onErrorContainer
            font.pixelSize: Theme.fontSizeSmall
        }
    }

    Component {
        id: usbCard

        UsbCard {
            daemon: shelf
        }
    }
    Component {
        id: newCard

        NewCard {
            daemon: shelf
        }
    }

    Component.onCompleted: {
        if (args.indexOf("fr") >= 0) {
            const xhr = new XMLHttpRequest();
            xhr.open("GET", Qt.resolvedUrl("../../translations/fr.json"), false);
            xhr.send();
            I18n.table = JSON.parse(xhr.responseText);
        }
        // Once the daemon has read its settings
        Qt.callLater(stage);
    }

    function stage() {
        if (fresh) {
            shelf.files.runner = fake;
            disk[file.path] = "1:7";
            shelf.newCard = file;
            card.active = true;
            if (frames)
                return;
            return scene === "new-entering" ? early.start() : settle.start();
        }
        if (scene === "trusted" || scene === "mounted-rw")
            shelf.settings = Object.assign({}, shelf.settings, {
                "usbTrusted": ["S1|U1|FWUPDATE"]
            });
        if (scene === "mounted")
            shelf.usbRo = stick.dev;
        shelf.usbCard = scene.startsWith("mounted") ? mountedStick : stick;
        card.active = true;
        scene === "entering" ? early.start() : settle.start();
    }

    Timer {
        id: settle

        interval: 1500
        onTriggered: {
            if (win.fresh)
                return win.pose();
            if (win.scene !== "turning")
                return win.shoot();
            shelf.usbRo = win.stick.dev;
            shelf.usbCard = win.mountedStick;
            early.start();
        }
    }
    // The new file's card settled: its state is set up, then pictured once it has turned to it
    function pose() {
        const it = card.item;
        if (scene === "new-pressed") {
            const group = part("usbActions");
            group.touched = true;
            group.held = 1;
        } else if (scene === "new-trashed") {
            // As the daemon's trash() leaves it: the file held for undo
            shelf.undo = {
                "tab": "shelf",
                "rows": [],
                "ids": [],
                "floor": -Infinity,
                "trashed": [file.path],
                "carry": "",
                "moved": [],
                "sent": []
            };
            shelf.newCard = Object.assign({}, file, {
                "trashed": "done"
            });
        } else if (scene === "new-trash-failed") {
            part("usb-trash").clicked();
        } else if (scene.startsWith("new-menu")) {
            // A picture's: the tools as read, tesseract among them or not
            if (scene.startsWith("new-menu-image"))
                shelf.tools.present = Object.assign({
                    "dnf": true,
                    "magick": true,
                    "exiftool": true,
                    "ffmpeg": true,
                    "rclone": true,
                    "lp": true
                }, scene.endsWith("-ocr") ? {
                    "tesseract": true
                } : {});
            // The stand-in menu draws in its parent: the window, as the real one is a surface of its own
            it.menu.parent = win.contentItem;
            shelf.devices = [{
                    "id": "a1b2",
                    "name": "Pixel 8"
                }];
            it.more();
            shelf.devices = [{
                    "id": "a1b2",
                    "name": "Pixel 8"
                }];
        } else if (scene.startsWith("new-rename")) {
            it.rename();
            const field = part("usbNamer");
            if (scene === "new-rename-error") {
                field.text = "2026/clip.mp4";
                field.textEdited();
            } else if (scene === "new-rename-exists") {
                disk[file.path.slice(0, file.path.lastIndexOf("/")) + "/clip.mp4"] = "1:8";
                field.text = "clip.mp4";
                field.textEdited();
                it.submit();
            }
        }
        posed.start();
    }
    NumberAnimation on clock {
        running: win.frames
        from: 0
        to: 3600000
        duration: 3600000
    }

    // Frames mode: plays the film's steps due by now, then grabs when the next 1/30 s is reached
    FrameAnimation {
        property int done: 0

        running: win.frames
        onTriggered: {
            const end = win.film[win.film.length - 1][0];
            for (let i = 0; i < win.film.length - 1; i++)
                if (i >= done && win.clock >= win.film[i][0]) {
                    done = i + 1;
                    win.film[i][1]();
                }
            if (win.clock >= end) {
                stop();
                win.quitWhenSaved();
            } else if (win.clock >= 300 + win.shots * 1000 / 30) {
                const name = win.out + "/" + String(win.shots++).padStart(4, "0") + ".png";
                win.saving++;
                contentItem.grabToImage(result => {
                    if (!result.saveToFile(name))
                        Qt.exit(1);
                    win.saving--;
                    win.quitWhenSaved();
                });
            }
        }
    }
    // The last grabs may still be on their way when the film ends
    function quitWhenSaved() {
        if (saving === 0 && clock >= film[film.length - 1][0])
            Qt.exit(0);
    }

    Timer {
        id: posed

        interval: 900
        onTriggered: win.shoot()
    }
    Timer {
        id: early

        interval: 140
        onTriggered: win.shoot()
    }
}
