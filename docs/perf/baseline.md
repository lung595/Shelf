# Perf baseline

Numbers before the perf work, taken with [`scripts/dev/perf-measure.sh`](../../scripts/dev/perf-measure.sh) on the committed HEAD of the dev checkout, `d3678d0` (release: 2.0.0), on 2026-12-04. The script copies the tree with `git archive HEAD` and runs it offscreen; the live shell is not touched.

```sh
sh scripts/dev/perf-measure.sh ~/.config/dms/plugins/shelf      # before
sh scripts/dev/perf-measure.sh ~/.cache/shelf-work/perf          # after (commit first: HEAD is measured)
```

Machine: Intel Core Ultra X9 388H (16 threads), Arc B390, Fedora 45, Qt 6.11.2, `qml-qt6` offscreen on the OpenGL RHI. Each phase settles 5 s, then 20 s are sampled.

## Results

Two runs, back to back:

| Phase | CPU % (one core) | Wake-ups/s | Spawns in 20 s | Frames/s | Frame ms mean / p95 | Note |
| --- | --- | --- | --- | --- | --- | --- |
| hidden (daemon, no face) | 0.3 | 19 | 0 | 0 | - | |
| shown (face idle) | 5.3 | 448 | 0 | 62.8 | 0.0 / 0 | |
| video (720p30 H.264 playing) | 10.1 | 682 | 0 | 72.8 | 0.2 / 1 | VA-API: no; decoder "libopenh264", no HW decoder found |
| open (build to first frame) | | | | | cold 146 ms, warm median 52 ms (n=5) | |
| hidden (daemon, no face) | 0.3 | 20 | 0 | 0 | - | |
| shown (face idle) | 5.8 | 446 | 0 | 62.7 | 0.0 / 0 | |
| video (720p30 H.264 playing) | 11.6 | 681 | 0 | 72.5 | 0.3 / 1 | VA-API: no; decoder "libopenh264", no HW decoder found |
| open (build to first frame) | | | | | cold 144 ms, warm median 49 ms (n=5) | |

## What the columns mean

- **CPU %**: user + system ticks of the whole `qml-qt6` process from `/proc/<pid>/stat`, over the window, as a share of one core.
- **Wake-ups/s**: voluntary and involuntary context switches of every thread (`/proc/<pid>/task/*/status`). Neither `strace` nor `perf` is installed here, so this stands in for timer ticks.
- **Spawns**: every program the daemon would start, counted in the window. The scratch copy's `Process` stand-in and `FakePlaces.qml`'s two runners print a marker; nothing is started for real. All 11 spawns of the daemon happen at start-up, before the window.
- **Frames/s, frame ms**: `QSG_RENDER_TIMING=1`'s "frame rendered in N ms" lines of the render thread inside the window. Offscreen, these are the CPU side of sync, render and swap: there is no GPU time and no vsync.
- **Open**: the face created on the daemon to the window's next `frameSwapped`, five times; the first one also compiles the QML.

## Findings

- **The idle face redraws at about 60 frames/s.** With the animations off (the stub Theme's `still`), the same 8 s give 61 frames instead of about 500, so a looping animation runs while the face sits idle. That is the CPU and wake-ups of the *shown* row.
- **No hardware video decode.** Qt Multimedia's FFmpeg backend links libva, but no Intel VA-API driver (`iHD_drv_video.so`, intel-media-driver) is installed, so it falls back to `libopenh264` on the CPU. This holds outside the offscreen platform too; the video row's CPU is software decode.
- **Hidden is quiet**: 0.3 % and no spawns once started.
