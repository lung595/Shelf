.pragma library

.import "Flash.js" as Flash

// "Format…" on a USB drive: which drive may be formatted, the formats offered, what a volume's
// name may hold in each, and the one job scripts/format.py is handed (UDisks2 does the work,
// polkit decides; no pkexec). Pure, so tests/format.test.js proves every rule on made-up lsblk
// trees: only a whole removable disk on USB is ever a target, never the one holding the running
// system, and no job is built for anything else. run/Format.qml runs it; the passphrase of an
// encrypted volume rides in the job, on the script's stdin, never in a command line.

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// What lsblk is asked for: Flash's columns (the same disks, told apart the same way), and what
// each partition holds and is called
const lsblk = ["lsblk", "-J", "-b", "-o", Flash.columns + ",LABEL,FSTYPE"];

// The formats, the first one pre-selected: type is UDisks' name, tool the mkfs it runs (a format
// whose tool is missing is greyed), max the longest name the file system keeps (UTF-8 bytes
// where bytes, else characters), own whether the new volume must be handed to the user (a FAT or
// NTFS volume belongs to whoever mounts it)
// shortcut: FAT32 is mkfs.vfat's own pick, which is FAT16 under 512 MB; force -F 32 (UDisks'
// mkfs-args) if sticks that small ever matter
const formats = [
    { "type": "exfat", "name": "exFAT", "tool": "mkfs.exfat", "max": 15, "bytes": false, "own": false },
    { "type": "vfat", "name": "FAT32", "tool": "mkfs.vfat", "max": 11, "bytes": false, "own": false },
    { "type": "ntfs", "name": "NTFS", "tool": "mkfs.ntfs", "max": 32, "bytes": false, "own": false },
    { "type": "ext4", "name": "ext4", "tool": "mkfs.ext4", "max": 16, "bytes": true, "own": true },
    { "type": "btrfs", "name": "btrfs", "tool": "mkfs.btrfs", "max": 255, "bytes": true, "own": true }
];

// The whole drive: a GPT table and one partition, typed as what it holds. FAT, exFAT and NTFS get
// "Microsoft basic data", the type Windows and macOS look for (an MBR's 0x0c and 0x07 in GPT's words)
const table = "gpt";
const kinds = {
    "data": "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7",
    "linux": "0fc63daf-8483-4772-8e79-3d69d8477de4",
    "luks": "ca7d7ccb-63ed-4c53-861c-1742536059cc"
};
// Where the one partition starts: 1 MiB in, as every partitioner aligns it
const first = 1048576;
// How the new volume is mounted, as every drive Shelf mounts (core/Drive.js mount), read-write:
// the user has just made it
const mountOptions = "noexec,nosymfollow";

function format(type) {
    return formats.find(f => f.type === type) ?? null;
}

// The formats as the sheet lists them: each with missing, whether its mkfs is not installed
function available(has) {
    return formats.map(f => Object.assign({}, f, { "missing": !has(f.tool) }));
}

// The format selected when the sheet opens: exFAT, else the first one installed, "" for none
function preferred(list) {
    return (list.find(f => !f.missing) ?? { "type": "" }).type;
}

// s cut to max characters (UTF-16 units, as FAT, exFAT and NTFS count) or UTF-8 bytes, never
// through the middle of a character
function cut(s, max, bytes) {
    let used = 0, i = 0;
    while (i < s.length) {
        const c = s.codePointAt(i);
        const units = c > 0xffff ? 2 : 1;
        const n = !bytes ? units : c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
        if (used + n > max)
            break;
        used += n;
        i += units;
    }
    return s.slice(0, i);
}

