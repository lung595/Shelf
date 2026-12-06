# Debugging Shelf

How to see what Shelf is doing, get DMS's own clipboard back, and report a problem. Using Shelf is covered in the [user guide](GUIDE.md).

> [!WARNING]
> Never paste clipboard content, a secret or a file path into an issue. Everything below shows counts and states only, except where it says otherwise.

## Contents

- [The status](#the-status)
- [Is the plugin loaded?](#is-the-plugin-loaded)
- [Reading the journal yourself](#reading-the-journal-yourself)
- [After a crash](#after-a-crash)
- [Getting DMS's clipboard back](#getting-dmss-clipboard-back)
- [Cases](#cases)
- [Hardware video decode](#hardware-video-decode)
- [Developer commands](#developer-commands)
- [Reporting](#reporting)

## The status

```sh
dms ipc call shelf status
```

One line of JSON, never any clipboard content:

| Field | Meaning |
| --- | --- |
| `islands` | Islands whose clipboard view Shelf took |
| `incompatible` | Islands left alone because a DMS internal Shelf needs is missing |
| `gaveUp` | `true` when the face failed to appear in time and DMS's view was given back, until the next reload |
| `mock` | `true` when the rows are made up (`dms ipc call shelf mock on`) |
| `open` | Whether the Island or Shelf's own window is open on Shelf |
| `window` | Whether Shelf's own window is open |
| `tab` | `shelf` or `clipboard` |
| `faceLive` | Whether a face exists right now (only while open) |
| `faceSize`, `dropSize` | Width and height of the face and of the drop target, or `null` |
| `entries` | How many entries DMS's clipboard history holds, as its backend last said (a count only) |
| `private` | Whether private mode is on (nothing copied is kept) |
| `privateMinutes` | Minutes of private mode left, for the header's button |
| `rcd` | The `rclone rcd` Proton Drive asks go through: `off` (not started yet, or plain `rclone` only), `starting`, `up` |

A healthy Shelf, closed: `islands` 1 or more, `incompatible` 0, `gaveUp` false. If the command prints nothing useful, Shelf is not loaded: see the next section.

## Is the plugin loaded?

```sh
dms ipc call plugins status shelf
```

When it says Shelf is off or missing, enable it in **Settings → Plugins**, or check that the folder is `~/.config/dms/plugins/shelf` (the id is `shelf`, lower case).

## Reading the journal yourself

```sh
journalctl --user -b --since "-10 min" | grep -i shelf
```

Shelf writes no row content to the journal, but other programs may; read the lines before you share any. QML errors there name the file and line, for example `ui/Tiles.qml:42`. After an update of Shelf, run `dms restart` first: a plugin reload keeps old copies of the files under `core/`, `store/` and `ui/`.

## After a crash

If the whole shell went away and came back:

```sh
coredumpctl list --since "-1 h" | grep quickshell
```

> [!CAUTION]
> A core dump holds the shell's memory, which can include clipboard content and paths. Never attach one to an issue; share only the list line (time and signal) and the journal lines from just before.

## Getting DMS's clipboard back

```sh
dms ipc call plugins disable shelf
```

The Island's clipboard view is DMS's again at once, and a <kbd>Mod</kbd>+<kbd>V</kbd> bound as in the [README](../README.md#3-bind-the-keys) falls back to `dms ipc call clipboard toggle`. If the Island still shows something odd, run `dms restart`. Removing the folder `~/.config/dms/plugins/shelf` and running `dms restart` removes Shelf completely.

## Cases

| What you see | What it means | What to do |
| --- | --- | --- |
| Toast: *The shelf could not open: the clipboard is back to normal* | The face did not appear within 1.5 s; `gaveUp` is `true` | `dms restart`; if it comes back, report it with the status and the journal lines |
| `incompatible` above 0 | That Island lacks something Shelf needs, often after a DMS update | It keeps DMS's view; report it with your DMS version |
| `islands` 0 and `incompatible` 0 | No Island found: the Island is off, or your bar has none | Turn the Island on in DMS's settings |
| The Island shows DMS's clipboard after a Shelf update | The old daemon's files are still loaded | `dms restart` |
| <kbd>Mod</kbd>+<kbd>V</kbd> opens DMS's clipboard | The key still calls DMS | Bind it as in the README |
| The bar's clipboard button opens DMS's clipboard | Expected: only the Island hosts Shelf | Nothing |
| The Clipboard tab is empty | DMS's history is empty, or its clipboard backend is not answering (`entries` 0) | Copy something and open the tab again; `dms ipc call shelf mock on` checks the face with made-up rows |

## Hardware video decode

A video's preview plays through Qt Multimedia's FFmpeg backend, inside the shell. It decodes on the GPU with VA-API when the system allows it, and on the CPU otherwise, with nothing to set in Shelf. Two things decide it:

- **A VA-API driver.** Intel needs `iHD_drv_video.so` in `/usr/lib64/dri`. `vainfo` (package `libva-utils`) lists the profiles it decodes; without a driver it fails to initialise.
- **FFmpeg's own decoder for the codec.** VA-API works through FFmpeg's native decoders. Fedora's `ffmpeg-free` has none for H.264 (only `libopenh264`, on the CPU) and none for HEVC, so those two always decode on the CPU there. VP8, VP9 and AV1 have native decoders. `ffmpeg -hide_banner -decoders | grep -E ' (h264|hevc|vp9|av1) '` shows which are there.

On Fedora:

```sh
sudo dnf install libva-intel-media-driver                   # Fedora's driver: VP9 and AV1
sudo dnf install intel-media-driver                         # or RPM Fusion's (nonfree): every codec
sudo dnf swap ffmpeg-free ffmpeg --allowerasing             # RPM Fusion's FFmpeg: H.264 and HEVC
dms restart
```

To see the decoder a video gets, run the shell with `QT_FFMPEG_DEBUG=1` and `QT_LOGGING_RULES='qt.multimedia.playbackengine.codec=true'`, or measure offscreen with `sh scripts/dev/perf-measure.sh TREE`: its video rows say `VA-API: yes` once both are in place. Qt already tries VA-API among its defaults on Linux; `QT_FFMPEG_DECODING_HW_DEVICE_TYPES=vaapi` in the session's environment (for example a file in `~/.config/environment.d/`) only narrows the list to it, and Shelf cannot set it for the shell.

## Developer commands

The `shelf` target answers more than the commands in the README. These are for working on Shelf, not for daily use:

| Command | What it does |
| --- | --- |
| `mock on`, `mock off` | Made-up rows on both tabs, shown instead of yours |
| `reset` | Puts the made-up rows back as they were (mock mode only) |
| `demo` | Puts the made-up rows back, opens the Shelf tab and runs a made-up action on three rows (mock mode only) |
| `preview` | Shows or hides the current row's preview, as <kbd>Space</kbd> does |
| `show N` | Shows row N in the pane |
| `act` | Pretends the first shelf row was dropped on its first tile (mock mode only) |
| `fake KIND X Y` | Pretends a drag of that kind at x, y (pixels) in the panel; an empty kind ends it |
| `formatting STEP SHARE` | Shows the Island's format pill as a format would, with no drive touched: STEP is `unmount`, `erase`, `table`, `format`, `unlock` or `mount`, SHARE 0 to 100 or `""` for none (the whole line waves); `formatting off ""` ends it (mock mode only) |
| `grab NAME.png` | Saves a picture of the panel, never of the screen, and only of made-up rows, as `~/.cache/dms-shelf/grab-NAME.png`, and prints that path |
| `refresh` | Reloads the whole shell, DMS and every plugin, not only Shelf |

## Reporting

Open a [bug report](https://github.com/lung595/Shelf/issues/new?template=bug.yml) with:

- the output of `dms ipc call shelf status`;
- your DMS version (`dms version`);
- what you did and what you expected, in a sentence or two.

No clipboard content, no secret, no file path, no core dump.
