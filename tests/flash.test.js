// Flash.js: which drives "Flash to USB" offers, on made-up lsblk trees shaped like lsblk 2.42's
// -J -b output: a laptop NVMe holding the system, a USB stick, a 1 TB USB SSD, an SD card reader
// (full and empty), a built-in card reader, the stick holding the image, a read-only stick, an
// encrypted stick, a system booted from USB. The system's drive and the image's drive are never
// offered whatever is changed in the tree; the commands name only a listed /dev/sdX or
// /dev/mmcblkN; dd's progress and errors read in plain words. Nothing runs: made-up values only.
// Run from the plugin root: gjs tests/flash.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Flash = load("Flash.js");
const Catalogue = load("Catalogue.js");

const GB = 1e9;
const iso = 2.1 * GB;

function node(name, size, more) {
    return Object.assign({ name, "path": "/dev/" + name, size, "model": null, "vendor": null, "tran": null, "rm": false, "hotplug": false, "type": "disk", "mountpoints": [null], "pkname": null, "ro": false, "serial": null, "id-link": null }, more);
}
function part(disk, n, size, mounts, more) {
    return node(disk.name + n, size, Object.assign({ "type": "part", "tran": disk.tran, "rm": disk.rm, "hotplug": disk.hotplug, "mountpoints": mounts ?? [null], "pkname": disk.name }, more));
}
function disk(name, size, more, parts) {
    const d = node(name, size, more);
    const kids = (parts || []).map(p => p(d));
    if (kids.length)
        d.children = kids;
    return d;
}

// The laptop: zram swap, an NVMe with EFI, /boot, and LUKS holding btrfs / and /home
function laptop() {
    return [disk("zram0", 8 * GB, { "mountpoints": ["[SWAP]"] }),
        disk("nvme0n1", 512 * GB, { "model": "KINGSTON SNV2S512G", "tran": "nvme", "serial": "50026B76" }, [
            d => part(d, "p1", 0.6 * GB, ["/boot/efi"]),
            d => part(d, "p2", 2 * GB, ["/boot"]),
            d => Object.assign(part(d, "p3", 509 * GB, [null]), { "children": [node("luks-7c1e", 509 * GB, { "path": "/dev/mapper/luks-7c1e", "type": "crypt", "mountpoints": ["/home", "/"], "pkname": "nvme0n1p3" })] })
        ])];
}
const usb = { "tran": "usb", "rm": true, "hotplug": true };
function stick() {
    return disk("sda", 30.8 * GB, Object.assign({ "model": "Ultra", "vendor": "SanDisk ", "serial": "4C530001", "id-link": "usb-SanDisk_Ultra_4C530001-0:0" }, usb), [d => part(d, "1", 30.8 * GB, ["/run/media/me/STICK"])]);
}
function ssd() {
    return disk("sdb", 1000.2 * GB, { "model": "PSSD T7", "vendor": "Samsung", "serial": "S5SXNS0R", "tran": "usb", "rm": false, "hotplug": true }, [d => part(d, "1", 1000.2 * GB, ["/run/media/me/T7"])]);
}
function reader() {
    return disk("sdc", 63.9 * GB, Object.assign({ "model": "STORAGE DEVICE", "vendor": "Generic", "serial": "000000000819" }, usb), [d => part(d, "1", 63.9 * GB)]);
}
function emptyReader() {
    return disk("sdd", 0, Object.assign({ "model": "SD/MMC", "vendor": "Generic-", "serial": "20120501" }, usb));
}
function builtIn() {
    return disk("mmcblk0", 31.9 * GB, { "serial": "0x1a2b3c4d" }, [d => part(d, "p1", 31.9 * GB, ["/run/media/me/CARD"])]);
}
function isoStick() {
    return disk("sde", 61.9 * GB, Object.assign({ "model": "DataTraveler 3.0", "vendor": "Kingston", "serial": "E0D55EA5" }, usb), [d => part(d, "1", 61.9 * GB, ["/run/media/me/ISOS"])]);
}
function readOnly() {
    return disk("sdf", 15.6 * GB, Object.assign({ "model": "Flash Disk", "vendor": "USB", "serial": "AA00000000", "ro": true }, usb), [d => part(d, "1", 15.6 * GB, [null], { "ro": true })]);
}
function locked() {
    return disk("sdg", 30.8 * GB, Object.assign({ "model": "Cruzer Blade", "vendor": "SanDisk", "serial": "4C5300AB" }, usb), [d => Object.assign(part(d, "1", 30.8 * GB), { "children": [node("luks-99aa", 30.8 * GB, { "path": "/dev/mapper/luks-99aa", "type": "crypt", "mountpoints": ["/run/media/me/SAFE"], "pkname": "sdg1" })] })]);
}
function small() {
    return disk("sdh", 2 * GB, Object.assign({ "model": "Mini", "vendor": "Verbatim", "serial": "0700" }, usb), [d => part(d, "1", 2 * GB)]);
}
function all() {
    return laptop().concat([stick(), ssd(), reader(), emptyReader(), builtIn(), isoStick(), readOnly(), locked(), small()]);
}
const image = { "size": iso, "disks": ["/dev/sde"] };
function paths(list) {
    return list.map(d => d.path);
}
function why(out) {
    return out.skipped.map(s => [s.drive.path, s.why]);
}

