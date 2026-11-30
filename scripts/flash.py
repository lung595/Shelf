#!/usr/bin/env python3
# Runs the one command of "Flash to USB" (pkexec dd, built by core/Flash.js) as the user's own
# process, so Cancel works: dd runs as root and cannot be signalled by the shell, but this relay
# can. On SIGTERM it stops the command (pkexec while it still waits for the password) and exits;
# dd then dies of SIGPIPE on its next progress line. It turns dd's "\r" progress into lines and
# keeps dd's messages in English (LC_ALL=C) for core/Flash.js failure().
# With --hash BYTES (Verify) it hashes the command's output and prints "sha256 <hex>" only when
# exactly BYTES came out and the command succeeded.
# Usage: python3 -I flash.py [--hash BYTES] -- COMMAND [ARG...]
import hashlib
import os
import signal
import subprocess
import sys
import threading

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


def main():
    global child
    args = sys.argv[1:]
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


main()
