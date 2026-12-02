// scripts/format.py's last look before it formats (plan()), on made-up UDisks objects shaped as
// GetManagedObjects gives them: a USB stick with one mounted partition, the same one encrypted
// and unlocked. Only a removable drive on USB that is not the system's, of the confirmed size
// and behind the confirmed /dev/disk/by-id name, gets a plan; the plan names what is unmounted
// and locked first. Then the script itself, on a job naming a drive that does not exist: it asks
// UDisks for its objects (read only) and refuses. Nothing is formatted, unmounted or locked.
// Run from the plugin root: gjs tests/format-script.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const script = GLib.path_get_dirname(GLib.path_get_dirname(GLib.canonicalize_filename(imports.system.programPath, GLib.get_current_dir()))) + "/scripts/format.py";
const U = "org.freedesktop.UDisks2.";
const B = "/org/freedesktop/UDisks2/block_devices/";
const D = "/org/freedesktop/UDisks2/drives/SanDisk_Ultra_4C530001";

// A path as UDisks gives it: bytes, a NUL at the end
const bytes = s => Array.from(new TextEncoder().encode(s)).concat([0]);
const block = (dev, more) => Object.assign({ "Device": bytes(dev), "Drive": D, "Size": 30800000000, "ReadOnly": false, "HintSystem": false, "CryptoBackingDevice": "/", "Symlinks": [bytes("/dev/disk/by-id/usb-SanDisk_Ultra_4C530001-0:0")] }, more);
function stick(change) {
    const o = {
        [D]: { [U + "Drive"]: { "ConnectionBus": "usb", "Removable": true, "Serial": "4C530001" } },
        [B + "sda"]: { [U + "Block"]: block("/dev/sda"), [U + "PartitionTable"]: { "Type": "dos" } },
        [B + "sda1"]: { [U + "Block"]: block("/dev/sda1", { "Symlinks": [] }), [U + "Partition"]: { "Table": B + "sda" }, [U + "Filesystem"]: { "MountPoints": [bytes("/run/media/u/KEY")] } },
        // Another disk, the system's: never part of a plan
        [B + "nvme0n1p2"]: { [U + "Block"]: block("/dev/nvme0n1p2", { "Drive": "/org/freedesktop/UDisks2/drives/KINGSTON", "HintSystem": true, "Symlinks": [] }), [U + "Filesystem"]: { "MountPoints": [bytes("/"), bytes("/home")] } }
    };
    change?.(o);
    return o;
}
const job = more => Object.assign({ "disk": "/dev/sda", "size": 30800000000, "id": "usb-SanDisk_Ultra_4C530001-0:0", "target": "/dev/sda1", "whole": false }, more);

// plan() in the script's own python, its answer as JSON, "refused: why" when it refuses
function plan(j, objects) {
    const code = "import importlib.util as u, json, sys\ns = u.spec_from_file_location('format', sys.argv[1]); m = u.module_from_spec(s); s.loader.exec_module(m)\ntry:\n    print(json.dumps(m.plan(json.loads(sys.argv[2]), json.loads(sys.argv[3]))))\nexcept m.Refused as e:\n    print(json.dumps('refused: ' + str(e)))";
    const [, out] = GLib.spawn_sync(null, ["python3", "-I", "-B", "-c", code, script, JSON.stringify(j), JSON.stringify(objects)], null, GLib.SpawnFlags.SEARCH_PATH, null);
    return JSON.parse(new TextDecoder().decode(out));
}

