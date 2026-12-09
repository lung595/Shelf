#!/bin/sh
# Runs the QML tests (tests/qml/*.test.qml) offscreen, without Quickshell or DMS:
# scripts/preview/imports stands in for them. Needs Qt 6 (qml6, qml-qt6 or qml).
# Any line a test prints that is not a print() line (a warning, a TypeError) fails the run.
# Run from anywhere: sh tests/qml/run.sh [name]   (a name keeps only the tests whose file name contains it)
# Copied from orbitBluetooth/tests/qml/run.sh (same author), without its device stand-ins
# and its PySide6 fallback.
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$(dirname "$here")")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The work folder mirrors the plugin root, the tests beside its files
cp -r "$root"/*.qml "$work"/
for d in core ui store run settings window scripts; do [ -d "$root/$d" ] && cp -r "$root/$d" "$work"/; done
cp "$here"/*.qml "$work"/
export QT_QPA_PLATFORM=offscreen
# Print to the terminal, not to journald, including print() lines
export QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES='qml.debug=true;js.debug=true;qt.multimedia*=false'
# Qt's player opens VA-API, whose libva prints "libva info:" lines on a machine with a driver:
# keep only its errors
export LIBVA_MESSAGING_LEVEL=1
# Fedora keeps Qt 6's tools out of PATH
for tool in qml6 qml-qt6 qml /usr/lib64/qt6/bin/qml; do
    command -v "$tool" >/dev/null 2>&1 || continue
    out="$work/out.txt"
    for test in "$work"/*"${1:-}"*.test.qml; do
        status=0
        # places.test.qml alone takes 4 to 9 minutes offscreen, more on a busy machine
        timeout 900 "$tool" -I "$root/scripts/preview/imports" "$test" >"$out" 2>&1 || status=$?
        cat "$out"
        [ "$status" -eq 0 ] || exit "$status"
        # Any engine line fails the test too: print() lines start with "qml:", everything
        # else is the engine speaking. Let through only a picture of a made-up file: the tests'
        # pretend disk under /d/, and the PDF page peek.test.qml's fake pdftoppm never drew
        # (Qt names the Image QQuickImage once QtQuick.Controls is loaded, as ui/Editor.qml does).
        # A row removed while its picture loads speaks as the pane's Loader (clippaste.test.qml).
        # Qt's player (ui/peek/Player.qml) says which video drivers it found: none is the test's.
        if grep -v '^qml: ' "$out" | grep -vE 'QML (QQuickImage|Image|Loader \(parent or ancestor of QQuickImage\)): Cannot open: file://(/d/|.*/dms-shelf/preview/.*\.png$)|^Failed to open VDPAU backend' | grep -q .; then
            echo "FAIL ${test##*/}: QML warnings (listed in the output above)" >&2
            exit 1
        fi
    done
    exit 0
done
echo "no Qt 6 qml tool found" >&2
exit 1
