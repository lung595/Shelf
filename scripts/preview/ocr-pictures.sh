#!/bin/sh
# Draws the made-up pictures Live Text is tried on, with ffmpeg (drawtext): desk.png (a
# dark desktop: a blurred terminal behind, a light note window with a heading, a date, an
# address, an e-mail, a phone number and a link, a menu bar, a dock of icons), ui.png (a real
# app window over that desk on a large screen: tiles, a list of files and key caps in small
# letters, an icon before most labels), doc.png (a
# photographed page: a little turned, unevenly lit, a heading and two paragraphs) and qr.png
# (a poster: two lines and a QR code from the plugin's own encoder, core/Qr.js, when gjs is
# there), then kana.png (a Japanese note: a heading over two lines, no space between words),
# kana-vert.png (the same note written in columns, read from the right-hand one) and
# vie.png (a Vietnamese paragraph, every vowel with its marks), in the system's own fonts for
# those languages. Nothing in them is anyone's: the two notes are the first article of the
# Universal Declaration of Human Rights. The preview harness shows them (pictures.sh), and
# tests/fixtures/ocr/make.sh has tesseract read them for the tests' fixtures.
#   sh scripts/preview/ocr-pictures.sh DIR
set -eu
out=${1:?usage: ocr-pictures.sh DIR}
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$out"
font() { fc-match -f '%{file}' "$1"; }
sans=$(font sans)
mono=$(font monospace)
serif=$(font serif)
# One drawtext: FONT SIZE COLOUR X Y TEXT. The text goes through a file, so none of its
# characters is read as one of ffmpeg's own marks
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
n=0
t() {
    n=$(ls "$tmp" | wc -l)
    printf "%s" "$6" >"$tmp/$n.txt"
    printf "drawtext=expansion=none:fontfile='%s':fontsize=%s:fontcolor=%s:x=%s:y=%s:textfile='%s'," "$1" "$2" "$3" "$4" "$5" "$tmp/$n.txt"
}
run() { ffmpeg -hide_banner -loglevel error -y "$@"; }

# --- desk: what stands behind is blurred before the window is drawn over it
term=""
y=70
for line in "nakki@desk ~ \$ journalctl -b -p warning" "kernel: usb 3-2 device descriptor read error" "systemd: Started session 4 of user nakki" "pipewire: default sink changed to speakers" "NetworkManager: wlan0 link is up 866 Mbps" "nakki@desk ~ \$ git status --short" " M core/Ocr.js  M ui/LiveText.qml" "nakki@desk ~ \$ make test" "412 tests passed in 3.8 s" "nakki@desk ~ \$ ls ~/Pictures/Screenshots" "capture-01.png capture-02.png capture-03.png" "nakki@desk ~ \$ uptime" "14:32:07 up 6 days, 3:12, 2 users" "nakki@desk ~ \$ df -h /home" "/dev/nvme0n1p3 931G 412G 472G 47% /home"; do
    term="$term$(t "$mono" 17 0x8fd6a0 60 $y "$line")"
    y=$((y + 30))
done
dock=""
x=470
for c in 0xe5534b 0x3b82f6 0x22c55e 0xf59e0b 0xa855f7 0x14b8a6; do
    dock="${dock}drawbox=x=$x:y=732:w=44:h=44:color=$c:t=fill,drawbox=x=$((x + 12)):y=744:w=20:h=20:color=0xffffff@0.85:t=fill,drawbox=x=$((x + 17)):y=749:w=10:h=10:color=$c:t=fill,"
    x=$((x + 58))
done
run -f lavfi -i "color=c=0x14161b:s=1280x800" -frames:v 1 -vf "${term}gblur=sigma=1.1,drawbox=x=0:y=0:w=1280:h=30:color=0x0d0e12:t=fill,$(t "$sans" 14 0xc9ccd4 16 8 "Activities")$(t "$sans" 14 0xc9ccd4 596 8 "Thu 3 Dec  14:32")drawbox=x=1196:y=9:w=12:h=12:color=0xc9ccd4:t=fill,drawbox=x=1222:y=9:w=12:h=12:color=0xc9ccd4:t=fill,drawbox=x=1248:y=9:w=12:h=12:color=0xc9ccd4:t=fill,drawbox=x=440:y=120:w=700:h=520:color=0x000000@0.35:t=fill,drawbox=x=430:y=110:w=700:h=520:color=0xf6f4ef:t=fill,drawbox=x=430:y=110:w=700:h=40:color=0xe4e0d8:t=fill,$(t "$sans" 15 0x55514a 740 122 "Notes")drawbox=x=446:y=124:w=12:h=12:color=0xe5534b:t=fill,drawbox=x=468:y=124:w=12:h=12:color=0xf59e0b:t=fill,$(t "$sans" 40 0x1d1b18 470 180 "Team offsite")$(t "$sans" 21 0x33302b 470 262 "We meet on Thursday 3 December 2026 at 14:30 in the")$(t "$sans" 21 0x33302b 470 294 "Horizon room. Bring the budget draft and the hiring")$(t "$sans" 21 0x33302b 470 326 "plan, we will go through both before lunch.")$(t "$sans" 21 0x33302b 470 392 "Venue: 12 rue de la Paix, 75002 Paris")$(t "$sans" 21 0x33302b 470 424 "Contact: accueil@example.org or +33 1 23 45 67 89")$(t "$sans" 21 0x33302b 470 456 "Agenda: https://example.org/offsite")$(t "$sans" 15 0x8a857c 470 580 "Edited 2 minutes ago")drawbox=x=450:y=722:w=380:h=64:color=0x2a2d35:t=fill,${dock}null" "$out/desk.png"

