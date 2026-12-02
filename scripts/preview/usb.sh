#!/bin/sh
# Renders the USB card of the Island offscreen (qml-qt6, no shell, no Island) through usb.qml:
# one picture per state, theme and language, named <state>-<theme>-<lang>.png. A QML warning
# fails the run.
#   sh scripts/preview/usb.sh OUTDIR
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: usb.sh OUTDIR}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0
for theme in dark light; do
    for lang in en fr; do
        for state in ask trusted unsupported mounted mounted-rw long entering turning; do
            png="$out/$state-$theme-$lang.png"
            rm -f "$png"
            set -- "$state" "$png"
            [ "$theme" = light ] && set -- "$@" light
            [ "$lang" = fr ] && set -- "$@" fr
            if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports usb.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
                echo "FAIL ${png##*/}" >&2
                cat "$log" >&2
                failed=1
            fi
        done
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