// --- what is offered ---------------------------------------------------------------
const out = Flash.eligible(all(), image, []);
eq("the stick, the 1 TB SSD and the full card reader are offered, nothing else", paths(out.drives), ["/dev/sda", "/dev/sdb", "/dev/sdc"]);
eq("each USB drive left out says why", why(out), [
    ["/dev/sdd", "No card or medium in it"],
    ["/dev/sde", "It holds this image"],
    ["/dev/sdf", "It is read-only (check its write-protect switch)"],
    ["/dev/sdg", "In use by encryption, LVM or RAID"],
    ["/dev/sdh", "Too small for this image"]]);
eq("the laptop's disks, its swap and the built-in reader are not even listed", why(out).concat(paths(out.drives)).filter(([p]) => /nvme|zram|mmcblk/.test(p)), []);
eq("a drive as the picker shows it", out.drives[0], { "path": "/dev/sda", "name": "SanDisk Ultra", "model": "Ultra", "vendor": "SanDisk", "serial": "4C530001", "id": "usb-SanDisk_Ultra_4C530001-0:0", "tran": "usb", "size": 30.8 * GB, "large": false, "parts": ["/dev/sda1"] });
eq("only the 1 TB SSD warns it is large", out.drives.map(d => d.large), [false, true, false]);
eq("a disk with no partition table unmounts itself", Flash.drive(disk("sdk", 8 * GB, Object.assign({ "mountpoints": ["/run/media/me/RAW"] }, usb))).parts, ["/dev/sdk"]);
eq("a hotplugged USB disk that is not marked removable is offered", paths(Flash.eligible([ssd()], image, []).drives), ["/dev/sdb"]);
eq("a USB disk neither removable nor hotplugged is not", why(Flash.eligible([disk("sdb", 500 * GB, { "tran": "usb", "model": "Dock" })], image, [])), [["/dev/sdb", "Not a removable drive"]]);
eq("a drive Shelf is writing to is not offered again", why(Flash.eligible([stick()], image, ["/dev/sda"])), [["/dev/sda", "Shelf is using it"]]);
eq("a stick exactly the image's size fits", paths(Flash.eligible([stick()], { "size": 30.8 * GB, "disks": [] }, []).drives), ["/dev/sda"]);
eq("one byte more does not", why(Flash.eligible([stick()], { "size": 30.8 * GB + 1, "disks": [] }, [])), [["/dev/sda", "Too small for this image"]]);

