// scripts/flash.py, the relay "Flash to USB" runs pkexec dd through, driven with stand-in
// commands (short python3 programs that print what dd prints): progress redrawn with "\r" comes
// out as lines, dd's messages stay in English, pkexec's 126/127 pass through, Verify prints a
// hash only when exactly the asked bytes came out, and Cancel stops the command even when it
// cannot be signalled (dd as root): it dies of SIGPIPE on its next line. Never runs pkexec or dd.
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
