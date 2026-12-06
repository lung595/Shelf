#!/bin/sh
# Renders the pane's editor in Markdown's live preview offscreen (qml-qt6, no shell) through
# markdown.qml, on mock/note.md: one picture per state and theme, named <state>-<theme>.png.
# bat, when installed, colours the note's fenced block as the editor would have it do. A QML
# warning fails the run.
# Another note than the mock one, and the picture's height, for a look at a text of your own.
#   sh scripts/preview/markdown.sh OUTDIR [WIDTH] [NOTE.md] [HEIGHT]
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: markdown.sh OUTDIR [WIDTH] [NOTE.md] [HEIGHT]}
width=${2:-560}
height=${4:-}
note=${3:+$(cd "$(dirname "$3")" && pwd)/${3##*/}}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
work=$(mktemp -d)
trap 'rm -rf "$log" "$work"' EXIT
qml=$(for tool in qml-qt6 qml6 /usr/lib64/qt6/bin/qml qml; do command -v "$tool" >/dev/null 2>&1 && echo "$tool" && break; done)
failed=0
for theme in dark light; do
    ansi=""
    if command -v bat >/dev/null 2>&1; then
        # The note's js block, as Editor.colour() hands it to bat
        sed -n '/^```js$/,/^```$/p' "$here/mock/note.md" | sed '1d;$d' >"$work/code"
        bat --no-config --color=always --paging=never --style=plain --wrap=never --theme=ansi --language js <"$work/code" >"$work/ansi-$theme" || true
        ansi="ansi=$work/ansi-$theme"
    fi
    for state in away table callout open; do
        png="$out/$state-$theme.png"
        rm -f "$png"
        set -- "$state" "$png" "width=$width" ${note:+"note=$note"} ${height:+"height=$height"}
        [ "$theme" = light ] && set -- "$@" light
        [ -n "$ansi" ] && set -- "$@" "$ansi"
        if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 timeout 60 "$qml" -I imports markdown.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
            echo "FAIL ${png##*/}" >&2
            cat "$log" >&2
            failed=1
        fi
    done
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
