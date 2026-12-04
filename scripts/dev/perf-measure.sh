#!/bin/sh
# Before/after numbers for the perf work, offscreen (qml-qt6, no shell, no Island): the committed
# HEAD of a plugin tree is copied to a scratch folder and run there through perf.qml, on the
# stand-ins of scripts/preview/imports and FakePlaces.qml's made-up rows, as face.sh does. The
# live shell and the tree itself are never touched. Prints markdown table rows.
#   sh scripts/dev/perf-measure.sh TREE
# WARM=5 (seconds left to settle before sampling) and WINDOW=20 (seconds sampled) per phase.
# What it cannot see: GPU time (offscreen reports the render thread's CPU side only), timer
# ticks (no strace or perf here: context switches of every thread stand in for wake-ups).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tree=$(cd "${1:?usage: perf-measure.sh TREE}" && pwd)
warm=${WARM:-5}
window=${WINDOW:-20}
hz=$(getconf CLK_TCK)
# Under the home, not /tmp: pictures.sh's gjs may be a flatpak that sees the home only
work=$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/shelf-perf.XXXXXX")
trap 'rm -rf "$work"' EXIT
git -C "$tree" archive HEAD | tar -x -C "$work"
mkdir -p "$work/scripts/dev"
cp "$here/perf.qml" "$work/scripts/dev/"
# Every program the daemon would start says so: the Process stand-in and FakePlaces' two runners
stub="$work/scripts/preview/imports/Quickshell/Io/Process.qml"
fake="$work/scripts/preview/FakePlaces.qml"
sed -i 's/^\(    property bool running: false\)$/\1\n    onRunningChanged: running \&\& console.warn("PERF spawn")/' "$stub"
sed -i 's/^\(    function \(spawn(argv, on)\|files(argv, done)\) {\)$/\1\n        console.warn("PERF spawn");/' "$fake"
spawns=yes
[ "$(grep -c 'PERF spawn' "$stub" "$fake" | awk -F: '{ n += $2 } END { print n }')" -eq 3 ] || spawns=no
(cd "$work" && sh scripts/preview/pictures.sh "$work/pics") >/dev/null
# A small clip without sound (nothing reaches the speakers): x264 when this ffmpeg has it, as demo.sh
codec="-c:v libx264 -preset veryfast"
ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libx264 || codec="-c:v libopenh264"
ffmpeg -loglevel error -f lavfi -i testsrc=size=1280x720:rate=30 -t 10 $codec -pix_fmt yuv420p -an "$work/clip.mp4"
# The same in VP9: FFmpeg has a native VP9 decoder, so VA-API can take it even where H.264 is libopenh264 only
ffmpeg -loglevel error -f lavfi -i testsrc=size=1280x720:rate=30 -t 10 -c:v libvpx-vp9 -deadline realtime -cpu-used 8 \
    -pix_fmt yuv420p -an "$work/clip.webm"

