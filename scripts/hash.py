#!/usr/bin/env python3
# Hashes one file with SHA-256, SHA-1, MD5 and SHA-512 in a single read, so the shelf can show
# progress on large files ("P <pct>" lines, parsed by core/Parse.js hashLine).
# Usage: python3 hash.py FILE
import hashlib
import os
import sys


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: hash.py FILE")
    path = sys.argv[1]
    hashes = [hashlib.sha256(), hashlib.sha1(), hashlib.md5(usedforsecurity=False), hashlib.sha512()]
    try:
        total = os.path.getsize(path)
        done, last = 0, -1
        with open(path, "rb") as f:
            while chunk := f.read(1 << 20):
                for h in hashes:
                    h.update(chunk)
                done += len(chunk)
                pct = done * 100 // total
                # Only when the integer changes: a 4 GiB ISO would otherwise print 4096 lines
                if pct != last:
                    print("P", pct, flush=True)
                    last = pct
    except OSError as e:
        sys.exit("hash.py: " + (e.strerror or str(e)) + ": " + path)
    for name, h in zip(("sha256", "sha1", "md5", "sha512"), hashes):
        print(name, h.hexdigest())


main()