// Older lsblk: "1"/"0" flags, sizes as text, MOUNTPOINT
const old = { "name": "sda", "path": "/dev/sda", "size": "30800000000", "model": "Ultra", "vendor": "SanDisk", "tran": "usb", "rm": "1", "hotplug": "1", "type": "disk", "ro": "0", "mountpoint": null, "children": [{ "name": "sda1", "path": "/dev/sda1", "type": "part", "mountpoint": "/run/media/me/STICK", "ro": "0" }] };
eq("older lsblk's text flags and sizes read the same", Flash.eligible([old], image, []).drives.map(d => [d.path, d.size, d.parts]), [["/dev/sda", 30.8 * GB, ["/dev/sda1"]]]);
eq("an older read-only flag \"1\" still refuses", why(Flash.eligible([Object.assign({}, old, { "ro": "1" })], image, [])).map(w => w[1]), ["It is read-only (check its write-protect switch)"]);
eq("a size lsblk did not give is no medium", why(Flash.eligible([Object.assign({}, old, { "size": null })], image, [])).map(w => w[1]), ["No card or medium in it"]);

// --- the system's drive and the image's drive, whatever the tree -----------------------
// Every disk made to look like the perfect stick: USB, removable, hotplug, writable, huge, plain
// partitions, a path of the allowed shape. Only the rules on mounts and on the image are left.
function perfect(d, i) {
    const out = Object.assign({}, d, usb, { "ro": false, "size": 4000 * GB, "type": "disk", "path": "/dev/sd" + "abcdefghijklmnopqrstuvwxyz"[i], "name": "sd" + "abcdefghijklmnopqrstuvwxyz"[i] });
    const flat = n => Object.assign({}, n, { "type": "part", "children": (n.children || []).map(flat) });
    out.children = (d.children || []).map(flat);
    return out;
}
const systemMounts = ["/", "/boot", "/boot/efi", "/efi", "/home", "/usr", "/var", "/etc", "/opt", "/srv", "/sysroot", "/cdrom", "[SWAP]", "/var/lib/flatpak", "/usr/local", "/boot/loader", "/run/initramfs/live", "/run/archiso/bootmnt", "/run/live/medium"];
let offered = [];
const trees = [all(), all().map(perfect)];
for (const tree of trees) {
    const system = tree.filter(d => Flash.holdsSystem(d)).map(d => d.path);
    const seen = paths(Flash.eligible(tree, { "size": iso, "disks": [] }, []).drives);
    offered = offered.concat(seen.filter(p => system.includes(p)));
}
eq("the laptop's NVMe is never offered, even made to look like a stick", offered, []);
offered = [];
let checked = 0;
for (const m of systemMounts) {
    for (let at = 0; at < 3; at++) {
        // That system mount on the stick: as its disk, as its partition, as a volume on top
        const d = perfect(stick(), 0);
        if (at === 0)
            d.mountpoints = [m];
        else if (at === 1)
            d.children[0].mountpoints = [null, m];
        else
            d.children[0].children = [{ "name": "vg-root", "path": "/dev/mapper/vg-root", "type": "part", "mountpoints": [m] }];
        checked++;
        offered = offered.concat(paths(Flash.eligible([d], { "size": iso, "disks": [] }, []).drives));
    }
}
eq("a stick holding any part of the running system is never offered (" + checked + " trees)", offered, []);
offered = [];
const perfectTree = all().map(perfect);
for (const d of perfectTree) {
    for (const n of Flash.family(d)) {
        // The image on that node, as findmnt names it
        const disks = Flash.holders(perfectTree, n.path);
        const seen = paths(Flash.eligible(perfectTree, { "size": iso, disks }, []).drives);
        if (disks === null || seen.includes(d.path))
            offered.push([n.path, disks, seen]);
    }
}
eq("whichever device holds the image, its own drive is never offered", offered, []);
eq("…on the real tree too: the image on the stick's partition", paths(Flash.eligible(all(), { "size": iso, "disks": Flash.holders(all(), "/dev/sde1") }, []).drives).includes("/dev/sde"), false);

