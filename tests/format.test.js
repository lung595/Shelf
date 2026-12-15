// Format.js: which drive "Format…" takes, on made-up lsblk trees (a USB stick, the same one
// encrypted and unlocked, an installer's stick, a stick with no table, the laptop's own disk, a
// system booted from USB, a built-in card reader, a read-only stick, a stick in an LVM); the
// formats offered and the one pre-selected; a volume's name as each format keeps it; the job
// handed to scripts/format.py, with UDisks' options as they are sent; the script's lines and its
// failures in plain words. Nothing runs and no drive is read: made-up values only.
// Run from the plugin root: gjs tests/format.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Format = load("Format.js");
const Catalogue = load("Catalogue.js");

const GB = 1e9;
function node(name, size, more) {
    return Object.assign({ name, "path": "/dev/" + name, size, "model": null, "vendor": null, "tran": null, "rm": false, "hotplug": false, "type": "disk", "mountpoints": [null], "ro": false, "serial": null, "id-link": null, "label": null, "fstype": null }, more);
}
const usb = { "tran": "usb", "rm": true, "hotplug": true, "model": "Ultra", "vendor": "SanDisk ", "serial": "4C530001", "id-link": "usb-SanDisk_Ultra_4C530001-0:0" };
function stick(parts, more) {
    const d = node("sda", 30.8 * GB, Object.assign({}, usb, more));
    if (parts.length)
        d.children = parts;
    return d;
}
const part = (n, more) => node("sda" + n, 30.7 * GB, Object.assign({ "type": "part", "fstype": "exfat", "label": "VACANCES" }, more));
const tree = disks => JSON.stringify({ "blockdevices": disks });
const tile = dev => ({ "dev": dev, "disk": "/dev/sda" });
const of = (disks, dev, busy) => Format.target(tree(disks), tile(dev ?? "/dev/sda1"), busy);

// --- the drive ------------------------------------------------------------------------------
const plain = of([stick([part("1", { "mountpoints": ["/run/media/u/VACANCES"] })])]);
eq("a USB stick: its make, size and by-id name, its volume's name, the partition to format", [plain.why, plain.drive.name, plain.drive.size, plain.drive.id, plain.drive.label, plain.drive.part, plain.drive.partitions, plain.drive.parts], ["", "SanDisk Ultra", 30.8 * GB, "usb-SanDisk_Ultra_4C530001-0:0", "VACANCES", "/dev/sda1", 1, ["/dev/sda1"]]);
const crypt = node("luks-9f", 30.7 * GB, { "path": "/dev/mapper/luks-9f", "type": "crypt", "fstype": "ext4", "label": "Secret", "mountpoints": ["/run/media/u/Secret"] });
const locked = of([stick([part("1", { "fstype": "crypto_LUKS", "label": null, "children": [crypt] })])], "/dev/mapper/luks-9f");
eq("an unlocked encrypted stick: the name of the volume inside, the partition around it", [locked.why, locked.drive.label, locked.drive.part], ["", "Secret", "/dev/sda1"]);
const bare = of([stick([], { "fstype": "vfat", "label": "BARE" })], "/dev/sda");
eq("no partition table: the disk itself is what is formatted", [bare.drive.part, bare.drive.partitions, bare.drive.label], ["/dev/sda", 0, "BARE"]);
const image = of([stick([part("1", { "fstype": "iso9660", "label": "Fedora-WS-Live" }), part("2", { "fstype": "vfat", "label": "ANACONDA" })])], "/dev/sda2");
eq("an installer's stick: the second partition is the tile's, and the one formatted", [image.drive.part, image.drive.partitions], ["/dev/sda2", 2]);
eq("the whole drive is proposed unless it has its one partition", [plain, bare, image].map(t => Format.wholeFirst(t.drive)), [false, true, true]);

