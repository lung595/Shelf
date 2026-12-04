#!/bin/sh
# Renders the face offscreen (qml-qt6, no shell, no Island) with the daemon's made-up
# rows, through face.qml and the stand-ins of imports/. One picture per size, theme,
# motion and state, named <state>-<W>x<H>-<theme>-<motion>.png. Every lot's gate runs it.
#   sh scripts/preview/face.sh OUTDIR [--sizes 650x550,...] [--states shelf-rest,...]
#                                     [--themes dark,light] [--motion on,off]
# SHELF_LANG=fr pictures the plugin's French (translations/fr.json).
# SHELF_ICONS=DIR pictures the systems' logos from that folder of SVGs (an icon theme's
# scalable/apps); without it an ISO keeps its glyph, as with a theme that has no logo.
# The translation card: --states translate,translate-loading,translate-partial,translate-swapped,
# translate-chosen,translate-banner,translate-engine,translate-installing,translate-model,
# translate-failed,translate-dismissed,translate-wide,translate-wide-whole,translate-file,clip-chips (made-up
# texts, translate.py played by a stand-in).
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
# The made-up home of the places, with its pictures (pictures.sh)
pics=$(mktemp -d)
trap 'rm -rf "$log" "$pics"' EXIT
sh "$here/pictures.sh" "$pics"
# The made-up album of the music card, only when one of its states is pictured (ffmpeg makes it)
case $states in *music*) sh "$here/music.sh" "$pics" ;; esac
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
                [ "${SHELF_LANG:-}" = fr ] && set -- "$@" fr
                set -- "$@" "pics=$pics"
                # A folder of SVGs (an icon theme's scalable/apps) the systems' logos are found in
                [ -n "${SHELF_ICONS:-}" ] && set -- "$@" "icons=$SHELF_ICONS"
                # On the GPU, as demo.sh: the software renderer draws no MultiEffect, so the wide
                # preview's frosted glass (ui/Glass.qml, ui/Ambient.qml) would picture as bare veils
                if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl QT_FORCE_STDERR_LOGGING=1 timeout 60 qml-qt6 -I imports face.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ]; then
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
