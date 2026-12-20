<div align="center">

<img src="docs/media/hero.gif" alt="A file named beach-cave.jpg is dragged onto the Island of Dux Modular Shell, over a painted wallpaper of a train carriage in the countryside. The Island opens into Shelf, its drop pane on the right with three lines, Actions, Image and Send to; resting on Actions opens WebP, PNG, JPG, AVIF, Text and Shrink, and PNG lights up under the pointer. The headline reads A shelf in your notch, with the line Drop a file on the Island. Convert, shrink, share or keep it" width="100%">

**A shelf for dropped files and a smarter clipboard, inside the Island of [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell) (DMS).**

Drop a file on the Island and it waits on the shelf. Drag it over and pick what to do with it.
Copy a token and it comes back masked, then goes away by itself.

[What it looks like](#what-it-looks-like) · [Getting started](#getting-started) · [Usage](#usage) · [Privacy](#privacy) · [Troubleshooting](#troubleshooting) · [User guide](docs/GUIDE.md) · [Roadmap](ROADMAP.md) · [Changelog](CHANGELOG.md)

</div>

> [!NOTE]
> **Version 3.0.1.** It needs Dux Modular Shell 2.2.1 or newer: DMS 2.1 is no longer supported. Everything below is in this release. Not yet run with real hardware or tools: *Flash to USB* (tested with made-up drives only), the text of a PDF page (without `pdftotext`), *Ready to share* (without `exiftool` and a real `rclone` remote), Proton Drive through `rclone rcd` (tested with a local `rcd` only, never against Proton), and videos whose H.264 level the decoder refuses (tested with a made-up level 6.0 file only).

## What it looks like

| Drop a file on the drop pane | The clipboard, secrets masked |
| --- | --- |
| <img src="docs/media/drop.gif" alt="The Shelf tab with six files. The pointer rests on the Convert tile, its choices WebP, PNG, JPG and AVIF open, and JPG is picked. A progress line fills the top of the panel and the row: Convert, JPG, 22, 50 then 78 percent. It ends on Converted, 412 KiB, with a green tick on the row" width="100%"> | <img src="docs/media/clipboard.png" alt="The Clipboard tab. On top, two held secrets shown masked with a countdown ring, a 2FA code erased in 0:59 and a token from Proton Pass, only its last characters 83f shown, erased in 4:11. Below: a git command, a link, an orange colour swatch, a JSON text and two plain texts, each with its kind and age. The pane shows the selected 2FA code as six dots and says 0:59 before it is erased" width="100%"> |
| **The places above the shelf** | **Format a USB drive** |
| <img src="docs/media/places.png" alt="The Shelf tab, with a gear at the right of the header. Under it, the row of places: recent files, Downloads with a ring, the last screenshot, Proton at 12 of 200 GB, a SanDisk USB stick of 29 GiB with an eject sign, and a Pixel 8 phone, Drop to send. Below, six shelf files and a PNG picture's preview. The foot reads open, Tab Clipboard, F1 help, and Ctrl K Actions at the right" width="100%"> | <img src="docs/media/format.gif" alt="Inside the SanDisk stick, the Format SanDisk sheet opens: exFAT, FAT32, NTFS, ext4 and btrfs, the name SanDisk, a passphrase, a full erase and the whole drive. Format starts it: Unmounting, then Erasing with a progress line. The sheet closes and a card alone takes the place of the stick's files, Erasing 31 then 48 percent, with Cancel. Back on the shelf, the SanDisk tile keeps a wave bar under its name: Erasing 82 percent, then Formatting and Mounting, the bar waving along its whole length" width="100%"> |

## What it does

Shelf lives in DMS's Island, in the place of its clipboard view. One panel, two tabs:

| Tab | Key | What it holds |
| --- | --- | --- |
| **Shelf** | <kbd>Mod</kbd>+<kbd>S</kbd> | Files, folders, links, text and pictures you dropped on the Island, or added with **+** |
| **Clipboard** | <kbd>Mod</kbd>+<kbd>V</kbd> | DMS's clipboard history, with a preview of each entry and what it is (link, colour, command, JSON...) |

- **Quick actions by kind.** Drag something over the Island and the drop pane lists what a drop can do, one line per family: *Actions* for its kind (a picture gets *Convert*, *Text* (OCR) and *Shrink*; a PDF *Shrink*, *To images* and *Text*; an archive *Extract*, *Contents* and *Checksum*), *Image* or *More*, *Move to*, *Copy to* and *Share*. A drop on a line runs the choice you used last; rest on it to open its choices (WebP, PNG, JPG, AVIF...). Rest on another row to group the two in a ZIP; hold <kbd>Alt</kbd> for the same pane from the keys. Drop several files and each one gets the action, two at a time, on one card that counts them. A copied picture gets *Convert* and *Shrink* too. Only the result lands on the shelf; your original file is never changed.
- **Ready to share.** One entry in a picture's menu makes a JPG at most 1920 pixels wide, cleans its metadata and sends it with Cloud's first choice.
- **Secrets stay hidden.** API keys, private keys, JWTs, payment cards, IBANs, 2FA codes and passwords that look generated are shown masked (`••••••••x7Q`: dots, then the last three characters, and the app it was copied in when known; a short secret and a 2FA code wholly), revealed only while you hold the eye, and deleted by themselves after a delay (2FA codes after 60 s, others after 5 min). They live in memory only.
- **A file manager's gestures on the shelf.** Click selects, double-click opens, <kbd>F2</kbd> renames the real file (never over another one), <kbd>Space</kbd> shows what a folder or an archive holds; in a folder <kbd>→</kbd> then walks it in columns, each file's preview beside the list.
- **Copied code, as in a terminal.** A copied snippet shows on a card with line numbers and `bat`'s colours, its language, lines, characters and indentation, whether a JSON or YAML text holds together, and a *Format* button.
- **Translation, offline.** A copied text in another language carries a chip with its language; select it and its translation into your language shows under it. <kbd>Ctrl</kbd>+<kbd>T</kbd> makes <kbd>Enter</kbd> paste the translation. [Argos Translate](https://github.com/argosopentech/argos-translate) does it on your computer, installed on your first click (about 1.4 GB): nothing you copy is sent anywhere, and a secret is never translated.
- **Edit text in the panel.** A text file on the shelf, a dropped text or a copied text opens in an editor that saves by itself. Markdown shows as in Obsidian's live preview: headings, lists and task boxes, tables as grids, callouts (folding ones too), highlights, footnotes, pictures, `%%comments%%`, #tags, quotes and code blocks coloured by `bat`, each one's marks back where the cursor is. A copied text written in Markdown is told apart from plain text and opens the same way.
- **Real previews of shelf files.** Select a Markdown file and read it rendered; a text or code file shows on the same card, a JSON file tidied, a log from its end; a PDF shows a page at a time, which zooms as a picture does and whose text you can select and copy; a DOCX or ODT shows its pages through LibreOffice, else its text, as an RTF or EPUB does. A picture tells its pixels and its shot; a video plays in the panel; an ISO, an archive, a package, a font, a folder and any other file say what they hold. Nothing is read until you select the row.
- **Live Text.** Select a picture, on either tab, and Shelf reads its text with `tesseract`. A sheen crosses the picture while it is read, the paragraphs found light up once, then the picture is clean again: only a small **Text** button stays in its corner. Point at a paragraph to see it highlighted, press the button to see them all. A screenshot's small labels are read a second time on a larger copy (`ffmpeg`), so a window's text is found too. Drag from letter to letter, click a block and again for all the text, or pull the two handles; a bubble by the selection copies it, selects everything, searches the web, and translates it on your computer (see *Translation, offline*). A link, an e-mail address, a phone number, a date or a postal address is underlined: click it to open it, write to it, copy it, add it to your calendar or see it on a map. A QR code gets a chip that opens or copies what it holds (`zbarimg`). A shelf PDF's page shows the PDF's own text the same way, through `pdftotext`, without OCR. What you type in the search is tinted on the picture. Each picture is read in its own language: `tesseract`'s script detection names its script (Japanese, Chinese, Korean, Cyrillic...), and Live Text offers the language pack a picture needs, Vietnamese's too, from the **Text** button.
- **Several at once.** Tick rows, then drag them all, ZIP them, merge PDFs, join texts, rename the files under one name (`trip 01`, `trip 02`...), or *Apply to all…* one action to each file. Tick two texts and *Compare* shows what changed as GitHub does, long unchanged runs folded. The paste queue gives your copies back one paste after another.
- **New files, offered above the shelf.** A recording, a screenshot or a download you just made shows on one line at the top of the Shelf tab: a click puts it on the shelf, its cross dismisses it. A script's or a build's files never show.
- **New screenshots on the shelf.** Turn on *Put new screenshots on the shelf* (Settings, General) and each picture saved to your Screenshots folder lands on the shelf by itself.
- **Private mode.** The eye button, or `dms ipc call shelf private on`, and nothing you copy is kept for 10 minutes (5 to 60, in Settings), not even in DMS's history.
- **An ISO onto a USB stick.** *Flash to USB…* lists only USB sticks (never the system's drive, never the one holding the image), asks before it erases anything, shows the progress, and can read the stick back to check it.
- **Your places, one row.** Above the shelf: recent files, Downloads, the last screenshot, Proton Drive, a plugged USB drive and your phone. Open one to browse it with back and forward, tick files there as on the shelf (Del moves them to the Trash, Ctrl+C copies them), or drop a file on it. Or type a path in the search (`/`, `~/` or `file://`), as in an address bar: the entries of its folder that match show as you type, <kbd>Tab</kbd> completes, <kbd>Enter</kbd> goes in. The gear in the header opens the *Places* settings: which tiles show, in what order, and what a plugged USB drive does.
- **A USB drive, plugged.** The Island opens on a card for the drive with *Mount read-only*, *Trust and mount* and *Ignore*. Nothing is mounted before your click, and no program can run from the drive.
- **A USB drive, formatted.** *Format…* on the drive's tile (right-click), in the palette or on the Island's card: exFAT, FAT32, NTFS, ext4 or btrfs, a name, a passphrase (LUKS), a full erase, the whole drive or one partition. It asks first in a red dialog that names the drive, and only ever takes a removable USB drive.
- **A music player.** A song's preview is a player: its cover on a glow of its own colour, a wavy progress bar, previous, play, next, shuffle, repeat and volume, and lyrics that follow the song, word by word when they are timed. Play queues the whole album, and the music plays on when Shelf closes (`mpv`); with `mpv-mpris` it shows in DMS's media widget and answers the media keys. Lyrics come from the file, a `.lrc` beside it, or [LRCLIB](https://lrclib.net) online (a setting; only the title, artist, album and length are sent).
- **Cloud through rclone.** Send a file to one of your rclone remotes, or send it and copy a public link, with a progress bar. The file goes into a `Shelf/` folder (on Proton Drive, a folder you pick): the same file already there counts as sent, another file of that name is replaced (Proton Drive and Google Drive keep the old one as a revision). A file dropped straight on *Share* only passes through the shelf; a shelf file with a copy on an account wears a small cloud and names the account. The network is used only for these gestures.
- **Back and forward with a swipe.** In a place, the header's arrows and the mouse's side buttons go back and forward; with the [Swipe Back](https://github.com/lung595/swipeBack) plugin, two fingers across the touchpad do too.
- **Nothing on screen at rest.** No bar pill, no widget: Shelf shows only when the Island opens. Where no Island can host it, the same panel opens just under the bar.

## Getting started

### Requirements

| Dependency | Version | Needed for |
| --- | --- | --- |
| [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell) | 2.2.1 or newer, with the Island | Everything |

Every other tool is optional. A missing one only greys out the actions that need it, with an *Install* button, which installs it with your package manager (`dnf`, `apt-get`, `pacman` or `zypper`). Settings, Tools lists them all, with *Install* for each missing one and *Install all* for the lot.

The packages below are Fedora's names; Shelf uses the name your package manager knows (`ffmpeg`, `p7zip-full`, `tesseract-ocr`...). Where it knows none, the Tools page says *Install X with your package manager*.

| Tool | Fedora package | Enables |
| --- | --- | --- |
| `ffmpeg`, `ffprobe` | `ffmpeg-free` | Picture convert, shrink and resize; video to GIF, shrink, audio; audio convert; durations |
| `7z` | `7zip` | ZIP, extract and list archives |
| `python3` | `python3` (and `python3-pyyaml` for YAML, `python3-gobject` for a copied picture's PNG twin; for offline translation only, `python3-venv` with `apt-get`, which holds `venv` and `ensurepip`) | Checksums with progress; copying a file in every format (file, path, picture; a JPEG, WebP or GIF also as PNG with `python3-gobject`); dragging a file into a Flatpak app; checking and formatting copied YAML |
| `tesseract` | `tesseract`, a `tesseract-langpack-` package per language of yours (your system's and `eng`), and `tesseract-osd`, its script detection; Live Text offers the packs of the other scripts it meets (`tesseract-langpack-jpn`, `-vie`...) | The *Text* action (OCR); Live Text, a picture's text selectable on it |
| `zbarimg` | `zbar` (`zbar-tools` with `apt-get`) | Live Text: the QR codes of a picture |
| `gs` | `ghostscript` | Shrink a PDF |
| `pdftoppm`, `pdftotext`, `pdfinfo` | `poppler-utils` | PDF pages to images, PDF text, the first page as preview, a shelf PDF's preview page by page, with its text selectable on the page |
| `qpdf` | `qpdf` | Merge PDFs, extract pages |
| `exiftool` | `perl-Image-ExifTool` | Clean metadata from pictures and PDFs; *Ready to share* |
| `soffice` | `libreoffice-writer`, `libreoffice-calc`, `libreoffice-impress` | Documents to PDF |
| `pandoc` | `pandoc-cli` | Convert between Markdown, HTML and DOCX; the preview of a DOCX, ODT, RTF or EPUB file (XLSX and PPTX need pandoc 3.8.3 or newer) |
| `udisksctl` | `udisks2` | Mount an ISO, read-only; *Flash to USB* (unmounts the stick first) |
| `mkfs.exfat`, `mkfs.vfat`, `mkfs.ntfs`, `mkfs.ext4`, `mkfs.btrfs` | `exfatprogs`, `dosfstools`, `ntfsprogs`, `e2fsprogs`, `btrfs-progs` | *Format…* on a USB drive, one format each; it also needs `udisks2` and `python3-gobject` |
| `gdbus` | `glib2` | Reveal a file in the file manager |
| `xdg-open` | `xdg-utils` | Open a file or a link |
| `rclone` | `rclone` | Cloud: send, and send and share; *Ready to share* |
| `kdeconnect-cli` | `kde-connect` | Send to a device |
| `bat` | `bat` | Colours in copied code, in text files on the shelf and in a Markdown note's code blocks |
| `lp` | `cups-client` | Print a picture, a PDF or a document |
| `mpv` | `mpv`, and `mpv-mpris` with it | Music in a song's preview; with `mpv-mpris`, the song in DMS's media widget and the media keys |

### 1. Install

> [!NOTE]
> Shelf is not in the [plugin browser](https://plugins.duxlabs.dev/) yet. Until it is, use the manual install below.

From the plugin browser: **Settings → Plugins**, search for **Shelf**, click *Install*. Or from a terminal:

```sh
dms plugins install shelf
```

<details>
<summary>Manual install</summary>

```sh
git clone https://github.com/lung595/Shelf ~/.config/dms/plugins/shelf
```

Then click **Settings → Plugins → *Scan for plugins***.
</details>

### 2. Enable

In **Settings → Plugins**, turn **Shelf** on. From then on, the Island's clipboard view is Shelf's. Turn it off and DMS's own view comes back.

### 3. Bind the keys

> [!IMPORTANT]
> **Enabling Shelf does not change your keys.** <kbd>Mod</kbd>+<kbd>V</kbd> keeps calling DMS's own clipboard until you bind it to Shelf yourself.

**In one click** (niri, Hyprland, mango): Shelf's settings, *General*, *Keyboard shortcuts*, then *Bind all*. It writes the two binds below into DMS's keybinds.

**By hand**, **niri** (`~/.config/niri/config.kdl`, or the file that holds your DMS binds), in place of your current <kbd>Mod</kbd>+<kbd>V</kbd>:

```kdl
binds {
    Mod+S { spawn "dms" "ipc" "call" "shelf" "toggle" "shelf"; }
    Mod+V { spawn "sh" "-c" "dms ipc call shelf toggle clipboard 2>&1 | grep -qi 'target not found' && dms ipc call clipboard toggle"; }
}
```

<kbd>Mod</kbd>+<kbd>V</kbd> falls back to DMS's clipboard only when Shelf is off or removed (`dms ipc call` succeeds even for a missing target, so the bind looks for its *target not found* message). Any other answer leaves DMS's toggle alone, as it would close the sheet Shelf just opened. With both keys on Shelf, pressing one then the other switches tabs, and the same key twice closes the Island. Other compositors: bind the same two commands.

## Usage

| On a row | Shelf tab | Clipboard tab |
| --- | --- | --- |
| Click | Select it and hold its preview | Paste into the app you were in |
| <kbd>Enter</kbd> | Open it in its default app (a link in your browser) | Paste; while the paste queue waits, paste its next entry |
| Double-click | Open it | |
| <kbd>Shift</kbd>+click | | Copy only |
| <kbd>Ctrl</kbd>+<kbd>Enter</kbd> | Show the file in its folder; with a path typed in the search, put the chosen entry on the shelf | A copied path: show it in its folder |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> | Copy the file (a link or a text as text); with rows ticked, their files together; with text selected on a picture, that text | With text selected on a picture, that text |
| <kbd>Ctrl</kbd>+<kbd>D</kbd> | Duplicate your file beside it, as *name (copy).ext*; the copy comes right under it | |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>C</kbd> | Copy the file's path as text | |
| Click, click again, drag on a picture | Select its text: a block, all of it, letter to letter; <kbd>Ctrl</kbd>+<kbd>A</kbd> all of it | Same |
| <kbd>F2</kbd> | Rename the file, in the same folder; with several rows ticked, all of them under one name, numbered | Name a pinned entry |
| <kbd>Space</kbd>, or <kbd>→</kbd> then <kbd>←</kbd> (the mouse's back button narrows too, forward widens again on the same row) | Widen the preview, narrow it again; a folder or an archive lists all its entries; a picture reaches the panel's edge | Same |
| <kbd>→</kbd> <kbd>←</kbd> in a folder's wide preview | <kbd>→</kbd> goes in, <kbd>↑</kbd> <kbd>↓</kbd> choose, <kbd>→</kbd> or <kbd>Space</kbd> opens the entry beside the list (a folder as the next column), <kbd>←</kbd> goes back, from the first column out of the wide preview, <kbd>Enter</kbd> opens it in its app | |
| <kbd>Shift</kbd>+<kbd>←</kbd> <kbd>→</kbd> on a video or a song seen wide | 5 s back or on | |
| <kbd>F</kbd> on a video, a picture or a page | Widen the preview; <kbd>F</kbd> again or <kbd>Esc</kbd> narrows it | Narrows a wide preview |
| <kbd>K</kbd> <kbd>J</kbd> <kbd>L</kbd> <kbd>M</kbd> <kbd>↑</kbd> <kbd>↓</kbd> <kbd>,</kbd> <kbd>.</kbd> <kbd>&lt;</kbd> <kbd>&gt;</kbd> <kbd>1</kbd>…<kbd>9</kbd> on a video seen wide | As on YouTube: play or pause, 10 s back or on, mute, volume, one frame back or on (paused), slower or faster, jump to 10–90 %. Other letters do nothing there; <kbd>/</kbd> searches. A song seen wide takes the same keys but the frames and the speed | |
| A pinch, <kbd>Ctrl</kbd>+wheel, or <kbd>+</kbd> <kbd>-</kbd> <kbd>0</kbd> in the wide preview, on a picture | Zoom in and out, about the pointer with a pinch or <kbd>Ctrl</kbd>+wheel, about the middle with the keys (<kbd>0</kbd> fits it again). Zoomed in, drag to move it | Same |
| <kbd>PgUp</kbd> <kbd>PgDn</kbd> <kbd>Home</kbd> <kbd>End</kbd> on a PDF or office page seen wide | The page before or after, the first or the last | |
| <kbd>Alt</kbd> held over a picture | A loupe, twice as large, on a pointer that goes half as far | Same |
| <kbd>Ctrl</kbd>+click or <kbd>Ctrl</kbd>+<kbd>Space</kbd> | Tick it | Tick it |
| <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> | Tick on from it, as a file manager does | Same |
| Hold still 0.4 s, then move up or down | Tick it and every row the pointer reaches, on top of the ticked ones; moving back unticks only those; near the list's edge it scrolls | Same |
| Rest the pointer, or <kbd>↑</kbd> <kbd>↓</kbd> | Show it in the preview pane (the row's tab follows the pointer at once, the pane once it rests) | Same |
| Drag | Take it to another app | Take its text to another app (secrets too; a text leaves whole, a picture as a picture) |
| <kbd>Delete</kbd>, or <kbd>Backspace</kbd> with the search closed | Remove it from the shelf (your file stays); with rows ticked, all of them; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings them back | Remove it from the history; the same with rows ticked |
| <kbd>Shift</kbd>+<kbd>Delete</kbd> | Move your file to the Trash after a confirmation; with rows ticked, your files among them after one; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s takes them out of the Trash | |
| A click on *expires in 1 h* | Pin it (an unpinned row says so in its last 2 hours) | |
| <kbd>Ctrl</kbd>+<kbd>S</kbd> | Pin or unpin it | Same |
| <kbd>Ctrl</kbd>+<kbd>K</kbd> | The palette: every action of the row, or of the ticked rows, filtered as you type | Same |
| <kbd>Ctrl</kbd>+<kbd>M</kbd> | *Move to* a folder, the USB drive or an account at once; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s moves it back (<kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd>: *Copy to*) | |
| Right-click, <kbd>Menu</kbd> or <kbd>Shift</kbd>+<kbd>F10</kbd> | The row's menu: pin, save a copy, rename, show in folder, every action of its kind, send to a device; for a file of yours, a card to move it to the Trash (<kbd>Shift</kbd> held: delete it for good), reached with <kbd>↑</kbd> <kbd>↓</kbd> too | Pin, mark sensitive, the text actions, send to a device or show a QR code |

A setting swaps click and <kbd>Shift</kbd>+click on the Clipboard tab, for those who would rather copy first.

On the Clipboard tab, a search that starts with `is:image`, `is:text`, `is:long`, `is:link`, `is:color`, `is:code`, `is:md`, `is:json`, `is:path`, `is:email` or `is:command` shows that type only, its pill in the field (`is:link github`). *Type filters in search*, in Settings, General, turns it off.

Hold <kbd>Shift</kbd>, <kbd>Ctrl</kbd> or <kbd>Ctrl</kbd>+<kbd>Alt</kbd> alone for a moment and the line of key hints at the foot says what the next key would do for the current row (<kbd>Shift</kbd> on a file of yours: *Del · to the Trash*, its row tinted).

| In the panel | Action |
| --- | --- |
| / , <kbd>Ctrl</kbd>+<kbd>F</kbd> or type | Search (the field unfolds from its icon) |
| <kbd>Tab</kbd> | Switch tabs; with a path typed in the search, complete the chosen name |
| <kbd>Ctrl</kbd>+<kbd>1</kbd> / <kbd>Ctrl</kbd>+<kbd>2</kbd> | Go to the Shelf / Clipboard tab |
| <kbd>Home</kbd> <kbd>End</kbd> <kbd>PgUp</kbd> <kbd>PgDn</kbd> | First or last row (search empty), a page up or down |
| <kbd>Ctrl</kbd>+<kbd>A</kbd> | Tick every row shown; again to untick them (on a picture with text, search empty: select its text) |
| **+** or <kbd>Ctrl</kbd>+<kbd>O</kbd> (Shelf tab) | Add files with DMS's file picker |
| Right-click on the USB drive's tile, or <kbd>Menu</kbd> with the keys on it | *Open*, *Format…* (its sheet, then a confirmation), *Eject* |
| <kbd>Ctrl</kbd>+<kbd>V</kbd>, search closed | Put what the clipboard holds on the shelf: files, a picture or a text |
| The sweep icon in the header | Clear the tab: press it, then *Clear all?* within 4 seconds. Pinned items stay, your files too; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings the rows back |
| The queue button (Clipboard tab) | Start or stop the paste queue |
| The eye button (Clipboard tab) | Private mode: nothing copied is kept for 10 minutes; it counts the minutes left, a click ends it |
| With rows ticked | A bar offers *Drag all* (shown as *Drag 7* with the first items fanned: drag it, a click only says so), *ZIP*, *Merge PDFs*, *Join texts*, *Compare*, *Rename…* or *Apply to all…*, as the ticked rows allow |
| <kbd>F1</kbd> | Show or hide every key of the panel |
| <kbd>Esc</kbd> | Close the key sheet, the preview, the search, untick the rows, then close the Island |

| Dragging onto the Island | Action |
| --- | --- |
| Drop on a line of the drop pane | Run its first choice, the one used last; several files, each one in turn (two at a time) |
| Rest on a line | Open its choices under it |
| Rest on another row while dragging | It joins the drag; a drop on it makes a ZIP of them |
| <kbd>Alt</kbd>+a digit | The same pane from the keys: run a line, or open it and pick its choice |
| Drop anywhere else | Put it on the shelf |

By default an item stays on the shelf for 24 hours and the shelf empties when the session ends; a pinned item stays until you remove it. These, the secret detectors and their delays, the quality of results, where results go and where Shelf opens are in **Settings → Plugins → Shelf**. The full tour is in the **[user guide](docs/GUIDE.md)**.

### Command line

```sh
dms ipc call shelf toggle shelf       # open the Shelf tab, or close it if it is shown
dms ipc call shelf toggle clipboard   # same for the Clipboard tab
dms ipc call shelf open clipboard     # open on a tab, never close
dms ipc call shelf status             # JSON: Islands found, open, tab, window... never clipboard content
dms ipc call shelf queue start        # the paste queue: start, stop, next, status (counts only)
dms ipc call shelf add "$PWD/file"    # shelve a file or folder (an absolute path), as a drop would
dms ipc call shelf paste 2            # paste the 2nd newest entry; a word pastes the pinned entry of that name
dms ipc call shelf private on         # private mode: nothing copied is kept for 10 min (off ends it)
dms ipc call shelf usb                # show the plugged USB drive's card in the Island again
dms ipc call shelf renameNew          # rename the new file the Island's card shows (SHELF_NO_CARD without one)
```

The new file's card never takes the keyboard by itself, even when it opens under the pointer: what you type goes on to your app. Move the pointer onto the card and it has the keys while the pointer stays there: <kbd>F2</kbd> renames, <kbd>Delete</kbd> moves the file to the Trash, <kbd>Esc</kbd> folds the card, and the arrows walk its menu. They go back to your app a moment after the pointer leaves, unless a name is being typed or the menu is open; a click on the card keeps them until it folds. To rename the file just made from any app, bind `renameNew` to a key of your own, for instance in **niri**:

```kdl
binds {
    Mod+F2 { spawn "dms" "ipc" "call" "shelf" "renameNew"; }
}
```

The `shelf` target has more commands, for working on Shelf only: see [Developer commands](docs/DEBUGGING.md#developer-commands).

## Privacy

- **No telemetry, and the network only when you ask.** The network is used by DMS's `dms dl`, when a song you preview has no lyrics in its tags or beside it and *Online lyrics* is on (LRCLIB gets its title, artist, album and length, never the file or its name); by rclone, when you send to the cloud or ask for its remotes, and, once rclone has a Proton Drive remote, when the Shelf tab opens (its quota, at most every ten minutes), when you browse the drive and when a drag of a file starts over the panel (its root is read ahead); by KDE Connect, when you send to a device or when the Shelf tab opens (which devices are reachable); and by `scripts/translate.py` when you press *Install translation* or *Download* (PyPI, download.pytorch.org, Argos Translate's index and models). Links open in your browser only when you click them. The QR code is made by Shelf itself.
- **Programs Shelf starts**, each with a fixed list of arguments. A few steps run `sh -c` with a fixed script, the paths and names passed as its arguments, never written into the script: reading the clipboard (`wl-paste` under `timeout`, cut by `head -c` or written to a file for a picture) and checking that copied files can still be read (`core/Clip.js`); the sizes of shelf files (`stat -L`, `store/ShelfStore.qml`); the track numbers of a music folder (`ffprobe`, `core/Music.js`); a `.deb`'s control file (`ar p` into `tar`, `core/peek/Box.js`); the check of which tools are installed (`command -v`, `run/Tools.qml`); and a copied command you run, in your terminal (the command in its environment). `sh` also runs `scripts/cache.sh`:
  - when you press a file row, in case you drag it: `python3 -I` with `scripts/portal.py`, which hands the file to the document portal, so a Flatpak app can open it; it ends after 60 s;
  - from a row's menu, when `kdeconnect-cli` is installed: `kdeconnect-cli -a --id-name-only` each time the menu opens, to list the reachable devices; `kdeconnect-cli --device=… --share=FILE` or `--share-text=TEXT` when you pick *Send to*. The text sent is in that program's arguments while it runs, where every account on this machine can read it, so a secret is never offered a device (its QR code stands in). *Save a copy…* runs `test -e`, then `cp -n -T`, never over a file. The QR code's *Copy image*, *Save as PNG…* and *Put on the shelf* first write its picture, drawn by Shelf, into a new folder of `~/.cache/dms-shelf/` (`install -d`, then `sh` with `scripts/cache.sh`, its bytes on standard input), which the next start sweeps;
  - when you run an action: that action's tool from the [requirements](#requirements) (`ffmpeg`, `ffprobe`, `7z`, `python3` with `scripts/hash.py`, `tesseract`, `gs`, `pdftoppm`, `pdftotext`, `qpdf`, `exiftool`, `soffice`, `pandoc`, `udisksctl`, `gdbus`, `xdg-open`, `kdeconnect-cli`, `lp`);
  - when you run a copied command: your terminal, only after you press *Run*;
  - when you compare two ticked texts: `python3 -I` with a short built-in script (difflib), both texts as JSON on its standard input, each cut past about 1 MB; never for a secret. A shelf text file is read first with `head -c 4000000`;
  - for translation ([guide](docs/GUIDE.md#translation)), only while *Offer translations* is on: at load, `unshare -rn true` (can a program run without network?) and Shelf's own Python with `scripts/translate.py status`, which lists the language models on the disk. When you press *Install translation* or *Download*: `python3 -I` with `scripts/translate.py install` or `model`, which uses the network to fetch Argos Translate from PyPI (and PyTorch's CPU build from download.pytorch.org) and the language models from Argos's index (with `dms dl`), into `~/.local/share/dms-shelf/translate/`; no text of yours is part of it. When the pane shows a text in another language, and only then: that Python with `scripts/translate.py serve`, inside `unshare -rn` (a network of its own, with no way out) where the kernel allows it, the text on its standard input (its first 5 000 characters), never in an argument; it is let go after two idle minutes. Never for a secret, code, a link or a path. Translations are kept in memory only. *Remove* in Settings: `rm -rf` of that one folder;
  - when the Clipboard tab's pane shows an entry that is code: `bat` with fixed arguments and the entry's text on its standard input (its first 500 lines, 64 KiB at most), once per entry and never at rest; the same for each code block of a Markdown note open in the editor, the block's code on its standard input, once per block and again only when you change it; for YAML also `python3 -I` with a short built-in script that checks it with PyYAML, the text on its standard input; the same script prints a tidy copy when you press *Format*. Never for a secret, a 2FA code or an entry marked sensitive;
  - for the places of the Shelf tab, each time their row shows (the panel opens on that tab, a place closes) and on <kbd>F5</kbd>, at most every 2 s: `find -H` one level of your Downloads and of `Pictures/Screenshots` (names, sizes and dates, never a content), `cat` of `~/.local/share/recently-used.xbel` then one `find` on the files it names, `lsblk -J` for a mounted USB drive, `kdeconnect-cli -a --id-name-only` when it is installed (5 s at most), `rclone listremotes --long` until a Proton Drive remote is known, then `rclone about REMOTE: --json` at most every ten minutes. When you go into a folder of a folder's wide preview (<kbd>→</kbd>): `stat` then `find -H` of that one folder on this computer, or the `rclone lsjson` below for a folder of the drive not read yet; a file there is read only once you open its preview, as a shelf file is. When you open a place: `find -H` of the folder shown, or `rclone lsjson REMOTE:FOLDER` (60 s at most) with one `find` of that folder's downloads in `~/.cache/dms-shelf/drive/`; the same `rclone lsjson` of the drive's root when a drag of a file starts over the panel. When you open, keep, copy, drag or preview (<kbd>Space</kbd>, up to 5 MiB) a file of the drive: `install -d -m 700`, then `rclone copyto REMOTE:FILE` into that folder. `rclone copyto` back to the drive only after you confirm *Send back to Proton*, or when you put a file in one of its folders. `test -e` then `cp -n -T` when you drop a file on Downloads or a USB drive, `kdeconnect-cli --share=FILE` on the phone; `udisksctl mount -b PARTITION -o ro,noexec,nosymfollow` when you click *Mount* on a USB drive (without `ro` for a drive you trusted, and without the click when *Mount trusted drives when plugged* is on; only FAT, exFAT, NTFS and ext4), `udisksctl unmount` then `power-off` when you eject; `rclone about` again, then your terminal with `rclone config update REMOTE --all` if the session is still refused, when you press *Reconnect*. After the drive's first ask: `mkdir -p -m 700` and `chmod 700` of `dms-shelf` in your session's runtime folder, `rm -f` of a `rclone.sock` left there, then one `setpriv --pdeathsig TERM -- rclone rcd --rc-addr unix://…/rclone.sock` that runs until DMS ends (no network port; a password made in memory reaches it through its environment only). From then on `about`, `lsjson`, the drive's *Delete*, *New folder* and a file's *Rename* or *Move* are `rclone rc --unix-socket` asks to it (`rc/noop` while it starts, `fscache/clear` on *Reconnect*), and plain `rclone` again whenever it cannot be reached; a download, a folder brought down, *Send back to Proton* and a file sent to the drive are its jobs (`operations/copyfile`, `sync/sync`), asked `job/status` and `core/stats` each second while they run, `job/stop` on <kbd>Esc</kbd>. The drive's file names are kept in memory only, until the shell ends;
  - when you type a path in the Shelf tab's search (one that starts with `/`, `~` or `file://`): `find -H` one level of the folder it names (names, sizes and dates, never a content), once the typing has rested 150 ms in that folder, and again only when it reaches another one; never deeper. The entries are only matched in memory, and none is read for a preview until you choose it (<kbd>↑</kbd> <kbd>↓</kbd>, the pointer or <kbd>Enter</kbd>). <kbd>Enter</kbd> on a folder browses it as a place, read the same way;
  - for the cloud: `rclone listremotes` and `rclone backend features` the first time you rest on *Share* or send a file (a drag only passing over it starts nothing), `rclone copyto` and `rclone link` when you send (and at the end of *Ready to share*, after `ffmpeg` and `exiftool` made and cleaned its copy), and your terminal with `rclone config` when you press *Set up in a terminal*;
  - after an ISO's checksum: `file -b` of the image and, for an ISO 9660 image, `dd if=IMAGE bs=1 skip=33581 count=16 status=none`, which reads its creation date (16 bytes), for the action card;
  - when you press *Convert* or *Shrink* on a copied picture: the picture is written to a new file in `~/.cache/dms-shelf/` (`install -d`, then `sh` with `scripts/cache.sh`, its bytes on standard input), the action's tool runs on it, then `realpath` and `rm` delete it;
  - for *Flash to USB…* on an ISO: each time the drive list opens or you press *Look again*, and twice more right before writing, `realpath -e` and `stat -L` of the image, `findmnt -n -v -o SOURCE -T` for the filesystem it is on, and `lsblk -J -b -o NAME,PATH,SIZE,MODEL,VENDOR,TRAN,RM,HOTPLUG,TYPE,MOUNTPOINTS,PKNAME,RO,SERIAL,ID-LINK` (read only). After you confirm: `udisksctl unmount -b PARTITION --no-user-interaction` for each mounted partition of that stick, then `python3 -I` with `scripts/flash.py`, which runs `pkexec /usr/bin/python3 -I scripts/flash.py --guard /dev/disk/by-id/LINK SIZE SERIAL -- /usr/bin/dd if=IMAGE of=/dev/disk/by-id/LINK bs=4M conv=fsync,nocreat oflag=direct status=progress` (it asks for your password; the prompt names `python3`) and stops it when you press *Cancel*. As root, the guard runs `lsblk -J -b -d -o SIZE,SERIAL` on the disk that name leads to and starts `dd` onto it only when the size and serial are the ones you confirmed; a stick swapped during the password prompt is never written. *Verify* runs the same checks, then `scripts/flash.py --hash BYTES` with `pkexec /usr/bin/dd if=/dev/sdX bs=4M iflag=count_bytes count=BYTES status=progress`, and `python3` with `scripts/hash.py` on the image;
  - for *Format…* on a USB drive: `lsblk -J -b -o NAME,PATH,SIZE,MODEL,VENDOR,TRAN,RM,HOTPLUG,TYPE,MOUNTPOINTS,PKNAME,RO,SERIAL,ID-LINK,LABEL,FSTYPE` (read only) each time its sheet opens and after a format that stopped. After you confirm: `python3 -I` with `scripts/format.py`, whose job (the drive, the format, the name, the passphrase if you set one) comes on its standard input, never in its arguments. The script talks to UDisks2 on the system bus, as GNOME Disks does: it checks the drive again there (removable, on USB, not a system drive, the size and the `/dev/disk/by-id` name you confirmed, nothing of the running system mounted from it), unmounts what is mounted from it and locks an unlocked volume, formats (`Block.Format`; for the whole drive a new table, then `PartitionTable.CreatePartitionAndFormat`), then unlocks and mounts the new volume (`noexec`, `nosymfollow`). polkit decides whether a password is asked; there is no `pkexec`, and nothing of Shelf runs as root. The passphrase is in no command line, log, toast or file;
  - when you press *Install*: `pkexec` with your package manager (`dnf install -y`, `apt-get install -y`, `pacman -S --needed --noconfirm` or `zypper --non-interactive install`) and that tool's package (for `tesseract`, with the language packages of your languages, those of the *Text languages* setting or your system's and English, and `tesseract-osd`); the language pack a picture needs, offered by its **Text** button or in Settings, Tools, installs the same way; *Install all*, in Settings, Tools, runs it once with every missing package, so one password prompt;
  - at load and after an install: a check of which tools exist (`command -v` for each), then `tesseract --list-langs` for the languages it has;
  - while *Show new files above the shelf* is on (on by default; Settings, Places): one `find -H` of your Pictures, Videos and Downloads folders (and of the folders you added) that lists the folders there, then `gio monitor --` on Pictures and Videos, the folders right in them, and Downloads, which prints the names of the files that change there; for a file made since, `find` reads its type and size (never its content) until the size holds. Nothing is kept on disk;
  - while *Put new screenshots on the shelf* is on (off by default): `gio monitor -- ~/Pictures/Screenshots`, which prints the names of the files that change there; a new picture lands on the shelf;
  - when you copy a file: `python3 -I` with `scripts/clip.py`, the file's path, its URI and nothing else on its standard input. It holds the clipboard and stays until the next copy replaces it, even after the shell ends; it opens a file only when it is one picture, to hand its bytes to the app that pastes it, and passes the files to the document portal for Flatpak apps. Where it cannot run: DMS's own `clipboard.copyFile`, or `wl-copy --type text/uri-list` for several files;
  - when you press <kbd>Ctrl</kbd>+<kbd>V</kbd> in the panel: `timeout 5 wl-paste --list-types`, then one read of the clipboard, never both: `timeout 10 wl-paste --type TYPE | head -c` for a text or a list of files (1 MiB at most), or `timeout 30 wl-paste --type image/…` straight into a new file (0600) of `~/.cache/dms-shelf/` for a picture. For copied files, one `sh` loop of `[ -r FILE ]` that tells which ones can be read, and `python3 -I` with a three-line built-in script that reads the real path behind a document portal's path (its `user.document-portal.host-path` attribute). A password manager's copy is not read;
  - while the plugin runs: `stdbuf -oL udevadm monitor --udev --subsystem-match=block`, which prints only block-device events (a USB drive plugged or pulled, never a file), so a drive's tile shows without the panel opening again; when it dies after running a while it is started again;
  - after you press Play on a song: `mpv --no-config`, driven over a socket in `$XDG_RUNTIME_DIR/dms-shelf/`, which outlives the panel (the music plays on) and is stopped after ten idle minutes or when DMS exits;
  - while the plugin runs: `wl-paste --watch wl-paste --list-types`, which prints only the MIME types of each new copy (the regular clipboard; the primary selection only for tests), never its content. It counts the copies, so that <kbd>Ctrl</kbd>+<kbd>V</kbd> knows a picture or a text it already took. While the password-manager watch is on, when a copy carries `x-kde-passwordManagerHint`, one `wl-paste --no-newline --type text` reads its text, which is kept in memory as a secret. If `wl-paste` keeps dying at start, the watch retries after 2 s, 4 s and so on, and stops after 7 quick deaths in a row;
  - for the shelf's own files, all inside `~/.cache/dms-shelf/`: `install -d` makes that folder (0700) before a copy; `install -m 600` copies a dropped file there when it has no stable original; `sh` with `scripts/cache.sh` writes dropped or pasted text, or picture data, into a new file there; `find` lists that folder at load, so files no item uses are removed; `realpath` and `rm` delete such a file, or an action's failed result, only when it resolves inside that folder; `mkdir` makes an action's output folder there;
  - at load: `mkdir` of an empty `dms-shelf` folder in your session's runtime folder (`$XDG_RUNTIME_DIR`), which tells a new session from a plugin reload;
  - when you drop a file, and for the shelf's items each time the panel opens: `stat` reads its size and type, never its content;
  - on the Shelf tab: `gio open` (or `xdg-open` where `gio` is missing) when you open a row or a folder's entry; `gdbus call` to your file manager's `org.freedesktop.FileManager1.ShowItems` for <kbd>Ctrl</kbd>+<kbd>Enter</kbd> and *Show in folder*; `stat` (the file's device and inode, never its content), `mv -n -T`, then `stat` again when you rename a row's file with <kbd>F2</kbd>, and before a rename of several files one `find` that tells which of the new names exist; `cat` reads a dropped link or text back from its file in `~/.cache/dms-shelf/` when you open, copy or run an action on it; `stat` and `find` (one level, through a symlinked folder) to list a folder, `7z l` to list an archive, for the preview;
  - on the Shelf tab and in a place, when you select a file, and only then: `stat -L` for its date and size, then `head -c 65536` (Markdown and text), `bat` (code: the file's path, its first 500 lines), `head` then `jq` (JSON), `tail` and `wc -l` (a log), `pandoc --sandbox` (office documents, its answer cut at 64 KiB), `soffice --headless --convert-to pdf` with a profile of its own under `~/.cache/dms-shelf/` (an office document, when LibreOffice is installed, 30 s at most), `pdfinfo` and `pdftoppm` (one PDF page at a time); `exiftool -j` (a picture); `ffprobe`, and `ffmpeg` for a video's frames, a song's cover, loudness, waveform and spectrogram; `head` for the `.lrc` beside a song; `7z l` (an ISO, an archive), `rpm -qip` and `rpm -qlp` (an RPM), `ar` and `tar` (a DEB's control file), `head -c 16384` (a Flatpak reference), `fc-scan` (a font), `du -sb` (a folder, 5 s at most), `file` and `od` (any other file). Every picture they make is a PNG under `~/.cache/dms-shelf/preview/`. A video plays through Qt's own player, inside the shell, and a song through `mpv` (started without your own mpv configuration, driven over a socket in a folder of yours alone under `$XDG_RUNTIME_DIR`), only when you press Play. What still runs stops when you select another row. The 20 last previews stay in memory; a link in a rendered document opens only when you click it, and only a web or mail link;
  - on both tabs, when you select a picture and `tesseract` or `zbarimg` is installed, and only then: 0.3 s later, `zbarimg --quiet --xml --nodbus -Sdisable -Sqrcode.enable -- PICTURE` looks for QR codes (where `zbarimg` is installed; `--nodbus` where it knows the option, so a code is never broadcast on D-Bus), then, where `tesseract` has its script detection, `tesseract PICTURE stdout --psm 0` names the script of its text, and `tesseract PICTURE stdout -l LANGUAGES tsv` reads its words and where they are, for you to select them on the picture. LANGUAGES are those of that script that `tesseract` has (`jpn+jpn_vert` for Japanese), or else your languages (your system's and English: `fra+eng`, then those of the *Text languages* setting it has) with Vietnamese's pack where it has it; a picture with no script named whose read goes wrong is read once more in the packs of the other scripts it has, and text written in columns (Japanese, Chinese, Korean) once more with `tesseract PICTURE stdout -l LANGUAGES --psm 5 tsv`. When those words are small (under 14 pixels tall, as in a screenshot), the picture is read once more: `ffmpeg -nostdin -y -v error -i PICTURE -frames:v 1 -vf scale=iw*3:ih*3:flags=lanczos COPY` draws a copy two or three times larger in `~/.cache/dms-shelf/` (after `install -d`), `tesseract` reads that copy, and `realpath` and `rm` delete it; without `ffmpeg`, `tesseract PICTURE stdout -l LANGUAGES --psm 11 tsv` reads the picture itself again. A shelf picture is read from its own file. A copied picture is first written to a new file in `~/.cache/dms-shelf/` (`install -d`, then `sh` with `scripts/cache.sh`, its bytes on standard input), which `realpath` and `rm` delete as soon as both have ended. What still runs stops when you select another row or close the panel, and after 20 s. The words and codes of the last 8 pictures stay in memory only, until their row leaves. Never for a held secret, a file gone missing or a made-up row. Text you copy from a picture goes to the clipboard through DMS, like any copy. A link or an address read in a picture, or held by a QR code, opens with `gio open` (or `xdg-open` where `gio` is missing), only when you select it and press its button, and only an `http`, `https`, `mailto` or `tel` one; a QR code's Wi-Fi password or sign-in key is never shown and never opened, only copied when you press Copy;
  - when you press a button of the bubble by a picture's selection, and only then: *Search the web* opens the address of the engine set in Settings, Actions (DuckDuckGo at first) with the selected text, 300 characters at most, in your browser; *Open in Maps* opens a `geo:` address in your maps app (`xdg-mime query default x-scheme-handler/geo`, asked at load, says whether there is one), or OpenStreetMap's search in your browser; *Add to calendar* writes a one-event `.ics` file in `~/.cache/dms-shelf/` (`sh` with `scripts/cache.sh`), opens it with `gio open`, and deletes it a minute later. A selection that reads as a secret is neither searched nor translated;
  - on the Shelf tab, when a PDF's page is shown, *Live Text* is on and `pdftotext` is installed, and only then: 0.3 s later, `pdftotext -bbox-layout -f N -l N FILE -` reads the words of that page and where they are, from the PDF itself, for you to select them on the page. No OCR: a scanned PDF gives no words. It stops like the read of a picture (another row or page, the panel closed, 20 s), and its words stay in memory the same way. Never for a file gone missing;
  - when you pick *Save a copy…* in a row's menu: `test -e` then `cp -n -T` into the folder you chose, with a number added to the name when it is taken; the same for *Copy to ›* and the drop pane's *Copy to*, into the folder you picked;
  - when you press <kbd>Ctrl</kbd>+<kbd>D</kbd> on a file of yours: `test -e`, then `cp -n -T` (`-R` for a folder) beside it as *name (copy).ext*, never over a file;
  - when you pick *Move to* (the palette, <kbd>Ctrl</kbd>+<kbd>M</kbd>, the drop pane): to a folder or the USB drive, `stat -L` and `chmod` as for a result next to its original, then `mv -n -T` and `test -e`, with a number added to the name when it is taken; to an account, `rclone copyto` into the folder chosen, then `dms trash put` on the file. <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s moves it back the same way, or runs `rclone deletefile` on the account's copy and takes the file out of the Trash;
  - when you press <kbd>Ctrl</kbd>+<kbd>Z</kbd> after a move to the Trash: `dms trash list --json`, then `dms trash restore` for each file, which never writes over a file;
  - when you pick *Copy contents* in a row's menu: `stat -L` for its size, then `head -c 65536` reads the file's first 64 KiB, which go to the clipboard through DMS;
  - when you pick an app in a row's *Open with ›*: that app, started by DMS with the file, as DMS's own *Open with* starts it. The list of apps comes from DMS each time the menu opens, nothing is started for it;
  - when *Where results go* is set to next to the original: `stat` reads the original's mode and `chmod` gives other accounts only the access they have to the original, then `mv -n -T` and `test -e` move the result beside its original, with a number added to its name when that name is taken.
- **Clipboard history**: read through DMS's own backend, page by page, only while the panel is open. Each new entry is also read once when it arrives, to catch a secret; a picture, a pinned entry or one over 64 KiB is never read. Shelf keeps no copy of it.
- **Secrets**: kept in memory only, never in the state file, the settings, a toast or a log, and gone when the session ends. An entry of DMS's history that is detected as a secret is deleted from that history a moment after it arrives (a setting, on by default): it sat in DMS's database for that moment. Only entries that arrive while Shelf runs are deleted, never an older one and never a pinned one. An entry you mark sensitive from its menu is deleted from that history the same way. With *Ignore copies from* (Settings, Secrets; empty by default), a copy made while one of the listed apps has the focus is deleted the same way and not kept at all. Shelf cannot see which app made a copy, only which window has the focus when DMS announces it: a copy an app makes in the background is judged by the focused window, and an ignored app focused while another copies makes that copy leave too. Passwords are recognised by their shape, in memory, by Shelf itself: no list, no network, no outside program ([how](docs/research/password-detection.md)).
- **Files**: Shelf points at your original file and copies it only when there is no stable one (a picture dragged from a browser, a file under `/tmp`), into `~/.cache/dms-shelf/` (folder 0700, files 0600). Every result is written under a new name in that folder, or moved next to its original when *Where results go* says so, never over a file. A PDF preview's pages are PNG files in `~/.cache/dms-shelf/preview/`, one folder per row, deleted when the row leaves the shelf, when they fall out of the 20 last previews, and at each load. Shelf deletes or overwrites files only inside its folder. The exceptions are yours to ask, each after you confirm: *Flash to USB* overwrites the whole USB stick you chose, and nothing else; *Format…* erases the USB drive you chose, or the one partition of it, and nothing else; a row menu's *Move file to Trash…*, or <kbd>Shift</kbd>+<kbd>Delete</kbd>, runs `dms trash put` on that file; and *Delete permanently…* (the row menu with <kbd>Shift</kbd> held) runs `rm -rf --one-file-system` on it, never on the root, your home folder or one that holds it. One asks no question: the bin of a new file's card in the Island runs `dms trash put` on that file at once. Its *Undo*, for 5 s, brings the file back, and the file is never deleted for good. *Save a copy…*, *Copy to ›* and <kbd>Ctrl</kbd>+<kbd>D</kbd> write a new file, never over one, and never move the original. An original changes only when you ask: your own <kbd>F2</kbd> rename, on a row or on a new file's card in the Island (same folder, never over another file), and *Move to*, which moves it to the folder you chose, or sends it to an account and puts it in the Trash (<kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings it back).
- **Written to disk** by DMS, on this machine only: your settings, the names and places of the shelf's items, the choice each action used last, and the names you gave to pinned clipboard entries (each with the entry's number, never its content), in `~/.local/state/dms/plugins/shelf_state.json`. Never the content of a row.
- **Toasts and logs** never hold the content of a row.

In detail: [Privacy](docs/GUIDE.md#privacy) in the user guide.

### Copy and paste files

**Copy** on a file (<kbd>Ctrl</kbd>+<kbd>C</kbd>, the palette, the card of a new file) puts the file on the clipboard for every kind of app at once: a file manager pastes the file itself, a terminal or a text field pastes its full path, and an app that takes pictures pastes a picture's own bytes (as PNG too, when it is another format). A video, a PDF or a folder is never offered as a picture. Flatpak apps get the file through the document portal.

In Claude Code, <kbd>Ctrl</kbd>+<kbd>V</kbd> attaches a copied **picture** (PNG, JPEG, GIF, WebP). It cannot attach a video or any other file: paste its path instead with <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd>, which Claude Code can then read.

<kbd>Ctrl</kbd>+<kbd>V</kbd> in the panel, with the search closed, puts what the clipboard holds on the shelf: copied files (a video of any size is only referenced, never read), a copied picture, or a text. A file, a picture or a text already taken is not added twice, a file that is gone or unreadable is said, and a secret is never added. A large picture takes a moment: a thin line above the list says the key was heard. While a place (a folder, a drive) is browsed, <kbd>Ctrl</kbd>+<kbd>V</kbd> only moves a file cut there with <kbd>Ctrl</kbd>+<kbd>X</kbd>; go back to the shelf to paste the clipboard.

Limits: this needs `python3` and a compositor with the data-control protocol (niri, Hyprland, Sway, KDE); without them the copy goes through DMS, which offers the file under the document portal's path and no plain picture. The PNG copy of a JPEG, WebP or GIF needs `python3-gobject` (GdkPixbuf); without it such a picture pastes only where its own format is taken, and Claude Code, which asks for PNG, does not attach it. A PNG file always pastes. A name with a line break pastes as two lines in a terminal. An entry of the Clipboard tab made by such an older copy still carries the portal's path.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| I want DMS's own clipboard back | `dms ipc call plugins disable shelf`; your <kbd>Mod</kbd>+<kbd>V</kbd> bind then falls back to it |
| <kbd>Mod</kbd>+<kbd>V</kbd> still opens DMS's clipboard | Bind it to Shelf, see [Bind the keys](#3-bind-the-keys) |
| <kbd>Mod</kbd>+<kbd>S</kbd> then <kbd>Mod</kbd>+<kbd>V</kbd> closes the Island instead of switching tabs | Your <kbd>Mod</kbd>+<kbd>V</kbd> bind still has the older `grep -q SHELF_OK \|\|` form: use the one in [Bind the keys](#3-bind-the-keys) |
| The Island shows DMS's clipboard view after an update of Shelf | `dms restart` (a plugin reload keeps the old copy of every file except `ShelfDaemon.qml`) |
| Shelf said it could not open and the clipboard is back to normal | Its face failed once, so DMS's view was given back until the next reload: run `dms restart`, and [report it](https://github.com/lung595/Shelf/issues/new?template=bug.yml) if it happens again |
| `dms ipc call shelf status` says `"incompatible"` above 0 | That Island lacks something Shelf needs (often after a DMS update): it keeps DMS's own view |
| The bar's clipboard button opens DMS's clipboard | It always does: only the Island hosts Shelf |
| Pasting from Shelf, a text action or the paste queue fails | Private mode is on (the eye button counts the minutes left): click it, or run `dms ipc call shelf private off` |
| A copied video does not paste in Claude Code | Claude Code attaches pictures only: paste the path with <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd>. See [Copy and paste files](#copy-and-paste-files) |
| An action is greyed out | Its program is missing: press *Install* on it, or install the package named in [Requirements](#requirements) |
| A picture's **Text** button is greyed (*Text selection needs tesseract*), or the picture has no button | Press the greyed button to install `tesseract` with the packages of your languages; a blurry or tiny text is left out rather than read wrong, and a picture where nothing was read has no button |
| Japanese, Chinese or Vietnamese text reads as nonsense, or not at all | Its language pack is missing: the greyed **Text** button, or the small button beside it in text mode, installs it (Settings, Tools, lists the packs of the scripts met). Without `tesseract-osd` Shelf cannot tell the script and offers that first. To always read a language, type its `tesseract` code in Settings, Actions, *Text languages* (`jpn`, `vie`, `chi_sim`); Settings, Tools, then offers its pack |
| *Flash to USB* says it could not tell which drive holds the image | The ISO is on a network, FUSE or loop filesystem: copy it to your home folder first |
| *Flash to USB* says the drive is not the one you chose any more | The stick was unplugged, swapped or changed since you picked it, and nothing was written: press *Look again* and pick it again |
| *Flash to USB* lists your stick greyed | The line under it says why (read-only switch, too small, holds the image, in use by encryption); a drive above 128 GB is offered with a warning |

More in [DEBUGGING.md](docs/DEBUGGING.md).

## Documentation

| File | Content |
| --- | --- |
| [docs/GUIDE.md](docs/GUIDE.md) | Full user guide |
| [docs/DEBUGGING.md](docs/DEBUGGING.md) | Checking what Shelf is doing, and reporting a problem |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each version |
| [ROADMAP.md](ROADMAP.md) | What comes next, in order |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Architecture, tests and release process, for anyone working on the code |

## Credits

The drop pane is inspired by Dropzone for macOS (the idea only, no code). The outgoing drag and its document portal transfer follow the Quick Capture plugin for DMS. The settings pieces and the test harness come from [Orbit Bluetooth](https://github.com/lung595/orbitBluetooth), the look of the figures and pills from the Dux Software Depot plugin for DMS, and its install button pattern too. The lyrics' model and their word-by-word line come from [pureLyrics+](https://github.com/lung595/pureLyrics) (same author), itself from DMS's media lyrics; both are MIT, their notices are in `docs/licenses/`. Built on [Dux Modular Shell](https://github.com/duxlabs-dev/dux-shell) ([docs](https://duxlabs.dev/docs)) and [Quickshell](https://quickshell.org).

## License

[MIT](LICENSE) © lung595

The wallpaper in the hero GIF at the top (and in `docs/media/registry.png`, the plugin browser's picture) is third-party art: it is not covered by the MIT licence. The other pictures come from Shelf's offscreen previews, with made-up rows.
