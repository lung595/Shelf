#!/bin/sh
# Makes the fixtures tests/ocr.test.js reads, again: tesseract's real TSV for the made-up
# pictures scripts/preview/ocr-pictures.sh draws (desk, doc, qr, ui, kana, kana-vert, vie), read as
# run/Ocr.qml reads a picture (core/Ocr.js argv). Needs ffmpeg, tesseract with its French and
# English packs, and gjs for the QR code. A tesseract of another version reads a little
# differently: the tests then say which of their figures moved.
# kana, kana-vert and vie need the jpn, jpn_vert and vie packs too; without them they are left as they
# are. They were recorded with tessdata_fast's (github.com/tesseract-ocr/tessdata_fast) beside
# Fedora's eng and fra, through TESSDATA_PREFIX. kana-latin and vie-latin are the same
# pictures read by a tesseract that has neither, as Live Text reads them before it knows.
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
# A Japanese note in the languages Live Text picks for Japanese (core/Ocr.js pick: jpn and
# jpn_vert alone), the same note in columns read as a page, then as one block of vertical text
# (core/Ocr.js upright, argv's psm 5), a Vietnamese one in English, French and Vietnamese
if tesseract --list-langs 2>/dev/null | grep -qx jpn_vert && tesseract --list-langs 2>/dev/null | grep -qx vie; then
    tesseract "$pics/kana.png" stdout -l jpn+jpn_vert tsv >"$here/kana.tsv" 2>/dev/null
    tesseract "$pics/kana-vert.png" stdout -l jpn+jpn_vert tsv >"$here/kana-vert.tsv" 2>/dev/null
    tesseract "$pics/kana-vert.png" stdout -l jpn+jpn_vert --psm 5 tsv >"$here/kana-vert-up.tsv" 2>/dev/null
    tesseract "$pics/vie.png" stdout -l eng+fra+vie tsv >"$here/vie.tsv" 2>/dev/null
fi
for name in kana vie; do
    tesseract "$pics/$name.png" stdout -l eng+fra tsv >"$here/$name-latin.tsv" 2>/dev/null
done