# Total CPU ticks of the process, and its context switches over every thread
ticks() { sed 's/.*) //' "/proc/$1/stat" | awk '{ print $12 + $13 }'; }
switches() { cat /proc/"$1"/task/*/status 2>/dev/null | awk '/ctxt_switches/ { n += $2 } END { print n }'; }
now() { date +%s.%N; }

# run PHASE ARGS...: starts perf.qml, samples from WARM to WARM+WINDOW, then stops it.
# Leaves cpu, wake, from, to and log for the caller.
run() {
    log="$work/$1.log"
    shift
    t0=$(now)
    (cd "$work/scripts/dev" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi \
        QSG_RHI_BACKEND=opengl QT_FORCE_STDERR_LOGGING=1 QSG_RENDER_TIMING=1 \
        QT_MESSAGE_PATTERN='%{time process}|%{message}' QT_LOGGING_RULES='qt.multimedia.playbackengine.codec=true' \
        exec qml-qt6 -I ../preview/imports perf.qml -- "$@" "pics=$work/pics") >"$log" 2>&1 &
    pid=$!
    sleep "$warm"
    a=$(ticks "$pid")
    wa=$(switches "$pid")
    from=$(echo "$(now) - $t0" | bc)
    sleep "$window"
    b=$(ticks "$pid")
    wb=$(switches "$pid")
    to=$(echo "$(now) - $t0" | bc)
    # Its video driver, while it still runs: a libva driver mapped means VA-API decodes
    vaapi=no
    grep -q '_drv_video\.so' "/proc/$pid/maps" && vaapi=yes
    kill "$pid"
    wait "$pid" 2>/dev/null || true
    cpu=$(awk -v d="$((b - a))" -v hz="$hz" -v s="$(echo "$to - $from" | bc)" 'BEGIN { printf "%.1f", d * 100 / hz / s }')
    wake=$(echo "scale=0; ($wb - $wa) / ($to - $from)" | bc)
}

# Lines of the log stamped inside the sampled window
inside() { awk -F'|' -v f="$from" -v t="$to" '$1 + 0 >= f && $1 + 0 <= t { print $2 }' "$log"; }

# frames/s and "mean / p95" of the render loop's "frame rendered in N ms"
frames() {
    inside | sed -n 's/.*frame rendered in \([0-9]*\)ms.*/\1/p' | sort -n | awk -v s="$(echo "$to - $from" | bc)" '
        { v[NR] = $1; sum += $1 }
        END { if (NR == 0) { print "0 | -"; exit } i = int(NR * 0.95); if (i < 1) i = 1
              printf "%.1f | %.1f / %d\n", NR / s, sum / NR, v[i] }'
}

count() {
    [ "$spawns" = yes ] || { echo n/a; return; }
    inside | grep -c 'PERF spawn' || true
}

echo "| Phase | CPU % (one core) | Wake-ups/s | Spawns in ${window} s | Frames/s | Frame ms mean / p95 | Note |"
echo "| --- | --- | --- | --- | --- | --- | --- |"
run hidden hidden
echo "| hidden (daemon, no face) | $cpu | $wake | $(count) | $(frames) | |"
run shown shown
echo "| shown (face idle) | $cpu | $wake | $(count) | $(frames) | |"
# The decoder QtMultimedia picked, and why no hardware one when it says
videonote() {
    note="VA-API: $vaapi; $(sed -n 's/.*found decoder \("[^"]*"\).*/decoder \1/p' "$log" | head -n 1)"
    grep -q 'No HW decoder found' "$log" && note="$note, no HW decoder found"
    grep -q 'PERF video-error' "$log" && note="$note; $(sed -n 's/.*PERF video-error //p' "$log" | head -n 1)"
    echo "$note"
}
run video video "$work/clip.mp4"
echo "| video (720p30 H.264 playing) | $cpu | $wake | $(count) | $(frames) | $(videonote) |"
run vp9 video "$work/clip.webm"
echo "| video (720p30 VP9 playing) | $cpu | $wake | $(count) | $(frames) | $(videonote) |"
# Time to open: the face built, to the next frame. The first build compiles the QML
log="$work/open.log"
(cd "$work/scripts/dev" && QML_XHR_ALLOW_FILE_READ=1 QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi \
    QSG_RHI_BACKEND=opengl QT_FORCE_STDERR_LOGGING=1 timeout 120 qml-qt6 -I ../preview/imports perf.qml -- open 6 "pics=$work/pics") >"$log" 2>&1 || true
sed -n 's/.*PERF open //p' "$log" | awk '
    NR == 1 { cold = $1; next } { v[++n] = $1 }
    END { if (cold == "") { print "| open | failed | | | | | |"; exit }
          asort(v); printf "| open (build to first frame) | | | | | cold %d ms, warm median %d ms (n=%d) | |\n", cold, v[int((n + 1) / 2)], n }'
