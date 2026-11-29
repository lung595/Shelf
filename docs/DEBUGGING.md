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
| `open` | Whether the Island is open on Shelf |
| `tab` | `shelf` or `clipboard` |
| `faceLive` | Whether a face exists right now (only while open) |
| `faceSize`, `dropSize` | Width and height of the face and of the drop target, or `null` |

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
| The Clipboard tab is empty | Expected on `dev`: the history is not wired yet | `dms ipc call shelf mock on` to check the face with made-up rows |

## Reporting

Open a [bug report](https://github.com/lung595/Shelf/issues/new?template=bug.yml) with:

- the output of `dms ipc call shelf status`;
- your DMS version (`dms version`);
- what you did and what you expected, in a sentence or two.

No clipboard content, no secret, no file path, no core dump.
