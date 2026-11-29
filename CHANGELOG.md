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
- **Your clipboard history in the Clipboard tab.** Rows come from DMS's own history, a page at a time, with search. <kbd>Enter</kbd> or a click pastes, <kbd>Shift</kbd> copies only, <kbd>Delete</kbd> removes and <kbd>Ctrl</kbd>+<kbd>S</kbd> pins. Each row says its kind and age.
- **Text actions on a clipboard row**: change case, trim, sort lines, URL and Base64 encode or decode, format or minify JSON, convert a colour to RGB, HSL or HEX, remove link trackers, turn a timestamp into a date. The result is pasted as a new entry; the history entry is never changed. A copied command opens in your terminal, and asks first when it looks risky.
- **Files on the Shelf tab.** A click selects a row and holds the preview on it; a double-click or <kbd>Enter</kbd> opens the file in its default app, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> shows it in its folder, <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it as a file (a link or a text as text). <kbd>F2</kbd> renames the file in its own folder and never over another file; <kbd>Esc</kbd> keeps the old name and leaves the Island open. A folder or an archive shows its entries in the preview (500 at most, with the total), all of them with their sizes after <kbd>Space</kbd>; a double-click opens a folder's entry. Dropped folders are told apart from files once the shelf's store is wired.
- **English and French**, following DMS's language (`translations/fr.json`).
- `dms ipc call shelf status`: a line of JSON with the Islands found, the ones left alone, whether the panel is open and on which tab. Counts and states only, never clipboard content.
- **Groundwork, built and tested but not wired to the panel yet**: reading DMS's clipboard history (at most two pictures read at a time); a memory-only secret store with deadlines, which deletes a secret from DMS's history only when it arrived after Shelf loaded and is not pinned; the shelf's own store in `~/.cache/dms-shelf/`; a watch that catches password-manager copies; the runner for actions and tool installs; detection of an entry's kind, of secrets, of link trackers and of risky commands; the command lines of every planned action; readers for the progress of ffmpeg, 7z, Ghostscript, pdftoppm, rclone and the checksum helper (`scripts/hash.py`, three hashes in one read).

### Security

- Before taking an Island's clipboard view, Shelf checks every DMS internal it needs; an Island that lacks one keeps DMS's own view.
- If Shelf's panel fails to appear within 1.5 s, DMS's own view comes back with a toast, so the clipboard never stays dead.
- On a plugin reload, DMS's original view is always the one given back, never a previous Shelf panel; Islands that went away are forgotten.
- The 1.5 s check also covers <kbd>Mod</kbd>+<kbd>V</kbd>, and waits once more before giving up, so a slow first build is not taken for a failure.
- With made-up rows on (`mock on`), the panel shows only made-up rows, so a check picture never holds your data.
- A system drag starts after the row's own handler has returned.
- A dragged row no longer crashes the shell when the Island closes mid-drag: the drag belongs to the plugin, not to the row.
- The *Pasted* toast no longer shows the row's text: toasts can reach the journal.

### Changed

- Looping motions (the preview's glow, the tile icon, the sheen) stop when the panel is hidden and when DMS's animations are off, so an idle Shelf redraws nothing.

### Known

- A pane button applies only its first choice; the other choices wait for the overflow menu.
- Dragging a clipboard row out carries only its preview text.
