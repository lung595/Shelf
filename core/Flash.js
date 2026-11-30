.pragma library

// "Flash to USB": which drives an image may be written to, and the only command lines that write
// or read one. Pure, so tests/flash.test.js proves every rule on made-up lsblk trees: the drive
// holding the running system and the one holding the image are never offered, whatever the tree,
// and the write is refused for any device that is not /dev/sdX or /dev/mmcblkN from the list
// just worked out, and goes to its /dev/disk/by-id name, never to the /dev/sdX a swapped stick could take. run/Flash.qml runs the commands; anything it cannot tell for sure offers nothing.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// What lsblk is asked for (argv only); SERIAL tells a stick from another of the same model, ID-LINK
// is its /dev/disk/by-id name (usb-Vendor_Model_Serial-0:0), the one the write names
const columns = "NAME,PATH,SIZE,MODEL,VENDOR,TRAN,RM,HOTPLUG,TYPE,MOUNTPOINTS,PKNAME,RO,SERIAL,ID-LINK";
const lsblk = ["lsblk", "-J", "-b", "-o", columns];

// The only devices a write or a read-back may name: a whole disk, never a partition
const device = /^\/dev\/(sd[a-z]+|mmcblk[0-9]+)$/;
// A /dev/disk/by-id link name as udev makes it (it keeps #+-.:=@_, escapes the rest as \xNN): one plain name
const link = /^[A-Za-z0-9][\w.:+@#=\\-]*$/;
// A partition of such a disk, the only thing unmounted first
const partition = /^\/dev\/(sd[a-z]+[0-9]*|mmcblk[0-9]+(p[0-9]+)?)$/;
// Mount points that make a disk the running system's; any mount under the last ones too
const system = ["/", "/boot", "/boot/efi", "/efi", "/home", "/usr", "/var", "/etc", "/opt", "/srv", "/sysroot", "/cdrom", "[SWAP]"];
const systemUnder = ["/boot/", "/usr/", "/var/", "/sysroot/", "/run/initramfs/", "/run/archiso/", "/run/live/", "/lib/live/"];
// Above this the drive is likely not a stick: a warning, never a block (bytes, decimal GB as sold)
const large = 128e9;
// Filesystems that live in memory: an image there sits on no drive
const memory = ["tmpfs", "ramfs"];

// lsblk prints true/false, or "1"/"0" in older versions
function yes(v) {
    return v === true || v === 1 || v === "1";
}

function count(v) {
    const n = typeof v === "number" ? v : /^\d+$/.test(String(v ?? "")) ? Number(v) : NaN;
    return Number.isFinite(n) ? n : -1;
}

function trim(v) {
    return String(v ?? "").trim();
}

// A node's mount points: MOUNTPOINTS is a list (holes are null), older lsblk has MOUNTPOINT
function mounts(node) {
    const all = Array.isArray(node.mountpoints) ? node.mountpoints : [node.mountpoint];
    return all.filter(m => typeof m === "string" && m !== "");
}

// The node and everything under it
function family(node) {
    return [node].concat((node.children || []).reduce((all, c) => all.concat(family(c)), []));
}

// The top-level devices of lsblk -J, null when the text is not its JSON
function parse(text) {
    try {
        const tree = JSON.parse(text);
        return Array.isArray(tree?.blockdevices) ? tree.blockdevices : null;
    } catch (e) {
        return null;
    }
}

// The disk holds the running system: something under it is mounted where the system lives
function holdsSystem(disk) {
    return family(disk).some(n => mounts(n).some(m => system.includes(m) || systemUnder.some(p => m.startsWith(p))));
}

// The disks holding the filesystem findmnt named for the image's mount: a list of paths, [] for a
// filesystem in memory, null when it cannot be told (fuse, network, a loop device: the drive under
// it is unknown). A RAID or LVM volume shows under each of its disks, so each is named.
function holders(disks, source) {
    const s = trim(source);
    if (memory.includes(s))
        return [];
    if (!s.startsWith("/dev/"))
        return null;
    const found = disks.filter(d => family(d).some(n => n.path === s || "/dev/" + n.name === s));
    if (found.length === 0 || found.some(d => d.type !== "disk"))
        return null;
    return found.map(d => d.path);
}

// stat -L -c "%s %F" of the image: its size, -1 unless it is a regular file with something in it
function imageSize(line) {
    const m = trim(line).match(/^(\d+) regular file$/);
    return m && Number(m[1]) > 0 ? Number(m[1]) : -1;
}

// realpath of the image: an absolute path outside the kernel's own trees, else "". Only the one
// newline realpath adds goes, never a trim: a name with a newline or a trailing space must not
// turn into another file's path that dd would then read.
function imagePath(line) {
    const p = String(line ?? "").replace(/\n$/, "");
    return p.startsWith("/") && !p.includes("\n") && !/^\/(dev|proc|sys)(\/|$)/.test(p) ? p : "";
}

// "31.0 GB", "1.0 TB": decimal, the way sticks are sold
function size(bytes) {
    const units = ["B", "kB", "MB", "GB", "TB", "PB"];
    let v = Math.max(0, bytes || 0), i = 0;
    while (v >= 1000 && i < units.length - 1) {
        v /= 1000;
        i++;
    }
    return (i === 0 || v >= 100 ? Math.round(v) : Math.round(v * 10) / 10) + " " + units[i];
}

// "SanDisk Ultra": the vendor once, then the model; "USB drive" when lsblk names neither
function title(vendor, model) {
    const v = trim(vendor), m = trim(model);
    if (m === "")
        return v || "USB drive";
    return v === "" || m.toLowerCase().startsWith(v.toLowerCase()) ? m : v + " " + m;
}

// One drive as the picker, the confirmation and the re-check see it
function drive(disk) {
    return {
        "path": disk.path,
        "name": title(disk.vendor, disk.model),
        "model": trim(disk.model),
        "vendor": trim(disk.vendor),
        "serial": trim(disk.serial),
        "id": trim(disk["id-link"]),
        "tran": trim(disk.tran).toLowerCase(),
        "size": count(disk.size),
        "large": count(disk.size) > large,
        // What must be unmounted first: the disk itself (no partition table) or its partitions
        "parts": family(disk).filter(n => mounts(n).length > 0).map(n => n.path)
    };
}

// Why a USB disk is not offered, "" when it may be written. image: { size, disks } where disks is
// what holders() said, null when unknown; busy: the paths Shelf is writing or reading now.
function refusal(disk, image, busy) {
    if (!yes(disk.rm) && !yes(disk.hotplug))
        return tr("Not a removable drive");
    if (holdsSystem(disk))
        return tr("It holds the running system");
    if (image.disks.includes(disk.path))
        return tr("It holds this image");
    if (yes(disk.ro))
        return tr("It is read-only (check its write-protect switch)");
    if (count(disk.size) <= 0)
        return tr("No card or medium in it");
    if (count(disk.size) < image.size)
        return tr("Too small for this image");
    if (!device.test(disk.path ?? ""))
        return tr("Not a drive Shelf writes to");
    if (family(disk).slice(1).some(n => n.type !== "part"))
        return tr("In use by encryption, LVM or RAID");
    if (busy.includes(disk.path))
        return tr("Shelf is using it");
    return "";
}

// The drives an image may be written to, and the USB ones it may not with why:
// { drives, skipped: [{ drive, why }] }. Only whole disks on USB, removable or hotplugged, are
// looked at; nothing at all when the image's size or its drive is unknown.
function eligible(disks, image, busy) {
    const out = { "drives": [], "skipped": [] };
    if (!Array.isArray(disks) || !image || !(image.size > 0) || !Array.isArray(image.disks))
        return out;
    for (const disk of disks) {
        if (disk.type !== "disk" || trim(disk.tran).toLowerCase() !== "usb")
            continue;
        const why = refusal(disk, image, busy || []);
        if (why === "")
            out.drives.push(drive(disk));
        else
            out.skipped.push({ "drive": drive(disk), why });
    }
    return out;
}

// The re-check right before writing: the drive at that path is still the one confirmed
function same(chosen, now) {
    return !!chosen && !!now && now.path === chosen.path && now.tran === "usb" && ["model", "vendor", "serial", "id", "size"].every(k => now[k] === chosen[k]);
}

// Only a drive of the list just worked out, by a path of the only two shapes allowed
function allowed(path, drives) {
    return typeof path === "string" && device.test(path) && Array.isArray(drives) && drives.some(d => d.path === path);
}

// udisksctl unmount of one mounted partition of that drive, null for anything else
function unmount(path, part, drives) {
    if (!allowed(path, drives) || typeof part !== "string" || !partition.test(part) || !part.startsWith(path))
        return null;
    return ["udisksctl", "unmount", "-b", part, "--no-user-interaction"];
}

// The write, through scripts/flash.py (relay): dd as root, argv only, never a shell. null when
// the device is not allowed, has no by-id name or no size, or the image is not an absolute path
// off /dev. dd names the stick by its by-id link, not /dev/sdX: a stick swapped during the
// password prompt may get the same sdX, never the same link. After the password the relay, as
// root (--guard), checks the link still leads to a disk of the confirmed size and serial, then
// starts dd. nocreat: a link gone fails the write instead of dd filling a /dev file as root.
function write(relay, image, path, drives) {
    const d = allowed(path, drives) ? drives.find(x => x.path === path) : null;
    if (!d || !link.test(d.id ?? "") || !Number.isInteger(d.size) || d.size <= 0 || typeof d.serial !== "string")
        return null;
    if (typeof image !== "string" || image === "" || imagePath(image) !== image)
        return null;
    const target = "/dev/disk/by-id/" + d.id;
    return ["python3", "-I", relay, "--", "pkexec", "/usr/bin/python3", "-I", relay, "--guard", target, String(d.size), d.serial, "--", "/usr/bin/dd", "if=" + image, "of=" + target, "bs=4M", "conv=fsync,nocreat", "oflag=direct", "status=progress"];
}

// The read-back for Verify: exactly bytes from the start of the drive, hashed by the relay
function readBack(relay, path, bytes, drives) {
    if (!allowed(path, drives) || !Number.isInteger(bytes) || bytes <= 0)
        return null;
    return ["python3", "-I", relay, "--hash", String(bytes), "--", "pkexec", "/usr/bin/dd", "if=" + path, "bs=4M", "iflag=count_bytes", "count=" + bytes, "status=progress"];
}

// The bytes a dd progress line says are done ("1073741824 bytes (1.1 GB, 1.0 GiB) copied, ..."),
// null for any other line. The number comes first in every locale.
function progress(line) {
    const m = trim(line).match(/^(\d+) \S/);
    return m ? Number(m[1]) : null;
}

// "35 MB/s" from the bytes done and the time taken
function speed(bytes, ms) {
    return ms > 500 && bytes > 0 ? size(bytes / (ms / 1000)) + "/s" : "";
}

// The write's speed and seconds still to go, from dd's first progress line (bytes0 at ms0) to
// this one: the password prompt before it never counts. left is -1 while it cannot be told.
function pace(bytes0, ms0, bytes, ms, total) {
    const done = bytes - bytes0, took = ms - ms0;
    const rate = took > 500 && done > 0 ? done / took * 1000 : 0;
    return { "speed": rate > 0 ? speed(done, took) : "", "left": rate > 0 ? Math.max(0, Math.ceil((total - bytes) / rate)) : -1 };
}

// What went wrong with the write, in plain words: two sentences to translate, the second saying
// whether the stick is unusable now. code is the relay's (dd's, or pkexec's 126/127).
const writeErrors = [
    [/device or resource busy/i, tr("The drive is busy: something still uses it.")],
    [/no medium found/i, tr("There is no card in the drive.")],
    [/input\/output error/i, tr("The drive reported an I/O error: it may be faulty or was unplugged.")],
    [/no space left/i, tr("The image does not fit on the drive.")],
    [/read-only file system|operation not permitted|permission denied/i, tr("The drive refused the write: it may be write-protected.")],
    [/no such file or directory|no such device/i, tr("The image or the drive is no longer there.")]
];

// scripts/flash.py --guard's exit: the drive behind the by-id name is not the one confirmed
const swapped = 3;

function failure(code, log, wrote) {
    if (code === swapped)
        return [tr("The drive is not the one you chose any more: it was unplugged, swapped or changed."), tr("Nothing was written.")];
    if (code === 126)
        return [tr("The password prompt was closed."), tr("Nothing was written.")];
    if (code === 127 && !wrote)
        return [tr("Writing to the drive was not authorised."), tr("Nothing was written.")];
    // -1: the relay did not start; 125: it could not start pkexec
    if (code === -1 || code === 125)
        return [tr("The write could not be started."), tr("Nothing was written.")];
    const text = (log || []).join("\n");
    const hit = writeErrors.find(([re]) => re.test(text));
    // dd says "error writing" once it began, even within its first second (before any progress)
    const began = wrote || /error writing/i.test(text);
    return [hit ? hit[1] : tr("Writing stopped with an error."), began ? tr("The stick is unusable until it is flashed again.") : tr("Nothing was written.")];
}

// What went wrong reading the drive back for Verify, in one plain sentence; nothing was changed
function readFailure(code, log) {
    if (code === 126)
        return tr("The password prompt was closed.");
    if (code === 127)
        return tr("Reading the drive was not authorised.");
    const text = (log || []).join("\n");
    const hit = writeErrors.slice(1, 3).concat(writeErrors.slice(5)).find(([re]) => re.test(text));
    return hit ? hit[1] : tr("The drive could not be read back.");
}