// --- the image's drive, as findmnt names it ------------------------------------------
eq("a partition names its disk", Flash.holders(all(), "/dev/sde1"), ["/dev/sde"]);
eq("the encrypted root names the NVMe", Flash.holders(all(), "/dev/mapper/luks-7c1e"), ["/dev/nvme0n1"]);
eq("a whole disk names itself", Flash.holders(all(), "/dev/sda"), ["/dev/sda"]);
eq("a volume on two disks names both", Flash.holders([stick(), Object.assign(ssd(), { "children": [Object.assign(part(ssd(), "1", GB), { "children": [node("md0", GB, { "type": "raid1", "path": "/dev/md0" })] })] }), Object.assign(stick(), { "name": "sdz", "path": "/dev/sdz", "children": [Object.assign(part(stick(), "9", GB), { "children": [node("md0", GB, { "type": "raid1", "path": "/dev/md0" })] })] })], "/dev/md0"), ["/dev/sdb", "/dev/sdz"]);
eq("an image in memory sits on no drive", [Flash.holders(all(), "tmpfs"), Flash.holders(all(), "ramfs")], [[], []]);
eq("a network, fuse or unknown source cannot be told", ["nas:/export", "//nas/share", "sshfs#me@host:", "portal", "", "/dev/sdq1", "overlay"].map(s => Flash.holders(all(), s)), [null, null, null, null, null, null, null]);
eq("a loop device cannot be told either", Flash.holders(all().concat([node("loop0", 4 * GB, { "type": "loop", "children": [node("loop0p1", 4 * GB, { "type": "part", "path": "/dev/loop0p1" })] })]), "/dev/loop0p1"), null);
eq("an image whose drive is unknown offers nothing", Flash.eligible(all(), { "size": iso, "disks": null }, []), { "drives": [], "skipped": [] });
eq("an image of unknown size offers nothing", [Flash.eligible(all(), { "size": -1, "disks": [] }, []).drives, Flash.eligible(all(), { "size": 0, "disks": [] }, []).drives], [[], []]);
eq("lsblk that did not answer offers nothing", [Flash.eligible(null, image, []).drives, Flash.parse("lsblk: failed"), Flash.parse("{}")], [[], null, null]);
eq("lsblk's JSON reads", Flash.parse(JSON.stringify({ "blockdevices": [stick()] }))[0].path, "/dev/sda");
eq("stat's size of a regular file", [Flash.imageSize("2100000000 regular file\n"), Flash.imageSize("4096 directory"), Flash.imageSize("0 regular file"), Flash.imageSize("0 block special file"), Flash.imageSize("")], [2100000000, -1, -1, -1, -1]);
eq("realpath's answer must be a plain absolute path", ["/home/me/Fedora.iso\n", "relative.iso", "/dev/sda", "/proc/self/fd/3", "/sys/x", ""].map(Flash.imagePath), ["/home/me/Fedora.iso", "", "", "", "", ""]);
// Only realpath's own newline goes: a name with a newline in it ("<dir>/a\n/x.iso") once became "<dir>/a",
// and a trailing space was trimmed, so dd and Verify read another file than the one shown
eq("a path with a newline inside is refused", Flash.imagePath("/d/a\n/x.iso\n"), "");
eq("a trailing space stays part of the name", Flash.imagePath("/d/img.iso \n"), "/d/img.iso ");
eq("write refuses an image path with a newline", Flash.write("/r/flash.py", "/d/a\n/x.iso", "/dev/sdb", [{ "path": "/dev/sdb", "id": "usb-X_1-0:0", "size": 8, "serial": "1" }]), null);

// --- the re-check right before writing ----------------------------------------------
const chosen = out.drives[0];
eq("the same drive passes", Flash.same(chosen, Flash.drive(stick())), true);
eq("another stick at the same path, or the same one changed, is refused", [
    { "serial": "4C530002" }, { "model": "Ultra Fit" }, { "vendor": "Kingston" }, { "size": 30.7 * GB }, { "tran": "sata" }, { "path": "/dev/sdb" }, { "id": "usb-SanDisk_Ultra_4C530002-0:0" }]
    .map(change => Flash.same(chosen, Object.assign({}, Flash.drive(stick()), change))), [false, false, false, false, false, false, false]);
