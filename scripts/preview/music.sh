#!/bin/sh
# Makes the made-up album of the music card's pictures, films and real runs:
# DIR/Music/Made Up Album/ with four short FLACs (a sine with a tremolo, so the loudness
# moves), their tags, a cover drawn by ffmpeg and attached to the first three, a .lrc with
# line stamps beside the first, one with word stamps beside the second; the third has a cover
# and no lyrics, the fourth neither. Beside each song, what the real programs say of it, for
# face.qml's stand-ins: <song>.probe.json (ffprobe) and <song>.env.txt (the loudness, ffmpeg).
#   sh scripts/preview/music.sh DIR    (DIR is the made-up home; face.qml takes it as pics=DIR)
set -eu
home=${1:?usage: music.sh DIR}
album="$home/Music/Made Up Album"
mkdir -p "$album"
ff() { ffmpeg -v error -nostdin -y "$@"; }
# A dusk: navy to orange to cream, a pale sun, a dark sea. The stand-in ColorQuantizer names
# the same three colours for a file called …-cover.png
ff -f lavfi -i "gradients=s=600x600:c0=0x10243f:c1=0xff8a3d:c2=0xf6e2c4:nb_colors=3:x0=300:y0=0:x1=300:y1=560" -frames:v 1 \
    -vf "format=gbrp,geq=r='if(lt(hypot(X-390,Y-300),70),246,r(X,Y))':g='if(lt(hypot(X-390,Y-300),70),226,g(X,Y))':b='if(lt(hypot(X-390,Y-300),70),196,b(X,Y))',drawbox=y=400:w=600:h=200:color=0x10243f@0.9:t=fill,format=rgb24" \
    "$album/album-cover.png"
song() {
    # number, title, note in Hz, tremolo in Hz, with a cover (1) or not (0)
    file="$album/0$1 - $2.flac"
    set -- "$1" "$2" "$3" "$4" "$5" "$file"
    if [ "$5" = 1 ]; then
        ff -f lavfi -i "sine=frequency=$3:duration=20" -i "$album/album-cover.png" -map 0:a -map 1:v -af "tremolo=f=$4:d=0.9,volume=0.5" \
            -c:a flac -c:v png -disposition:v attached_pic \
            -metadata title="$2" -metadata artist="The Stand-Ins" -metadata album="Made Up Album" -metadata date=2026 \
            -metadata track="$1/4" -metadata disc=1 -metadata genre=Ambient -metadata REPLAYGAIN_TRACK_GAIN="-6.50 dB" "$6"
    else
        ff -f lavfi -i "sine=frequency=$3:duration=20" -af "tremolo=f=$4:d=0.9,volume=0.5" -c:a flac \
            -metadata title="$2" -metadata artist="The Stand-Ins" -metadata album="Made Up Album" -metadata date=2026 \
            -metadata track="$1/4" -metadata disc=1 -metadata genre=Ambient "$6"
    fi
    ffprobe -v error -print_format json -show_format -show_streams -- "$6" >"$6.probe.json"
    ffmpeg -v error -nostdin -i "$6" -vn \
        -af "aformat=sample_rates=8000:channel_layouts=mono,asetnsamples=800,astats=metadata=1:reset=1,ametadata=print:key=lavfi.astats.Overall.RMS_level:file=-" -f null - >"$6.env.txt"
}
song 1 "First Light" 220 1.5 1
song 2 "Second Wind" 277 2 1
song 3 "Third Shore" 330 1 1
song 4 "Fourth Wall" 392 2.5 0
# The studio's two pictures of the first song, as the card's own ffmpeg draws them
ff -i "$album/01 - First Light.flac" -filter_complex "showwavespic=s=1600x320:split_channels=1:scale=sqrt:colors=d0bcff|d0bcff" -frames:v 1 "$album/studio-wave.png"
ff -i "$album/01 - First Light.flac" -filter_complex "showspectrumpic=s=1600x256:legend=0:mode=combined:color=magma:scale=log:fscale=log" -frames:v 1 "$album/studio-spectrum.png"
cat >"$album/01 - First Light.lrc" <<'LRC'
[ar:The Stand-Ins]
[ti:First Light]
[00:01.00]The harbour sleeps beneath the paling sky
[00:04.50]A single lamp is burning on the pier
[00:08.00]And every wave that folds itself away
[00:11.50]Returns a little brighter than before
[00:15.00]First light, first light
[00:17.50]Carry me over
LRC
cat >"$album/02 - Second Wind.lrc" <<'LRC'
[00:01.00]<00:01.00>Run <00:01.60>a <00:01.90>little <00:02.50>further <00:03.30>than <00:03.70>the <00:04.00>road
[00:05.00]<00:05.00>Breathe <00:05.80>in <00:06.20>the <00:06.50>morning <00:07.40>air
[00:09.00]<00:09.00>Second <00:09.80>wind, <00:10.60>second <00:11.40>wind
[00:13.00]<00:13.00>Nothing <00:13.90>left <00:14.40>to <00:14.70>carry <00:15.50>now
LRC
