#!/bin/sh
# Films the new file's card of the Island offscreen (usb.qml's frames mode, a made-up file and
# disk): the card lands, a button is pressed, the bin moves the file to the Trash, Undo brings
# it back, its name is typed anew. OUTDIR/newcard.mp4 (and newcard-light.mp4), 30 fps.
#   sh scripts/preview/newcard.sh OUTDIR
# SHELF_LANG=fr films the plugin's French. SCALE=2 (default) films at twice the size.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: newcard.sh OUTDIR}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0
# x264 as demo.sh where ffmpeg has it; Fedora's own ffmpeg only has OpenH264
codec="-c:v libx264 -preset slow -crf 20"
ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libx264 || codec="-c:v libopenh264 -b:v 3M"
for theme in dark light; do
    name=newcard
    [ "$theme" = light ] && name=newcard-light
    frames="$work/$name"
    mkdir "$frames"
    set -- new-clip "$frames" frames
    [ "$theme" = light ] && set -- "$@" light
    [ "${SHELF_LANG:-}" = fr ] && set -- "$@" fr
    # One frame of the animation clock per render, whatever the grab costs (see usb.qml)
    if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 QT_SCALE_FACTOR=${SCALE:-2} \
        QSG_RENDER_LOOP=basic QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl QSG_FIXED_ANIMATION_STEP=1 \
        timeout 600 qml-qt6 -I imports usb.qml -- "$@") >"$work/log" 2>&1 || [ -s "$work/log" ]; then
        echo "FAIL $name" >&2
        cat "$work/log" >&2
        failed=1
        continue
    fi
    # shellcheck disable=SC2086
    ffmpeg -loglevel error -y -framerate 30 -i "$frames/%04d.png" $codec \
        -pix_fmt yuv420p -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -movflags +faststart "$out/$name.mp4"
    echo "$out/$name.mp4"
done
exit "$failed"
