# Roadmap

Ideas, not promises, and no dates. The sections below come in this order, each one built, tested and reviewed before the next. A ticked item works on the `dev` branch. Shelf stays local: the network is used only for the cloud, and only when you ask.

## The real clipboard tab

- [x] Your DMS clipboard history in the Clipboard tab, 100 entries at first and more as you scroll, pinned entries on top, refreshed while the panel is open.
- [x] What each entry is: command, link, colour (`#hex`, `rgb()`, `hsl()`), JSON, e-mail, phone, path, timestamp, base64 or plain text, with its own badge and figures (words, characters, keys, site, trackers found, size, pixels).
- [x] The full text of the current entry, read only when you look at it. Pictures with a real thumbnail, at most two read at a time while you scroll.
- [x] Click or <kbd>Enter</kbd> pastes, <kbd>Shift</kbd> copies only, <kbd>Delete</kbd> removes, pin and unpin, search sent to DMS's history.
- [x] Text actions: paste without formatting, change case, trim, sort lines, URL and base64 encode / decode, JSON pretty / minify, colour to RGB / HSL / hex, strip trackers from a link, open a link, QR code (DMS's own), timestamp to date, open or reveal a path, run a command in your terminal with a warning on risky ones (`rm -rf`, `sudo`, `curl | sh`, `dd`, `mkfs`, `--force`, hidden or bidirectional characters).

## Secrets

- [x] Detection of known shapes: GitHub, GitLab, Slack, Stripe, AWS, Google and OpenAI-style keys, JWTs, PEM private keys, payment cards (Luhn check), IBANs (mod 97 check) and 2FA codes (6 to 8 digits alone).
- [x] Passwords that look generated, by their shape (letters, digits and symbols mixed in one word, not reading as words), with a *Passwords* switch.
- [x] Copies from password managers that mark themselves (`x-kde-passwordManagerHint`) caught too.
- [x] Masked rows (`gh********3f`; a 2FA code and a guessed password fully masked), revealed while you hold the eye, with a countdown ring and an automatic delete: 60 s for a 2FA code, 5 min for the rest, both settings. *Not sensitive* and *Mark as sensitive*.
- [x] *Never on disk* (on by default): a secret that reaches DMS's history is deleted from it a moment later and kept in memory instead. Only entries that arrive while Shelf runs, never older or pinned ones.
- [x] A secret pastes and drags like any text, and never reaches a toast, the search, the state file or a log.

## The real shelf

- [x] What you drop is kept: a reference to the original file, or a private copy in `~/.cache/dms-shelf/` when there is no stable file (a picture from a browser, a file under `/tmp`). A file that vanished shows greyed as *file not found*.
- [x] Drop files, folders, links, text and pictures; add with **+**.
- [x] <kbd>Ctrl</kbd>+<kbd>V</kbd> on the Shelf tab adds the newest clipboard entry.
- [x] An item lasts 24 hours by default and the shelf empties at the end of the session; a pinned item stays for good. Settings: lifetime, *empty an item once it is dropped elsewhere*, *keep everything across reboots*.
- [x] Real previews and figures: pictures, the first lines of text and code, a PDF's first page and page count, a video frame and duration, audio duration and tags, an archive's listing, a folder's item count.

## Actions

- [x] Every action of the drop pane does what it says, with progress, cancel and a plain sentence when it fails. Jobs keep running when the Island closes. The result is a new shelf item; the original stays where it was.
- [x] Pictures: convert (WebP, PNG, JPG, AVIF), text by OCR, shrink. PDF: shrink, pages to images, text. Documents: to PDF, ZIP, checksum. ISO: checksum, mount, folder. Archives: extract, list, checksum. Video: GIF, shrink, audio. Audio: convert (MP3, FLAC, OGG, WAV), ZIP, checksum. Other files: checksum, ZIP, open.
- [x] Checksum: SHA-256, SHA-1 or MD5 with progress; when the clipboard holds a hash of the same length, a green *identical* or a red *different*.
- [x] The last choice of each action is what a quick drop applies.
- [x] A missing tool greys its action out, with an *Install* button.
- [x] In the menu: clean metadata, resize, merge PDFs, convert with pandoc.

## Cloud

- [x] Your rclone remotes as *Share*'s choices, each as *send* and, when the remote can make public links, *send and share*.
- [x] Upload to `remote:Shelf/` with progress, cancel and retry; *send and share* copies the link.
- [x] No rclone, or no remote yet: *Share* says so and offers to install it or set it up in a terminal.

## The menu and the extras

- [x] A three-dot menu: pin, save as, rename, reveal, mark sensitive, every other action of the kind, send to a device, delete.
- [x] Select several rows, then drag them together, ZIP them, merge PDFs or join texts.
- [x] A paste queue: copy several things, and each paste gives the next one, with a counter.
- [x] Send to a device with KDE Connect, or a QR code for text and links.

## Settings

- [x] A settings page in the style of Orbit Bluetooth's, with a search: General (lifetimes, what a click does), Secrets (each detector, delays, never on disk), Actions (defaults, quality, where results go), Cloud (remotes, share by default), Tools (state of each, install), Advanced (Island or window, reset).
- [x] Every setting works out of the box and has a one-line description.

## When the Island cannot host it

- [x] Shelf's own window just under the bar, with the same panel, chosen by itself when the Island lacks something Shelf needs, or by a setting. A thin strip still opens it when a drag reaches it.

## Added along the way

- [x] Previews of shelf files: Markdown rendered, text and code on the dark card, PDF pages, office documents through pandoc.
- [x] Live Text: a picture's text read by `tesseract` and selectable on the picture (not yet run with a real `tesseract`).
- [x] Rename several files under one name, numbered; name a pinned clipboard entry.
- [x] One action over several files, from a multi-file drop or *Apply to all…*, on one card that counts them.
- [x] *Ready to share* for pictures; *Convert* and *Shrink* on a copied picture.
- [x] Compare two ticked texts as GitHub does, long unchanged runs folded.
- [x] Private mode: nothing copied is kept for 10 minutes.
- [x] *Open with ›*, *Copy as ›* and favourite folders with *Copy to ›*.
- [x] Flash an ISO to a USB stick, then Verify it (tested with made-up drives only, not yet on a real stick).
- [x] A 5-second undo of every removal, key hints that follow what you do, the <kbd>F1</kbd> sheet, empty tabs that say how to fill them.

## Drop pane and palette

- [x] The drop pane in place of the row of tiles: *Actions*, *Image* or *More*, *Move to*, *Copy to* and *Share*, a line's choices opening as the drag rests, <kbd>Alt</kbd> and a digit from the keys.
- [x] The palette (<kbd>Ctrl</kbd>+<kbd>K</kbd>): every action of the row, or of the ticked rows, and the panel's own; <kbd>Ctrl</kbd>+<kbd>M</kbd> on *Move to*, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd> on *Copy to*.
- [x] *Move to* a folder, the USB drive or an account, undone by <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s.
- [x] *Print* a picture, a PDF or a document; *Extract pages* of a PDF.
- [x] A file manager's keys: <kbd>Ctrl</kbd>+<kbd>A</kbd>, <kbd>Shift</kbd>+arrows, <kbd>Home</kbd> <kbd>End</kbd> <kbd>PgUp</kbd> <kbd>PgDn</kbd>, <kbd>Ctrl</kbd>+<kbd>D</kbd>, <kbd>Ctrl</kbd>+<kbd>O</kbd>, <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>C</kbd>, <kbd>Shift</kbd>+<kbd>Delete</kbd> to the Trash.

## Places

On `dev`. Reading Proton Drive was run against a real account; the rest on programs played by hand.

- [x] A row of places under the header of the Shelf tab, always there: Recents, Downloads, Screenshots, Proton Drive (an rclone remote named `Proton`, with its quota), a USB drive and a phone while one is there.
- [x] A click opens the place in the panel: the same list and pane as the shelf, a breadcrumb in the tabs' place, <kbd>Enter</kbd> into a folder, <kbd>Backspace</kbd> up, <kbd>Esc</kbd> back to the shelf, typing to filter, *Keep* to put a file on the shelf.
- [x] Proton Drive: a folder listed before shows at once and is read again behind; a file comes down before it opens or leaves by drag; a local copy that changed is sent back only after a second yes; file names stay in memory.
- [x] Drop on a place: copy to Downloads or the drive (never over a file), send to the phone.
- [x] A file dropped on *Share* is put in a folder of the drive: its folders open under a held drag, or the file waits while the folder is chosen from the keys, the recent ones first.
- [ ] A new folder on the drive (<kbd>Ctrl</kbd>+<kbd>N</kbd>), and sending later when offline.
- [ ] The downloaded copies in `~/.cache/dms-shelf/drive/` are never swept: sweep the unchanged ones.
- [ ] Any rclone remote as a place, more than one USB drive, the phone's files.

## First release

- [x] One review of the whole plugin (correctness, privacy, crash risks) and its fixes, screenshots, then 1.0.0.
- [ ] Shelf in the plugin browser.

## Performance

Next up. Shelf already draws on the GPU; this pass is about less CPU work and fewer wake-ups. Measure before and after each step with `sh scripts/dev/perf-measure.sh <tree>`; the numbers before the work, and what they show, are in [docs/perf/baseline.md](docs/perf/baseline.md). Each step must keep the gjs and QML tests green.

- [x] A measurement script and the baseline on 2.0.0: idle CPU hidden and shown, CPU while a video plays, time to open, frame times, wake-ups.
- [x] **The idle face redraws at about 60 frames/s**, because a looping animation runs while nothing moves (5–6 % of a core, about 450 wake-ups/s). It was the preview's glow (`ui/Preview.qml`): it now breathes twice after each row, then rests.
- [ ] Video preview (`ui/peek/Player.qml`) decoded on the GPU with VA-API, falling back to the CPU. Needs the Intel VA-API driver (`intel-media-driver`), which is not installed on the test machine: see [docs/DEBUGGING.md](docs/DEBUGGING.md).
- [ ] The glass blur (`ui/Glass.qml`, `ui/EdgeFade.qml`) computed again only when the background changes, and off while Shelf is hidden.
- [ ] The timers that drive visuals become display-synced animations; the others run only when needed, and nothing wakes the CPU while Shelf is hidden.
- [ ] *Encode with the GPU* (VA-API `h264_vaapi` / `hevc_vaapi`) for Shrink and GIF, on by default when the GPU can, falling back to the CPU.
- [ ] An audit: pictures decoded at their shown size (`sourceSize`), asynchronous loading where safe, costly bindings, lists that should be virtualised, start-up time.
- [ ] The music glow follows a loudness curve computed once per track and animated on the GPU; lyrics fill with a gradient or a shader, never a Canvas.
- [ ] After the steps: measure again and write the before/after table in `docs/perf/results.md`.

## Drop pane, reorganised

The drop pane works, but where things are and what a drop does can surprise. This pass makes it predictable: each family has one meaning, an action keeps the same place for every kind of file, and a drop never runs something you did not pick. The drop pane, the row's menu and the palette (<kbd>Ctrl</kbd>+<kbd>K</kbd>) change together, so they keep the same words and order. No action goes away.

- [ ] **Print goes in *Send to*.**
  *Problem:* *Print* sits in *Image* (or *More*) next to *Clean metadata* and *Resize*, which work on the file. Printing does not: it sends the file out, so it is not where you look for it.
  *Solution:* *Print* comes in *Send to*, after the places and the accounts and before *Other…*, for pictures, PDFs and documents. It is in the same spot in the row's menu and the palette.
- [ ] **One meaning per family, the same for every kind.**
  *Problem:* a picture gets an *Image* family, but every other kind gets a vague *More*. The same action can sit in a different family from one kind to the next, and some families hold a single item.
  *Solution:* three families. *Actions* holds the main changes, the ones a drop is most often for (convert, shrink, ZIP, extract). The kind's own family, named after it (*Image*, *PDF*, *Video*, *Audio*, *Document*, *ISO*, *Archive*, *Folder*), holds its finer tools (clean metadata, resize, extract pages, merge, checksum). *Send to* lists where it goes (places, accounts, devices, the printer, *Other…*). An action keeps its name, icon and family in every kind, the most used first. A family with a single item joins another one.
- [ ] **A drop on *Copy* or *Move* asks where.**
  *Problem:* in *Send to*, the *Copy | Move* switch only picks the verb. A file dropped on it goes nowhere, and *Other…* opens the palette, not a folder.
  *Solution:* a drop on *Copy* or *Move* opens Shelf's own folder browser in a "pick a folder" mode, headed *Copy to…* or *Move to…*, with a button to confirm. It works with the mouse and the keys. Confirming copies or moves the file there; a move is undone by <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s, as the other moves are. <kbd>Esc</kbd> cancels and nothing changes.
- [ ] **A drop on a closed family opens it instead of running it.**
  *Problem:* dropping on a family's line runs its first choice (the one used last) at once. Aiming at *Image* can run *Convert › JPG* without you seeing it, and the pane closes as soon as the drag ends.
  *Solution:* a drop on a closed family opens it in place, its first choice focused. <kbd>↑</kbd> <kbd>↓</kbd> <kbd>←</kbd> <kbd>→</kbd> move, <kbd>Enter</kbd> runs, <kbd>Esc</kbd> closes, and a click runs a choice. The pane stays open after the drag until you pick or cancel. A drop straight on a choice that is already shown still runs it at once. This replaces the quick drop of the *Actions* section above.

## When DMS 2.2 is out

- [ ] Move to the Island's plugin interface that DMS 2.2 brings: Shelf then asks DMS for its place in the Island instead of taking the clipboard view through DMS internals (see *Known limits*), and the checks for those internals go.

## Not planned

- **A bar widget or a pill**: Shelf shows nothing while the Island is closed.

## Known limits

- The panel's size is DMS's *clipboard size* setting; a plugin cannot change it.
- Shelf takes the Island's clipboard view through DMS internals that are not a plugin interface. Shelf checks for every one of them first and leaves an Island alone when one is missing, but a DMS update may need a Shelf update.
- The bar's clipboard button and DMS's own `dms ipc call clipboard toggle` still open DMS's clipboard, and the latter closes an open Island.
