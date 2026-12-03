import QtQuick
import qs.Common
import qs.Services
import "ui"

// "Flash to USB", end to end on the real daemon, store, jobs and pane, with a fake runner that
// plays realpath, stat, findmnt, lsblk, udisksctl and the relay (scripts/flash.py): the picker
// lists only the USB drives that may be written (never the system's, never the one holding the
// image), "Flash…" asks first with Cancel selected, the write runs its commands in order (look,
// unmount, look again, then pkexec dd on the confirmed /dev/sdX only), the card shows the drive,
// the percent and the speed, then Verify compares the read-back hash with the image's. A drive
// swapped before the write stops it before dd; Cancel says what it left on the stick; pkexec
// dismissed and a busy drive read in plain words. Nothing runs: every program is made up.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 640

    property string isoId: ""
    property var spawned: []
    // The fake system: what lsblk lists, and the relay or hash.py waiting for the test to answer
    property bool mounted: true
    property string serial: "4C530001"
    property bool swap: false
    property bool holdUnmount: false
    property var held: null
    property int killed: 0
    readonly property string same: "ab".repeat(32)

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function named(name) {
        return walk(face, c => c.objectName === name && c.visible, []);
    }
    // The programs the flash runs, in order, from a mark on
    function ran(from) {
        return h.spawned.slice(from).filter(a => ["realpath", "stat", "findmnt", "lsblk", "udisksctl", "python3"].includes(a[0]));
    }
    function heads(from) {
        return ran(from).map(a => a[0] === "udisksctl" ? a.slice(0, 4).join(" ") : a[0]);
    }
    function row() {
        return daemon.shelfItems.get(daemon.store.indexOf(h.isoId));
    }

    // lsblk 2.42's -J -b shape: the laptop's NVMe holding /, a SanDisk stick (sda), a 1 TB USB
    // SSD (sdb) and the Kingston stick the image is on (sde)
    function tree() {
        const n = (name, size, more) => Object.assign({
                name,
                "path": "/dev/" + name,
                size,
                "model": null,
                "vendor": null,
                "tran": null,
                "rm": false,
                "hotplug": false,
                "type": "disk",
                "mountpoints": [null],
                "pkname": null,
                "ro": false,
                "serial": null
            }, more);
        const usb = {
            "tran": "usb",
            "rm": true,
            "hotplug": true
        };
        return {
            "blockdevices": [n("nvme0n1", 512e9, {
                    "model": "KINGSTON SNV2S512G",
                    "tran": "nvme",
                    "serial": "50026B76",
                    "children": [n("nvme0n1p1", 511e9, {
                            "type": "part",
                            "tran": "nvme",
                            "mountpoints": ["/"],
                            "pkname": "nvme0n1"
                        })]
                }), n("sda", 30.8e9, Object.assign({
                    "model": "Ultra",
                    "vendor": "SanDisk ",
                    "serial": h.serial,
                    "id-link": "usb-SanDisk_Ultra_" + h.serial + "-0:0",
                    "children": [n("sda1", 30.8e9, Object.assign({
                                "type": "part",
                                "mountpoints": [h.mounted ? "/run/media/me/STICK" : null],
                                "pkname": "sda"
                            }, usb))]
                }, usb)), n("sdb", 1000.2e9, {
                    "model": "PSSD T7",
                    "vendor": "Samsung",
                    "serial": "S5SXNS0R",
                    "tran": "usb",
                    "hotplug": true
                }), n("sde", 61.9e9, Object.assign({
                    "model": "DataTraveler 3.0",
                    "vendor": "Kingston",
                    "serial": "E0D55EA5",
                    "children": [n("sde1", 61.9e9, Object.assign({
                                "type": "part",
                                "mountpoints": ["/run/media/me/ISOS"],
                                "pkname": "sde"
                            }, usb))]
                }, usb))]
        };
    }

    readonly property var fake: ({
            "spawn": (argv, on) => {
                h.spawned.push(argv);
                let ended = false;
                const say = (code, out) => {
                    String(out ?? "").split("\n").filter(l => l !== "").forEach(l => on.stdout?.(l));
                    ended = true;
                    on.exit?.(code);
                };
                const proc = {
                    "kill": () => {
                        if (ended)
                            return;
                        h.killed++;
                        h.held = null;
                        ended = true;
                        on.exit?.(143);
                    }
                };
                if (argv[0] === "realpath")
                    say(0, "/run/media/me/ISOS/disk.iso");
                else if (argv[0] === "stat")
                    say(0, "2100000000 regular file");
                else if (argv[0] === "findmnt")
                    say(0, "/dev/sde1");
                else if (argv[0] === "lsblk")
                    say(0, JSON.stringify(h.tree()));
                else if (argv[0] === "udisksctl" && h.holdUnmount)
                    h.held = on;
                else if (argv[0] === "udisksctl") {
                    h.mounted = false;
                    if (h.swap)
                        h.serial = "0000OTHER";
                    say(0, "Unmounted /dev/sda1.");
                } else if (argv[0] === "python3")
                    h.held = on;
                else
                    say(0, "");
                return proc;
            }
        })

    ShelfDaemon {
        id: daemon

        mock: false
    }
    ShelfFace {
        id: face

        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    property int mark: 0
    property var hex: ""

    readonly property var steps: [() => {
            // The shelf's own look at its files: the image is there
            daemon.store.runner = (argv, input, done) => done(0, argv[0] === "sh" ? argv.slice(4).map(() => "2100000000").join("\n") + "\n" : argv[0] === "stat" ? "2100000000 regular file\n" : "");
            daemon.tools.present = {
                "udisksctl": true
            };
            daemon.tools.runner = h.fake;
            daemon.store.items.append(daemon.item({
                "id": "iso1",
                "kind": "iso",
                "title": "disk.iso",
                "url": "file:///data/disk.iso",
                "path": "/data/disk.iso"
            }));
            h.isoId = daemon.store.items.get(0).id;
        }, () => {
            h.mark = h.spawned.length;
            face.menuAt(0, 40, 40, false);
            const entry = face.menu.menuItems.find(i => i.text === "Flash to USB…");
            tally.check("the ISO's menu offers Flash to USB…", entry !== undefined, true);
            face.menu.activate(entry);
        }, () => {
            const found = daemon.usb.found;
            tally.check("the menu entry opens the picker, it starts nothing", [daemon.usb.picking, daemon.jobOf[h.isoId] === undefined], [h.isoId, true]);
            tally.check("the picker looks: where the image really is, its size, its filesystem, then every drive", h.ran(h.mark), [["realpath", "-e", "--", "/data/disk.iso"], ["stat", "-L", "-c", "%s %F", "--", "/run/media/me/ISOS/disk.iso"], ["findmnt", "-n", "-v", "-o", "SOURCE", "-T", "/run/media/me/ISOS/disk.iso"], ["lsblk", "-J", "-b", "-o", "NAME,PATH,SIZE,MODEL,VENDOR,TRAN,RM,HOTPLUG,TYPE,MOUNTPOINTS,PKNAME,RO,SERIAL,ID-LINK"]]);
            tally.check("it shows in the pane, for the ISO", [h.named("flashRefresh").length, daemon.usb.picking === h.isoId], [1, true]);
            tally.check("the stick and the USB SSD are offered, never the system's NVMe nor the stick holding the image", found.drives.map(d => d.path), ["/dev/sda", "/dev/sdb"]);
            tally.check("the image's own stick stays listed with why", found.skipped.map(s => [s.drive.path, s.why]), [["/dev/sde", "It holds this image"]]);
            tally.check("each drive: name, size and device; the 1 TB one warned", h.named("flashDrive").map(r => [...new Set(h.walk(r, c => typeof c.text === "string" && c.visible && c.text !== "" && c.name === undefined, []).map(c => c.text))]), [["SanDisk Ultra", "29 GiB  ·  /dev/sda", "Flash…"], ["Samsung PSSD T7", "932 GiB  ·  /dev/sdb", "This is a large drive — make sure it is the USB stick.", "Flash…"]]);
            h.mark = h.spawned.length;
            h.named("flashGo")[0].clicked();
        }, () => {
            const c = daemon.confirm;
            tally.check("Flash… asks first: DMS's confirmation, danger, Cancel selected", [c.shouldBeVisible, c.confirmTitle, c.confirmMessage, c.confirmButtonText, c.cancelButtonText, c.danger, c.selectedButton], [true, "Flash to USB", "Erase SanDisk Ultra 29 GiB (/dev/sda)? Everything on it will be lost.", "Erase and flash", "Cancel", true, 0]);
            c._activate(0);
            tally.check("Cancel: nothing runs, the picker stays", [h.ran(h.mark).length, daemon.jobOf[h.isoId] === undefined, daemon.usb.picking === h.isoId], [0, true, true]);
            h.named("flashGo")[1].clicked();
            tally.check("a large drive's confirmation warns again", c.confirmMessage, "Erase Samsung PSSD T7 932 GiB (/dev/sdb)? Everything on it will be lost.\n\nThis is a large drive — make sure it is the USB stick.");
            c._activate(0);
            h.named("flashGo")[0].clicked();
            c._activate(1);
        }, () => {
            tally.check("confirmed: looked at again, unmounted, looked at once more, then the write", h.heads(h.mark), ["realpath", "stat", "findmnt", "lsblk", "udisksctl unmount -b /dev/sda1", "realpath", "stat", "findmnt", "lsblk", "python3"]);
            tally.check("the write: pkexec, the relay's guard, then dd on the confirmed stick's by-id name only, argv only", h.ran(h.mark).pop().slice(3).map((a, i) => i === 4 ? a.endsWith("/scripts/flash.py") : a), ["--", "pkexec", "/usr/bin/python3", "-I", true, "--guard", "/dev/disk/by-id/usb-SanDisk_Ultra_4C530001-0:0", "30800000000", "4C530001", "--", "/usr/bin/dd", "if=/run/media/me/ISOS/disk.iso", "of=/dev/disk/by-id/usb-SanDisk_Ultra_4C530001-0:0", "bs=4M", "conv=fsync,nocreat", "oflag=direct", "status=progress"]);
            tally.check("the relay is scripts/flash.py, isolated", h.ran(h.mark).pop().slice(0, 3).map((a, i) => i === 2 ? a.endsWith("/scripts/flash.py") : a), ["python3", "-I", true]);
            tally.check("the picker closed, the row works", [daemon.usb.picking, h.row().op], ["", "Flash to USB"]);
            h.held.stderr("840000000 bytes (840 MB, 801 MiB) copied, 10 s, 84 MB/s");
        }, () => {
            h.held.stderr("1050000000 bytes (1.1 GB, 1001 MiB) copied, 12 s, 87.5 MB/s");
            tally.check("dd's lines move the bar", Math.round(daemon.jobs.items.get(0).progress * 100), 50);
            tally.check("the card: the drive, the speed, Cancel", [h.named("cardDrive")[0]?.value, h.named("cardSpeed")[0]?.value !== "", h.named("cardCancel").length, h.named("cardVerify").length], ["SanDisk Ultra · 29 GiB · /dev/sda", true, 1, 0]);
            h.held.exit(0);
        }, () => {
            tally.check("written: said on the row, Verify offered", [h.row().done, h.row().ok, h.named("cardVerify").length, h.named("cardCancel").length], ["Written to SanDisk Ultra", true, 1, 0]);
            h.mark = h.spawned.length;
            h.named("cardVerify")[0].clicked();
        }, () => {
            tally.check("Verify looks again, then reads back exactly the image's length", h.heads(h.mark), ["realpath", "stat", "findmnt", "lsblk", "python3"]);
            tally.check("the read-back: pkexec dd from the drive, counted in bytes, hashed by the relay", h.ran(h.mark).pop().slice(3), ["--hash", "2100000000", "--", "pkexec", "/usr/bin/dd", "if=/dev/sda", "bs=4M", "iflag=count_bytes", "count=2100000000", "status=progress"]);
            h.held.stdout("sha256 " + h.same);
            h.held.exit(0);
            tally.check("then the image itself, by hash.py", h.ran(h.mark).pop().slice(1), [daemon.jobs.script, "/run/media/me/ISOS/disk.iso"]);
            h.held.stdout("P 50");
            h.held.stdout("sha256 " + h.same);
            h.held.exit(0);
        }, () => {
            tally.check("the same hash: Verified, Verify again in the hash's well, nothing to flash again", [daemon.details[h.isoId].verdict, h.row().done, h.named("cardReread").length, h.named("cardVerify").length, h.named("cardAgain").length], ["identical", "Verified", 1, 0, 0]);
            h.named("cardReread")[0].clicked();
            h.held.stdout("sha256 " + h.same);
            h.held.exit(0);
            h.held.stdout("sha256 " + "cd".repeat(32));
            h.held.exit(0);
        }, () => {
            tally.check("another hash: Does not match, Flash again offered", [daemon.details[h.isoId].verdict, h.row().done, h.named("cardAgain").length, h.named("flashGo").length], ["different", "Does not match", 1, 0]);
            // A drive swapped while it unmounts: the write stops before dd. The card's Flash
            // again lists the drives as the pane's button does
            h.mounted = true;
            h.swap = true;
            h.named("cardAgain")[0].clicked();
        }, () => {
            h.named("flashGo")[0].clicked();
            h.mark = h.spawned.length;
            daemon.confirm._activate(1);
        }, () => {
            tally.check("a swapped drive: no dd, why in plain words", [h.heads(h.mark).includes("python3"), h.row().done], [false, "The drive is not the one you chose any more: it was unplugged, swapped or changed. Nothing was written."]);
            h.swap = false;
            h.serial = "4C530001";
            h.mounted = true;
            h.holdUnmount = true;
            daemon.flashPick(0);
        }, () => {
            h.named("flashGo")[0].clicked();
            h.mark = h.spawned.length;
            daemon.confirm._activate(1);
            daemon.flashCancel(h.isoId);
        }, () => {
            tally.check("Cancel before dd: nothing was written", [h.heads(h.mark).includes("python3"), h.killed, h.row().done], [false, 1, "Cancelled. Nothing was written."]);
            h.holdUnmount = false;
            h.mounted = true;
            daemon.flashPick(0);
        }, () => {
            h.named("flashGo")[0].clicked();
            daemon.confirm._activate(1);
            h.held.stderr("4194304 bytes (4.2 MB, 4.0 MiB) copied, 1 s, 4.2 MB/s");
            h.named("cardCancel")[0].clicked();
        }, () => {
            tally.check("Cancel during dd: the relay is stopped, the stick said unusable", [h.killed, h.row().done], [2, "Cancelled. The stick is unusable until it is flashed again."]);
            tally.check("a cancel is no failure on the card: noted, Flash again offered", [daemon.details[h.isoId].cancelled, h.named("cardVerdict")[0]?.name, h.named("cardAgain").length], [true, "block", 1]);
            h.mounted = true;
            daemon.flashPick(0);
        }, () => {
            h.named("flashGo")[0].clicked();
            daemon.confirm._activate(1);
            h.held.exit(126);
        }, () => {
            tally.check("the password prompt closed: nothing written", h.row().done, "The password prompt was closed. Nothing was written.");
            h.mounted = true;
            daemon.flashPick(0);
        }, () => {
            h.named("flashGo")[0].clicked();
            daemon.confirm._activate(1);
            h.held.stderr("dd: failed to open '/dev/sda': Device or resource busy");
            h.held.exit(1);
        }, () => {
            tally.check("a busy drive, in plain words", [h.row().done, h.named("cardError")[0]?.text], ["The drive is busy: something still uses it. Nothing was written.", "The drive is busy: something still uses it. Nothing was written."]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
