#!/bin/sh
# Renders the pane's action card offscreen (qml-qt6, no shell, no Island) through card.qml:
# every state on one picture per card width, theme and language, named
# card-<width>-<theme>-<lang>.png. A QML warning fails the run.
#   sh scripts/preview/card.sh OUTDIR [widths]     (default: 220,400, a narrow pane's and a wide one's)
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: card.sh OUTDIR [widths]}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0
for wide in $(echo "${2:-220,400}" | tr ',' ' '); do
    for theme in dark light; do
        for lang in en fr; do
            png="$out/card-$wide-$theme-$lang.png"
            rm -f "$png"
            set -- "$wide" "$png"
            [ "$theme" = light ] && set -- "$@" light
            [ "$lang" = fr ] && set -- "$@" fr
            if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports card.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
                echo "FAIL ${png##*/}" >&2
                cat "$log" >&2
                failed=1
            fi
        done
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
