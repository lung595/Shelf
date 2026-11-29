#!/bin/sh
# Renders the shelf's own window offscreen (qml-qt6, no shell) on a made-up 1920x1080 screen
# with a top bar, through window.qml and the stand-ins of imports/: where it opens and how
# big, for each size of DMS's clipboardSize setting (read from a "size=" argument by the
# stub SettingsData, never from the user's settings) and each theme.
# One picture each, named window-<size>-<theme>.png.
#   sh scripts/preview/window.sh OUTDIR [--sizes micro,compact,medium,large] [--themes dark,light]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: window.sh OUTDIR [--sizes micro,...] [--themes dark,light]}
shift
sizes=micro,compact,medium,large
themes=dark,light
while [ $# -gt 1 ]; do
    case $1 in
    --sizes) sizes=$2 ;;
    --themes) themes=$2 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
    shift 2
done
[ $# -eq 0 ] || { echo "missing value for $1" >&2; exit 2; }
# Pictures stay private: the folder is the user's only
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
list() { echo "$1" | tr ',' ' '; }
failed=0
for size in $(list "$sizes"); do
    for theme in $(list "$themes"); do
        png="$out/window-$size-$theme.png"
        rm -f "$png"
        set -- "$png" "size=$size"
        [ "$theme" = light ] && set -- "$@" light
        if ! (cd "$here" && QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports window.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ]; then
            echo "FAIL ${png##*/}" >&2
            cat "$log" >&2
            failed=1
        elif [ -s "$log" ]; then
            # Rendered, but the engine spoke: a warning is a bug to fix
            echo "WARN ${png##*/}" >&2
            cat "$log" >&2
            failed=1
        fi
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
