# Roadmap

Ideas, not promises, and no dates. The sections below come in this order, each one built, tested and reviewed before the next. Shelf stays local: the network is used only for the cloud, and only when you ask.

## The real clipboard tab

- Your DMS clipboard history in the Clipboard tab, 100 entries at first and more as you scroll, pinned entries on top, refreshed while the panel is open.
- What each entry is: command, link, colour (`#hex`, `rgb()`, `hsl()`), JSON, e-mail, phone, path, timestamp, base64 or plain text, with its own badge and figures (words, characters, keys, site, trackers found, size, pixels).
- The full text of the current entry, read only when you look at it. Pictures with a real thumbnail, at most two read at a time while you scroll.
- Click or <kbd>Enter</kbd> pastes, <kbd>Shift</kbd> copies only, <kbd>Delete</kbd> removes, pin and unpin, search sent to DMS's history.
- Text actions: paste without formatting, change case, trim, sort lines, URL and base64 encode / decode, JSON pretty / minify, colour to RGB / HSL / hex, strip trackers from a link, open a link, QR code (DMS's own), timestamp to date, open or reveal a path, run a command in your terminal with a warning on risky ones (`rm -rf`, `sudo`, `curl | sh`, `dd`, `mkfs`, `--force`, hidden or bidirectional characters).

## Secrets

- Detection of known shapes: GitHub, GitLab, Slack, Stripe, AWS, Google and OpenAI-style keys, JWTs, PEM private keys, payment cards (Luhn check), IBANs (mod 97 check) and 2FA codes (6 to 8 digits alone). No guess from how random a text looks.
- Copies from password managers that mark themselves (`x-kde-passwordManagerHint`) caught too, if a first test shows it can be done safely; otherwise detection by shape only.
- Masked rows (`gh********3f`, a 2FA code fully masked), revealed while you hold the eye, with a countdown ring and an automatic delete: 60 s for a 2FA code, 5 min for the rest, both settings. *Not sensitive* and *Mark as sensitive*.
- *Never on disk* (on by default): a secret that reaches DMS's history is deleted from it a moment later and kept in memory instead. Only entries that arrive while Shelf runs, never older or pinned ones.
- A secret pastes and drags like any text, and never reaches a toast, the search, the state file or a log.

## The real shelf

- What you drop is kept: a reference to the original file, or a private copy in `~/.cache/dms-shelf/` when there is no stable file (a picture from a browser, a file under `/tmp`). A file that vanished shows greyed as *file not found*.
- Drop files, folders, links, text and pictures; add with **+**; <kbd>Ctrl</kbd>+<kbd>V</kbd> on the Shelf tab adds the clipboard's content.
- An item lasts 24 hours by default and the shelf empties at the end of the session; a pinned item stays for good. Settings: lifetime, *empty an item once it is dropped elsewhere*, *keep everything across reboots*.
- Real previews and figures: pictures, the first lines of text and code, a PDF's first page and page count, a video frame and duration, audio duration and tags, an archive's listing, a folder's item count.

## Actions

- Every tile does what it says, with progress, cancel and a plain sentence when it fails. Jobs keep running when the Island closes. The result is a new shelf item; the original stays where it was.
- Pictures: convert (WebP, PNG, JPG, AVIF), text by OCR, shrink. PDF: shrink, pages to images, text. Documents: to PDF, ZIP, checksum. ISO: checksum, mount, folder. Archives: extract, list, checksum. Video: GIF, shrink, audio. Audio: convert (MP3, FLAC, OGG, WAV), ZIP, checksum. Other files: checksum, ZIP, open.
- Checksum: SHA-256, SHA-1 or MD5 with progress; when the clipboard holds a hash of the same length, a green *identical* or a red *different*.
- The last choice of each action is what a quick drop applies.
- A missing tool greys its action out, with an *Install* button.
- In the menu: clean metadata, resize, merge PDFs, convert with pandoc.

## Cloud

- Your rclone remotes as the Cloud tile's choices, each as *send* and, when the remote can make public links, *send and share*.
- Upload to `remote:Shelf/` with progress, cancel and retry; *send and share* copies the link.
- No rclone, or no remote yet: the tile says so and offers to install it or set it up in a terminal.

## The menu and the extras

- A three-dot menu: pin, save as, rename, reveal, mark sensitive, every other action of the kind, send to a device, delete.
- Select several rows, then drag them together, ZIP them, merge PDFs or join texts.
- A paste queue: copy several things, and each paste gives the next one, with a counter.
- Send to a device with KDE Connect, or a QR code for text and links.

## Settings

- A settings page in the style of Orbit Bluetooth's, with a search: General (lifetimes, what a click does), Secrets (each detector, delays, never on disk), Actions (defaults, quality, where results go), Cloud (remotes, share by default), Tools (state of each, install), Advanced (Island or window, reset).
- Every setting works out of the box and has a one-line description.

## When the Island cannot host it

- Shelf's own window just under the bar, with the same panel, chosen by itself when the Island lacks something Shelf needs, or by a setting. A thin strip still opens it when a drag reaches it.
- Today DMS's own clipboard opens instead in that case.

## First release

- One review of the whole plugin (correctness, privacy, crash risks) and its fixes, screenshots from the offscreen previews, then 1.0.0 in the plugin browser.

## Not planned

- **A bar widget or a pill**: Shelf shows nothing while the Island is closed.
- **Guessing secrets from how random a text looks**: too many false alarms.

## Known limits

- The panel's size is DMS's *clipboard size* setting; a plugin cannot change it.
- Shelf takes the Island's clipboard view through DMS internals that are not a plugin interface. Shelf checks for every one of them first and leaves an Island alone when one is missing, but a DMS update may need a Shelf update.
- The bar's clipboard button and DMS's own `dms ipc call clipboard toggle` still open DMS's clipboard, and the latter closes an open Island.
