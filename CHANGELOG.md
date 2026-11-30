# Changelog

All notable changes to Shelf are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

Nothing is released yet. This is what the `dev` branch holds today (version 0.0.1).

### Added

- **Shelf in the Island.** While Shelf is enabled, the Island's clipboard view is Shelf's panel, with two tabs: Shelf and Clipboard. `dms ipc call shelf toggle shelf` and `toggle clipboard` open a tab, switch to it when the other one is shown, and close the Island when it is already shown; `open` never closes. Disabling Shelf gives DMS's own view back.
- **Drop on the shelf.** Files, folders, links and text dropped on the Island, or picked with **+** (DMS's file picker), go on top of the Shelf tab, newest first. Shelf points at your original file; text, picture data and files under `/tmp` or `/run` are copied into `~/.cache/dms-shelf/` (folder 0700, files 0600). An item stays 24 hours and the shelf empties when the session ends; a pinned item stays until you remove it. The plugin's state file keeps the names and places of the items, never their content.
- **Tiles while you drag.** Something dragged over the Island shows four tiles for its kind (its three handiest actions, then Cloud); resting 550 ms on a tile opens its choices in a second row.
- **File actions run for real.** Dropping on a tile, or a pane button on a shelf item, runs the action with the choice you used last (remembered across reloads), else the one set in Settings; the tile shows which. The row shows its progress, a result file lands on top of the shelf, and a printed result (OCR text, a listing, a hash) is copied. Your original is never changed. A checksum is compared with a hash you copied: *Checksum verified* or *Does not match*. The done line names what came out (*Converted to WebP*, *Extracted 12 files*, *SHA-256 computed*), never the copy that came with it.
- **Secrets on the Clipboard tab.** A new clipboard entry that looks like a secret (tokens and API keys, private keys, JWTs, payment cards, IBANs, 2FA codes) is moved out of DMS's history into memory. It shows on top of the Clipboard tab, masked, with a countdown ring: 60 s for a 2FA code, 5 minutes for the rest. Hold the eye to see it. It pastes and drags as its text, and pasting it does not leave it in the history. *Not sensitive* puts it back into DMS's history for good. A copy from a password manager that marks itself, and a secret text dropped on the shelf, are held the same way. Only entries that arrive after Shelf loaded are moved, never a pinned one; a secret sits in DMS's database for the moment before it is moved.
- **Drag a row out.** A shelf row can be dragged into another app: file links are encoded so names with `#`, `?` or `%` arrive whole, file managers get the list they paste from, and Flatpak apps get the file through the document portal.
- **The look of the mockup**: the current row and its preview drawn as one surface in the item's colour, previews (picture, page, terminal, link card, code, swatch, morphing shape), figures and key hints, and Material 3 Expressive motion from DMS's theme.
- **Your clipboard history in the Clipboard tab.** Rows come from DMS's own history, a page at a time, with search. <kbd>Enter</kbd> or a click pastes, <kbd>Shift</kbd> copies only, <kbd>Delete</kbd> removes and <kbd>Ctrl</kbd>+<kbd>S</kbd> pins. Each row says its kind and age.
- **Text actions on a clipboard row**: change case, trim, sort lines, URL and Base64 encode or decode, format or minify JSON, convert a colour to RGB, HSL or HEX, remove link trackers, turn a timestamp into a date. The result is pasted as a new entry; the history entry is never changed. A copied command opens in your terminal, and asks first when it looks risky.
- **Files on the Shelf tab.** A click selects a row and holds the preview on it; a double-click or <kbd>Enter</kbd> opens the file in its default app, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> shows it in its folder, <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it as a file (a link or a text as text). <kbd>F2</kbd> renames the file in its own folder and never over another file; <kbd>Esc</kbd> keeps the old name and leaves the Island open. A folder or an archive shows its entries in the preview (500 at most, with the total), all of them with their sizes after <kbd>Space</kbd>; a double-click opens a folder's entry.
- **Clear a tab in two presses**: the sweep icon in the header turns into a red *Clear all?* button, and a second press clears every unpinned row of the open tab. Left alone, it folds back after 4 s. On the Clipboard tab it clears the history; on the Shelf tab it takes the rows off the shelf, and the files on disk stay.
- **Shelf's own window**, for when the Island cannot host the panel: the same panel just under the bar, at the size of DMS's clipboard size setting, closed by a click outside or <kbd>Esc</kbd>, and a thin see-through strip under the bar that opens it when a drag reaches it.
- **English and French**, following DMS's language (`translations/fr.json`).
- `dms ipc call shelf status`: a line of JSON with the Islands found, the ones left alone, whether the panel is open and on which tab. Counts and states only, never clipboard content.
- `dms ipc call shelf queue start|stop|next|status`: the paste queue from a key binding. `status` gives counts only, never an entry.
- **Missing tools, greyed with an install.** Once Shelf has checked which programs are there, an action whose program is missing shows DMS's disabled look on its tile, its choices, its pane button and its menu entry, and says which Fedora package it needs. A drop on that tile, its pane button, or the *Install <package>* entry the row menu adds installs it (`pkexec dnf install`, which asks for your password); then Shelf checks again and the action comes back. While a package installs, the action says so and no second install starts. A refusal or a failed install gives one plain toast and changes nothing. The Tools page of the settings greys a package with a missing program and offers *Install* next to it. The Cloud tile's *Install rclone* goes through the same path.
- **A file that went missing** since it was put on the shelf shows greyed, *File not found*: it cannot be opened, copied, renamed, dragged or acted on, and its menu keeps only *Remove from the shelf*. Shelf checks every item with one `stat` each time the panel opens, never in the background.
- **Tick several rows** with the check on a row's icon (shown on hover, and on every row once one is ticked), <kbd>Ctrl</kbd>+click or <kbd>Ctrl</kbd>+<kbd>Space</kbd>. A bar at the foot of the panel says how many and offers what they can do together: *Drag all* into another app, *ZIP* (files and folders), *Merge PDFs* in tick order (two PDFs or more), and on the Clipboard tab *Join texts*, one per line (texts only, never a secret). A ZIP or a merged PDF lands on the shelf like any result. Ticks belong to one tab: switching tabs or <kbd>Esc</kbd> clears them, and a row that leaves loses its tick.
- **Sweep to tick a run of rows**: hold a row still for 0.4 s and it lights up as ticked; moving up or down then ticks every row from it to the pointer, on top of the rows already ticked, and moving back unticks only what the sweep added. Near the list's top or bottom edge it scrolls on. Release ends it; a hold released in place ticks only that row. A quick press and move still drags the row out. Both tabs.
- **The paste queue.** The queue button in the header (Clipboard tab) starts it: the clipboard rows ticked at that moment come first, then every copy you make, in order, even with the panel closed. <kbd>Enter</kbd> on the Clipboard tab or `dms ipc call shelf queue next` pastes the next one into the app you are in, and the button counts "2 of 5"; it ends after the last one, or when you press it again. A deleted entry or a secret whose time is up leaves the queue. The copy the queue's own paste makes is not queued again.
- **A menu on each row**: the three dots in the pane, a right click on the row, or <kbd>Menu</kbd> / <kbd>Shift</kbd>+<kbd>F10</kbd> on the current row (then <kbd>↑</kbd> <kbd>↓</kbd>, <kbd>Enter</kbd>, <kbd>Esc</kbd>). On the Shelf tab: pin, *Save a copy…* into a folder you pick (never over a file), rename, show in folder, every action of the kind including the ones without a tile (*Clean metadata*, *Resize*, one line per Pandoc format...), send to a device, remove. On the Clipboard tab: pin, *Mark sensitive*, the text actions, send to a device or the QR code, delete.
- **Send to a device** with KDE Connect: when `kdeconnect-cli` is installed, the menu lists the reachable devices; a file goes as a file, a text or a link as its text.
- **A QR code in the pane** for a text or a link when no device is reachable, made on this machine (no network, no new dependency). A secret shows one only when you pick it from its own menu.
- **Mark sensitive**: a text from the history (or dropped on the shelf) leaves it and is held in memory as a secret, with its countdown.
- **A settings page** in DMS's Settings, Plugins, Shelf, laid out like orbitBluetooth's: a rail of six categories (General, Secrets, Actions, Cloud, Tools, Advanced), a search over every setting with a count per category, a list of the programs behind the actions, and a reset. Every key and default lives in `settings/Keys.js`, which the daemon reads at load and again at each change: the lifetime, the two shelf switches, the secret detectors and delays, the clipboard click, the first choice of a quick drop, the quality, where results go and where Shelf opens.
- **Under the panel**: reading DMS's clipboard history (at most two pictures read at a time); a memory-only secret store with deadlines, which deletes a secret from DMS's history only when it arrived after Shelf loaded and is not pinned; the shelf's own store in `~/.cache/dms-shelf/`; a watch that catches password-manager copies; the runner for actions and tool installs; detection of an entry's kind, of secrets, of link trackers and of risky commands; the command lines of every planned action; readers for the progress of ffmpeg, 7z, Ghostscript, pdftoppm, rclone and the checksum helper (`scripts/hash.py`, three hashes in one read).

- **Cloud sending from the Cloud tile** and the Cloud button of a shelf file: the remotes from `rclone listremotes`, read only the first time you rest on the tile or send a file; *send* for each remote and *send and share* for those that can make a public link (first with *Share by default*); the upload into `Shelf/` with its wavy progress on the row and the tile, a cancel button, then *Retry* or *Dismiss* after a failure; the link copied through DMS with a *Link copied* toast that never shows it, and never kept on a row; a remote name that cannot leave `Shelf/`; one plain sentence on the tile, the row and a toast when rclone is missing, no account is set up, the upload fails or no link comes, with *Install rclone* and *Set up in a terminal* (`rclone config`) offered.
- **A cloud send never replaces a file**: a file of the same name already in `Shelf/` stays, and the send says so.
- **The action card.** Selecting a shelf item an action ran on, or the result it made, shows a card in the pane: the action and its choice; while it runs, the percent and the time left (DMS's spinning ring and no percent when the tool tells none); once done, the outcome. A checksum shows a large check or cross against the hash you copied, the hash cut in the middle and a *Copy* button; with no hash copied, only the computed hash. An ISO image's checksum also shows its volume label, its creation date and whether it is bootable (`file -b` and the volume descriptor). Other actions show before and after: size and its change in percent, file type, pixels, length, only what is known. A failure says what went wrong in plain words. A *Details* fold, closed at first, holds the tool, each command as its list of arguments, the time taken and the last 10 lines the tool printed on stderr. Kept in memory only, at most a few KB per action, and gone with the item.
- **SHA-512**: a copied hash of 128 hex digits is compared with the file's SHA-512.
- **A toast when an action ends with the panel closed**, naming the item and the outcome (*report.zip: Extracted 12 files*). DMS's toasts take no click, so it cannot open the panel on the item.

### Security

- Before taking an Island's clipboard view, Shelf checks every DMS internal it needs; an Island that lacks one keeps DMS's own view.
- If Shelf's panel fails to appear within 1.5 s, DMS's own view comes back with a toast, so the clipboard never stays dead.
- On a plugin reload, DMS's original view is always the one given back, never a previous Shelf panel; Islands that went away are forgotten.
- The 1.5 s check also covers <kbd>Mod</kbd>+<kbd>V</kbd>, and waits once more before giving up, so a slow first build is not taken for a failure.
- With made-up rows on (`mock on`), the panel shows only made-up rows, so a check picture never holds your data.
- A system drag starts after the row's own handler has returned.
- A dragged row no longer crashes the shell when the Island closes mid-drag: the drag belongs to the plugin, not to the row.
- The *Pasted* toast no longer shows the row's text: toasts can reach the journal.

### Fixed

- <kbd>Mod</kbd>+<kbd>S</kbd> and <kbd>Mod</kbd>+<kbd>V</kbd> in turn only switch tabs, also on DMS's own clipboard (when the focused screen has no Island) and while an Island on another screen shows the panel. The README's <kbd>Mod</kbd>+<kbd>V</kbd> bind now falls back to DMS's clipboard only when Shelf is missing, so a slow answer no longer closes the panel: bind it again as the README shows.
- A dropped link opens in your browser with <kbd>Enter</kbd>. <kbd>Ctrl</kbd>+<kbd>C</kbd> and the text actions on a dropped link or text use its text, never its private cache file.
- <kbd>F2</kbd> on an item whose file went away says *This item has no file to rename*, instead of pointing the row at another file that has the new name.
- A folder dropped through a symlink lists its entries.
- A folder or an archive with hundreds of thousands of entries no longer freezes the shell while its preview loads.
- Secrets are caught when DMS's socket comes up after Shelf, and after DMS's backend restarts. A secret pasted in its last seconds still leaves the history.
- With an Island on two screens, or the window and an Island open at once, closing one panel no longer leaves the other without its drop tiles and its QR code. With the panel open on one screen's Island, the other tab's key switches its tab instead of opening a second panel on the focused screen.
- Switching tabs in Shelf's own window keeps it on its screen.
- *Join texts* and *Drag all* wait for every whole text, so a row read by the pane meanwhile no longer drops a text or loses the ticks.
- A picture Qt cannot read no longer keeps a colour reader alive for the rest of the session.
- A held secret you paste or copy again leaves DMS's history also when *Never on disk* is off.
- Removing a folder result, and the job folders a reload left behind, now deletes them from `~/.cache/dms-shelf/`.
- A held secret is never offered a device in the row menu: the text sent would be readable by every account on the machine while it goes.
- A drag only passing over the Cloud tile no longer asks rclone for your remotes; resting on it does.
- A result placed next to its original gives other accounts only the access they have to the original, so a private file never gets a copy others can read.
- The pane's QR code button draws the code in the pane, made on this machine, instead of opening DMS's QR window, which wrote picture files and closed the Island.
- The row menu has a line for each choice of an action (*Case · ABC*, *Convert · HSL*, *Convert · AVIF*...), not only the first.
- <kbd>Esc</kbd> with words typed in the search closes the search instead of the Island.
- A new secret no longer shows in the clear on the Clipboard tab for the moment before Shelf holds it: its history row stays out of the list, and the secret shows masked on top once held. A secret DMS refuses to delete shows again as a plain row.
- A search on the Clipboard tab filters the held secrets like the other rows: one whose text does not hold the words leaves the top, and comes back in its place when the search clears.
- An action whose tool tells no progress (a mount, a still picture, a video whose length could not be read) no longer shows *0 %*: its ring on the row spins, as DMS draws an unknown progress, and the row, the pane and the tile show no percent.
- Several files dropped at once all show their rows. A row pushed down while it still faded in stayed see-through: an empty band the pointer could still make current, with a preview none of the visible rows matched.
- The pane of a shelf item shows its own size and its format from its name (*MD*, *ISO*, *JPG*...), no longer the mockup's made-up figures (*DOCX · 88 Ko · 12 pages*, *2,4 Go · SHA-256*, *2560 × 1440*). A dropped text counts its own words, not its cache file's name, and its preview shows its text.
- Switching to the Clipboard tab while a shelf picture is current no longer logs `TypeError: Cannot read property 'split' of undefined`.
- *Mount* on a hybrid ISO image (most Linux installers) no longer stops with *The action stopped with an error.*: its file system sits on the image's first partition (`/dev/loopNp1`), which Shelf now mounts when the whole device is no file system. A failed mount no longer leaves its loop device behind (`udisksctl loop-delete`).
- *Where results go: next to the original* now places the result next to your file; the result always stayed in `~/.cache/dms-shelf/`.
- A failed action says what went wrong when the tool tells it (*The file is not a valid archive.*, *The disk is full.*, *Permission was refused.*...), instead of only *The action stopped with an error.*

### Changed

- Looping motions (the preview's glow, the tile icon, the sheen) stop when the panel is hidden and when DMS's animations are off, so an idle Shelf redraws nothing.

### Known

- On the Clipboard tab, a text action's pane button applies its first choice; the row menu has a line for each of the others.
- Dragging a clipboard row out carries only its preview text.
- A dropped link or text is named after its file in the cache (`text-<date>.txt`).
- Of several files dropped on a tile, only the first gets the action; the others go on the shelf.