// A volume's name as that format keeps it: no control character, no slash (UDisks mounts the
// volume under its name), none of the characters Windows refuses on FAT, exFAT and NTFS; FAT32
// in capitals and plain ASCII, the only names every reader of it shows right; cut to the
// format's length. While typing, the space before the next word stays.
function label(type, text, typing) {
    const f = format(type);
    if (!f)
        return "";
    let s = String(text ?? "").replace(/[\u0000-\u001f\u007f-\u009f\/\\]/g, "").replace(/^\s+/, "");
    if (!f.own)
        s = s.replace(/["*:<>?|]/g, "");
    if (type === "vfat")
        s = s.toUpperCase().replace(/[^\x20-\x7e]|[+,.;=\[\]]/g, "");
    s = cut(s, f.max, f.bytes);
    return typing ? s : s.replace(/\s+$/, "");
}

// Why the two passphrase fields cannot be used yet, "" when they can
function secret(one, two) {
    if (String(one ?? "") === "")
        return tr("Type a passphrase");
    return one === two ? "" : tr("The two passphrases differ");
}

// Why a disk of lsblk's tree is not formatted, "" when it may be. Only a whole disk on USB that
// can be pulled out; busy: the paths Shelf is writing or reading now (Flash to USB).
function refusal(disk, busy) {
    if (disk.type !== "disk" || Flash.trim(disk.tran).toLowerCase() !== "usb" || !Flash.yes(disk.rm) && !Flash.yes(disk.hotplug))
        return tr("Not a removable USB drive");
    if (Flash.holdsSystem(disk))
        return tr("It holds the running system");
    if (Flash.yes(disk.ro))
        return tr("It is read-only (check its write-protect switch)");
    if (Flash.count(disk.size) <= 0)
        return tr("No card or medium in it");
    if (!Flash.allowed(disk.path, [{ "path": disk.path }]))
        return tr("Not a drive Shelf writes to");
    // An unlocked encrypted volume is locked again first; LVM and RAID are someone else's to undo
    if (Flash.family(disk).slice(1).some(n => n.type !== "part" && n.type !== "crypt"))
        return tr("In use by LVM or RAID");
    if ((busy || []).includes(disk.path))
        return tr("Shelf is using it");
    return "";
}

// The drive behind the places' USB tile (core/Drive.js usb: { dev, disk }), read again from
// lsblk's answer: { drive, why }. drive is Flash's (path, name, size, serial…) and: label, the
// name of the volume the tile shows; part, what "this partition only" formats (the partition
// holding it, or the disk itself when it has no partition table; "" when that volume went, as
// after a format that stopped halfway: only the whole drive is left to format); partitions, how
// many it has. drive is null, with why, for anything that may not be formatted or cannot be told.
function target(text, usb, busy) {
    const gone = { "drive": null, "why": tr("The drive is no longer there.") };
    const disk = (Flash.parse(text) ?? []).find(d => d.path === usb?.disk);
    if (!disk)
        return gone;
    const why = refusal(disk, busy);
    if (why !== "")
        return { "drive": null, why };
    const parts = (disk.children || []).filter(n => n.type === "part");
    // The tile's volume may sit inside an unlocked encrypted partition: that partition is the one
    const part = parts.length === 0 ? disk : parts.find(p => Flash.family(p).some(n => n.path === usb.dev));
    const shown = Flash.family(disk).find(n => n.path === usb.dev);
    return {
        "drive": Object.assign(Flash.drive(disk), {
            "label": Flash.trim(shown?.label),
            "part": part && shown ? part.path : "",
            "partitions": parts.length
        }),
        "why": ""
    };
}

// "Whole drive" as the sheet opens: off for a drive with its one partition, the usual stick; on
// for anything else (several partitions, as an installer's image leaves, or no table at all)
function wholeFirst(drive) {
    return drive.partitions !== 1 || drive.part === "";
}

// The job scripts/format.py reads on its stdin, null for a choice that may not run. choice:
// { type, label, whole, erase, encrypt, passphrase, again }; list: available(). The disk goes
// with its size and its /dev/disk/by-id name (which carries its serial): the script checks both
// against UDisks before it touches anything, so a drive with no such name is not formatted.
// options is UDisks' Block.Format (or CreatePartitionAndFormat) dictionary as it is sent; with
// the whole drive the zero-fill rides on the new table (wipe), so the disk is cleared once, not
// the partition a second time.
function job(drive, choice, list) {
    const f = (list || []).find(x => x.type === choice?.type && !x.missing);
    if (!drive || !f || !Flash.allowed(drive.path, [drive]) || !Flash.link.test(drive.id ?? "") || !Number.isInteger(drive.size) || drive.size <= 0)
        return null;
    if (choice.encrypt && secret(choice.passphrase, choice.again) !== "")
        return null;
    const whole = choice.whole === true;
    if (!whole && (drive.part ?? "") === "")
        return null;
    const options = { "label": label(f.type, choice.label) };
    if (f.own)
        options["take-ownership"] = true;
    if (choice.encrypt) {
        options["encrypt.passphrase"] = choice.passphrase;
        options["encrypt.type"] = "luks2";
    }
    if (choice.erase && !whole)
        options["erase"] = "zero";
    // The partition's type follows what it now holds; a new partition is given its type outright
    if (!whole)
        options["update-partition-type"] = true;
    return {
        "disk": drive.path,
        "size": drive.size,
        "id": drive.id,
        "target": whole ? drive.path : drive.part,
        "whole": whole,
        "table": table,
        "wipe": whole && choice.erase ? { "erase": "zero" } : {},
        "start": first,
        "kind": choice.encrypt ? kinds.luks : f.own ? kinds.linux : kinds.data,
        "type": f.type,
        "options": options,
        "encrypted": choice.encrypt === true,
        "mount": mountOptions
    };
}

// The script, the job on its stdin: nothing of the job is in the command line
function argv(script) {
    return ["python3", "-I", script];
}

// What each step of the script is called while it runs
const steps = {
    "unmount": tr("Unmounting…"),
    "erase": tr("Erasing…"),
    "table": tr("Creating the partition…"),
    "format": tr("Formatting…"),
    "unlock": tr("Unlocking…"),
    "mount": tr("Mounting…")
};
// A running format in one line, outside its sheet (the drive's tile, the drive's own view): the
// step's words as translated, then the share done in place of their ellipsis ("Erasing 42 %"),
// or the words alone while the job tells none
function said(words, progress) {
    return progress >= 0 ? words.replace(/…$/, "") + " " + Math.round(Math.min(1, progress) * 100) + " %" : words;
}
// From these on the drive's old contents are going or gone
const destructive = ["erase", "table", "format", "unlock", "mount"];

// A line the script prints: { step }, { progress } (0 to 1, -1 when UDisks tells none) or
// { mounted } (where the new volume is); null for anything else
function reading(line) {
    const m = String(line ?? "").match(/^(step|progress|mounted) (.+)$/);
    if (!m)
        return null;
    if (m[1] === "step")
        return steps[m[2]] ? { "step": m[2] } : null;
    if (m[1] === "mounted")
        return m[2].startsWith("/") ? { "mounted": m[2] } : null;
    const p = Number(m[2]);
    return { "progress": Number.isFinite(p) && p >= 0 && p <= 1 ? p : -1 };
}

// The script's exits that are not UDisks' own failure (1): the drive is not the one confirmed or
// may not be formatted (3), python3 has no GLib bindings (4)
const refused = 3;
const unbound = 4;

const errors = [
    [/NotAuthorizedDismissed/, tr("The password prompt was closed.")],
    [/NotAuthorized/, tr("Formatting the drive was not authorised.")],
    [/DeviceBusy|target is busy|is mounted/i, tr("The drive is busy: something still uses it.")],
    [/no medium|NoSuchDevice|UnknownObject|No such (device|file|interface)/i, tr("The drive is no longer there.")],
    [/read-only|write-protect/i, tr("The drive refused the write: it may be write-protected.")],
    [/input\/output error/i, tr("The drive reported an I/O error: it may be faulty or was unplugged.")],
    [/ServiceUnknown|NameHasNoOwner/, tr("UDisks is not running on this computer.")]
];

// What went wrong, in plain words: two sentences to translate, the second saying what is left of
// the drive. code is the script's, log what it wrote (UDisks' error), step the last one it named.
function failure(code, log, step) {
    const kept = tr("Nothing was changed.");
    // format.py checks UDisks' own flags (Removable, HintSystem, ReadOnly) and mounts, which lsblk's may not match
    const text = (log || []).join("\n");
    if (code === refused && /refused: not a removable USB drive/.test(text))
        return [tr("UDisks does not see this drive as a removable USB drive, which alone Shelf formats."), kept];
    if (code === refused && /refused: the drive holds the running system/.test(text))
        return [tr("The drive holds the running system, which Shelf never formats."), kept];
    if (code === refused && /refused: not a whole drive that can be written/.test(text))
        return [tr("UDisks sees this drive as read-only or as a partition, not a whole drive Shelf can write."), kept];
    if (code === refused)
        return [tr("The drive is not the one you chose any more: it was unplugged, swapped or changed."), kept];
    if (code === unbound)
        return [tr("Formatting needs Python's GObject bindings (python3-gobject)."), kept];
    // -1: the script did not start
    if (code === -1 || code === 127)
        return [tr("Formatting could not be started."), kept];
    const hit = errors.find(([re]) => re.test((log || []).join("\n")));
    return [hit ? hit[1] : tr("Formatting stopped with an error."), destructive.includes(step) ? tr("The drive must be formatted again before it can be used.") : kept];
}
