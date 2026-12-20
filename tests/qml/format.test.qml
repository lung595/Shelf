import QtQuick
import qs.Common
import qs.Services
import "ui"

// "Format…" on a USB drive, end to end on the real daemon, places, sheet and confirmation, with a
// fake runner that plays lsblk, the tools' probe, the package manager and scripts/format.py (so
// UDisks is never reached): the three ways in (the drive tile's menu, the palette inside the
// drive or with the keys on its tile, the Island card's button) all open the sheet and none
// formats; the sheet names the drive, pre-selects exFAT, greys a format whose mkfs is missing and
// installs it, keeps the name within the format's rules, wants the passphrase twice; "Format…"
// asks first, in the danger style, Cancel selected; only its yes starts the script, the job on
// its stdin and no passphrase in its arguments; the step and the share done show; a success
// says "Formatted as exFAT" and opens the drive; a failure and a cancel read in plain words and
// leave the sheet open; a drive that is not on USB, or read-only, is never formatted; a blank or
// locked stick keeps its tile, which only leads to Format….
// Nothing runs: every program is made up. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 640

    property var spawned: []
    // The made-up stick: its bus, whether it is read-only, where it is mounted, its volume's name
    property string tran: "usb"
    property bool ro: false
    property string mount: "/run/media/u/KEY"
    property string label: "Mes: Photos"
    // What its partition holds
    property string fstype: "exfat"
    // The mkfs tools the probe does not find
    property var absent: ["mkfs.ntfs"]
    // scripts/format.py waiting for the test to answer: its handlers, and the job it read
    property var held: null
    property var job: null
    property int killed: 0
    readonly property var sheet: daemon.formatSheet
    readonly property var body: sheet.contentLoader.item

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    // The sheet's parts of that name that show
    function named(name) {
        return h.body ? walk(h.body, c => c.objectName === name && c.visible, []) : [];
    }
    function one(name) {
        return named(name)[0] ?? null;
    }
    function ran(program) {
        return h.spawned.filter(a => a[0] === program);
    }
    function strip() {
        return walk(face, c => c.objectName === "place-usb", [])[0].parent;
    }
    function entries() {
        return strip().menu.menuItems.filter(i => i.type === "item" && !i.hidden).map(i => i.text);
    }
    function type(field, text) {
        field.text = text;
        field.textEdited();
    }

    function lsblk() {
        return JSON.stringify({
            "blockdevices": [{
                    "name": "sdz",
                    "path": "/dev/sdz",
                    "size": 8000000000,
                    "model": "Ultra",
                    "vendor": "SanDisk",
                    "serial": "S1",
                    "id-link": "usb-SanDisk_Ultra_S1-0:0",
                    "tran": h.tran,
                    "rm": true,
                    "hotplug": true,
                    "ro": h.ro,
                    "type": "disk",
                    "mountpoints": [null],
                    "children": [{
                            "name": "sdz1",
                            "path": "/dev/sdz1",
                            "size": 7999000000,
                            "label": h.label,
                            "uuid": "U1",
                            "type": "part",
                            "fstype": h.fstype,
                            "mountpoints": [h.mount === "" ? null : h.mount]
                        }]
                }]
        });
    }

    readonly property var programs: ({
            "spawn": (argv, on) => {
                h.spawned.push(argv);
                let ended = false;
                const say = (code, out) => {
                    String(out ?? "").split("\n").filter(l => l !== "").forEach(l => on.stdout?.(l));
                    ended = true;
                    on.exit?.(code);
                };
                if (argv[0] === "lsblk")
                    say(0, h.lsblk());
                // run/Tools.qml's probe: every tool it asks about is there, but the absent ones
                else if (argv[0] === "sh")
                    say(0, argv.slice(4).filter(t => !h.absent.includes(t)).join("\n"));
                // Install: the package's tools are there afterwards
                else if (argv[0] === "pkexec") {
                    h.absent = [];
                    say(0, "");
                } else if (argv[0] === "python3" && argv[argv.length - 1].endsWith("/scripts/format.py")) {
                    h.job = JSON.parse(on.input);
                    h.held = Object.assign({}, on, {
                        "end": code => {
                            ended = true;
                            h.held = null;
                            on.exit(code);
                        }
                    });
                } else
                    say(argv[0] === "udisksctl" ? 0 : 1, "");
                return {
                    "kill": () => {
                        if (ended)
                            return;
                        h.killed++;
                        h.held = null;
                        ended = true;
                        on.exit?.(143);
                    }
                };
            }
        })

    ShelfDaemon {
        id: daemon

        width: h.width
        height: h.height
    }
    ShelfFace {
        id: face

        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    // The drive is read again, as when the row of tiles shows
    function plug() {
        daemon.places.glance(true);
    }
    function open() {
        daemon.formatAsk();
    }

    readonly property var steps: [() => {
            daemon.places.runner = h.programs;
            daemon.tools.runner = h.programs;
            daemon.tools.probe();
            daemon.tab = "shelf";
            h.plug();
        }, () => {
            const at = daemon.places.tiles.findIndex(t => t.id === "usb");
            tally.check("the drive has its tile, on USB", [at >= 0, daemon.places.usb.tran, daemon.places.usb.name], [true, "usb", "Mes: Photos"]);
            // --- the palette --------------------------------------------------------------------
            tally.check("the palette: no Format while the drive is neither browsed nor under the keys", face.commands().some(c => c.what === "format"), false);
            face.tileFocus = at;
            const typed = {
                "key": Qt.Key_Control,
                "modifiers": Qt.ControlModifier,
                "accepted": false
            };
            face.key(typed);
            tally.check("Ctrl alone leaves the keys on the tile", face.tileFocus, at);
            const line = face.commands().find(c => c.what === "format");
            tally.check("the palette: Format with the keys on the drive's tile, by its name", [line?.label, line?.arg, line?.danger], ["Format %1…", "Mes: Photos", true]);
            face.command(line);
            tally.check("its command opens the sheet and formats nothing", [h.sheet.shouldBeVisible, h.ran("python3").length], [true, 0]);
            h.sheet.close();
            face.tileFocus = -1;
            // --- the tile's menu ----------------------------------------------------------------
            tally.check("a right click on another tile opens no menu", [h.strip().menuAt(0, 4, 4, false), h.strip().menu.renderActive], [false, false]);
            tally.check("a right click on the drive's tile opens its menu", [h.strip().menuAt(at, 4, 4, false), h.strip().menu.renderActive, h.entries()], [true, true, ["Open", "Format…", "Eject Mes: Photos"]]);
            const esc = {
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier,
                "accepted": false
            };
            face.key(esc);
            tally.check("Esc closes the menu, not the panel", [h.strip().menu.renderActive, esc.accepted], [false, true]);
            h.strip().menuAt(at, 0, 0, true);
            h.strip().menu.activate(h.strip().menu.menuItems.find(i => i.text === "Format…"));
        }, () => {
            // --- the sheet ----------------------------------------------------------------------
            tally.check("Format… opens the sheet on the drive, read again; nothing is formatted", [h.sheet.shouldBeVisible, h.ran("lsblk").slice(-1)[0][4].endsWith(",ID-LINK,LABEL,FSTYPE"), h.ran("python3").length], [true, true, 0]);
            tally.check("it names the drive: its volume, its make, size and device, as plain text", [h.one("formatTitle").text, h.one("formatTitle").textFormat === Text.PlainText, h.one("formatDrive").text], ["Format Mes: Photos", true, "SanDisk Ultra · 7.5 GiB · /dev/sdz"]);
            tally.check("exFAT is selected; the format whose mkfs is missing is greyed", [["exfat", "vfat", "ntfs", "ext4", "btrfs"].map(t => h.one("format-" + t).variant), h.one("format-ntfs").enabled, h.one("format-vfat").enabled], [["filled", "tonal", "tonal", "tonal", "tonal"], false, true]);
            const lacks = h.named("formatMissing");
            tally.check("and says the package it needs, with its Install", [lacks.length, h.walk(lacks[0], c => c.text !== undefined && c.objectName === "", [])[0].text, h.one("formatInstall").text], [1, "NTFS needs ntfsprogs", "Install"]);
            h.one("formatInstall").clicked();
            tally.check("Install goes through the Tools' own install, then NTFS is offered", [h.ran("pkexec"), h.one("format-ntfs").enabled, h.named("formatMissing").length], [[["pkexec", "dnf", "install", "-y", "ntfsprogs"]], true, 0]);
            tally.check("the name is the volume's, as exFAT keeps it", h.one("formatName").text, "Mes Photos");
            h.one("format-vfat").clicked();
            tally.check("FAT32 turns it to capitals", [h.one("format-vfat").variant, h.one("formatName").text], ["filled", "MES PHOTOS"]);
            h.type(h.one("formatName"), "été à la mer, 2026");
            tally.check("and keeps 11 plain characters of what is typed", h.one("formatName").text, "T  LA MER 2");
            h.one("format-exfat").clicked();
            h.type(h.one("formatName"), "Vacances d'été 2026");
            tally.check("exFAT keeps 15", h.one("formatName").text, "Vacances d'été ");
            tally.check("one partition: this partition only, at first", [h.body.whole, h.one("formatWhole").checked, h.one("formatWhole").description], [false, false, "Only /dev/sdz1 is formatted; the rest of the drive stays."]);
            // --- the passphrase -------------------------------------------------------------------
            tally.check("no passphrase asked until encryption is on", [h.named("formatPass").length, h.one("formatGo").enabled], [0, true]);
            h.one("formatEncrypt").toggled(true);
            tally.check("encryption: two masked fields, and no Format… yet", [h.one("formatPass").echoMode === TextInput.Password, h.one("formatAgain").echoMode === TextInput.Password, h.one("formatGo").enabled], [true, true, false]);
            h.type(h.one("formatPass"), "correct horse");
            h.type(h.one("formatAgain"), "correct house");
            tally.check("two passphrases that differ: said, still no Format…", [h.one("formatSecret").text, h.one("formatGo").enabled], ["The two passphrases differ", false]);
            h.type(h.one("formatAgain"), "correct horse");
            tally.check("the same twice: Format… is offered", [h.named("formatSecret").length, h.one("formatGo").enabled], [0, true]);
            // --- the confirmation -----------------------------------------------------------------
            h.one("formatGo").clicked();
            tally.check("Format… asks first: the danger dialog, Cancel selected, the button says Format", [daemon.confirm.shouldBeVisible, daemon.confirm.danger, daemon.confirm.selectedButton, daemon.confirm.confirmButtonText, daemon.confirm.cancelButtonText], [true, true, 0, "Format", "Cancel"]);
            tally.check("it names the drive: its volume, its make, its size, its device, and what goes", [daemon.confirm.confirmTitle, daemon.confirm.confirmMessage], ["Format “Mes: Photos”?", "SanDisk Ultra · 7.5 GiB · /dev/sdz\n\nEverything on /dev/sdz1 is erased. This cannot be undone."]);
            daemon.confirm._activate(0);
            tally.check("Cancel: nothing starts, the sheet and what was typed stay", [h.ran("python3").length, h.sheet.shouldBeVisible, h.one("formatPass").text], [0, true, "correct horse"]);
            h.one("formatErase").toggled(true);
            h.one("formatGo").clicked();
            daemon.confirm._activate(1);
        }, () => {
            // --- the format -------------------------------------------------------------------------
            const argv = h.ran("python3");
            tally.check("its yes starts the script, once, nothing in its arguments", [argv.length, argv[0].slice(0, 2), argv[0].length, JSON.stringify(h.spawned).includes("correct horse")], [1, ["python3", "-I"], 3, false]);
            tally.check("the job is on its stdin: the drive with its size and by-id name, the partition, exFAT", [h.job.disk, h.job.size, h.job.id, h.job.target, h.job.whole, h.job.type], ["/dev/sdz", 8000000000, "usb-SanDisk_Ultra_S1-0:0", "/dev/sdz1", false, "exfat"]);
            tally.check("with UDisks' options: the name, the passphrase, LUKS2, the zero-fill", h.job.options, {
                "label": "Vacances d'été",
                "encrypt.passphrase": "correct horse",
                "encrypt.type": "luks2",
                "erase": "zero",
                "update-partition-type": true
            });
            tally.check("the fields let go of the passphrase", [h.walk(h.body, c => c.objectName === "formatPass", [])[0].text, h.walk(h.body, c => c.objectName === "formatAgain", [])[0].text], ["", ""]);
            tally.check("the sheet shows it working, the choices gone", [daemon.formatter.working, h.one("formatStep").text, h.named("formatGo").length, h.named("formatName").length, h.one("formatCancel").text], [true, "Formatting…", 0, 0, "Cancel"]);
            h.held.stdout("step erase");
            h.held.stdout("progress 0.4231");
            tally.check("the zero-fill: its step and its share done, on a bar as wide as the sheet's content, its track showing", [h.one("formatStep").text, h.one("formatBar").value, h.one("formatBar").known, h.one("formatBar").width === h.one("formatBar").parent.width && h.one("formatBar").width > 300, h.one("formatBar").trackColor.a > 0.2], ["Erasing…  42 %", 0.4231, true, true, true]);
            const live = IslandActivityService.entries.find(e => e.source === "shelf" && e.id === "device");
            tally.check("the closed Island shows it as a live activity, its click asks for the sheet", [live?.title, live?.clickTarget, live?.clickMethod, JSON.stringify(live).indexOf("SanDisk")], ["Formatting", "shelf", "formatShown", -1]);
            h.sheet.close();
            const ipc = Array.from(daemon.data).find(o => typeof o.daemon === "object" && o.data && Array.from(o.data).some(x => typeof x.formatShown === "function"));
            const verbs = Array.from(ipc.data).find(x => typeof x.formatShown === "function");
            tally.check("that click opens the sheet on the format running", [verbs.formatShown(), h.sheet.shouldBeVisible], ["SHELF_OK", true]);
            h.held.stdout("step format");
            tally.check("making the file system tells no share: the whole line waves, no playhead", [h.one("formatStep").text, h.one("formatBar").known, h.one("formatBar").value, h.one("formatBar").isPlaying, h.one("formatBar").playheadColor.a], ["Formatting…", false, 1, true, 0]);
            SettingsData.reduceMotion = true;
            tally.check("with DMS's animations off nothing waves: the bare track", [h.one("formatBar").isPlaying, h.one("formatBar").value], [false, 0]);
            SettingsData.reduceMotion = false;
            // Closed meanwhile, opened again from the Island's card: still that format
            h.sheet.close();
            daemon.usbAct("format", daemon.places.usb);
            tally.check("closed and reopened while it works: the same format, no second one", [h.sheet.shouldBeVisible, h.one("formatStep").text, h.ran("python3").length], [true, "Formatting…", 1]);
            // --- outside the sheet ------------------------------------------------------------------
            h.sheet.close();
            const at = daemon.places.tiles.findIndex(t => t.id === "usb");
            const tile = h.walk(face, c => c.objectName === "place-usb", [])[0];
            const part = name => h.walk(tile, c => c.objectName === name, [])[0];
            tally.check("the sheet closed: the drive's tile waves a bar as wide as its text, says the step, offers no Eject", [part("tileFormatBar").visible, part("tileFormatBar").known, part("tileFormatBar").width === part("tileDetail").width && part("tileFormatBar").width > 20, part("tileDetail").text, part("eject").visible], [true, false, true, "Formatting…", false]);
            h.held.stdout("step erase");
            h.held.stdout("progress 0.4231");
            tally.check("a zero-fill: the share done, on the bar and in words", [part("tileFormatBar").value, part("tileDetail").text], [0.4231, "Erasing 42 %"]);
            face.tileFocus = at;
            tally.check("the palette offers no Eject meanwhile", face.commands().some(c => c.what === "eject"), false);
            face.tileFocus = -1;
            face.openPlace(at);
            tally.check("a click on the tile shows the sheet again, opens nothing, starts nothing", [h.sheet.shouldBeVisible, daemon.places.at, h.ran("python3").length], [true, "", 1]);
            h.sheet.close();
            tally.check("its menu too: the sheet, no menu", [h.strip().menuAt(at, 4, 4, false), h.strip().menu.renderActive, h.sheet.shouldBeVisible], [true, false, true]);
            h.sheet.close();
            // The face opened inside the drive: a card in the list's place
            daemon.places.open("usb");
            const card = name => h.walk(face, c => c.objectName === name && c.visible, [])[0] ?? null;
            tally.check("inside the drive: the card's step, its bar as wide as the card, its Cancel; no file, no empty folder", [face.formatting, card("placeFormatStep")?.text, card("placeFormatBar")?.value, card("placeFormatBar")?.width === card("placeFormatBar")?.parent.width && card("placeFormatBar")?.width > 300, card("placeFormatCancel")?.text, h.walk(face, c => c.visible && c.mode === "folder", []).length], [true, "Erasing 42 %", 0.4231, true, "Cancel", 0]);
            tally.check("the header shows neither Eject nor refresh meanwhile", [h.walk(face, c => c.objectName === "placeEject", [])[0]?.visible, h.walk(face, c => c.objectName === "placeRefresh", [])[0]?.visible], [false, false]);
            tally.check("the card spans the body, from its left edge, as the list does", [card("placeFormatCard")?.x, card("placeFormatCard")?.width === card("placeFormatCard")?.parent.width], [0, true]);
            daemon.places.close();
            h.held.stdout("step format");
            h.label = "Vacances d'été";
            h.mount = "/run/media/u/Vacances d'été";
            h.held.stdout("step mount");
            h.held.stdout("mounted /run/media/u/Vacances d'été");
            h.held.end(0);
        }, () => {
            tally.check("done: the sheet closes, the toast says as what", [h.sheet.shouldBeVisible, daemon.formatter.working, ToastService.said.slice(-1)[0].trim()], [false, false, "Formatted as exFAT"]);
            tally.check("and the new volume opens in the places", [daemon.places.at, daemon.places.usb.name, daemon.places.usb.mount], ["usb", "Vacances d'été", "/run/media/u/Vacances d'été"]);
            tally.check("the palette offers Format inside the drive", face.commands().some(c => c.what === "format"), true);
            tally.check("the header's Eject and refresh are back", [h.walk(face, c => c.objectName === "placeEject", [])[0]?.visible, h.walk(face, c => c.objectName === "placeRefresh", [])[0]?.visible], [true, true]);
            face.closePlace();
            // --- the Island's card ------------------------------------------------------------------
            const drive = daemon.places.usb;
            tally.check("the card offers Format… last; the notification's choices do not", [daemon.usbCardChoices(drive).map(c => c.id), daemon.usbChoices(drive).map(c => c.id)], [["open", "eject", "format"], ["open", "eject"]]);
            const before = h.ran("python3").length;
            daemon.usbAct("format", Object.assign({}, drive, {
                "uuid": "OTHER"
            }));
            tally.check("the card of a stick that is no longer the one plugged opens nothing", h.sheet.shouldBeVisible, false);
            daemon.usbAct("format", drive);
            tally.check("its button opens the sheet too: nothing is formatted without the confirmation", [h.sheet.shouldBeVisible, daemon.confirm.shouldBeVisible, h.ran("python3").length - before], [true, false, 0]);
            // --- a failure ----------------------------------------------------------------------------
            h.one("formatWhole").toggled(true);
            h.one("format-ext4").clicked();
            h.one("formatGo").clicked();
            tally.check("the whole drive: the confirmation says every partition goes", daemon.confirm.confirmMessage.split("\n\n")[1], "Everything on the drive is erased, every partition of it. This cannot be undone.");
            daemon.confirm._activate(1);
            tally.check("the job: the disk, a GPT table, a Linux partition handed to the user", [h.job.target, h.job.whole, h.job.table, h.job.kind, h.job.options], ["/dev/sdz", true, "gpt", "0fc63daf-8483-4772-8e79-3d69d8477de4", {
                    "label": "Vacances d'été",
                    "take-ownership": true
                }]);
            h.held.stderr("format.py: GDBus.Error:org.freedesktop.UDisks2.Error.NotAuthorizedDismissed: The authentication dialog was dismissed");
            h.held.end(1);
        }, () => {
            tally.check("the password prompt closed: one plain sentence, the sheet and its choices back", [h.sheet.shouldBeVisible, h.one("formatError").text, h.one("formatGo").enabled, h.one("format-ext4").variant], [true, "The password prompt was closed. Nothing was changed.", true, "filled"]);
            // --- Cancel -------------------------------------------------------------------------------
            h.one("formatGo").clicked();
            daemon.confirm._activate(1);
            h.held.stdout("step table");
            // Cancelled from the drive's own view, the sheet's own Cancel being the same call
            daemon.places.open("usb");
            h.walk(face, c => c.objectName === "placeFormatCancel", [])[0].clicked();
        }, () => {
            tally.check("Cancel stops the script and says what that left", [h.killed, daemon.formatter.working, h.one("formatError").text], [1, false, "Cancelled. The drive must be formatted again before it can be used."]);
            const card = name => h.walk(face, c => c.objectName === name && c.visible, [])[0] ?? null;
            tally.check("inside the drive the card stays: the same sentence, Back and Format…, no bar, no Cancel, no empty folder", [face.formatting, card("placeFormatStep")?.text, card("placeFormatBack")?.text, card("placeFormatAgain")?.text, card("placeFormatBar"), card("placeFormatCancel"), h.walk(face, c => c.visible && c.mode === "folder", []).length], [true, "Cancelled. The drive must be formatted again before it can be used.", "Back", "Format…", null, null, 0]);
            card("placeFormatBack").clicked();
            tally.check("Back leaves the drive, and the card with it", [daemon.places.at, face.formatting, face.formatFailed], ["", false, false]);
            // The table is new and empty: the tile's partition is gone
            h.one("formatGo").clicked();
            daemon.confirm._activate(1);
            h.held.stdout("step format");
            h.held.stderr("format.py: GDBus.Error:org.freedesktop.UDisks2.Error.Failed: Error creating file system");
            h.held.end(1);
            tally.check("UDisks' own failure once it began: the drive must be formatted again", h.one("formatError").text, "Formatting stopped with an error. The drive must be formatted again before it can be used.");
            h.sheet.close();
            // --- drives never formatted -----------------------------------------------------------------
            h.ro = true;
            h.open();
        }, () => {
            tally.check("a read-only stick: the sheet says why, and offers no Format…", [h.one("formatRefused").text, h.named("formatGo").length, h.named("formatName").length, h.one("formatCancel").text], ["It is read-only (check its write-protect switch)", 0, 0, "Close"]);
            h.one("formatCancel").clicked();
            h.ro = false;
            // --- nothing on it to mount -------------------------------------------------------------
            h.fstype = "";
            h.label = "";
            h.mount = "";
            h.plug();
        }, () => {
            const at = daemon.places.tiles.findIndex(t => t.id === "usb");
            const tile = daemon.places.tiles[at];
            tally.check("a blank stick (wiped, a format cancelled) keeps its tile, which says so: no drop, no Eject", [daemon.places.usbBare, tile.label, tile.detail, tile.drop, tile.eject], ["blank", "SanDisk Ultra", ["Not formatted"], false, false]);
            face.openPlace(at);
            tally.check("a click on it opens its menu, where Format… is alone; nothing is opened or mounted", [h.strip().menu.renderActive, h.entries(), daemon.places.at, h.ran("udisksctl").length], [true, ["Format…"], "", 0]);
            h.strip().menu.hide();
            face.tileFocus = at;
            tally.check("the palette, the keys on its tile: Format, no Eject; it is no place to move a file to", [face.commands().filter(c => c.what === "format" || c.what === "eject").map(c => c.what), face.destinations().some(p => p.key === "usb")], [["format"], false]);
            face.tileFocus = -1;
            tally.check("the Island's card says it and offers Format…", [daemon.usbState(daemon.places.usb).words, daemon.usbCardChoices(daemon.places.usb).map(c => c.id), daemon.usbChoices(daemon.places.usb).map(c => c.id)], ["Not formatted", ["ignore", "format"], ["ignore"]]);
            h.open();
        }, () => {
            tally.check("its sheet: the drive under its make, exFAT, this partition", [h.one("formatTitle").text, h.one("format-exfat").variant, h.one("formatName").text, h.one("formatWhole").description], ["Format SanDisk Ultra", "filled", "", "Only /dev/sdz1 is formatted; the rest of the drive stays."]);
            h.one("formatGo").clicked();
            daemon.confirm._activate(1);
            tally.check("and it is formatted as any drive", [h.job.target, h.job.type, h.job.options.label], ["/dev/sdz1", "exfat", ""]);
            h.held.end(1);
            h.sheet.close();
            h.fstype = "crypto_LUKS";
            h.plug();
        }, () => {
            const at = daemon.places.tiles.findIndex(t => t.id === "usb");
            tally.check("a locked encrypted stick: its tile says Encrypted, the card too, and Format… is all it offers", [daemon.places.usbBare, daemon.places.tiles[at].detail, daemon.usbState(daemon.places.usb).words, daemon.usbCardChoices(daemon.places.usb).map(c => c.id), h.strip().menuAt(at, 0, 0, false), h.entries()], ["locked", ["Encrypted"], "Encrypted", ["ignore", "format"], true, ["Format…"]]);
            h.strip().menu.hide();
            h.fstype = "exfat";
            h.label = "Vacances d'été";
            h.mount = "/run/media/u/Vacances d'été";
            h.tran = "sata";
            h.plug();
        }, () => {
            const at = daemon.places.tiles.findIndex(t => t.id === "usb");
            const before = h.ran("lsblk").length;
            face.tileFocus = at;
            tally.check("a removable drive that is not on USB: no Format in its menu, the palette or the card", [h.entries(), face.commands().some(c => c.what === "format"), daemon.usbCardChoices(daemon.places.usb).map(c => c.id)], [["Open", "Eject Vacances d'été"], false, ["open", "eject"]]);
            h.open();
            tally.check("and asking anyway opens nothing", [h.sheet.shouldBeVisible, h.ran("lsblk").length - before], [false, 0]);
            tally.check("across the whole test the passphrase reached no command line and no toast", [JSON.stringify(h.spawned).includes("correct"), JSON.stringify(ToastService.said).includes("correct")], [false, false]);
        }]

    Timer {
        property int step: 0
        interval: 500
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
