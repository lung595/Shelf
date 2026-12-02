#!/usr/bin/env python3
# Formats one USB drive for "Format…", through UDisks2 on the system bus, as GNOME Disks does:
# polkit decides, nothing here runs as root and there is no pkexec. core/Format.js builds the job,
# run/Format.qml hands it over on stdin as JSON, so the passphrase of an encrypted volume is never
# in a command line; it is never printed either.
# Before anything is touched the drive is looked at again, through UDisks this time (plan()): a
# removable drive on USB that is not the system's (HintSystem), of the confirmed size, still
# behind the confirmed /dev/disk/by-id name, with nothing of the running system mounted from it.
# Anything else exits 3 and nothing is changed.
# Then: what is mounted from it is unmounted and an unlocked volume locked; the partition is
# formatted (Block.Format), or the whole drive gets a new table and one partition
# (Block.Format, then PartitionTable.CreatePartitionAndFormat); the new volume is unlocked if it
# is encrypted, and mounted. A mount that fails does not fail the format.
# stdout, one line each: "step NAME", "progress 0.42" (-1: UDisks tells none), "mounted PATH".
# stderr: UDisks' error, for core/Format.js failure(). SIGTERM (Cancel) cancels UDisks' job.
# Exit: 0 formatted, 1 an error, 3 refused, 4 no GLib bindings for python3.
# Usage: python3 -I format.py < job.json
import json
import os
import re
import signal
import sys

REFUSED = 3
UNBOUND = 4

BUS = "org.freedesktop.UDisks2"
ROOT = "/org/freedesktop/UDisks2"
BLOCK = BUS + ".Block"
DRIVE = BUS + ".Drive"
PARTITION = BUS + ".Partition"
TABLE = BUS + ".PartitionTable"
FILESYSTEM = BUS + ".Filesystem"
ENCRYPTED = BUS + ".Encrypted"
JOB = BUS + ".Job"
MANAGER = "org.freedesktop.DBus.ObjectManager"
PROPERTIES = "org.freedesktop.DBus.Properties"

# Mount points that make a drive the running system's, as core/Flash.js holdsSystem()
SYSTEM = ("/", "/boot", "/boot/efi", "/efi", "/home", "/usr", "/var", "/etc", "/opt", "/srv", "/sysroot", "/cdrom")
UNDER = ("/boot/", "/usr/", "/var/", "/sysroot/", "/run/initramfs/", "/run/archiso/", "/run/live/", "/lib/live/")

# UDisks' name for the zero-fill, the one job of a format that tells its progress
ERASE = "format-erase"


class Refused(Exception):
    pass


def text(value):
    # UDisks gives a path as bytes with a NUL at the end
    try:
        return bytes(value).split(b"\0")[0].decode("utf-8", "replace")
    except (TypeError, ValueError):
        return ""


