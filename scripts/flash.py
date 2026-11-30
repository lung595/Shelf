#!/usr/bin/env python3
# Runs the one command of "Flash to USB" (pkexec dd, built by core/Flash.js) as the user's own
# process, so Cancel works: dd runs as root and cannot be signalled by the shell, but this relay
# can. On SIGTERM it stops the command (pkexec while it still waits for the password) and exits;
# dd then dies of SIGPIPE on its next progress line. It turns dd's "\r" progress into lines and
# keeps dd's messages in English (LC_ALL=C) for core/Flash.js failure().
# With --hash BYTES (Verify) it hashes the command's output and prints "sha256 <hex>" only when
# exactly BYTES came out and the command succeeded.
# With --guard (the write; pkexec runs this file again as root, after the password) it checks that
# the stick's /dev/disk/by-id name still leads to a whole disk of the confirmed size and serial,
# then becomes dd onto that disk; anything else exits 3 before a byte is written. The prompt can
# stay open for minutes: a stick swapped meanwhile must not be written, even if it took the same sdX.
# Usage: python3 -I flash.py [--hash BYTES] -- COMMAND [ARG...]
#        python3 -I flash.py --guard /dev/disk/by-id/LINK SIZE SERIAL -- /usr/bin/dd ... of=/dev/disk/by-id/LINK ...
import hashlib
import json
import os
import re
import signal
import stat
import subprocess
import sys
import threading

# The guard's refusal, told apart by core/Flash.js failure() (dd itself exits 0 or 1)
SWAPPED = 3

child = None


def stop(signum, frame):
    if child is not None:
        try:
            child.send_signal(signal.SIGTERM)
        except OSError:
            # Already dd as root (EPERM) or gone: leaving closes its pipes, dd dies of SIGPIPE
            pass
    os._exit(128 + signum)


def relay(stream):
    # dd redraws its progress with "\r": each redraw becomes a line
    out = sys.stderr.buffer
    while chunk := os.read(stream.fileno(), 4096):
        try:
            out.write(chunk.replace(b"\r", b"\n"))
            out.flush()
        except OSError:
            # Nobody reads any more: keep draining so the command is not stopped halfway
            pass


def matches(text, size, serial):
    # lsblk -J -b -d -o SIZE,SERIAL of one disk says the confirmed size and serial
    try:
        disks = json.loads(text)["blockdevices"]
        d = disks[0]
        return len(disks) == 1 and str(d["size"]) == str(size) and (d["serial"] or "").strip() == serial
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        return False


def guard(args):
    usage = "usage: flash.py --guard /dev/disk/by-id/LINK SIZE SERIAL -- /usr/bin/dd ARG..."
    if len(args) < 5 or args[3] != "--" or args[4] != "/usr/bin/dd" or not args[1].isdigit():
        sys.exit(usage)
    target, size, serial, command = args[0], int(args[1]), args[2], args[4:]
    name = target.removeprefix("/dev/disk/by-id/")
    # dd writes to its last of=: the checked name must be the only one
    if name == target or name in ("", ".", "..") or "/" in name or command.count("of=" + target) != 1 or sum(a.startswith("of=") for a in command) != 1:
        sys.exit(usage)
    real = os.path.realpath(target)
    try:
        ok = re.fullmatch(r"/dev/(sd[a-z]+|mmcblk[0-9]+)", real) is not None and stat.S_ISBLK(os.stat(real).st_mode)
    except OSError:
        ok = False
    if ok:
        # The same lsblk the picker read, as root now: udev's serial, the size in bytes
        r = subprocess.run(["/usr/bin/lsblk", "-J", "-b", "-d", "-o", "SIZE,SERIAL", real], stdin=subprocess.DEVNULL, capture_output=True, text=True)
        ok = r.returncode == 0 and matches(r.stdout, size, serial)
    if not ok:
        print("flash.py: the drive is not the one confirmed; nothing was written", file=sys.stderr, flush=True)
        sys.exit(SWAPPED)
    # dd onto the disk just checked, not the link again; with SIGPIPE back (Python ignores it, and
    # an ignored signal stays ignored across exec), so Cancel still ends dd on its next line
    command[command.index("of=" + target)] = "of=" + real
    signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    os.execve(command[0], command, dict(os.environ, LC_ALL="C"))


def main():
    global child
    args = sys.argv[1:]
    if args[:1] == ["--guard"]:
        guard(args[1:])
    want = None
    if len(args) >= 2 and args[0] == "--hash":
        if not args[1].isdigit() or int(args[1]) <= 0:
            sys.exit("usage: flash.py [--hash BYTES] -- COMMAND [ARG...]")
        want = int(args[1])
        args = args[2:]
    if len(args) < 2 or args[0] != "--":
        sys.exit("usage: flash.py [--hash BYTES] -- COMMAND [ARG...]")
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, stop)
    env = dict(os.environ, LC_ALL="C")
    try:
        # restore_signals (the default) gives the command SIGPIPE back, which Python ignores
        child = subprocess.Popen(args[1:], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE if want else subprocess.DEVNULL, stderr=subprocess.PIPE, env=env)
    except OSError as e:
        # 125, as env and timeout say it: not the command's own code, nor pkexec's 126 and 127
        print("flash.py: " + (e.strerror or str(e)) + ": " + args[1], file=sys.stderr, flush=True)
        sys.exit(125)
    errors = threading.Thread(target=relay, args=(child.stderr,), daemon=True)
    errors.start()
    digest, got = hashlib.sha256(), 0
    if want:
        while chunk := child.stdout.read(1 << 20):
            digest.update(chunk)
            got += len(chunk)
    code = child.wait()
    errors.join()
    if code < 0:
        code = 128 - code
    if code == 0 and want and got != want:
        print("flash.py: read", got, "of", want, "bytes", file=sys.stderr, flush=True)
        code = 1
    if code == 0 and want:
        print("sha256", digest.hexdigest(), flush=True)
    sys.exit(code)


# Imported by tests/flash-relay.test.js for matches() alone
if __name__ == "__main__":
    main()
