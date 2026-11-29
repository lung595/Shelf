#!/bin/sh
# Writes standard input into a new file of the shelf's cache, mode 0600. A Process cannot redirect
# its output, and a picture arrives as base64 because binary bytes do not survive a QML string.
# Usage: sh cache.sh DIR NAME [base64]   (NAME is a plain file name; an existing file is never overwritten)
set -eu
case "$2" in */* | "" | . | ..) exit 2 ;; esac
umask 077
set -C
if [ "${3:-}" = base64 ]; then base64 -d >"$1/$2"; else cat >"$1/$2"; fi