def plan(job, objects):
    """What to do, from the job and UDisks' objects (GetManagedObjects, unpacked):
    { disk, target, unmount, lock } as object paths. Raises Refused for a drive that is not
    the one confirmed, or that may not be formatted."""
    blocks = {path: faces[BLOCK] for path, faces in objects.items() if BLOCK in faces}
    disk = next((path for path, b in blocks.items() if text(b.get("Device")) == job["disk"]), None)
    if disk is None:
        raise Refused("the drive is gone")
    b = blocks[disk]
    drive = objects.get(b.get("Drive"), {}).get(DRIVE)
    if drive is None or drive.get("ConnectionBus") != "usb" or drive.get("Removable") is not True or b.get("HintSystem") is not False:
        raise Refused("not a removable USB drive")
    if b.get("ReadOnly") is not False or PARTITION in objects[disk]:
        raise Refused("not a whole drive that can be written")
    links = [text(link) for link in b.get("Symlinks", [])]
    if not job["id"] or b.get("Size") != job["size"] or "/dev/disk/by-id/" + job["id"] not in links:
        raise Refused("the drive is not the one confirmed")
    # Every block device of the drive, and the unlocked volumes of its encrypted ones
    mine = [path for path, x in blocks.items() if x.get("Drive") == b["Drive"]]
    clear = [path for path, x in blocks.items() if x.get("CryptoBackingDevice") in mine]
    mounts = {path: [text(m) for m in objects[path].get(FILESYSTEM, {}).get("MountPoints", [])] for path in mine + clear}
    if any(m in SYSTEM or m.startswith(UNDER) for where in mounts.values() for m in where):
        raise Refused("the drive holds the running system")
    if job["whole"]:
        target, scope = disk, mine + clear
    else:
        target = next((path for path in mine if text(blocks[path].get("Device")) == job["target"]), None)
        if target is None or target != disk and objects[target].get(PARTITION, {}).get("Table") != disk:
            raise Refused("the partition is gone")
        scope = [target] + [path for path in clear if blocks[path]["CryptoBackingDevice"] == target]
    return {
        "disk": disk,
        "target": target,
        # A volume mounted in two places is unmounted twice
        "unmount": [path for path in scope for _ in mounts[path]],
        "lock": [blocks[path]["CryptoBackingDevice"] for path in scope if path in clear],
    }


def ours(path, disk):
    # A job's object is the drive's own block device or one of its partitions (sda1, mmcblk0p1)
    return path == disk or re.fullmatch(re.escape(disk) + r"p?[0-9]+", path) is not None


def say(*words):
    print(*words, flush=True)


