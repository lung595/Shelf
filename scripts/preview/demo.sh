#!/bin/sh
# Films the face offscreen for demos: each clip of Clips.qml (face.qml's frames mode, the
# daemon's made-up rows, never the real clipboard) becomes OUTDIR/<clip>.mp4, 30 fps.
#   sh scripts/preview/demo.sh OUTDIR [clip,...] [light]
# SHELF_LANG=fr films the plugin's French (translations/fr.json).
# Default: every clip, dark theme. A clip named <clip>-light films <clip> in the light theme. SCALE=2 (default) films at twice the size, like a HiDPI screen.
# The installed DMS's real wavy ring and Material shapes replace the flat stand-ins when found
# (DMS_QML, default /usr/share/quickshell/dms): they are what moves on screen.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: demo.sh OUTDIR [clip,...] [light]}
clips=${2:-drop,drop-light,running,tabs,ocr,empty,flash,compare,send,card,here,paste,hold,hold-clip,places,places-light,places-keys,proton-cold,places-drop,proton-changed,fs-ressort,fs-drop,fs-search,fs-cold,format,translate,columns,keep,keep-path,keep-columns}
theme=${3:-dark}
size=${SIZE:-650x550}
dms=${DMS_QML:-/usr/share/quickshell/dms}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -r "$here/imports" "$work/imports"
# The stub Theme's wallpaper sits beside its imports
cp -r "$here/mock" "$work/mock"
# The made-up home of the places, with its pictures
sh "$here/pictures.sh" "$work/home"
# The made-up album of the music card, only when one of its clips is filmed (ffmpeg makes it)
case $clips in *music*) sh "$here/music.sh" "$work/home" ;; esac
w="$dms/DCommon/Widgets"
if [ -f "$w/DCircularWavyProgress.qml" ] && [ -f "$dms/Widgets/MorphShape.qml" ]; then
    cp "$w/DCircularWavyProgress.qml" "$w/DMaterialShape.qml" "$w/MaterialShapes.js" "$w/MaterialShapeData.js" "$w/DLogoShape.js" "$work/imports/qs/DCommon/Widgets/"
    cp "$dms/Widgets/MorphShape.qml" "$work/imports/qs/Widgets/"
    mkdir -p "$work/imports/qs/DCommon/Shaders/qsb"
    cp "$dms/DCommon/Shaders/qsb/circular_wavy_progress.frag.qsb" "$work/imports/qs/DCommon/Shaders/qsb/"
    # They read DMS's Style: imports/qs/DCommon/Common holds its stand-in
    # The music card's wavy bar, as DMS draws it
    if [ -f "$w/M3WaveProgress.qml" ] && [ -f "$dms/DCommon/Shaders/qsb/wave_progress.frag.qsb" ]; then
        cp "$w/M3WaveProgress.qml" "$work/imports/qs/DCommon/Widgets/"
        cp "$dms/DCommon/Shaders/qsb/wave_progress.frag.qsb" "$work/imports/qs/DCommon/Shaders/qsb/"
    fi
else
    echo "no DMS widgets in $dms: flat stand-ins" >&2
fi
# x264 when this ffmpeg has it; Fedora's ffmpeg-free has OpenH264 only
codec="-c:v libx264 -preset slow -crf 20"
ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libx264 || codec="-c:v libopenh264 -b:v 6M"
failed=0
for clip in $(echo "$clips" | tr ',' ' '); do
    frames="$work/$clip"
    mkdir "$frames"
    # SIZE=500x480 films another of the Island's sizes
    set -- "${size%x*}" "${size#*x}" "${clip%-light}" "$frames" frames
    { [ "$theme" = light ] || [ "$clip" != "${clip%-light}" ]; } && set -- "$@" light
    [ "${SHELF_LANG:-}" = fr ] && set -- "$@" fr
    set -- "$@" "pics=$work/home"
    # One frame of the animation clock per render, whatever the grab costs (see face.qml)
    if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 QT_SCALE_FACTOR=${SCALE:-2} \
        QSG_RENDER_LOOP=basic QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl QSG_FIXED_ANIMATION_STEP=1 \
        timeout 600 qml-qt6 -I "$work/imports" face.qml -- "$@") >"$work/log" 2>&1; then
        echo "FAIL $clip" >&2
        cat "$work/log" >&2
        failed=1
        continue
    fi
    # Rendered, but the engine spoke: a warning is a bug to fix
    if [ -s "$work/log" ]; then
        echo "WARN $clip" >&2
        cat "$work/log" >&2
        failed=1
    fi
    ffmpeg -loglevel error -y -framerate 30 -i "$frames/%04d.png" $codec \
        -pix_fmt yuv420p -vf "scale=trunc(iw/2)*2:trunc(ih/2)*2" -movflags +faststart "$out/$clip.mp4"
    rm -rf "$frames"
    echo "$out/$clip.mp4"
done
exit "$failed"
