#!/bin/sh
# Renders the USB card of the Island offscreen (qml-qt6, no shell, no Island) through usb.qml,
# and the new file's card (its new-… states), with motion off too for one of them:
# one picture per state, theme and language, named <state>-<theme>-<lang>.png. A QML warning
# fails the run.
#   sh scripts/preview/usb.sh OUTDIR
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: usb.sh OUTDIR}
mkdir -p -m 700 "$out"
out=$(cd "$out" && pwd)
log=$(mktemp)
# The made-up picture a new screenshot's card shows in its badge
pics=$(mktemp -d)
trap 'rm -rf "$log" "$pics"' EXIT
sh "$here/pictures.sh" "$pics"
failed=0
shoot() {
    png=$1
    shift
    rm -f "$png"
    # On the GPU, as the shell draws: the software renderer rounds no picture (the badge of a
    # screenshot's card, imports/Quickshell/Widgets/ClippingRectangle.qml)
    if ! (cd "$here" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl timeout 60 qml-qt6 -I imports usb.qml -- "$@") >"$log" 2>&1 || [ ! -s "$png" ] || [ -s "$log" ]; then
        echo "FAIL ${png##*/}" >&2
        cat "$log" >&2
        failed=1
    fi
}
for theme in dark light; do
    for lang in en fr; do
        for state in ask trusted unsupported mounted mounted-rw long entering turning new-long new-short new-image new-pdf new-shelved new-pressed new-trashed new-menu new-rename new-rename-error new-entering new-verylong new-menu-image new-menu-image-ocr new-trash-failed new-rename-exists; do
            png="$out/$state-$theme-$lang.png"
            set -- "$state" "$png" "pics=$pics"
            [ "$theme" = light ] && set -- "$@" light
            [ "$lang" = fr ] && set -- "$@" fr
            shoot "$png" "$@"
        done
    done
done
# Motion off: the pressed button does not widen, the notice has no draining ground
for state in new-pressed new-trashed; do
    shoot "$out/$state-still.png" "$state" "$out/$state-still.png" still
done
[ "$failed" -eq 0 ] && echo "pictures in $out"
exit "$failed"