const why = (disk, busy) => Format.target(tree([disk]), { "dev": disk.children?.[0].path ?? disk.path, "disk": disk.path }, busy);
const laptop = node("nvme0n1", 512 * GB, { "tran": "nvme", "children": [node("nvme0n1p1", 1 * GB, { "type": "part", "mountpoints": ["/boot/efi"] }), node("nvme0n1p2", 511 * GB, { "type": "part", "mountpoints": ["/", "/home"] })] });
const sata = node("sdb", 2000 * GB, { "tran": "sata", "hotplug": true, "children": [node("sdb1", 2000 * GB, { "type": "part", "mountpoints": ["/mnt/data"] })] });
const card = node("mmcblk0", 32 * GB, { "tran": "mmc", "rm": true, "hotplug": true, "children": [node("mmcblk0p1", 32 * GB, { "type": "part" })] });
const fixed = stick([part("1")], { "rm": false, "hotplug": false });
eq("never an internal disk, a hot-plug SATA disk, a built-in card reader, a USB disk that cannot be pulled", [laptop, sata, card, fixed].map(d => [why(d).drive, why(d).why]), [[null, "Not a removable USB drive"], [null, "Not a removable USB drive"], [null, "Not a removable USB drive"], [null, "Not a removable USB drive"]]);
eq("never the drive holding / or /home, even on USB", [["/"], ["/home"], ["/boot/efi"], ["/var/lib/x"]].map(m => why(stick([part("1", { "mountpoints": m })])).why), ["It holds the running system", "It holds the running system", "It holds the running system", "It holds the running system"]);
const live = stick([part("1", { "children": [node("live-rw", 8 * GB, { "path": "/dev/mapper/live-rw", "type": "dm", "mountpoints": ["/"] })] })]);
eq("the system deep under it counts too", why(live).why, "It holds the running system");
eq("read-only, empty, in an LVM, a path that is no disk's, one Shelf is flashing: refused, with why", [
    why(stick([part("1")], { "ro": true })).why,
    why(stick([], { "size": 0 })).why,
    why(stick([part("1", { "fstype": "LVM2_member", "children": [node("vg-lv", 1, { "path": "/dev/mapper/vg-lv", "type": "lvm" })] })])).why,
    why(node("loop0", 1 * GB, Object.assign({}, usb, { "type": "loop" }))).why,
    why(node("dm-0", 1 * GB, usb)).why,
    why(stick([part("1")]), ["/dev/sda"]).why], ["It is read-only (check its write-protect switch)", "No card or medium in it", "In use by LVM or RAID", "Not a removable USB drive", "Not a drive Shelf writes to", "Shelf is using it"]);
eq("a drive pulled since, an answer that is not lsblk's, no drive to look for: nothing to format", [
    Format.target(tree([]), tile("/dev/sda1")), Format.target("lsblk: failed", tile("/dev/sda1")), Format.target(tree([stick([part("1")])]), null)].map(t => [t.drive, t.why]), [[null, "The drive is no longer there."], [null, "The drive is no longer there."], [null, "The drive is no longer there."]]);
const halfway = of([stick([])], "/dev/sda1");
eq("the tile's volume went (a format that stopped halfway): the drive is still there, to format whole only", [halfway.why, halfway.drive.part, halfway.drive.label, Format.wholeFirst(halfway.drive), Format.job(halfway.drive, { "type": "exfat", "label": "", "whole": false }, Format.available(() => true)), Format.job(halfway.drive, { "type": "exfat", "label": "", "whole": true }, Format.available(() => true)).target], ["", "", "", true, null, "/dev/sda"]);
eq("lsblk is asked for Flash's columns and each volume's name", Format.lsblk.slice(0, 4).concat([Format.lsblk[4].split(",").slice(-3)]), ["lsblk", "-J", "-b", "-o", ["ID-LINK", "LABEL", "FSTYPE"]]);

// --- the formats ------------------------------------------------------------------------------
const all = Format.available(() => true);
eq("exFAT, FAT32, NTFS, ext4, btrfs, by UDisks' names; exFAT first", [all.map(f => f.name), all.map(f => f.type), Format.preferred(all)], [["exFAT", "FAT32", "NTFS", "ext4", "btrfs"], ["exfat", "vfat", "ntfs", "ext4", "btrfs"], "exfat"]);
const some = Format.available(t => t === "mkfs.vfat" || t === "mkfs.ext4");
eq("a format whose mkfs is missing is greyed, and the first one there is selected", [some.filter(f => f.missing).map(f => f.name), Format.preferred(some), Format.preferred(Format.available(() => false))], [["exFAT", "NTFS", "btrfs"], "vfat", ""]);
eq("each mkfs has its package, so a greyed format offers Install", Format.formats.map(f => Catalogue.pkgs[f.tool]), ["exfatprogs", "dosfstools", "ntfsprogs", "e2fsprogs", "btrfs-progs"]);
eq("each manager names them", ["apt-get", "pacman", "zypper"].map(m => Format.formats.map(f => Catalogue.nameFor(m, Catalogue.pkgs[f.tool]))), [["exfatprogs", "dosfstools", "ntfs-3g", "e2fsprogs", "btrfs-progs"], ["exfatprogs", "dosfstools", "ntfs-3g", "e2fsprogs", "btrfs-progs"], ["exfatprogs", "dosfstools", "ntfsprogs", "e2fsprogs", "btrfsprogs"]]);

