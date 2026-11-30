// scripts/flash.py, the relay "Flash to USB" runs pkexec dd through, driven with stand-in
// commands (short python3 programs that print what dd prints): progress redrawn with "\r" comes
// out as lines, dd's messages stay in English, pkexec's 126/127 pass through, Verify prints a
// hash only when exactly the asked bytes came out, and Cancel stops the command even when it
// cannot be signalled (dd as root): it dies of SIGPIPE on its next line. The write's root guard
// refuses a by-id name that leads nowhere or to another disk (matches() on made-up lsblk JSON) and
// any command but dd onto that name. Never runs pkexec or dd: every guard call here is refused.
// Run from the plugin root: gjs tests/flash-relay.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { eq, done } = imports.lib;
const GLib = imports.gi.GLib;

const relay = GLib.path_get_dirname(GLib.path_get_dirname(GLib.canonicalize_filename(imports.system.programPath, GLib.get_current_dir()))) + "/scripts/flash.py";

// The exit code from a raw wait status, -1 when killed by a signal
function exitOf(status) {
    return (status & 0x7f) === 0 ? (status >> 8) & 0xff : -1;
}
function run(args, fake) {
    const argv = ["python3", "-I", relay].concat(args, fake === undefined ? [] : ["--", "python3", "-I", "-c", fake]);
    const [, out, err, status] = GLib.spawn_sync(null, argv, null, GLib.SpawnFlags.SEARCH_PATH, null);
    const text = b => new TextDecoder().decode(b);
    return { "out": text(out), "err": text(err), "code": exitOf(status) };
}

const progress = "import sys; sys.stderr.write('\\r4194304 bytes (4.2 MB) copied, 1 s, 4.2 MB/s\\r8388608 bytes (8.4 MB) copied, 2 s, 4.2 MB/s\\n2+0 records in\\n2+0 records out\\n')";
let r = run([], progress);
eq("dd's redrawn progress comes out one line each", [r.err.split("\n").filter(l => l !== ""), r.out, r.code], [["4194304 bytes (4.2 MB) copied, 1 s, 4.2 MB/s", "8388608 bytes (8.4 MB) copied, 2 s, 4.2 MB/s", "2+0 records in", "2+0 records out"], "", 0]);
eq("the command speaks English", run([], "import os, sys; sys.stderr.write(os.environ.get('LC_ALL', ''))").err, "C");
eq("the command's exit passes through: pkexec's 126 and 127, dd's 1", [126, 127, 1].map(c => run([], "import sys; sys.exit(" + c + ")").code), [126, 127, 1]);
eq("the write's output goes nowhere", run([], "print('x' * 10)").out, "");
eq("a command that cannot start exits 125, not a code of pkexec's", run(["--", "/made/up/no-such-command"]).code, 125);
eq("no command, or no --, is refused", [run([]).code, run(["python3", "-c", "pass"]).code, run(["--hash", "0"], "pass").code, run(["--hash", "-5"], "pass").code, run(["--hash", "x"], "pass").code], [1, 1, 1, 1, 1]);

// Verify: 3 MiB of a made-up pattern, its SHA-256 known
const bytes = 3 * 1048576;
const write = "import sys; sys.stdout.buffer.write(bytes(range(256)) * " + bytes / 256 + ")";
const [, sum] = GLib.spawn_sync(null, ["python3", "-I", "-c", "import hashlib; print(hashlib.sha256(bytes(range(256)) * " + bytes / 256 + ").hexdigest())"], null, GLib.SpawnFlags.SEARCH_PATH, null);
const sha = new TextDecoder().decode(sum).trim();
r = run(["--hash", String(bytes)], write);
eq("Verify: exactly the asked bytes, their SHA-256", [r.out, r.code], ["sha256 " + sha + "\n", 0]);
r = run(["--hash", String(bytes + 1)], write);
eq("fewer bytes than asked: no hash, an error", [r.out, r.err.trim(), r.code], ["", "flash.py: read " + bytes + " of " + (bytes + 1) + " bytes", 1]);
r = run(["--hash", String(bytes)], write + "; sys.exit(126)");
eq("a read-back that failed prints no hash", [r.out, r.code], ["", 126]);

// The guard (as root after the password, in real use): the disk behind the name is the confirmed one
function matches(text, size, serial) {
    const code = "import importlib.util as u, sys\ns = u.spec_from_file_location('flash', sys.argv[1]); m = u.module_from_spec(s); s.loader.exec_module(m)\nprint(m.matches(sys.argv[2], int(sys.argv[3]), sys.argv[4]))";
    const [, out] = GLib.spawn_sync(null, ["python3", "-I", "-B", "-c", code, relay, text, String(size), serial], null, GLib.SpawnFlags.SEARCH_PATH, null);
    return new TextDecoder().decode(out).trim();
}
const one = (size, serial) => JSON.stringify({ "blockdevices": [{ size, serial }] });
eq("the guard: the confirmed size and serial pass", [matches(one(30800000000, "4C530001"), 30800000000, "4C530001"), matches(one("30800000000", "4C530001 "), 30800000000, "4C530001"), matches(one(8000000000, null), 8000000000, "")], ["True", "True", "True"]);
eq("the guard: another stick behind the same name is refused", [
    matches(one(30800000000, "4C530002"), 30800000000, "4C530001"),
    matches(one(30700000000, "4C530001"), 30800000000, "4C530001"),
    matches(one(30800000000, null), 30800000000, "4C530001"),
    matches(JSON.stringify({ "blockdevices": [{ "size": 30800000000, "serial": "4C530001" }, { "size": 1, "serial": "x" }] }), 30800000000, "4C530001"),
    matches(JSON.stringify({ "blockdevices": [] }), 30800000000, "4C530001"),
    matches("lsblk: /dev/sda: not a block device", 30800000000, "4C530001"),
    matches("{}", 30800000000, "4C530001")], ["False", "False", "False", "False", "False", "False", "False"]);
