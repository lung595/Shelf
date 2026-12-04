#!/bin/sh
# The copy of files, for real, on this Wayland session: core/Clip.js builds the job,
# scripts/clip.py owns the selection, wl-paste reads every type back. Only the PRIMARY
# selection is used (saved first, put back at the end): the clipboard is never touched.
# Made-up files in a temporary folder. Needs python3, wl-paste and gjs (GJS names another one).
# Run from anywhere: sh tests/clip-e2e.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(dirname "$here")
# --no-documents-portal: the test must not need the portal's mount, which can be down
gjs=${GJS:-flatpak run --no-documents-portal --command=gjs --filesystem=home org.gnome.Platform//51}
clip="$root/scripts/clip.py"
work=$(mktemp -d)
fails=0
count=0

# The primary selection as it is now: its types, and each one's bytes
saved="$work/saved"
mkdir "$saved"
wl-paste --primary --list-types > "$saved/types" 2>/dev/null || : > "$saved/types"
n=0
while read -r type; do
    n=$((n + 1))
    timeout 5 wl-paste --primary --no-newline --type "$type" > "$saved/$n" 2>/dev/null
done < "$saved/types"

restore() {
    if [ -s "$saved/types" ]; then
        # Through the same helper, each type with its own bytes (text only: bytes that are
        # not UTF-8 are left out)
        python3 -I - "$saved" <<'PY' | python3 -I "$clip"
import json, sys
d = sys.argv[1]
offers = []
for i, t in enumerate(open(d + "/types").read().split("\n")[:-1]):
    try:
        offers.append({"types": [t], "text": open("%s/%d" % (d, i + 1), encoding="utf-8", newline="").read()})
    except (OSError, UnicodeDecodeError):
        pass
print(json.dumps({"primary": True, "offers": offers}))
PY
    else
        wl-copy --primary --clear 2>/dev/null
    fi
    rm -rf "$work"
}
trap restore EXIT

check() {
    count=$((count + 1))
    if [ "$2" = "$3" ]; then
        echo "ok   $1"
    else
        fails=$((fails + 1))
        echo "FAIL $1"
        echo "  got:  $2"
        echo "  want: $3"
    fi
}
# The copy: 0 once the helper has the primary selection
copy() {
    $gjs "$here/clip-job.js" --primary "$@" | python3 -I "$clip"
}
# The types offered, without the document portal's key (there only where the portal runs)
types() {
    wl-paste --primary --list-types | grep -v '^application/vnd.portal.filetransfer$' | tr '\n' ' '
}
get() {
    wl-paste --primary --no-newline --type "$1"
}
uri() {
    python3 -I -c 'import sys, urllib.parse; print("file://" + urllib.parse.quote(sys.argv[1]), end="")' "$1"
}
helpers() {
    pgrep -f "^python3 -I $clip\$" | wc -l
}
# One of Clip.js's functions on JSON arguments; run: the argv it gives, for real
call() {
    $gjs "$here/clip-job.js" --call "$1" "$2"
}
run() {
    call "$1" "$2" | python3 -I -c 'import json, subprocess, sys; sys.exit(subprocess.run(json.load(sys.stdin)).returncode)'
}
files="x-special/gnome-copied-files text/uri-list text/plain;charset=utf-8 text/plain UTF8_STRING STRING TEXT "

# Made-up files with awkward names: a PNG, its JPEG twin (needs GdkPixbuf), a stand-in video
dir="$work/dossier été #1 100%"
mkdir "$dir"
png="$dir/image née.png"
jpg="$dir/photo a b.jpg"
mp4="$dir/Desktop - 2026-12-04 13-06-16.mp4"
python3 -I - "$png" "$jpg" <<'PY'
import struct, sys, zlib
def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
rows = b"".join(b"\0" + b"".join(bytes((x * 4, y * 5, 128)) for x in range(64)) for y in range(48))
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 64, 48, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))
try:
    import gi
    gi.require_version("GdkPixbuf", "2.0")
    from gi.repository import GdkPixbuf
    GdkPixbuf.Pixbuf.new_from_file(sys.argv[1]).savev(sys.argv[2], "jpeg", [], [])
except Exception:
    pass
PY
printf '\000\000\000\030ftypisom\000\000\002\000isomiso2 made up video bytes' > "$mp4"

# --- a PNG ---
copy "$png"
check "a PNG: the helper takes the selection" "$?" "0"
check "a PNG offers the file list, the path and its picture, nothing else" "$(types)" "${files}image/png "
check "the file list is the real file, encoded" "$(get text/uri-list | tr -d '\r\n')" "$(uri "$png")"
check "a file manager's own list" "$(get x-special/gnome-copied-files)" "copy
$(uri "$png")"
check "a terminal gets the path, no newline after it" "$(get text/plain | od -c | tail -2 | head -1 | grep -c '\\n')$(get text/plain)" "0$png"
check "every text alias is the path" "$(get 'text/plain;charset=utf-8')$(get UTF8_STRING)$(get STRING)$(get TEXT)" "$png$png$png$png"
get image/png | cmp -s - "$png"
check "its picture is the file's own bytes" "$?" "0"
one=$(helpers)

