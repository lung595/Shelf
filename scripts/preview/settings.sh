#!/bin/sh
# Renders the settings page offscreen (qml-qt6, no shell) in the dark and the light
# theme: one picture per state, named <state>-<theme>.png. A QML warning fails the run.
#   sh scripts/preview/settings.sh OUTDIR
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: settings.sh OUTDIR}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=0
for theme in dark light; do
    for state in general secrets actions tools advanced search none narrow; do
        png="$out/$state-$theme.png"
        rm -f "$png"
        set -- "$state" "$png"
        [ "$theme" = light ] && set -- "$@" light
        if ! (cd "$here" && QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports settings.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
            echo "FAIL ${png##*/}" >&2
            cat "$log" >&2
            failed=1
        fi
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