// A by-id name that leads nowhere: refused (3) before anything starts. The command is a dd that
// could do nothing anyway (no input, no block, no create), and a stand-in that leaves a mark.
const tmp = GLib.dir_make_tmp("shelf-guard-XXXXXX");
const mark = tmp + "/ran";
const gone = "/dev/disk/by-id/usb-Made_Up_Shelf_Test_0000-0:0";
const inert = ["/usr/bin/dd", "if=/dev/null", "of=" + gone, "count=0", "conv=nocreat"];
function guard(args) {
    return run(["--guard"].concat(args));
}
r = guard([gone, "100", "X", "--"].concat(inert));
eq("the guard: a name gone (stick pulled or swapped) is refused, nothing runs", [r.code, r.err.trim(), r.out], [3, "flash.py: the drive is not the one confirmed; nothing was written", ""]);
// A temp file's link stands in for any name outside /dev/disk/by-id
const outside = tmp + "/link";
GLib.file_set_contents(mark + "-target", "");
imports.gi.Gio.File.new_for_path(outside).make_symbolic_link(mark + "-target", null);
eq("the guard: only a /dev/disk/by-id name", guard([outside, "100", "X", "--", "/usr/bin/dd", "if=/dev/null", "of=" + outside, "count=0", "conv=nocreat"]).code, 1);
const stand = ["python3", "-I", "-c", "open(" + JSON.stringify(mark) + ", 'w')", "of=" + gone];
eq("the guard: only dd, onto that same name once, with a size", [
    guard([gone, "100", "X", "--"].concat(stand)).code,
    guard([gone, "100", "X", "--", "/usr/bin/dd", "if=/dev/null", "count=0"]).code,
    guard([gone, "100", "X", "--", "/usr/bin/dd", "of=" + gone, "of=" + gone, "count=0"]).code,
    guard([gone, "100", "X", "--", "/usr/bin/dd", "of=" + gone, "of=/dev/null", "count=0"]).code,
    guard(["/dev/disk/by-id/../sda", "100", "X", "--"].concat(inert.slice(0, 1), ["of=/dev/disk/by-id/../sda", "count=0"])).code,
    guard([gone, "-1", "X", "--"].concat(inert)).code,
    guard([gone, "100", "X"].concat(inert)).code,
    GLib.file_test(mark, GLib.FileTest.EXISTS)], [1, 1, 1, 1, 1, 1, 1, false]);
[outside, mark + "-target"].forEach(f => GLib.unlink(f));
GLib.rmdir(tmp);

// Cancel. The stand-in prints its pid, then a progress line every 50 ms, ignoring SIGTERM when
// asked to (dd as root cannot be signalled by the user)
function cancel(deaf) {
    const fake = "import os, signal, sys, time\n" + (deaf ? "signal.signal(signal.SIGTERM, signal.SIG_IGN)\n" : "") +
        "sys.stderr.write('pid %d\\n' % os.getpid()); sys.stderr.flush()\nfor i in range(400):\n    sys.stderr.write('\\r%d bytes copied' % (i * 4194304)); sys.stderr.flush(); time.sleep(0.05)\n";
    const [, pid, , , err] = GLib.spawn_async_with_pipes(null, ["python3", "-I", relay, "--", "python3", "-I", "-c", fake], null, GLib.SpawnFlags.SEARCH_PATH | GLib.SpawnFlags.DO_NOT_REAP_CHILD, null);
    const stream = new imports.gi.Gio.DataInputStream({ "base_stream": new imports.gi.GioUnix.InputStream({ "fd": err, "close_fd": true }) });
    const [line] = stream.read_line_utf8(null);
    const child = Number(String(line).replace("pid ", ""));
    GLib.usleep(200000);
    GLib.spawn_command_line_sync("kill -TERM " + pid);
    let status = null;
    GLib.child_watch_add(GLib.PRIORITY_DEFAULT, pid, (p, s) => status = s);
    // The relay is gone at once; the stand-in within its next line or two
    let gone = false;
    for (let i = 0; i < 40 && !gone; i++) {
        GLib.MainContext.default().iteration(false);
        GLib.usleep(25000);
        gone = status !== null && !alive(child);
    }
    stream.close(null);
    return [status !== null ? exitOf(status) : null, gone];
}
// A stand-in reparented after the relay left may linger a moment as a zombie: that is gone too
function alive(pid) {
    try {
        const [, stat] = GLib.file_get_contents("/proc/" + pid + "/stat");
        return !/^\d+ \([^)]*\) Z/.test(new TextDecoder().decode(stat));
    } catch (e) {
        return false;
    }
}
eq("Cancel stops a command it may signal (pkexec still asking): the relay exits 143", cancel(false), [143, true]);
eq("Cancel stops a command it may not signal (dd as root): it dies on its next line", cancel(true), [143, true]);

done();