eq("a drive gone is refused", [Flash.same(chosen, undefined), Flash.same(null, chosen)], [false, false]);

// --- the only commands that touch a drive -------------------------------------------
const relay = "/made/up/shelf/scripts/flash.py";
eq("the write: dd as root through the relay's guard, onto the stick's by-id name, argv only", Flash.write(relay, "/home/me/Fedora.iso", "/dev/sda", out.drives),
   ["python3", "-I", relay, "--", "pkexec", "/usr/bin/python3", "-I", relay, "--guard", "/dev/disk/by-id/usb-SanDisk_Ultra_4C530001-0:0", "30800000000", "4C530001", "--", "/usr/bin/dd", "if=/home/me/Fedora.iso", "of=/dev/disk/by-id/usb-SanDisk_Ultra_4C530001-0:0", "bs=4M", "conv=fsync,nocreat", "oflag=direct", "status=progress"]);
// A stick swapped during the password prompt can take the same /dev/sdX, never the same by-id name
const listed = id => [Object.assign({}, out.drives[0], { id })];
eq("a drive lsblk gave no by-id name, or a name that is not one plain link, is refused", [null, undefined, "", "../sda", "usb-a/../../sdb", "-usb-x", ".hidden", "usb x", "usb-x\n"].map(id => Flash.write(relay, "/i.iso", "/dev/sda", listed(id))), [null, null, null, null, null, null, null, null, null]);
eq("a by-id name with udev's escapes is kept as it is", Flash.write(relay, "/i.iso", "/dev/sda", listed("usb-Generic\\x20Disk_0819-0:0"))?.[9], "/dev/disk/by-id/usb-Generic\\x20Disk_0819-0:0");
// udev keeps # and = in a name (its other characters it escapes as \xNN)
eq("a by-id name with udev's # and = is kept too", Flash.write(relay, "/i.iso", "/dev/sda", listed("usb-Disk#2_A=B_0819-0:0"))?.[9], "/dev/disk/by-id/usb-Disk#2_A=B_0819-0:0");
eq("a drive of unknown size, or no serial field, is refused", [{ "size": -1 }, { "size": 1.5 }, { "serial": undefined }].map(c => Flash.write(relay, "/i.iso", "/dev/sda", [Object.assign({}, out.drives[0], c)])), [null, null, null]);
eq("a stick with no serial still goes by its by-id name, the guard checking an empty serial", Flash.write(relay, "/i.iso", "/dev/sda", [Object.assign({}, out.drives[0], { "serial": "", "id": "usb-Generic_Disk-0:0" })])?.slice(9, 12), ["/dev/disk/by-id/usb-Generic_Disk-0:0", "30800000000", ""]);
const bad = ["/dev/nvme0n1", "/dev/sda1", "/dev/sde", "/dev/zram0", "/dev/mapper/luks-7c1e", "/dev/disk/by-id/usb-SanDisk", "/dev/sda/../nvme0n1", "/dev/sdA", "/dev/sd", "/dev/mmcblk0p1", "dev/sda", " /dev/sda", "/dev/sda ", "/dev/sda\n", "-/dev/sda", "/dev/loop0", "/home/me/file", "", null, undefined, 3];
eq("any other device, or one not in the list just made, is refused", bad.map(p => Flash.write(relay, "/home/me/Fedora.iso", p, out.drives)), bad.map(() => null));
eq("a listed shape that is not in the list is refused", ["/dev/sdz", "/dev/mmcblk0"].map(p => Flash.write(relay, "/home/me/Fedora.iso", p, out.drives)), [null, null]);
eq("a forged list entry of the wrong shape is still refused", Flash.write(relay, "/home/me/Fedora.iso", "/dev/nvme0n1", [{ "path": "/dev/nvme0n1" }]), null);
eq("an mmcblk card in the list is allowed", Flash.write(relay, "/i.iso", "/dev/mmcblk0", [{ "path": "/dev/mmcblk0", "id": "mmc-SD32G_0x1a2b3c4d", "size": 31900000000, "serial": "0x1a2b3c4d" }])?.[15], "of=/dev/disk/by-id/mmc-SD32G_0x1a2b3c4d");
eq("no list, no write", [Flash.write(relay, "/i.iso", "/dev/sda", []), Flash.write(relay, "/i.iso", "/dev/sda", null)], [null, null]);
eq("the image must be an absolute path off /dev", ["Fedora.iso", "-rf", "/dev/sdb", "/dev/zero", "", "/proc/self/fd/0"].map(i => Flash.write(relay, i, "/dev/sda", out.drives)), [null, null, null, null, null, null]);
eq("the read-back: exactly the image's bytes, hashed by the relay", Flash.readBack(relay, "/dev/sda", 2100000000, out.drives),
   ["python3", "-I", relay, "--hash", "2100000000", "--", "pkexec", "/usr/bin/dd", "if=/dev/sda", "bs=4M", "iflag=count_bytes", "count=2100000000", "status=progress"]);