# --- a video ---
copy "$mp4"
check "a video offers the file list and the path, and no picture type at all" "$(types)" "$files"
check "its URI is the real file, never the document portal's" "$(get text/uri-list | tr -d '\r\n' | grep -c '/run/user/')$(get text/uri-list | tr -d '\r\n')" "0$(uri "$mp4")"
check "its path for a terminal" "$(get text/plain)" "$mp4"
check "the PNG's helper left when the video took the selection: no helper more" "$(helpers)" "$one"

# --- a JPEG: its own bytes, and a PNG twin made on the first ask ---
if [ -s "$jpg" ]; then
    copy "$jpg"
    check "a JPEG offers itself and a PNG twin" "$(types)" "${files}image/jpeg image/png "
    get image/jpeg | cmp -s - "$jpg"
    check "the JPEG's own bytes" "$?" "0"
    check "the twin is a real PNG" "$(get image/png | head -c 8 | od -An -c | tr -d ' ')" "211PNG\\r\\n032\\n"
    check "asked twice, the twin is the same" "$(get image/png | cksum)" "$(get image/png | cksum)"
    # A phone's photo: 64x48 on disk, tagged "turn a quarter" (EXIF Orientation 6)
    turned="$dir/phone.jpg"
    python3 -I - "$jpg" "$turned" <<'PY'
import struct, sys
data = open(sys.argv[1], "rb").read()
exif = b"Exif\0\0II*\0" + struct.pack("<IHHHIHHI", 8, 1, 0x0112, 3, 1, 6, 0, 0)
open(sys.argv[2], "wb").write(data[:2] + b"\xff\xe1" + struct.pack(">H", len(exif) + 2) + exif + data[2:])
PY
    copy "$turned"
    get image/jpeg | cmp -s - "$turned"
    check "a turned JPEG: its own bytes, tag and all" "$?" "0"
    check "its PNG twin is turned as the tag says: 48 wide, 64 high" "$(get image/png | od -An -tu1 -j16 -N8 | tr -s ' ')" " 0 0 0 48 0 0 0 64"
else
    echo "skip the JPEG checks: no GdkPixbuf to make one"
fi

# --- an extension that lies ---
cp "$mp4" "$dir/not a picture.jpg"
copy "$dir/not a picture.jpg"
check "a video named .jpg: its first bytes decide, no picture type" "$(types)" "$files"

# --- a symlink, a file deleted after the copy ---
ln -s "$png" "$dir/lien.png"
copy "$dir/lien.png"
get image/png | cmp -s - "$png"
check "a symlink: the link's own path, the picture read through it" "$?$(get text/plain)" "0$dir/lien.png"
cp "$png" "$dir/gone soon.png"
copy "$dir/gone soon.png"
rm "$dir/gone soon.png"
get image/png | cmp -s - "$png"
check "deleted after the copy: the picture still pastes" "$?" "0"

# --- a name with a newline ---
nl="$dir/two
lines.txt"
echo "made up" > "$nl"
copy "$nl"
check "a newline in a name is %0A in the URI" "$(get text/uri-list | tr -d '\r\n' | grep -c '%0Alines.txt$')" "1"

# --- several files, a folder ---
copy "$png" "$mp4" "$dir"
check "several files: no picture type" "$(types)" "$files"
check "every URI, CRLF after each" "$(get text/uri-list | od -c | grep -c '\\r')$(get text/uri-list | tr -d '\r' | wc -l)" "33"
check "one path per line, no newline after the last" "$(get text/plain)" "$png
$mp4
$dir"

# --- Ctrl+V's own reads, on what Shelf just copied ---
copy "$png" "$mp4"
listed=$(run listArgv '[true]' | python3 -I -c 'import json, sys; print(json.dumps([sys.stdin.read()]))')
check "the types read back mean files" "$(call pick "$listed")" '{"kind":"files","type":"text/uri-list"}'
list=$(run readArgv '["text/uri-list", true]' | python3 -I -c 'import json, sys; print(json.dumps([sys.stdin.read()]))')
check "the list read back is the two real files" "$(call uris "$list")" "$(python3 -I -c 'import json, sys, urllib.parse; print(json.dumps(["file://" + urllib.parse.quote(p) for p in sys.argv[1:]], separators=(",", ":")))' "$png" "$mp4")"
copy "$png"
dest="$work/pasted.png"
run saveArgv "$(python3 -I -c 'import json, sys; print(json.dumps(["image/png", sys.argv[1], True]))' "$dest")"
check "a picture is saved straight to its file, private" "$?$(stat -c %a "$dest")$(cmp -s "$dest" "$png"; echo $?)" "06000"
run saveArgv "$(python3 -I -c 'import json, sys; print(json.dumps(["image/png", sys.argv[1], True]))' "$dest")" 2>/dev/null
check "never over a file that is there" "$?" "1"
run saveArgv "$(python3 -I -c 'import json, sys; print(json.dumps(["image/webp", sys.argv[1], True]))' "$work/none.webp")" 2>/dev/null
check "a type that is not offered fails" "$?" "1"

# --- nothing to copy ---
copy "$dir/never there.png"
check "a file that is not there: exit 5, the selection is left as it was" "$?$(get text/plain)" "5$png"

echo
[ "$fails" -eq 0 ] && echo "$count checks passed" || echo "$fails/$count failed"
[ "$fails" -eq 0 ]
