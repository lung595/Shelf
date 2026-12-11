#!/bin/sh
# Renders Format…'s sheet and its pill offscreen (qml-qt6, no shell, no Island, no drive) through
# format.qml: one picture per state, theme and language, named <state>-<theme>-<lang>.png. A QML
# warning fails the run. SHELF_ICONS=DIR (a folder of SVGs, as an icon theme's scalable/apps)
# shows the running system's logo; without it the pictures show the drive's glyph.
#   sh scripts/preview/format.sh OUTDIR
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: format.sh OUTDIR}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0
for theme in dark light; do
    for lang in en fr; do
        for state in sheet running pill pill-side; do
            png="$out/$state-$theme-$lang.png"
            rm -f "$png"
            set -- "$state" "$png"
            [ "$theme" = light ] && set -- "$@" light
            [ "$lang" = fr ] && set -- "$@" fr
            [ -n "${SHELF_ICONS:-}" ] && set -- "$@" "icons=$SHELF_ICONS"
            if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports format.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
                echo "FAIL ${png##*/}" >&2
                cat "$log" >&2
                failed=1
            fi
        done
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
