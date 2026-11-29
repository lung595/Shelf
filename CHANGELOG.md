# Changelog

All notable changes to Shelf are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

Nothing is released yet. This is what the `dev` branch holds today (version 0.0.1).

### Added

- **Shelf in the Island.** While Shelf is enabled, the Island's clipboard view is Shelf's panel, with two tabs: Shelf and Clipboard. `dms ipc call shelf toggle shelf` and `toggle clipboard` open a tab, switch to it when the other one is shown, and close the Island when it is already shown; `open` never closes. Disabling Shelf gives DMS's own view back.
- **Drop on the shelf.** Files, links and text dropped on the Island, or picked with **+** (DMS's file picker), go on top of the Shelf tab. They are kept in memory for the session only: no copy, nothing written to disk.
- **Tiles while you drag.** Something dragged over the Island shows four tiles for its kind (its three handiest actions, then Cloud); resting 550 ms on a tile opens its choices in a second row. The actions themselves do not run yet.
- **Drag a row out.** A shelf row can be dragged into another app: file links are encoded so names with `#`, `?` or `%` arrive whole, file managers get the list they paste from, and Flatpak apps get the file through the document portal.
- **The look of the mockup**: the current row and its preview drawn as one surface in the item's colour, previews (picture, page, terminal, link card, code, swatch, morphing shape), figures and key hints, and Material 3 Expressive motion from DMS's theme.
- **English and French**, following DMS's language (`translations/fr.json`).
- `dms ipc call shelf status`: a line of JSON with the Islands found, the ones left alone, whether the panel is open and on which tab. Counts and states only, never clipboard content.
- **Groundwork, built and tested but not wired to the panel yet**: reading DMS's clipboard history (at most two pictures read at a time); a memory-only secret store with deadlines, which deletes a secret from DMS's history only when it arrived after Shelf loaded and is not pinned; detection of an entry's kind, of secrets, of link trackers and of risky commands; the command lines of every planned action; readers for the progress of ffmpeg, 7z, Ghostscript, pdftoppm, rclone and the checksum helper (`scripts/hash.py`, three hashes in one read).

### Security

- Before taking an Island's clipboard view, Shelf checks every DMS internal it needs; an Island that lacks one keeps DMS's own view.
- If Shelf's panel fails to appear within 1.5 s, DMS's own view comes back with a toast, so the clipboard never stays dead.
- On a plugin reload, DMS's original view is always the one given back, never a previous Shelf panel; Islands that went away are forgotten.
- A dragged row no longer crashes the shell when the Island closes mid-drag: the drag belongs to the plugin, not to the row.
- The *Pasted* toast no longer shows the row's text: toasts can reach the journal.

### Changed

- Looping motions (the preview's glow, the tile icon, the sheen) stop when the panel is hidden and when DMS's animations are off, so an idle Shelf redraws nothing.

### Known

- The Clipboard tab is empty on `dev` until the clipboard history is wired (`dms ipc call shelf mock on` fills both tabs with made-up rows for checks).
- Click and <kbd>Enter</kbd> on a row only close the Island for now; they do not paste yet.