# --- ui: a real window (the fixture window.png, a render of this plugin's own face with its
# made-up rows) on the desk drawn above, stretched to a large screen and out of focus. Its
# labels are 9 to 12 pixels tall: what tesseract reads badly at their own size
run -i "$out/desk.png" -i "$here/../../tests/fixtures/ocr/window.png" -frames:v 1 -filter_complex "[0:v]scale=1920:1200,gblur=sigma=2[d];[d][1:v]overlay=530:170" "$out/ui.png"

# --- doc: the page, then a small turn and a darker side as a phone's picture has
page=""
y=250
for line in "The reading room opens at nine every weekday and closes" "at six. Members may borrow up to eight books at a time," "for three weeks, and renew them twice unless another" "reader has asked for the same title."; do
    page="$page$(t "$serif" 25 0x24211d 130 $y "$line")"
    y=$((y + 40))
done
y=$((y + 34))
for line in "Returns left in the box outside are counted the next" "morning. Late returns cost twenty cents a day, and never" "more than the price of the book."; do
    page="$page$(t "$serif" 25 0x24211d 130 $y "$line")"
    y=$((y + 40))
done
run -f lavfi -i "color=c=0xf3eee2:s=900x700" -frames:v 1 -vf "$(t "$serif" 44 0x1c1915 130 130 "Library rules")${page}rotate=1.6*PI/180:c=0x6b5d4a:ow=960:oh=760,geq=r='r(X,Y)*(0.74+0.26*X/W)':g='g(X,Y)*(0.74+0.26*X/W)':b='b(X,Y)*(0.72+0.26*X/W)',gblur=sigma=0.5" "$out/doc.png"

# --- qr: the code is the plugin's own (core/Qr.js), drawn as a bitmap ffmpeg lays on the poster
code="$out/qr-code.pbm"
gjs=""
command -v gjs >/dev/null 2>&1 && gjs=gjs
[ -z "$gjs" ] && command -v flatpak >/dev/null 2>&1 && flatpak info org.gnome.Platform//51 >/dev/null 2>&1 && gjs="flatpak run --command=gjs --filesystem=home org.gnome.Platform//51"
if [ -n "$gjs" ]; then
    $gjs -c "imports.searchPath.unshift('$here/../../tests'); const { load } = imports.lib; const rows = load('Qr.js').encode('https://example.org/concert'); const q = 4, n = rows.length + 2 * q; let s = 'P1\n' + n + ' ' + n + '\n'; for (let y = 0; y < n; y++) { let l = ''; for (let x = 0; x < n; x++) l += (rows[y - q]?.[x - q] ? '1' : '0') + ' '; s += l + '\n'; } print(s);" >"$code"
    run -f lavfi -i "color=c=0x20335c:s=900x600" -i "$code" -frames:v 1 -filter_complex "[1:v]scale=260:260:flags=neighbor[q];[0:v]$(t "$sans" 54 0xffffff 70 110 "Summer concert")$(t "$sans" 28 0xc8d4f0 70 210 "Saturday 12 June 2027 at 20:00")$(t "$sans" 28 0xc8d4f0 70 256 "Tickets on example.org/concert")$(t "$sans" 20 0x93a3cc 70 500 "Scan the code to book a seat")null[p];[p][q]overlay=570:270" "$out/qr.png"
    rm -f "$code"
fi

# --- kana and vie: the scripts Live Text picks its languages for (core/Ocr.js pick)
cjk=$(font sans:lang=ja)
# A font of fixed weight: drawtext spaces a variable one's stacked marks apart from their letter
latin=$(font "Adwaita Sans:lang=vi")
run -f lavfi -i "color=c=0xfbf8f1:s=900x340" -frames:v 1 -vf "$(t "$cjk" 46 0x1d1b18 60 50 "人権宣言")$(t "$cjk" 30 0x2b2925 60 150 "すべての人間は、生まれながらにして自由であり、")$(t "$cjk" 30 0x2b2925 60 205 "かつ、尊厳と権利とについて平等である。")null" "$out/kana.png"
# In columns: one character a line, drawtext's lines spaced a little apart
column() { printf '%s' "$1" | LC_ALL=C.UTF-8 sed 's/./&\n/g' | head -c -1; }
run -f lavfi -i "color=c=0xfbf8f1:s=300x1100" -frames:v 1 -vf "$(t "$cjk" 36 0x1d1b18 220 30 "$(column "人権宣言")")$(t "$cjk" 28 0x2b2925 140 30 "$(column "すべての人間は、生まれながらにして自由であり、")")$(t "$cjk" 28 0x2b2925 70 30 "$(column "かつ、尊厳と権利とについて平等である。")")null" "$out/kana-vert.png"
viet=""
y=60
for line in "Tất cả mọi người sinh ra đều được tự do và bình đẳng" "về nhân phẩm và quyền lợi. Mọi con người đều được tạo hóa" "ban cho lý trí và lương tâm, và cần phải đối xử" "với nhau trong tình bằng hữu."; do
    viet="$viet$(t "$latin" 28 0x24211d 60 $y "$line")"
    y=$((y + 48))
done
run -f lavfi -i "color=c=0xf6f4ef:s=900x290" -frames:v 1 -vf "${viet}null" "$out/vie.png"
