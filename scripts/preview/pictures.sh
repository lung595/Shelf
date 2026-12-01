#!/bin/sh
# Draws the made-up pictures of the places' previews (FakePlaces.qml names them): six
# "screenshots" and a wallpaper, each a sky over a sea as an SVG, its hue turned a little per
# picture. Qt reads a picture by what it holds, so each keeps the name a real one would have.
#   sh scripts/preview/pictures.sh DIR    (DIR is the made-up home; face.qml takes it as pics=DIR)
set -eu
home=${1:?usage: pictures.sh DIR}
mkdir -p "$home/Pictures/Screenshots" "$home/Downloads"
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
