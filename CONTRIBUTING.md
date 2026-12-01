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
> `dms ipc call plugins reload shelf` reloads only `ShelfDaemon.qml`. After a change to any file under `core/`, `run/`, `settings/`, `store/`, `ui/` or `window/`, run `dms restart`, or Quickshell keeps the old copy.

Useful while working (the dev-only commands are listed in [DEBUGGING.md](docs/DEBUGGING.md#developer-commands)):

```sh
dms ipc call shelf status        # JSON: Islands found, incompatible, gaveUp, mock, open, window, tab, face and drop sizes, entries, private mode
dms ipc call shelf mock on       # made-up rows in both tabs (default only on the offscreen platform)
dms ipc call shelf demo          # open on made-up rows
dms ipc call shelf fake image 300 200  # a drag of that kind at x, y (pixels) in the face; an empty kind ends it
dms ipc call shelf grab out.png  # screenshot of the face into ~/.cache/dms-shelf/grab-out.png, mock mode only
dms ipc call plugins disable shelf      # DMS's own clipboard view back
```

You need Dux Modular Shell 2.1.0 or newer with the Island, `gjs` for the unit tests and `qml-qt6` for the QML tests and previews.

## Architecture

Shelf is a composite plugin with a single daemon. The daemon holds every bit of state; the face in the Island is thrown away and rebuilt on every open.

| Component | File | Role |
| --- | --- | --- |
| Daemon | `ShelfDaemon.qml` | IPC target `shelf`; finds every Island, checks the DMS internals it needs, swaps the Island's clipboard view for Shelf's face and gives the original back on disable, reload or failure (1.5 s watchdog); owns the tab, the rows, the drag carrier and the drop target |
| Face | `ui/ShelfFace.qml` | The panel: header, list, pane, tiles, keys; reads and writes only the daemon |
| Header | `ui/Head.qml` | Tab pill, search that unfolds, **+** |
| Row | `ui/Row.qml` | One row of the list, drawn as one surface with the pane |
| Pane | `ui/Pane.qml` | The current row's actions, preview and figures |
| Preview | `ui/Preview.qml` | Picture, page, terminal, link card, code, swatch, shape |
| Zoom | `ui/Zoomable.qml` | The zooming stage of a picture and of a PDF page, with the Live Text overlay |
| Tiles | `ui/Tiles.qml` | The four tiles while dragging, and the second row of choices |
| Places | `ui/Places.qml`, `ui/Crumbs.qml`, `ui/PlacePane.qml`, `ui/Loading.qml` | The row of places under the header, and a place browsed in the face: its breadcrumb, its pane, its first listing. A mockup on made-up files for now |
| Motion | `ui/Motion.qml` | Spatial, effect and tint motions from DMS's expressive theme tokens |
| Kinds and secrets | `core/Detect.js` | Kind of an entry, secret shapes (Luhn, mod 97), mask, link trackers, risky commands |
| Catalogue | `core/Catalogue.js` | Every action as an argv array, its tool and Fedora packages, results under new names in the output folder |
| Progress | `core/Parse.js` | Progress readers for ffmpeg, 7z, Ghostscript, pdftoppm, rclone and `scripts/hash.py` |
| Feed | `core/Feed.js` | Paging of DMS's history, at most two pictures read at a time |
| Vault | `core/Vault.js` | Which secrets may be deleted from DMS's history (newer than the load, not pinned) |
| Actions | `core/Actions.js` | The kinds of items, their icons, and each kind's tiles and quick actions |
| Places rules | `core/Places.js` | The tiles and what each says, their widths in a narrow row, the breadcrumb and its fold, the order of a folder's rows, "Keep both" names, what a row's state allows |
| Hover | `core/Hover.js` | The tab that joins a row to the pane: the pull of a moving pointer, the spring of its edges, the cap on its stretch |
| Drag | `core/Drag.js` | The data of an outgoing drag: `text/uri-list` (CRLF), `x-special/gnome-copied-files`, the document portal key |
| Clipboard feed | `store/ClipFeed.qml` | Reads DMS's history through its backend, page by page |
| Secrets | `store/Secrets.qml` | Memory-only secret store with deadlines and one timer |
| Shelf store | `store/ShelfStore.qml` | The shelf's items, their private copies in `~/.cache/dms-shelf/`, the state file |
| Places source | `store/PlacesMock.qml` | **Mockup**: the made-up files and pretend transfers behind the places; the real source (folders, rclone, udisks, KDE Connect) will keep its interface and replace it |
| Password managers | `store/Watch.qml` | Holds a copy marked `x-kde-passwordManagerHint` as a secret |
| Runners | `run/*.qml` | Processes the daemon starts: tools and installs, jobs, files, Live Text, cloud, Flash to USB |
| Settings | `ShelfSettings.qml`, `settings/` | The settings page: search, categories, one page each |
| Own window | `window/` | Shelf's panel and drop strip where no Island can host the face |
| Checksum helper | `scripts/hash.py` | SHA-256, SHA-1 and MD5 in one read, with progress |

## Project layout

```
shelf/
├── plugin.json
├── ShelfDaemon.qml
├── ShelfSettings.qml
├── core/            pure JavaScript, no QML import, tested with gjs
├── store/           QML stores the daemon owns
├── run/             the processes the daemon starts (tools, jobs, files, OCR, cloud, flash)
├── settings/        the settings page's parts (ShelfSettings.qml is its root)
├── window/          Shelf's own window, where no Island can host the face
├── ui/              the face and its parts
├── scripts/
│   ├── hash.py, flash.py, portal.py, cache.sh
│   └── preview/     offscreen renders (face.sh, face.qml, stub imports)
├── tests/
│   ├── *.test.js    unit tests (gjs), with lib.js
│   └── qml/         QML tests (qml-qt6 offscreen), with Tally.qml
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

Each render is written as `<state>-<W>x<H>-<theme>-<motion>.png` in `OUTDIR`, created 0700. Any engine warning fails the run. Look at every size and both themes after a change to the face.

## House rules

- **Theme tokens only.** Colours, radii, spacing, fonts and durations come from DMS's `Theme`; no hard-coded colour or duration.
- **No infinite animation.** A looping motion runs only while the face is shown and moving (`face.moving`), and never with DMS's animations off.
- **Argv, not shell strings.** Every program is started with an argument array from `core/Catalogue.js`. A file name never goes through a shell, and a relative one is passed as `./name` so it cannot read as an option.
- **Privacy.** The text of a row never goes into a log, a toast, the state file or the settings. `dms ipc call shelf status` holds counts and states only. Secrets live in memory only.
- **Files are deleted only inside the cache.** Shelf deletes or overwrites files only under `~/.cache/dms-shelf/`; results always get a new name there. Never touch the user's original.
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
