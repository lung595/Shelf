#!/bin/sh
# Makes the fixtures tests/ocr.test.js reads, again: tesseract's real TSV for the made-up
# pictures scripts/preview/ocr-pictures.sh draws (desk, doc, qr, ui), read as run/Ocr.qml reads
# a picture (core/Ocr.js argv). Needs ffmpeg, tesseract with its French and English packs, and
# gjs for the QR code. A tesseract of another version reads a little differently: the tests
# then say which of their figures moved.
# qr.xml is not made here: zbarimg was not installed where the fixtures were recorded, so it is
# written by hand in the format zbarimg 0.23 documents for --xml (one <symbol> per code, its
# <polygon points> and its <data> as CDATA), for the code qr.png holds, where it is drawn.
# window.png is not made here either: it is the window ui.png shows, a render of this plugin's
# own face with its made-up rows, kept so that the pictures need no Qt:
#   sh scripts/preview/face.sh DIR --sizes 860x860 --states listing --themes dark --motion on
#   sh tests/fixtures/ocr/make.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
pics=$(mktemp -d)
trap 'rm -rf "$pics"' EXIT
sh "$here/../../../scripts/preview/ocr-pictures.sh" "$pics"
for name in desk doc qr ui; do
    tesseract "$pics/$name.png" stdout -l fra+eng tsv >"$here/$name.tsv" 2>/dev/null
done
# ui.png's letters are small: run/Ocr.qml reads it once more, three times larger (core/Ocr.js
# enlarge and enlargeArgv, whose line this is)
ffmpeg -nostdin -y -v error -i "$pics/ui.png" -frames:v 1 -vf "scale=iw*3:ih*3:flags=lanczos" "$pics/ui-big.png"
tesseract "$pics/ui-big.png" stdout -l fra+eng tsv >"$here/ui-big.tsv" 2>/dev/null