def main():
    try:
        job = json.load(sys.stdin)
        secret = job["options"].get("encrypt.passphrase", "")
    except (ValueError, KeyError, TypeError, AttributeError):
        sys.exit("usage: format.py < job.json")
    try:
        import gi
        gi.require_version("Gio", "2.0")
        from gi.repository import Gio, GLib
    except (ImportError, ValueError):
        print("format.py: python3 has no GLib bindings (python3-gobject)", file=sys.stderr, flush=True)
        sys.exit(UNBOUND)

    loop = GLib.MainLoop()
    # UDisks' jobs on this drive, alive now: path -> operation
    jobs = {}
    found = {}

    def fail(error):
        # UDisks' own words; the passphrase is not in them, and is taken out if it ever were
        words = getattr(error, "message", None) or str(error)
        if secret:
            words = words.replace(secret, "…")
        print("format.py: " + words, file=sys.stderr, flush=True)
        sys.exit(1)

    try:
        bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    except GLib.Error as e:
        fail(e)

    def call(path, face, method, args, kind=None):
        # Through the loop, so UDisks' signals (a job's progress) are heard while it works. No
        # timeout: a zero-fill takes as long as the drive is large.
        answer = {}

        def done(source, result):
            try:
                answer["value"] = source.call_finish(result)
            except GLib.Error as e:
                answer["error"] = e
            loop.quit()

        bus.call(BUS, path, face, method, args, GLib.VariantType(kind) if kind else None, Gio.DBusCallFlags.NONE, GLib.MAXINT32, None, done)
        loop.run()
        if "error" in answer:
            raise answer["error"]
        return answer["value"].unpack()

    def variants(options):
        return {key: GLib.Variant("b" if isinstance(value, bool) else "s", value) for key, value in options.items()}

    def added(connection, sender, path, face, name, parameters):
        where, faces = parameters.unpack()
        work = faces.get(JOB)
        if work is None or not any(ours(o, found["disk"]) for o in work.get("Objects", [])):
            return
        jobs[where] = work.get("Operation", "")
        if jobs[where] == ERASE:
            say("step", "erase")

    def removed(connection, sender, path, face, name, parameters):
        where, faces = parameters.unpack()
        # The zero-fill is over: the file system comes next, and tells no progress
        if JOB in faces and jobs.pop(where, "") == ERASE:
            say("step", "format")
            say("progress", -1)

    def changed(connection, sender, path, face, name, parameters):
        which, values, gone = parameters.unpack()
        if path in jobs and "Progress" in values:
            say("progress", round(values["Progress"], 4))

    def stop():
        # Cancel: UDisks stops the job where it can (a zero-fill; a mkfs runs to its end)
        for path in list(jobs):
            try:
                bus.call_sync(BUS, path, JOB, "Cancel", GLib.Variant("(a{sv})", ({},)), None, Gio.DBusCallFlags.NONE, 2000, None)
            except GLib.Error:
                pass
        os._exit(128 + signal.SIGTERM)

    # GLib moved its Unix calls to GLibUnix (2.80); older ones only have the first name
    try:
        gi.require_version("GLibUnix", "2.0")
        from gi.repository import GLibUnix
        GLibUnix.signal_add(GLib.PRIORITY_HIGH, signal.SIGTERM, stop)
    except (ImportError, ValueError, AttributeError):
        GLib.unix_signal_add(GLib.PRIORITY_HIGH, signal.SIGTERM, stop)

    try:
        objects = call(ROOT, MANAGER, "GetManagedObjects", None, "(a{oa{sa{sv}}})")[0]
        try:
            found.update(plan(job, objects))
        except (Refused, KeyError, TypeError) as e:
            print("format.py: refused: " + str(e), file=sys.stderr, flush=True)
            sys.exit(REFUSED)
        bus.signal_subscribe(BUS, MANAGER, "InterfacesAdded", ROOT, None, Gio.DBusSignalFlags.NONE, added)
        bus.signal_subscribe(BUS, MANAGER, "InterfacesRemoved", ROOT, None, Gio.DBusSignalFlags.NONE, removed)
        bus.signal_subscribe(BUS, PROPERTIES, "PropertiesChanged", None, JOB, Gio.DBusSignalFlags.NONE, changed)

        if found["unmount"] or found["lock"]:
            say("step", "unmount")
        for path in found["unmount"]:
            call(path, FILESYSTEM, "Unmount", GLib.Variant("(a{sv})", ({},)))
        for path in found["lock"]:
            call(path, ENCRYPTED, "Lock", GLib.Variant("(a{sv})", ({},)))

        target = found["target"]
        if job["whole"]:
            say("step", "table")
            call(found["disk"], BLOCK, "Format", GLib.Variant("(sa{sv})", (job["table"], variants(job["wipe"]))))
            say("step", "format")
            target = call(found["disk"], TABLE, "CreatePartitionAndFormat", GLib.Variant("(ttssa{sv}sa{sv})", (job["start"], 0, job["kind"], "", {}, job["type"], variants(job["options"]))), "(o)")[0]
        else:
            say("step", "format")
            call(target, BLOCK, "Format", GLib.Variant("(sa{sv})", (job["type"], variants(job["options"]))))
    except GLib.Error as e:
        fail(e)

    # Formatted. The new volume is unlocked when UDisks left it locked, then mounted
    try:
        volume = target
        if job["encrypted"]:
            say("step", "unlock")
            volume = call(target, PROPERTIES, "Get", GLib.Variant("(ss)", (ENCRYPTED, "CleartextDevice")), "(v)")[0]
            if volume == "/":
                volume = call(target, ENCRYPTED, "Unlock", GLib.Variant("(sa{sv})", (secret, {})), "(o)")[0]
        say("step", "mount")
        say("mounted", call(volume, FILESYSTEM, "Mount", GLib.Variant("(a{sv})", ({"options": GLib.Variant("s", job["mount"])},)), "(s)")[0])
    except GLib.Error as e:
        words = e.message.replace(secret, "…") if secret else e.message
        print("format.py: formatted, not mounted: " + words, file=sys.stderr, flush=True)
    sys.exit(0)


# Imported by tests/format-script.test.js for plan() alone
if __name__ == "__main__":
    main()