// --- a volume's name ---------------------------------------------------------------------------
eq("FAT32: 11 characters, capitals, plain ASCII, none of FAT's forbidden ones", [Format.label("vfat", "vacances d'été 2026"), Format.label("vfat", "a.b+c,d;e=f[g]"), Format.label("vfat", "Clé USB"), Format.label("vfat", "exactly11ch")], ["VACANCES D'", "ABCDEFG", "CL USB", "EXACTLY11CH"]);
eq("exFAT 15, NTFS 32, as typed", [Format.label("exfat", "Vacances d'été 2026"), Format.label("ntfs", "x".repeat(40)).length, Format.label("exfat", "Clé USB")], ["Vacances d'été ".trim(), 32, "Clé USB"]);
eq("ext4 16 and btrfs 255 count bytes, never cutting a character in two", [Format.label("ext4", "ééééééééé"), Format.label("ext4", "abcdefghijklmnopq"), Format.label("ext4", "aaaaaaaaaaaaaaa€"), Format.label("btrfs", "é".repeat(200)).length], ["éééééééé", "abcdefghijklmnop", "aaaaaaaaaaaaaaa", 127]);
eq("an emoji is two of exFAT's characters, four of ext4's bytes", [Format.label("exfat", "😀".repeat(9)), Format.label("ext4", "😀".repeat(9))], ["😀".repeat(7), "😀".repeat(4)]);
eq("no control character, no slash anywhere; Windows' forbidden ones only where Windows reads", [Format.label("exfat", " a\n\tb/c\\d:e*f?g\"h<i>j|k "), Format.label("ext4", " a\n\tb/c\\d:e*f?g ")], ["abcdefghijk", "abcd:e*f?g"]);
eq("typing keeps the space before the next word; the name sent does not end on one", [Format.label("exfat", "  My ", true), Format.label("exfat", "  My "), Format.label("nope", "x"), Format.label("exfat", null)], ["My ", "My", "", ""]);
eq("the two passphrases: one typed, both the same", [Format.secret("", ""), Format.secret("a", "b"), Format.secret("correct horse", "correct horse")], ["Type a passphrase", "The two passphrases differ", ""]);