eq("the read-back is refused for the same devices, and for no length", bad.map(p => Flash.readBack(relay, p, 100, out.drives)).concat([0, -1, 1.5, NaN, "100"].map(n => Flash.readBack(relay, "/dev/sda", n, out.drives))), bad.map(() => null).concat([null, null, null, null, null]));
eq("unmount: only a partition of that drive", [Flash.unmount("/dev/sda", "/dev/sda1", out.drives), Flash.unmount("/dev/sda", "/dev/sda", out.drives), Flash.unmount("/dev/sdc", "/dev/sda1", out.drives), Flash.unmount("/dev/sda", "/dev/nvme0n1p3", out.drives), Flash.unmount("/dev/sde", "/dev/sde1", out.drives), Flash.unmount("/dev/sda", "-/dev/sda1", out.drives)],
   [["udisksctl", "unmount", "-b", "/dev/sda1", "--no-user-interaction"], ["udisksctl", "unmount", "-b", "/dev/sda", "--no-user-interaction"], null, null, null, null]);

// --- dd's progress and errors -------------------------------------------------------
eq("dd's progress line gives the bytes, in any locale", ["1073741824 bytes (1,1 GB, 1,0 GiB) copied, 26 s, 41,3 MB/s", "  524288000 octets (524 MB, 500 MiB) copiés, 12 s, 43,7 MB/s", "4194304 bytes (4.2 MB, 4.0 MiB) copied, 0.1 s, 42 MB/s"].map(Flash.progress), [1073741824, 524288000, 4194304]);
eq("other lines are not progress", ["503+1 records in", "503+1 records out", "dd: error writing '/dev/sda': No space left on device", "", "12"].map(Flash.progress), [null, null, null, null, null]);
eq("the speed from bytes and time", [Flash.speed(410e6, 10000), Flash.speed(1e6, 100), Flash.speed(0, 5000)], ["39 MiB/s", "", ""]);
eq("sizes in the one unit system of every size Shelf shows", [30.8 * GB, 1000.2 * GB, 512, 2.1 * GB, 128 * GB].map(Flash.size), ["29 GiB", "932 GiB", "512 B", "2 GiB", "119 GiB"]);
eq("the drive's name: vendor once, then model", [Flash.title("SanDisk ", "Ultra"), Flash.title("Kingston", "Kingston DataTraveler"), Flash.title(null, "KINGSTON SNV2S"), Flash.title("Generic", ""), Flash.title(null, null)], ["SanDisk Ultra", "Kingston DataTraveler", "KINGSTON SNV2S", "Generic", "USB drive"]);
eq("pkexec's prompt closed: nothing written", Flash.failure(126, [], false), ["The password prompt was closed.", "Nothing was written."]);
eq("pkexec refused", Flash.failure(127, ["Error executing command as another user: Not authorized"], false), ["Writing to the drive was not authorised.", "Nothing was written."]);
eq("the relay, or pkexec, could not start", [Flash.failure(-1, [], false), Flash.failure(125, ["flash.py: No such file or directory: pkexec"], false)], [["The write could not be started.", "Nothing was written."], ["The write could not be started.", "Nothing was written."]]);
eq("a write error in dd's first second, before any progress, still says the stick is unusable", Flash.failure(1, ["dd: error writing '/dev/sda': Input/output error"], false)[1], "The stick is unusable until it is flashed again.");
eq("the read-back's failures", [Flash.readFailure(126, []), Flash.readFailure(127, []), Flash.readFailure(1, ["dd: error reading '/dev/sda': Input/output error"]), Flash.readFailure(1, ["dd: failed to open '/dev/sda': No such file or directory"]), Flash.readFailure(1, ["flash.py: read 12 of 99 bytes"])],
   ["The password prompt was closed.", "Reading the drive was not authorised.", "The drive reported an I/O error: it may be faulty or was unplugged.", "The image or the drive is no longer there.", "The drive could not be read back."]);