eq("this partition: it is unmounted first, nothing else is touched", plan(job(), stick()), { "disk": B + "sda", "target": B + "sda1", "unmount": [B + "sda1"], "lock": [] });
eq("the whole drive: the disk is the target", plan(job({ "whole": true, "target": "/dev/sda" }), stick()), { "disk": B + "sda", "target": B + "sda", "unmount": [B + "sda1"], "lock": [] });
const unlocked = o => {
    o[B + "sda1"] = { [U + "Block"]: block("/dev/sda1", { "Symlinks": [] }), [U + "Partition"]: { "Table": B + "sda" }, [U + "Encrypted"]: { "CleartextDevice": B + "dm_2d3" } };
    o[B + "dm_2d3"] = { [U + "Block"]: block("/dev/dm-3", { "Drive": "/", "CryptoBackingDevice": B + "sda1", "Symlinks": [] }), [U + "Filesystem"]: { "MountPoints": [bytes("/run/media/u/Secret"), bytes("/mnt/again")] } };
};
eq("an unlocked encrypted partition: its volume unmounted from each place, then locked", [plan(job(), stick(unlocked)), plan(job({ "whole": true }), stick(unlocked)).lock], [{ "disk": B + "sda", "target": B + "sda1", "unmount": [B + "dm_2d3", B + "dm_2d3"], "lock": [B + "sda1"] }, [B + "sda1"]]);
eq("nothing mounted: nothing to unmount", plan(job(), stick(o => o[B + "sda1"][U + "Filesystem"].MountPoints = [])).unmount, []);

const refused = (change, j) => plan(job(j), stick(change));
eq("not on USB, not removable, the system's own (HintSystem), or no drive behind it: refused", [
    refused(o => o[D][U + "Drive"].ConnectionBus = "sata"),
    refused(o => o[D][U + "Drive"].Removable = false),
    refused(o => o[B + "sda"][U + "Block"].HintSystem = true),
    refused(o => delete o[B + "sda"][U + "Block"].HintSystem),
    refused(o => delete o[D])], Array(5).fill("refused: not a removable USB drive"));
eq("another stick behind the same /dev/sda (size, by-id name), or none: refused", [
    refused(o => o[B + "sda"][U + "Block"].Size = 30700000000),
    refused(o => o[B + "sda"][U + "Block"].Symlinks = [bytes("/dev/disk/by-id/usb-SanDisk_Ultra_4C530002-0:0")]),
    refused(null, { "id": "" }),
    refused(o => delete o[B + "sda"])], ["refused: the drive is not the one confirmed", "refused: the drive is not the one confirmed", "refused: the drive is not the one confirmed", "refused: the drive is gone"]);
eq("read-only, a partition named as the disk, the running system mounted from it: refused", [
    refused(o => o[B + "sda"][U + "Block"].ReadOnly = true),
    refused(null, { "disk": "/dev/sda1" }),
    refused(o => o[B + "sda1"][U + "Filesystem"].MountPoints = [bytes("/home")]),
    refused(o => o[B + "sda1"][U + "Filesystem"].MountPoints = [bytes("/var/lib/x")])], ["refused: not a whole drive that can be written", "refused: not a whole drive that can be written", "refused: the drive holds the running system", "refused: the drive holds the running system"]);
eq("a partition that went, or one of another drive: refused", [
    refused(null, { "target": "/dev/sda7" }),
    refused(null, { "target": "/dev/nvme0n1p2" }),
    refused(o => o[B + "sda1"][U + "Partition"].Table = B + "sdb")], Array(3).fill("refused: the partition is gone"));

// The script whole, on a drive that does not exist: exit 3 (refused), or 1 where UDisks does not
// run (a build machine); never 0, and the passphrase is in none of what it prints
function run(input) {
    const launcher = new imports.gi.Gio.SubprocessLauncher({ "flags": imports.gi.Gio.SubprocessFlags.STDIN_PIPE | imports.gi.Gio.SubprocessFlags.STDOUT_PIPE | imports.gi.Gio.SubprocessFlags.STDERR_PIPE });
    const p = launcher.spawnv(["python3", "-I", "-B", script]);
    const [, out, err] = p.communicate_utf8(input, null);
    return { out, err, "code": p.get_exit_status() };
}
const r = run(JSON.stringify(job({ "disk": "/dev/shelf-made-up-none", "options": { "label": "X", "encrypt.passphrase": "correct horse" } })));
eq("a made-up drive is refused before anything, saying nothing of the passphrase", [[1, 3].includes(r.code), r.out, (r.out + r.err).includes("correct horse")], [true, "", false]);
eq("no job on its stdin: an error, nothing done", [run("not json").code, run("{}").code], [1, 1]);

done();
