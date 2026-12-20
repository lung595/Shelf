# Contributing to Shelf

Notes for anyone working on the code. To use Shelf, read the [README](README.md) and the [user guide](docs/GUIDE.md) instead.

## Contents

- [Development setup](#development-setup)
- [Architecture](#architecture)
- [Project layout](#project-layout)
- [Tests](#tests)
- [Offscreen previews](#offscreen-previews)
- [House rules](#house-rules)
- [Conventions](#conventions)
- [Releasing a version](#releasing-a-version)

## Development setup

```sh
git clone https://github.com/lung595/Shelf ~/.config/dms/plugins/shelf
git -C ~/.config/dms/plugins/shelf checkout dev
```

Then **Settings → Plugins → *Scan for plugins***, and turn **Shelf** on.

> [!IMPORTANT]
> `dms ipc call plugins reload shelf` reloads only `ShelfDaemon.qml`. After a change to `Ipc.qml` or any file under `core/`, `run/`, `settings/`, `store/`, `ui/` or `window/`, run `dms restart`, or Quickshell keeps the old copy.

Useful while working (the dev-only commands are listed in [DEBUGGING.md](docs/DEBUGGING.md#developer-commands)):

```sh
dms ipc call shelf status        # JSON: Islands found, incompatible, gaveUp, mock, open, window, tab, face and drop sizes, entries, private mode, rclone rcd state
dms ipc call shelf mock on       # made-up rows in both tabs (default only on the offscreen platform)
dms ipc call shelf demo          # open on made-up rows
dms ipc call shelf fake image 300 200  # a drag of that kind at x, y (pixels) in the face; an empty kind ends it
dms ipc call shelf grab out.png  # screenshot of the face into ~/.cache/dms-shelf/grab-out.png, mock mode only
dms ipc call shelf protonCheck   # a real Proton round trip (256 KB to shelf-test/, back, compared, deleted); ask again until SHELF_OK or SHELF_FAILED
dms ipc call plugins disable shelf      # DMS's own clipboard view back
```

You need Dux Modular Shell 2.2.1 or newer with the Island, `gjs` for the unit tests and `qml-qt6` for the QML tests and previews. DMS 2.2 runs on dux-qt-runtime, a fork of Quickshell with the same QML API. When you read DMS's own files, read the tree `dms` runs (`ps` shows `dms qs -p <tree>`), not an older copy left in `/usr/share/quickshell/dms`.

## Architecture

Shelf is a composite plugin with a single daemon. The daemon holds every bit of state; the face in the Island is thrown away and rebuilt on every open.

| Component | File | Role |
| --- | --- | --- |
| Daemon | `ShelfDaemon.qml`, `Ipc.qml` | IPC target `shelf` (its commands in `Ipc.qml`); finds every Island, checks the DMS internals it needs, swaps the Island's clipboard view for Shelf's face and gives the original back on disable, reload or failure (1.5 s watchdog); owns the tab, the rows, the drag carrier and the drop target |
| Face | `ui/ShelfFace.qml`, `ui/Fillet.qml` | The panel: header, list, pane, tiles, keys; reads and writes only the daemon. The surface the current row and the pane share is drawn in pieces the motion only moves, its two inner corners in `ui/Fillet.qml` |
| Header | `ui/Head.qml` | Tab pill, search that unfolds, **+** |
| Row | `ui/Row.qml`, `ui/Sheen.qml` | One row of the list, drawn as one surface with the pane; the light that crosses what was copied |
| Pane | `ui/Pane.qml` | The current row's actions, preview and figures; seen wide (Space), the preview fills it between two floating bars, the foot's in `ui/WideBar.qml`, both on the dark glass of `ui/Glass.qml`, over the frosted margin of `ui/Ambient.qml`; a PDF page fills the stage's width and scrolls (`Zoomable.fill`), and the face asks its host to grow (`wantWidth`, `wantHeight`: `window/ShelfWindow.qml` follows, the Island cannot) |
| Preview | `ui/Preview.qml`, `core/Shape.js` | Picture, page, terminal, link card, contact card, code, swatch, shape |
| Zoom | `ui/Zoomable.qml` | The zooming stage of a picture and of a PDF page, with the Live Text overlay |
| Tiles | `ui/Tiles.qml` | The four tiles while dragging, and the second row of choices |
| Places | `ui/Places.qml`, `ui/Crumbs.qml`, `ui/PlacePane.qml`, `ui/Loading.qml`, `ui/Stow.qml`, `ui/Shelved.qml`, `core/Arc.js` | The row of places under the header, and a place browsed in the face: its breadcrumb, its pane, its first listing; the bar of a file that waits for its folder on the drive; a file kept on the shelf from there, its icon flying to the Shelf pill (`ShelfFace.shelved`), and the check of what is on the shelf already (`daemon.shelfPaths`) |
| USB card | `ui/UsbCard.qml` | A drive just plugged, in the Island's own sheet: its name, make, size and state, *Mount read-only*, *Trust and mount*, *Ignore*, then *Open* and *Eject*, and *Format…* for a drive on USB. The daemon (`showUsb`) lends it the power menu's slot and gives the slot back. `sh scripts/preview/usb.sh OUTDIR` pictures it |
| Format | `ui/FormatSheet.qml`, `ui/FormatCard.qml`, `run/Format.qml`, `core/Format.js`, `scripts/format.py` | *Format…* on the places' USB drive: its sheet (a DModal of its own), the runner, the rules (which drive may be formatted, the formats, a name as each keeps it, UDisks' options) and the script that asks UDisks2 over D-Bus, its job on stdin. The daemon's `formatAsk` opens the sheet, `formatConfirm` asks before anything runs; while it runs, the Island shows it as a live activity (`run/Activity.qml`), whose click opens the sheet (`dms ipc call shelf formatShown`). With the sheet closed, the drive's tile and the card inside the drive show the step |
| System logos | `ui/OsLogo.qml`, `ui/OsBadge.qml`, `run/Os.qml`, `core/Os.js` | The logo of the system an ISO holds (its row, the pane, Flash to USB…) and of the running one (Format…): the image's label and telling files read without a mount, an id as os-release writes one, the icon theme's logo turned into a one-colour mark on a canvas. Nothing is bundled; without a logo the glyph stays |
| Places rules | `core/Places.js`, `core/Path.js` | The tiles and what each says, their widths in a narrow row, the breadcrumb and its fold, the order of a folder's rows, what a row's state allows; a path typed in the search (the folder it names, the entries that match, Tab's completion), browsed as the place `folder` |
| Places commands | `core/Drive.js` | Every command of the places as an argument array, and each answer read back: `find`, `recently-used.xbel`, `rclone lsjson`, `about` and `copyto`, `lsblk`, `udisksctl`, `kdeconnect-cli`; the drive's asks for `rclone rc` (`listAsk`, `aboutAsk`...) |
| rclone rcd | `run/Rclone.qml` | One `rclone rcd` the daemon starts on the first Proton call, on a unix socket under `$XDG_RUNTIME_DIR/dms-shelf/` (mode 700, a password in memory, no `--rc-no-auth`), ended with the daemon; `PlaceStore.rclone()` sends lists, about, delete, move and mkdir through it, and plain rclone when it is not up; `job()` runs the drive's transfers there (`PlaceStore.transfer()`, `Cloud.qml`'s sends to that remote), polled each second, plain rclone again if rcd goes |
| Places source | `store/PlaceStore.qml` | What the tiles say, the folder being browsed, downloads from the drive into the cache's `drive/`, drops copied or sent; listings in memory only. `scripts/preview/FakePlaces.qml` plays its programs for the tests and the previews |
| Password managers | `store/Watch.qml` | Holds a copy marked `x-kde-passwordManagerHint` as a secret |
| Runners | `run/*.qml` | Processes the daemon starts: tools and installs, jobs, files, Live Text, cloud, Flash to USB, Format |
| Settings | `ShelfSettings.qml`, `settings/` | The settings page: search, categories, one page each |
| Own window | `window/` | Shelf's panel and drop strip where no Island can host the face |
| Checksum helper | `scripts/hash.py` | SHA-256, SHA-1 and MD5 in one read, with progress |

## Project layout

```
shelf/
├── plugin.json
├── ShelfDaemon.qml
├── Ipc.qml          the daemon's commands, dms ipc call shelf …
├── ShelfSettings.qml
├── core/            pure JavaScript, no QML import, tested with gjs
├── store/           QML stores the daemon owns
├── run/             the processes the daemon starts (tools, jobs, files, OCR, cloud, flash, format)
├── settings/        the settings page's parts (ShelfSettings.qml is its root)
├── window/          Shelf's own window, where no Island can host the face
├── ui/              the face and its parts
├── scripts/
│   ├── hash.py, flash.py, format.py, portal.py, cache.sh
│   └── preview/     offscreen renders (face.sh, face.qml, stub imports)
├── tests/
│   ├── *.test.js    unit tests (gjs), with lib.js
│   └── qml/         QML tests (qml-qt6 offscreen), with Tally.qml
├── i18n/            Strings.qml: the strings read through a variable, written out for extraction (never loaded)
└── translations/
    └── fr.json
```

## Tests

```sh
sh tests/run.sh        # unit tests of core/ with gjs
sh tests/qml/run.sh    # QML tests: face, Island, stores, motion
```

Both must pass before a commit. `tests/qml/run.sh` copies the plugin to a temporary folder and runs it offscreen against stub imports; any line the engine prints (a warning, a TypeError) fails the run, so fix warnings, do not silence them. The only lines let through are a picture of a made-up file: the tests' pretend disk under `/d/`, and a PDF page a faked `pdftoppm` never drew. A new pure function goes in `core/` with its test in `tests/`; a new piece of QML gets a QML test when it has logic.

## Offscreen previews

```sh
sh scripts/preview/face.sh OUTDIR --sizes 650x550 --states shelf-rest,drag --themes dark --motion off
```

| Option | Values | Default |
| --- | --- | --- |
| `--sizes` | `WxH`, comma separated | `500x480,650x550,720x720,860x860` (DMS's four clipboard sizes) |
| `--states` | `shelf-rest`, `clip-rest`, `drag`, `choices`, `running`, and every state listed at the top of `scripts/preview/face.qml` (the places: `places-all`, `proton-folder`, `proton-cold`…) | the nine of `face.sh` |
| `--themes` | `dark`, `light` | both |
| `--motion` | `on`, `off` | both |

`sh scripts/preview/markdown.sh OUTDIR [WIDTH] [NOTE.md] [HEIGHT]` pictures the pane's editor in Markdown's live preview on `scripts/preview/mock/note.md` (or a note of your own), every element it draws, in both themes: away from the cursor, the cursor in the table, in a callout, a folded callout opened. The look is decided in two places: `Edit.sizes` and `Edit.html` (`core/Edit.js`) for what rich text draws, the decorations at the end of `ui/Editor.qml` for what it cannot (cards, chips, pills, dots, boxes, the header's tint), from `Edit.decor`.

The previews have no icon theme, so an ISO shows its glyph. `SHELF_ICONS=DIR` (a folder of SVGs, such as an icon theme's `scalable/apps`) shows the systems' logos; `sh scripts/preview/format.sh OUTDIR` pictures Format…'s sheet the same way.

Each render is written as `<state>-<W>x<H>-<theme>-<motion>.png` in `OUTDIR`, created 0700. Any engine warning fails the run. Look at every size and both themes after a change to the face.

## House rules

- **Theme tokens only.** Colours, radii, spacing, fonts and durations come from DMS's `Theme`; no hard-coded colour or duration.
- **No infinite animation.** A looping motion runs only while the face is shown and moving (`face.moving`), and never with DMS's animations off.
- **Argv, not shell strings.** Every program is started with an argument array from `core/Catalogue.js`. A file name never goes through a shell, and a relative one is passed as `./name` so it cannot read as an option.
- **Privacy.** The text of a row never goes into a log, a toast, the state file or the settings. `dms ipc call shelf status` holds counts and states only. Secrets live in memory only.
- **Files are deleted only inside the cache.** Shelf deletes or overwrites files only under `~/.cache/dms-shelf/`; results always get a new name there. Never touch the user's original, except in the pane's editor (`ui/Editor.qml`), where the user edits it on purpose: FileView's atomic write, only when the text changed.
- **Drag only on the daemon's carrier.** `Drag.*` properties live on the daemon's `carrier` item, never on a row or the face: the face can be destroyed mid-drag.
- **Island safety.** Every DMS internal the daemon touches is checked before use; when one is missing, the Island keeps DMS's own view. Do not remove the watchdog or the safe give-back.
- **Strings** go through `I18n.trFor("shelf", ...)`, with the French in `translations/fr.json`; `tests/i18n.test.js` checks that every key is there.

## Conventions

- Commits follow [Conventional Commits](https://www.conventionalcommits.org/): `feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`.
- Work happens on `dev`; `main` holds releases.
- Every user-facing change gets a line under `## Unreleased` in [CHANGELOG.md](CHANGELOG.md), written for users.
- User-facing names: Dux Modular Shell (DMS), the Island, the Bar.

## Releasing a version

1. Bump `version` in `plugin.json`.
2. In [CHANGELOG.md](CHANGELOG.md), move `Unreleased` under the new version with today's date.
3. Refresh the screenshots with `sh scripts/preview/face.sh`.
4. Run `sh tests/run.sh` and `sh tests/qml/run.sh`.
5. Commit, merge into `main`, then tag: `git tag v<version> && git push --tags`.