// --- the job -----------------------------------------------------------------------------------
const drive = plain.drive;
const pick = more => Object.assign({ "type": "exfat", "label": "Photos: 2026", "whole": false, "erase": false, "encrypt": false, "passphrase": "", "again": "" }, more);
eq("this partition, exFAT: UDisks formats it under its cleaned name and retypes it", Format.job(drive, pick(), all), {
    "disk": "/dev/sda", "size": 30.8 * GB, "id": "usb-SanDisk_Ultra_4C530001-0:0", "target": "/dev/sda1", "whole": false, "table": "gpt", "wipe": {}, "start": 1048576,
    "kind": "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "type": "exfat", "options": { "label": "Photos 2026", "update-partition-type": true }, "encrypted": false, "mount": "noexec,nosymfollow" });
eq("full erase of a partition: UDisks zero-fills it first", Format.job(drive, pick({ "erase": true }), all).options, { "label": "Photos 2026", "erase": "zero", "update-partition-type": true });
const whole = Format.job(drive, pick({ "whole": true, "erase": true, "type": "vfat" }), all);
eq("the whole drive: the disk itself, a GPT table that takes the zero-fill, one partition typed for Windows and macOS", [whole.target, whole.whole, whole.table, whole.wipe, whole.kind, whole.type, whole.options], ["/dev/sda", true, "gpt", { "erase": "zero" }, "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7", "vfat", { "label": "PHOTOS 2026" }]);
eq("ext4 and btrfs: a Linux partition, handed to the user", ["ext4", "btrfs"].map(t => [Format.job(drive, pick({ "type": t, "whole": true }), all).kind, Format.job(drive, pick({ "type": t }), all).options["take-ownership"]]), [["0fc63daf-8483-4772-8e79-3d69d8477de4", true], ["0fc63daf-8483-4772-8e79-3d69d8477de4", true]]);
const sealed = Format.job(drive, pick({ "encrypt": true, "passphrase": "correct horse", "again": "correct horse", "whole": true }), all);
eq("encrypted: LUKS2 under the format, its passphrase in the job, a LUKS partition", [sealed.options, sealed.kind, sealed.encrypted], [{ "label": "Photos 2026", "encrypt.passphrase": "correct horse", "encrypt.type": "luks2" }, "ca7d7ccb-63ed-4c53-861c-1742536059cc", true]);
eq("the passphrase is nowhere in the command line", [Format.argv("/p/scripts/format.py"), JSON.stringify(Format.argv("/p/scripts/format.py")).includes("horse")], [["python3", "-I", "/p/scripts/format.py"], false]);
eq("no job: passphrases that differ, a format whose mkfs is missing, an unknown one, no drive, a drive with no by-id name, a path that is no disk's", [
    Format.job(drive, pick({ "encrypt": true, "passphrase": "a", "again": "b" }), all),
    Format.job(drive, pick({ "encrypt": true }), all),
    Format.job(drive, pick({ "type": "ntfs" }), some),
    Format.job(drive, pick({ "type": "xfs" }), all),
    Format.job(null, pick(), all),
    Format.job(Object.assign({}, drive, { "id": "" }), pick(), all),
    Format.job(Object.assign({}, drive, { "path": "/dev/nvme0n1" }), pick(), all),
    Format.job(Object.assign({}, drive, { "path": "/dev/sda1" }), pick(), all)], [null, null, null, null, null, null, null, null]);

// --- what the script says ------------------------------------------------------------------------
eq("its lines: a step, a share done, where the volume is", ["step erase", "progress 0.4231", "progress -1", "progress 7", "mounted /run/media/u/Photos 2026", "step dance", "mounted nowhere", "hello", null].map(Format.reading), [{ "step": "erase" }, { "progress": 0.4231 }, { "progress": -1 }, { "progress": -1 }, { "mounted": "/run/media/u/Photos 2026" }, null, null, null, null]);
eq("every step has its words", Object.keys(Format.steps), ["unmount", "erase", "table", "format", "unlock", "mount"]);
eq("outside the sheet: the share done takes the ellipsis' place; no share, the words alone", [Format.said("Erasing…", 0.4231), Format.said("Effacement…", 1), Format.said("Formatting…", -1)], ["Erasing 42 %", "Effacement 100 %", "Formatting…"]);
const udisks = name => ["format.py: GDBus.Error:org.freedesktop.UDisks2.Error." + name + ": Error"];
eq("refused before anything: nothing was changed", [Format.failure(3, [], ""), Format.failure(4, [], ""), Format.failure(-1, [], "")].map(f => f[1]), ["Nothing was changed.", "Nothing was changed.", "Nothing was changed."]);
eq("refused: a drive UDisks does not call removable, one holding the system, one read-only or a partition are said so, any other refusal is a swap", ["not a removable USB drive", "the drive holds the running system", "not a whole drive that can be written", "the drive is not the one confirmed", "the drive is gone"].map(why => Format.failure(3, ["format.py: refused: " + why], "")[0]), ["UDisks does not see this drive as a removable USB drive, which alone Shelf formats.", "The drive holds the running system, which Shelf never formats.", "UDisks sees this drive as read-only or as a partition, not a whole drive Shelf can write.", "The drive is not the one you chose any more: it was unplugged, swapped or changed.", "The drive is not the one you chose any more: it was unplugged, swapped or changed."]);
eq("the password prompt closed, or refused, in its own words", [Format.failure(1, udisks("NotAuthorizedDismissed"), "")[0], Format.failure(1, udisks("NotAuthorized"), "")[0], Format.failure(1, udisks("NotAuthorizedCanObtain"), "unmount")], ["The password prompt was closed.", "Formatting the drive was not authorised.", ["Formatting the drive was not authorised.", "Nothing was changed."]]);
eq("a busy drive, a pulled one, UDisks' own failure: once it began, the drive must be formatted again", [Format.failure(1, udisks("DeviceBusy"), "unmount"), Format.failure(1, ["format.py: Object does not exist at path “/x” (UnknownObject)"], "format"), Format.failure(1, udisks("Failed"), "erase"), Format.failure(1, [], "table")], [
    ["The drive is busy: something still uses it.", "Nothing was changed."],
    ["The drive is no longer there.", "The drive must be formatted again before it can be used."],
    ["Formatting stopped with an error.", "The drive must be formatted again before it can be used."],
    ["Formatting stopped with an error.", "The drive must be formatted again before it can be used."]]);

done();