eq("a busy drive before a byte was written", Flash.failure(1, ["dd: failed to open '/dev/sda': Device or resource busy"], false), ["The drive is busy: something still uses it.", "Nothing was written."]);
eq("an I/O error midway leaves the stick unusable", Flash.failure(1, ["dd: error writing '/dev/sda': Input/output error"], true), ["The drive reported an I/O error: it may be faulty or was unplugged.", "The stick is unusable until it is flashed again."]);
eq("write-protected, no card, gone, full", [["dd: failed to open '/dev/sda': Read-only file system"], ["dd: failed to open '/dev/sdd': No medium found"], ["dd: failed to open '/dev/sda': No such file or directory"], ["dd: error writing '/dev/sda': No space left on device"]].map(l => Flash.failure(1, l, false)[0]),
   ["The drive refused the write: it may be write-protected.", "There is no card in the drive.", "The image or the drive is no longer there.", "The image does not fit on the drive."]);
eq("the guard found another drive behind the name: nothing written", Flash.failure(3, ["flash.py: the drive is not the one confirmed; nothing was written"], false), ["The drive is not the one you chose any more: it was unplugged, swapped or changed.", "Nothing was written."]);
eq("anything else is a plain error", Flash.failure(2, ["dd: something odd"], true), ["Writing stopped with an error.", "The stick is unusable until it is flashed again."]);
eq("lsblk is asked for the serial too, as argv", Flash.lsblk, ["lsblk", "-J", "-b", "-o", "NAME,PATH,SIZE,MODEL,VENDOR,TRAN,RM,HOTPLUG,TYPE,MOUNTPOINTS,PKNAME,RO,SERIAL,ID-LINK"]);

eq("the pace: from dd's first line, the password prompt left out", [Flash.pace(4e6, 1000, 4e6, 1000, 2e9), Flash.pace(4e6, 1000, 44e6, 3000, 2e9), Flash.pace(4e6, 1000, 2e9, 50000, 2e9), Flash.pace(4e6, 1000, 4e6, 9000, 2e9)],
   [{ speed: "", left: -1 }, { speed: "19 MiB/s", left: 98 }, { speed: "39 MiB/s", left: 0 }, { speed: "", left: -1 }]);

// The ISO's tile and menu entry: greyed without udisksctl, which udisks2 brings, as Mount is
const flashTile = { "icon": "usb", "label": "Flash to USB…" };
eq("Flash to USB… needs udisksctl, offers udisks2", [Catalogue.lacks("iso", flashTile, "", t => t !== "udisksctl"), Catalogue.lacks("iso", flashTile, "", () => true)], [{ "tools": ["udisksctl"], "pkg": "udisks2" }, null]);
done();
