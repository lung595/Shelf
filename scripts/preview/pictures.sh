#!/bin/sh
# Draws the made-up pictures of the previews: those Live Text is tried on (ocr-pictures.sh: a
# desktop, a photographed page, a poster with a QR code), and the places' (FakePlaces.qml names them): six
# "screenshots" and a wallpaper, each a sky over a sea as an SVG, its hue turned a little per
# picture. Qt reads a picture by what it holds, so each keeps the name a real one would have.
#   sh scripts/preview/pictures.sh DIR    (DIR is the made-up home; face.qml takes it as pics=DIR)
set -eu
home=${1:?usage: pictures.sh DIR}
mkdir -p "$home/Pictures/Screenshots" "$home/Downloads"
# The pictures Live Text is tried on (ocr-pictures.sh), where ffmpeg is there to draw them
if command -v ffmpeg >/dev/null 2>&1; then
    sh "$(dirname "$0")/ocr-pictures.sh" "$home/ocr"
fi
# QtSvg reads rgb() colours, not hsl(): awk turns each hue into one
rgb() {
    awk -v h="$1" -v s="$2" -v l="$3" 'function f(n,  k, a, m) { k = (n + h / 30) % 12; a = s * (l < 0.5 ? l : 1 - l); m = k - 3 < 9 - k ? k - 3 : 9 - k; m = m < 1 ? m : 1; m = m > -1 ? m : -1; return int((l - a * m) * 255 + 0.5) }
        BEGIN { h = h % 360; printf "rgb(%d,%d,%d)", f(0), f(8), f(4) }'
}
sky() {
    printf "%s" "<svg xmlns='http://www.w3.org/2000/svg' width='320' height='200'><defs><linearGradient id='s' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='$(rgb $((205 + $1 * 31)) 0.7 0.6)'/><stop offset='1' stop-color='$(rgb $((28 + $1 * 13)) 0.85 0.7)'/></linearGradient></defs><rect width='320' height='200' fill='url(#s)'/><circle cx='$((230 - $1 * 23))' cy='116' r='24' fill='$(rgb 47 1 0.92)'/><rect y='130' width='320' height='70' fill='$(rgb $((210 + $1 * 9)) 0.5 0.36)'/></svg>" >"$2"
}
for i in 0 1 2 3 4 5; do
    sky "$i" "$home/Pictures/Screenshots/Capture du 2026-12-01 $((18 - i))-0$((2 + i))-11.png"
done
sky 3 "$home/Downloads/fond-écran.jpg"
# The wallpaper as large as a real one (1920 x 1200), so the wide preview fits it, not its own pixels
sed -i "s/width='320' height='200'>/width='1920' height='1200' viewBox='0 0 320 200'>/" "$home/Downloads/fond-écran.jpg"
# A made-up album for the folder columns (face.qml's states "columns..."): eight tracks, a
# cover, a booklet and the words, a hidden file that is never listed; beside it an empty folder
album="$home/Musique/Nuit Blanche (2024)"
mkdir -p "$album" "$home/Musique/Lives"
for t in "01 - Aube" "02 - Les quais" "03 - Néons" "04 - Dernier métro" "05 - Insomnie" "06 - Toits" "07 - Petit matin" "08 - Minuit"; do
    : >"$album/$t.flac"
done
sky 4 "$album/cover.jpg"
sed -i "s/width='320' height='200'>/width='1200' height='1200' viewBox='60 0 200 200'>/" "$album/cover.jpg"
: >"$album/livret.pdf"
printf '%s\n' "Aube" "" "La ville dort encore un peu," "les quais comptent leurs bateaux." >"$album/paroles.txt"
: >"$album/.directory"
printf '%s\n' "# Écoutes" "" "- Nuit Blanche, en entier" >"$home/Musique/notes.md"
# A PDF page as pdftoppm draws one at 96 dpi (an A4 sheet, 794 x 1123): a title and lines of text
{
    printf "%s" "<svg xmlns='http://www.w3.org/2000/svg' width='794' height='1123'><rect width='794' height='1123' fill='#ffffff'/><rect x='80' y='90' width='360' height='34' rx='4' fill='#1d2a44'/><rect x='560' y='90' width='154' height='60' rx='6' fill='#d8e2f4'/>"
    y=200
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28; do
        printf "%s" "<rect x='80' y='$y' width='$((634 - (i * 37) % 180))' height='12' rx='3' fill='#9aa3b2'/>"
        y=$((y + 30))
        [ $((i % 7)) -eq 0 ] && y=$((y + 24))
    done
    printf "%s" "</svg>"
} >"$home/page.svg"
