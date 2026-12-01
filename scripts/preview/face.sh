#!/bin/sh
# Renders the face offscreen (qml-qt6, no shell, no Island) with the daemon's made-up
# rows, through face.qml and the stand-ins of imports/. One picture per size, theme,
# motion and state, named <state>-<W>x<H>-<theme>-<motion>.png. Every lot's gate runs it.
#   sh scripts/preview/face.sh OUTDIR [--sizes 650x550,...] [--states shelf-rest,...]
#                                     [--themes dark,light] [--motion on,off]
# Defaults: every size of DMS's clipboardSize setting, both themes, motion on and
# off, all nine states. Motion off sets the stub Theme's animation speed to 0.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: face.sh OUTDIR [--sizes WxH,...] [--states s,...] [--themes dark,light] [--motion on,off]}
shift
sizes=500x480,650x550,720x720,860x860
states=shelf-rest,clip-rest,drag,choices,cloud,running,listing,listing-wide,rename
themes=dark,light
motion=on,off
while [ $# -gt 1 ]; do
    case $1 in
    --sizes) sizes=$2 ;;
    --states) states=$2 ;;
    --themes) themes=$2 ;;
    --motion) motion=$2 ;;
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
        for m in $(list "$motion"); do
            for state in $(list "$states"); do
                png="$out/$state-$size-$theme-$m.png"
                rm -f "$png"
                # "light" and "still" are read by the stub Theme; "dark" and "on" mean neither
                set -- "${size%x*}" "${size#*x}" "$state" "$png"
                [ "$theme" = light ] && set -- "$@" light
                [ "$m" = off ] && set -- "$@" still
                # FR=1: the plugin's French (translations/fr.json), read by face.qml
                [ -n "${FR:-}" ] && set -- "$@" fr
                # PROTO=copy:reflet,palette:volet: the directions of the palette exploration (face.proto)
                [ -n "${PROTO:-}" ] && set -- "$@" "proto=$PROTO"
                if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports face.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ]; then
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
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
