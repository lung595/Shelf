# Changelog

All notable changes to Shelf are documented here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and versions follow [Semantic Versioning](https://semver.org/).

## Unreleased

### Added

- **Move a new file to the Trash from the Island.** The new file's card has a red bin: one click moves the file to the Trash, without asking, never for good. The card then says **Moved to Trash** with **Undo** for five seconds (longer while the pointer is on it); Undo puts the file back where it was, and on the shelf if it was there.
- **More on the new file's card.** Three dots open a menu with the rest: **Rename**, the action its buttons do not show (Open, Copy or Show in folder), what Shelf does with that kind of file (a recording: To GIF, Shrink, Audio; a screenshot: Convert, Text, Shrink...; an action keeps the file on the shelf first, where its result lands), **Cloud**, and **Send to** your phone.
- **Rename a new file where it shows.** Click its name on the card: it becomes a field with the name selected, without its extension. <kbd>Enter</kbd> renames, <kbd>Esc</kbd> cancels; a name with a slash or one that already exists is refused and said on the card. Click the card once and <kbd>F2</kbd> renames, <kbd>Delete</kbd> moves to the Trash and <kbd>Esc</kbd> folds it (the card still never takes the keyboard by itself). `dms ipc call shelf renameNew` opens the field from a key of your own.
- **Drag a new file out of the Island.** Drag the card's badge (the screenshot's picture, or the file's icon) into any app.
- **Ctrl+V puts the clipboard on the shelf, from either tab.** With the search closed, <kbd>Ctrl</kbd>+<kbd>V</kbd> takes what the clipboard holds now: files copied in a file manager or in Shelf (a video of any size is only referenced, never read; a Flatpak app's portal path lands as the real file), a copied picture (saved straight to Shelf's private folder) or a text. On the Shelf tab the new row comes in on top and is selected (several files are also counted in a short message); a large picture still being written shows a thin line above the list; from the Clipboard tab a short message says what landed and the tab stays. <kbd>Ctrl</kbd> held names the key at the foot of both tabs. A file, a picture or a text already taken only pulses, files gone or unreadable are counted in one message (*2 files put on the shelf · 1 gone · 1 unreadable*), a secret or a password manager's copy is never added, an empty clipboard says so. With the search open the key pastes into the search, as in any field. Where `wl-paste` is missing, the key still takes DMS's newest history entry.
- **Offline translation.** A copied text in another language gets a small chip with its language (`EN`, `DE`...) on its row. Select it and the pane shows the text and, under it, its translation into your language, paragraph by paragraph as it comes. <kbd>Ctrl</kbd>+<kbd>T</kbd> chooses the translation, so <kbd>Enter</kbd> pastes it and <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it; the arrows button puts the translation on top. *Translate* in a row's menu and in the palette does the same for a text or Markdown file on the shelf, and for a PDF's first pages. The translator is [Argos Translate](https://github.com/argosopentech/argos-translate), installed on your first click into a folder of Shelf's own (about 1.4 GB, then 60 to 150 MB per language): nothing you copy leaves the computer, the translator runs without network access, and a secret is never translated. Settings, Translation: turn it off, pick your language, name languages never to translate, remove the engine.
- **Folders open in columns.** <kbd>Space</kbd> on a folder (on the shelf, in a place, on the drive) still shows what it holds; <kbd>→</kbd> now goes in, as a file manager's column view. <kbd>↑</kbd> <kbd>↓</kbd> choose an entry; <kbd>→</kbd> or <kbd>Space</kbd> opens it to the right: a folder lists what it holds, a file shows its own preview beside the list (a picture, a PDF page, code, music, a video, an archive, the same cards as a shelf file) with its name, format and size. <kbd>←</kbd> goes back, onto the folder just left; <kbd>Enter</kbd> opens the chosen entry in its app; <kbd>Esc</kbd> closes the preview. Below the folder previewed, a line on top says where you are and takes clicks; a click chooses, a double click opens. Hidden files are not listed, a folder is read only when you go into it, a file only when its preview opens. An empty folder, one you may not read and one that went each say so. On the drive nothing is downloaded from a column: a file that is online only shows its name and size, and <kbd>Enter</kbd> takes the place to its folder. Until you press <kbd>→</kbd> every key does what it did. The foot's hints and <kbd>F1</kbd> list the new keys.

### Changed

- **The Island's cards fill their width.** The buttons of the new file's card and of the USB drive's card are now one connected group as wide as the card, instead of a row left empty on the right under a long name. The first button is filled, the pressed one widens a little, and the cross sits on the name's line.
- **A folder lists its folders first.** In a folder's preview the folders now come before the files, each lot by name; an archive's entries stay by name.

### Fixed

- **A copied file pastes everywhere.** *Copy* on a file (the card of a new file, <kbd>Ctrl</kbd>+<kbd>C</kbd> on a row or on ticked rows, the palette, a place) now offers each app what it can use: the real file for a file manager (it used to be a document-portal path under `/run/user/…/doc/`), its full path as text for a terminal, and a picture's own bytes, plus PNG when it is another format. A video was announced as a JPEG that could not be read, which is why pasting it did nothing; nothing is announced any more that cannot be served. Several files paste in a terminal as one path per line (they used to paste as `file://` lines). Flatpak apps still get the files, through the document portal. *Copied* is said only once the clipboard really holds the file, and a file deleted meanwhile is said to be gone. Needs `python3`; without it the copy is the older one.
- **A copied picture pastes in Claude Code.** <kbd>Ctrl</kbd>+<kbd>V</kbd> there attaches the picture. Claude Code cannot attach a video or another file: <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd> pastes its path, which it can read.
- **Ctrl+V on the Shelf tab after copying a file.** It added nothing, since DMS's history keeps no usable file, and could take an older entry when the newest copy was private or too large. It now reads the clipboard itself.
- **Space right after a drop.** After dropping something on the Island, <kbd>Space</kbd> did nothing until Shelf was closed and opened again: the sheet a drag opens never had the keyboard, and the row that was current before the drop stayed current. The face now takes the keys when the drag ends, and what was dropped is the current row (the top one when several files came), so <kbd>Space</kbd>, the arrows and <kbd>Enter</kbd> act on it at once. A drop while the preview is wide or while searching closes them, so the new row shows.
- **A password prompt is no longer hidden behind Shelf.** When an action asks for your password (Flash to USB, installing a missing tool), Shelf steps aside while DMS's prompt shows, then comes back on the same tab.
- **No more crash after copying a video.** DMS keeps a copied file in the clipboard history as the file's own bytes; the Clipboard tab read a fresh recording (tens of MB) as text, which crashed the shell. Such an entry now shows no text.

## 1.7.0 - 2026-12-04

### Added

- **New files, offered above the shelf.** A screen recording, a screenshot or a download you just made shows on one line at the top of the Shelf tab, without a drop: click it (or <kbd>↑</kbd> then <kbd>Enter</kbd>) to put it on the shelf, <kbd>Shift</kbd> to open it, drag it straight into an app, or dismiss it; it goes by itself after ten minutes. Shelf looks in Pictures and Videos (and the folders right in them, where recorders and Screenshots save) and in Downloads, never deeper. A download shows only once it is whole, and what a script, a build or an archive writes (temporary and hidden files, many files within seconds) never shows. Settings, Places: the switch, each folder, and up to five folders of your own. A file moved into a watched folder from another one shows too, as a recorder's take filed in its own folder does. Deleted or renamed while it is offered, it leaves the line.
- **A new file shows in the Island.** When the Island is closed it opens a little on the file just made, as it does for a USB drive: its name, type and size, the folder it landed in, and three buttons. A screenshot: **Copy**, **Keep on shelf**, **Open**. A recording: **Open**, **Copy**, **Keep on shelf**. Anything else: **Open**, **Show in folder**, **Keep on shelf**. The cross lets it go. It folds after six seconds unless the pointer is on it, never takes the keyboard, and stays away during a drag, in Do Not Disturb and while the Island shows something else; files that land while it shows are counted on it (+1). With **Put new screenshots on the shelf** on, a screenshot lands on the shelf as before and the card says so, with **Copy**, **Open** and **Remove from shelf**, and it is never offered a second time above the shelf. Settings, Places: **Show a new file in the Island**. `dms ipc call shelf news` prints the files offered and the folders watched.

### Changed

- **Code files show coloured first.** A script, a CSV, a JSON or a config file on the shelf or in a place now opens in the same coloured card as copied code: syntax colours, its language from its name or guessed from its text, numbered lines. Click the card or press <kbd>Ctrl</kbd>+<kbd>E</kbd> to edit it there, numbered the same way; <kbd>Esc</kbd>, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> or a click outside saves it and gives the card back. Markdown and plain text still open in the editor at once, now with the same comfortable margins as the card.

### Fixed

- **Ctrl+A on the clipboard takes the whole history.** The history comes a hundred entries at a time: Ctrl+A ticked only the pages scrolled to, and Delete left the rest. It now reads every page first.
- **Ticked rows look like pills.** Rows ticked one under another no longer leave small notches against the pane.
- **The tab stays on its row.** With the pointer below the last row, the shape that joins the row to the pane no longer stretches toward it.
- **The play bar shows where to click.** At rest, a song's or a video's bar now shows its track line.
- **Ctrl+K on an empty shelf.** The empty shelf's picture no longer shows through the palette.

## 1.6.1 - 2026-12-03

### Added

- **Right-click an action for its choices.** Right-click an action button in the pane or the wide preview (**Audio**, **Shrink**, **To GIF**, **Convert**, **Cloud**…) and a small menu lists its choices, the one a plain click runs ticked: pick one to run it, and Shelf remembers it for the next click. <kbd>Esc</kbd> or a click outside closes it. A video's **Audio** now saves as MP3, FLAC, OGG, WAV, M4A or Opus, its **Shrink** offers the three sizes of the Quality setting (the setting's own stays the default), and **To GIF** makes a GIF 480, 320 or 720 px wide. From the keyboard, the same choices are in the row menu (<kbd>Menu</kbd> or <kbd>Shift</kbd>+<kbd>F10</kbd>).

### Changed

- **The pointer on its way to the pane.** Moving the pointer from a row to the pane on the right no longer selects the rows it crosses on the way: the row under the pointer is chosen once it slows down or stops there, and a click still selects at once. Moving up and down the list is as quick as before.

## 1.6.0 - 2026-12-03

### Added

- **A preview for every kind of file (Space).** Select a file and its pane shows what it holds; <kbd>Space</kbd> shows more. A JSON file comes tidied and coloured, a log opens at its end with its real line numbers. A picture tells its pixels and, wide, its camera, lens, exposure, ISO, focal length and date, and whether it holds a GPS position (never where). A video shows its length, size and frame rate, a poster frame, and a bar to look through its frames. An ISO tells its label, its system and whether it boots, with a button for its SHA-256. A ZIP, TAR or 7z shows its tree, an RPM, a DEB or a Flatpak reference what it installs. A font shows a sample at several sizes, a folder its size and count, any other file its type and its first bytes in hex. A DOCX or ODT shows its real pages when LibreOffice is installed, turned as a PDF's. Nothing is read until you select the row, and nothing it reads is ever run.
- **Songs and videos play in the panel.** Play a song or a video right in the pane or in the wide preview, on DMS's wave bar, which waves while it plays: click or drag it to go elsewhere, <kbd>←</kbd> and <kbd>→</kbd> go 5 s back or on in the wide preview. A song shows its tags and cover; wide, a studio's view: the waveform a lane per channel, the spectrogram, a ruler of time and the time under the pointer. The sound stops when you select another row or the panel hides.
- **Arrows in places, as in Finder.** In Downloads, a USB drive or Proton, <kbd>←</kbd> or <kbd>Backspace</kbd> goes up a folder, onto the one you came from, and out of the place from its root; <kbd>→</kbd> opens a folder, or widens a file's preview. <kbd>Alt</kbd>+<kbd>←</kbd> and <kbd>Alt</kbd>+<kbd>→</kbd> keep going back and forward.
- **A pill for Flash to USB.** While a stick is written, the Island shows its pill, as for **Format…**.
- **Close the card of an action.** The card of the last action on a file (a checksum, a conversion…) has a close button.

- **The system's logo on an ISO and on Format… ([#1](https://github.com/lung595/Shelf/issues/1)).** An ISO now shows the logo of the system it holds: on its row, large in the pane, at the head of **Flash to USB…** and on the card while the stick is written. Shelf reads the image's volume label and the small files that name it, without mounting it, and falls back to the file's name. **Format…** shows the logo of the system you run, on its sheet, on the drive's card and on the Island's pill. The logos come from your icon theme, in your theme's colour; nothing is bundled, and a system your icon theme has no logo for keeps the disc.

- **Edit and copy a command from its terminal card.** On the Clipboard tab, click a copied command's terminal card to edit it in place, with a caret and an accent edge. <kbd>Ctrl</kbd>+<kbd>Enter</kbd> or a click outside saves it to the same clipboard entry; <kbd>Esc</kbd> puts the text back. <kbd>Ctrl</kbd>+<kbd>E</kbd> starts the edit from the keyboard, and <kbd>Tab</kbd> then reaches the copy button. A copy button at the top right of the card, on the line of its three dots, puts the command back on the clipboard and turns into a check for a moment.

### Changed

- **A full-size wide preview (Space).** The preview now fills the whole pane, inside a soft, darkened frosted margin drawn from what it shows. The header and the row of places step aside meanwhile, and come back when you close it or start typing. A portrait PDF page fills the width: scroll or swipe through it, and on past its end to the next page. A picture fits whole, never blown up past its own pixels. Two slim bars float over it on dark glass and stay in sight while you zoom or scroll: on top, back, the name, its pill and the same actions for every kind of file (pin or keep, copy, open, the menu, and Delete last, red under the pointer); at the foot, a PDF's pages, the zoom (click it to go from the fit to the real pixels and back) and the size and age in small type, in place of the big figures. A command's terminal card takes the whole preview. In Shelf's own window, the panel grows to fit a portrait PDF page whole, a landscape picture or a document's text, up to 92 % of the screen, and shrinks back when you close it. The Island keeps the size of DMS's clipboard setting.
- **Real gestures on pictures and PDF pages.** Pinch on a touchpad or a touchscreen to zoom about your fingers; past the largest or smallest size the picture gives a little and springs back. Zoomed in, two fingers (or one finger on a touchscreen, beside its text: on a word it selects) move the picture as far as they go, and it glides on after you lift them; resting your fingers past an edge holds it there until you lift them. A double click or a double tap, even a slightly off one, goes to the picture's own pixels and back; <kbd>+</kbd>, <kbd>-</kbd> and <kbd>0</kbd> zoom smoothly in the wide preview, even while you search. Two fingers no longer zoom by scrolling: use <kbd>Ctrl</kbd> and the wheel. On a fitted PDF page, two fingers slide the page with them and turn it one page when you let go a little way on, however long the swipe, pulling on past a zoomed page's edge turns it too, and the wheel turns one page a notch, even a fine-stepped wheel. Pinch or swipe beside a narrow picture works too.
- **A tidier card for the last action.** What an action did (a checksum, a conversion, a write to a USB drive and its Verify) now sits in one rounded card, and the file's figures (its size) stand on the same grid as the drive, so every line starts on one edge. A round badge says how it stands: tinted while it works, filled with a check, a cross or a mark once it ended, grey after your own Cancel, which is no longer shown as an error. An outcome that says it all (**Verified**, **Converted to WebP**) stands alone beside it, and the share a conversion saved shows in a small pill at its end. The hash has its own line with a small copy button at its end, and nothing overlaps in a narrow panel. The card's foot holds what to do next and **Details**, which always keeps its word: **Cancel** while a stick is written or read, **Verify** once written, **Retry** after a Verify that could not end, and **Flash again** after a write that failed or was cancelled, or a stick found different. Where the buttons leave no room, **Details** takes a line of its own under them. A stick found the same has nothing left to do: reading it again is a small button beside the hash. The drive shows its name first, then its size and device, which move to the next line together when the card is narrow. A cancelled action is grey on its row too. Under **Details**, commands and log lines sit in their own boxes and break between arguments, and a long log scrolls in place under a scrollbar. In the smallest panel the card keeps to one line for the drive and its buttons drop their icons, so the preview keeps its place while a stick is written; the rest waits under **Details**.
- **A clearer actions palette (Ctrl+K).** A card on top shows what the actions apply to: the item's picture or icon, its name, its kind and size. Under the search, the actions come in sections: the item's own first, then the panel's, then a red **Danger** section with Remove, Format… and Clear. The rows are lower, and the places to move or copy a file to sit behind one **Move to…** and one **Copy to…** line (or <kbd>Ctrl</kbd>+<kbd>M</kbd>, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd>), so a file's palette fits without scrolling in a large panel; typing still finds every place. **Copy path** is listed once. The **Danger** section stays in sight under the list, even while the list scrolls.

### Fixed

- **The copy of a command's terminal card.** Its check mark showed on the click, before the copy was made; it now waits until DMS took it, with <kbd>Ctrl</kbd>+<kbd>C</kbd> too.
- **Space after a click.** Since DMS 2.1.2 a button keeps the keyboard once clicked, so <kbd>Space</kbd> pressed that button again instead of widening the preview, on the shelf, in a place and on the clipboard. A button of the panel now gives the keys back once the click is done: to the search, so <kbd>Enter</kbd> then opens the current row and no longer clicks the button again; or to the field that had them, the editor's text or its find bar.
- **Actions palette with the mouse.** A click on an action of the Ctrl+K palette now runs it, and the row under the pointer lights up. Before, only the keyboard worked.
- **Overlapping icons and pills in a place's pane.** While a folder such as Downloads was browsed, the shelf's own pane was drawn under the place's pane, so pills (PART over ISO), the big icon and the action buttons showed two glyphs at once.

## 1.5.1 - 2026-12-03

### Fixed

- **Swipe Back in the Island's panel.** The panel opened on the Island now tells the swipeBack plugin it is open from the first time, not only after Shelf's own window had opened once.

## 1.5.0 - 2026-12-03

A USB drive is handled from the Island, and can be formatted from Shelf.

### Added

- **Places settings.** A new *Places* page in the settings. It shows or hides each tile, moves tiles up or down the row, and turns the line under tile names off. It also sets what a USB drive does when plugged, and lists the drives you trust.
- **USB drive when plugged.** The Island opens a little on a card for the drive: its name, make and size, and three buttons, *Mount read-only*, *Trust and mount* and *Ignore*. You choose right there, with no notification to click first. Nothing is mounted until you click. A drive you do not know is mounted read-only; *Trust and mount* mounts it normally, now and every time after, and *Mount trusted drives when plugged* skips the click for those. Once the drive is mounted the same card turns to *Open* and *Eject*, then the Island closes by itself after a few seconds; <kbd>Esc</kbd> or a click elsewhere closes it at once. No program can run from a drive, and only FAT, exFAT, NTFS and ext4 drives are mounted: any other is shown as not supported. A drive plugged while the screen is locked waits until you unlock it. Where the Island is busy or Shelf opens in its own window, a notification offers the same buttons.
- **Format a USB drive.** *Format…* is in the menu of the drive's tile (right-click), in the palette (<kbd>Ctrl</kbd>+<kbd>K</kbd>) while you are inside the drive or the keys are on its tile, and on the Island's card. Its sheet offers exFAT (selected first), FAT32, NTFS, ext4 and btrfs; a format whose `mkfs` tool is missing is greyed, with *Install*. You can name the volume, encrypt it with a passphrase (LUKS), fill the drive with zeros first (slow; its progress shows), and take the whole drive (a new GPT table with one partition) instead of the current partition only. *Format…* then asks in a red dialog that names the drive, *Cancel* selected: nothing is erased before its yes, from the Island's card too. UDisks does the work, as GNOME Disks does, without `pkexec`. Only a removable drive on USB can be formatted, never an internal disk, never the one the system runs from. Once done the new volume is mounted and opens in the panel. See [Formatting a USB drive](docs/GUIDE.md#formatting-a-usb-drive).
- **Format progress outside its sheet.** Close the sheet while a drive is formatted and the drive's tile keeps a wave bar under its name, with the step (*Erasing 42 %*, *Formatting…*, *Mounting…*). Meanwhile the tile neither opens nor ejects the drive: a click shows the sheet again. Inside the drive, a card takes the place of its files, with the same bar and *Cancel*; cancelled or failed, it says what that left, with *Back* and *Format…*.
- **Format progress on the closed Island.** While a USB drive is formatted, the closed Island shows the step and a wave bar: it fills to the share done, or waves along its whole length while the step tells none. A click on it opens the format's sheet. Once the format is done or stopped, the Island goes back to its usual face.
- **Back and forward buttons.** The mouse's side buttons go back or forward in a place. The touchpad swipe now comes from the [Swipe Back](https://github.com/lung595/swipeBack) plugin, everywhere, Shelf's panel included: Shelf tells it when the panel is open (`takesSideButtons`).
- **Settings button.** A gear in the header, right of +, opens the *Places* settings.
- **Edit text in the panel.** A text file on the shelf (.txt, .md, .conf, .json, .sh, .py…), a dropped text and a copied text open in an editor, as in DMS's Notepad. Changes save by themselves a moment after you stop typing, and at once with Ctrl+S. Ctrl+Z undoes, Ctrl+Y or Ctrl+Shift+Z redoes, Ctrl+F finds. Markdown shows as in Obsidian's live preview: titles, bold, links and task boxes are drawn, and their marks come back on the line you edit. A click on a task box ticks it. Files over 1 MiB and binary files stay read-only. Copied code keeps its coloured view.
- **Select files in a place.** In Downloads or any other place, rows can be ticked as on the shelf: Ctrl+click, the check, Ctrl+Space, Shift+Up or Down, and Ctrl+A for every row shown. Del moves the ticked files to the Trash after one question, Shift+Del deletes them for good after a warning, and Ctrl+C copies them. Files that cannot be deleted from there are left and named in the question. Esc clears the ticks.

### Changed

- **A quieter foot.** The key hints at the bottom of the panel are smaller, with lower keys and more room between them. <kbd>Ctrl</kbd> <kbd>K</kbd> *Actions* now sits at the bottom right whatever the hints say; a click on it opens the palette, as the keys do. On a narrow panel the hints on the left give way to it.

### Fixed

- **Commands pasted with a prompt.** A copied `! sudo …` or `user@host:~$ sudo …` is a command again, with its terminal background and *Run*. *Run* leaves the prompt out.

## 1.4.0 - 2026-12-02

A file of a place goes straight to another place, without the shelf.

### Added

- **Send a file of a place without the shelf.** A file dragged from a place shows the drop pane's *Send to*: the other places, the USB drive, the phone and Proton Drive. Let go on one and the file is copied there from where it is; it is not added to the shelf.

## 1.3.0 - 2026-12-02

Places: your folders, Proton Drive, a USB drive and a phone, browsed in the panel; a drop pane that says what a drop will do; and the palette.

### Added

- **Places.** A row under the header of the Shelf tab: Recents, Downloads, Screenshots, Proton Drive (an rclone remote, with its quota), a USB drive while one is mounted (with *Eject*) and a phone while KDE Connect reaches one. A click opens the place in the panel: <kbd>Enter</kbd> into a folder, <kbd>Backspace</kbd> up, <kbd>Esc</kbd> back to the shelf, typing to filter, <kbd>Ctrl</kbd>+<kbd>S</kbd> to keep a file on the shelf. The mouse's back button goes up a folder, then out of the place; its forward button goes back down, and on the shelf opens the place last left again. See [Places](docs/GUIDE.md#places).
- **Proton Drive in the panel.** A folder read before shows at once and is read again behind; a file comes down before it opens, is kept or leaves by drag; a copy you changed is sent back only after you confirm. Its file names stay in memory.
- **The drop pane.** While something is dragged over the Island, a pane beside the rows lists what a drop can do in the palette's words: *Actions*, *Image* (or *More*, or *Group* for several rows) and *Send to*, where every place, phone and account is once. *Send to* opens on a *Copy* | *Move* switch: rest on a side, or press <kbd>Alt</kbd>+<kbd>M</kbd>, to pick it. A drop on a line runs its first choice; resting on it opens its choices; *Other…* opens the palette on *Copy to* or *Move to*. A ticked row dragged carries every ticked row; another row rested on joins the drag and a drop makes a ZIP. Hold <kbd>Alt</kbd> for the same pane with a digit on each line. See [Dropping onto the Island](docs/GUIDE.md#dropping-onto-the-island).
- **A folder of the drive for what you send.** The drive in the drop pane's *Send to*: rest on it and it opens under the drag, its folders too; or drop at once and choose the folder from the keys, the recent ones first. *Put here* (<kbd>Ctrl</kbd>+<kbd>Enter</kbd>) sends to the folder shown. While a drag is held in the drive, resting on the header's back arrow goes up a folder, and out of the drive from its root.
- **New screenshots on the shelf.** *Put new screenshots on the shelf* (Settings, General, off by default) watches the Screenshots folder with `gio monitor` and adds each new picture. See [Places](docs/GUIDE.md#places).
- **Drop on a place**: a file is copied to Downloads or to the USB drive, never over another, or sent to the phone.
- **The palette.** <kbd>Ctrl</kbd>+<kbd>K</kbd> lists every action of the row, or of the ticked rows, and the panel's own, filtered as you type, in the preview's place. <kbd>Ctrl</kbd>+<kbd>M</kbd> opens it on *Move to*, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd> on *Copy to*; there, <kbd>←</kbd> with nothing typed gives the keys back to the rows. See [The palette](docs/GUIDE.md#the-palette).
- **Move to.** A file goes to a folder, the USB drive or an account at once, its row outlined in dashes on the way; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s moves it back, or deletes the account's copy and takes the file out of the Trash.
- **Passwords are caught.** A copied word that looks generated (`hT7pVxa3QmK9dE`, `x7#Kq!2mPz9L`) is held and masked like a key, without a password manager's hint; names, file names, versions, hashes and code are left alone. A *Passwords* switch in Settings, Secrets turns it off. See [Secrets](docs/GUIDE.md#secrets).
- **Ignore copies from.** A list of app ids in Settings, Secrets (empty by default): a copy made while one of them has the focus leaves DMS's history and is not kept. The focused window stands in for the copying app. See [Secrets](docs/GUIDE.md#secrets).
- **Print** a picture, a PDF or a document (`lp`, package `cups-client`), and **extract pages** of a PDF (first, last, odd, even), from the row menu or the palette.
- **A file manager's keys.** <kbd>Ctrl</kbd>+<kbd>A</kbd> ticks every row shown (again unticks them), <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> tick on from the current row, <kbd>Home</kbd> <kbd>End</kbd> <kbd>PgUp</kbd> <kbd>PgDn</kbd> move, <kbd>Backspace</kbd> with the search closed removes as <kbd>Delete</kbd> does, <kbd>Ctrl</kbd>+<kbd>F</kbd> searches, <kbd>Ctrl</kbd>+<kbd>1</kbd> <kbd>Ctrl</kbd>+<kbd>2</kbd> pick the tab, <kbd>Ctrl</kbd>+<kbd>O</kbd> adds files, <kbd>Ctrl</kbd>+<kbd>D</kbd> duplicates a file of yours beside it (*name (copy).ext*), and <kbd>Ctrl</kbd>+<kbd>Enter</kbd> on a copied path shows its folder.
- **`add` and `paste` from the command line.** `dms ipc call shelf add "$PWD/file"` shelves a file, from a script or a file manager's menu (Nautilus and Dolphin examples in the guide). `dms ipc call shelf paste 2` pastes the 2nd newest entry, `paste NAME` a named pinned entry, for key bindings. See [Keys and command line](docs/GUIDE.md#keys-and-command-line).
- **Move to Trash and Delete permanently**, from the row menu of a file or folder of yours, each after a confirmation that names it; <kbd>Shift</kbd> held in the menu turns the first into the second. <kbd>Shift</kbd>+<kbd>Delete</kbd> moves the file, or the ticked files, to the Trash; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s takes them out again.
- **A file is never added twice.** Dropped or picked again, its row is not doubled: the list goes to it and marks it for a moment.
- **A modifier held alone says what its keys do.** Hold <kbd>Shift</kbd>, <kbd>Ctrl</kbd> or <kbd>Ctrl</kbd>+<kbd>Alt</kbd> and the foot shows what the next key would do on the current row.
- <kbd>/</kbd> opens the search, its key shown beside the icon.
- **Search the clipboard by type.** A search that starts with `is:image`, `is:text`, `is:long`, `is:link`, `is:color`, `is:code`, `is:json`, `is:path`, `is:email` or `is:command` shows that type only, its pill in the field. A *Type filters in search* switch in Settings, General (on). See [The Clipboard tab](docs/GUIDE.md#the-clipboard-tab).
- **A file dropped straight on *Share* only passes through the shelf**: its row shows the send, then leaves; a failed send stays for *Retry*.

- <kbd>Ctrl</kbd>+<kbd>C</kbd> on a Clipboard row puts that entry back on the clipboard.
- <kbd>Ctrl</kbd>+<kbd>S</kbd> with rows ticked pins them all, or unpins them all when every one is already pinned.
- While the Clipboard search has words, <kbd>Ctrl</kbd>+<kbd>K</kbd> also offers *Clear N matching* once the results are in (loaded, unpinned entries; <kbd>Ctrl</kbd>+<kbd>Z</kbd> for 5 s). *Clear the history* stays.
- Hovering a row whose name is cut short shows the full name.
- Copied code shows as code in the Clipboard list: code icon, monospace title, *Code* in its status line (never for secrets).

### Changed

- The drop pane replaces the row of action tiles, and its *Move to* moves the file itself (<kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings it back). The fill that showed an action's progress on its tile is gone: the row and the pane's card still show it.
- The foot's hint line says *Ctrl+K actions* in place of *Space expand*; <kbd>Space</kbd> stays on the F1 sheet and in the palette.
- <kbd>Ctrl</kbd>+<kbd>C</kbd> on a shelf row says *Copied* on the row, with a sheen, in place of a notification while the panel is open.
- *Install* uses the package manager it finds (`dnf`, `apt-get`, `pacman` or `zypper`) and that manager's package names; where it knows none, Settings, Tools says *Install X with your package manager*.
- **A name already taken in the cloud.** The same file already in `Shelf/` counts as sent; another file of that name is replaced (Proton Drive and Google Drive keep the old one as a revision), where the send used to stop.
- With a Proton Drive remote in rclone, the Shelf tab asks the drive for its quota when it opens (at most every ten minutes) and reads its root when a drag of a file starts over the panel. See [Privacy](README.md#privacy).

- <kbd>Ctrl</kbd>+<kbd>K</kbd> lists the item's own actions before *Move to* and *Copy to*; in the <kbd>Ctrl</kbd>+<kbd>M</kbd> picker, *Another folder…* starts with a capital, and <kbd>Ctrl</kbd>+<kbd>M</kbd> (or <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd> in *Copy to*) pressed again runs the selected place.
- Folder and archive previews sort names naturally: f2 before f10, accented names next to their letter.

### Fixed

- <kbd>Ctrl</kbd>+<kbd>Z</kbd> after *Move to the Trash* brings the file back even when the desktop's Trash listing (gvfs) has not caught up: the home Trash is read from its own files first.
- A click beside a picture's selected text lets the selection go: on the picture zoomed in, on the space around it, or anywhere on the pane.
- A long selection of a picture's text stays on its one line under the picture, cut in the middle, instead of spilling over the size above it.
- <kbd>Ctrl</kbd>+<kbd>V</kbd> of a file copied in a file manager puts the file on the shelf, not its address as text.
- <kbd>Ctrl</kbd>+<kbd>V</kbd> no longer shelves a clipboard history entry you just deleted.
- <kbd>Ctrl</kbd>+<kbd>A</kbd> and <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> no longer tick hidden rows in an open place.
- The pane's pill takes its warning, error or success colour.
- With animations off, no ghost rows are left behind.
- Long figures in the pane are cut short with an ellipsis instead of spilling.
- A folder's preview always shows its *N more* line.
- The F1 sheet: the keys of a place and of the row of places, *Esc* closing the palette and a comparison, and the picture's text selected by click (no double or triple click); the settings speak of the drop pane, not tiles.
- A copied colour's pill and figures are readable on the pane in both themes; its swatches still show the colour itself.
- A file name with a line break or tab shows whole in its row (⏎ / space); the file itself is untouched.
- Adding a file already on the shelf while the first add is still being checked no longer makes a second row.

### Known

- The mouse's side buttons and the drop pane's *Copy* | *Move* switch are tested in made-up runs only, not yet with a real mouse.
- *Copy* | *Move* applies to folders and the USB drive; Proton Drive and a phone always get a copy.

## 1.2.0 - 2026-12-01

The keys that open Shelf, bound from its settings in one click.

### Added

- **Keyboard shortcuts in Settings.** At the top of General, *Bind* sets <kbd>Super</kbd>+<kbd>S</kbd> and <kbd>Super</kbd>+<kbd>V</kbd> in DMS's keybinds (niri, Hyprland, mango), *Bind all* does both; a key bound already shows its keycaps. On other compositors each row shows the command to bind.

### Known

- *Bind* is tested against a stand-in for DMS's keybinds, and seen live on niri with both keys bound already; not yet clicked on Hyprland or mango.

## 1.1.0 - 2026-12-01

Live Text grows up, pictures and PDF pages zoom, and the hover feels alive.

### Added

- **The row under the pointer joins the pane at once.** The coloured tab that ties a row to the pane goes to the row the pointer is on straight away and follows every row you sweep over. The pane's content changes once the pointer rests (0.07 s instead of 0.12 s). A row no longer has a hover background of its own.
- **A livelier tab.** A spring carries the tab, so it keeps its speed when you change row mid-way. It stretches in the way it goes, then is exactly the row again. While the pointer moves, the tab leans to it; when the pointer slows, the row takes it back. Moving with <kbd>↑</kbd> <kbd>↓</kbd> goes row to row as before.
- **A preview that glides in.** The preview of a new row slides in from the side you moved to, over the old one fading out, in place of the hard cut and the pop. A picture stays until the next one is read. A copied picture shows its row's small copy, enlarged, until the sharp one came, where a placeholder icon showed before.
- **Hold to peek.** <kbd>F1</kbd> or <kbd>Space</kbd> held down keeps the key sheet, or the wide preview, open for as long as the key is down, and letting go closes it. A short press still switches it on or off; a held key no longer opens and closes it without end.
- **Live Text selects by letter.** A drag over a picture's text now cuts words where the pointer is, so one letter or a part of a word can be copied (a word's letters are taken as equally wide). A click still takes a block, then all.
- **The selection shows under the picture.** The line under the picture shows the selected text on one line, its start and its end when it is long, and how many characters it holds.
- **Links, addresses and numbers in a picture.** A link, an e-mail address or a phone number that `tesseract` read in a picture is underlined. Click it: the line under the picture shows it and offers to open the link, write to the address, or copy it. A link read with a doubtful character, or cut at a space, is left as plain text and never opens.
- **Search in the picture.** While a picture shows its text, the words that hold what you type in the search are tinted on it, case and accents aside, and the line under the picture counts them.
- **Zoom into a picture.** The wheel (or two fingers) zooms about the pointer, up to the picture's own pixels. Zoomed in, a drag moves the picture, and a pill shows the percent: a click on it fits the picture again. The text found in the picture zooms with it. A new picture starts fitted.
- **Zoom into a PDF page.** A shelf PDF's page zooms as a picture does: the wheel about the pointer, a drag, the percent pill, the <kbd>Alt</kbd> loupe. Another page starts fitted.
- **Text of a PDF, selectable on its page.** The words a PDF holds lie over its page, read with `pdftotext` (no OCR, no `tesseract` needed): click a block, click again for all the text, drag from word to word, <kbd>Ctrl</kbd>+<kbd>C</kbd> to copy, or the button under the page. Only the page shown is read; a scanned PDF, which holds no text, says *No text on this page*. The *Live Text* switch turns it off too. Built and tested with a stand-in for `pdftotext`; not run on a real PDF yet.
- **A loupe.** With <kbd>Alt</kbd> held over a picture, a round loupe shows it twice as large; its pointer goes half as far as yours, so a small thing is easy to aim at.
- **A picture seen wide reaches the edge.** After <kbd>Space</kbd> a picture takes the pane down to its edge; its figures, in one line, lie over its foot.
- **Live Text shows its work.** While `tesseract` reads a picture, a line of light with a soft halo goes down it and back up; the lines found then light up in reading order and stay faintly tinted, and the line under the picture counts them (*2 blocks · 84 words*).
- **Text languages.** Settings, Actions picks what `tesseract` reads: French + English (as before), English, French, or German, Spanish, Italian, Portuguese or Dutch with English. `tesseract` without one of these languages now counts as missing, so *Install* brings the language package.
- **Live Text switch.** Off, Shelf reads no picture on its own; the *Text* action still does.
- **Private mode lasts** 5, 10, 30 or 60 minutes (Settings, Secrets); 10 as before.
- **Install all.** Settings, Tools installs every missing program at once, with one password prompt. The *Install* button of each package stays.

### Changed

- **A copy made with the pointer keeps the panel open.** A click that only copies a clipboard row (the *copy* click setting, or <kbd>Shift</kbd>+click) no longer closes the panel, so several things can be copied in a row. A paste still closes it, and so does <kbd>Shift</kbd>+<kbd>Enter</kbd>.
- **Live Text selects by block.** A click on a word takes its whole block, a click on a block already taken takes all the text. Dragging still selects word to word. The double click (a word) and the triple click (a line) are gone.

### Fixed

- **A row cut by the list's edge and rested on comes whole**, its tab with it: the tab no longer stands beside it under the edge's shade. The list scrolls once, and the pointer picks no other row until it moves again.
- **The list stays still under the pointer.** Resting on a row cut by the list's edge no longer scrolls the list, which then put another row under the pointer; a click or a key still shows the row whole. When you scroll with the wheel, the tab moves with its row and no longer trails behind it.
- **A row left in passing.** Going to another row and back before the pane changed no longer makes that other row the current one.
- **Space after a tab switch.** A clicked tab kept the keyboard, so <kbd>Space</kbd> pressed the tab again instead of widening the preview: the keys now go back to the panel.
- **The mouse wheel zooms a picture in the Island.** It did nothing there.
- **A long title no longer wraps over the wide preview's buttons**: one line, cut in the middle.
- **A row taken with the pointer shows whole**, so the pane's surface no longer looks cut at the list's edge.
- **The first key no longer jumps to the top row.** A panel opened with the pointer takes the keyboard at its first key (<kbd>Space</kbd>, an arrow): the Island then started the session again, and Shelf went back to the first row and narrowed the preview. The row, the wide preview and the search now stay as they are.
- **Opening the Clipboard tab no longer stutters with copied pictures.** Each picture row asked DMS for its whole picture at every opening, megabytes read on the interface's thread while the panel moved. A row now keeps a small copy of its picture in memory (the 120 last) and shows it at once; only the selected row's picture is read again, a quarter of a second after the panel opened.
- Closing a diff no longer logs a TypeError from the diff view.

### Known

- The text and zoom of a PDF page are built and tested with a stand-in for `pdftotext`, not run on a real PDF yet.
- Not yet checked with a real mouse: the wheel zoom in the Island, <kbd>Space</kbd> after a tab click, holding <kbd>F1</kbd>, selecting by letter, and a cut row at the list's foot.

## 1.0.0 - 2026-11-30

The first release.

### Added

- **Ctrl+V on the Shelf tab.** With nothing typed in the search, <kbd>Ctrl</kbd>+<kbd>V</kbd> puts the newest entry of DMS's clipboard history on the shelf, as dropping it would: a text or a picture becomes a private copy, a secret is held in memory and never written. The history is only read.
- **Private mode.** The eye button in the Clipboard tab's header, or `dms ipc call shelf private on|off`, keeps nothing you copy for 10 minutes; the button counts the minutes left and a click ends it. It uses DMS's own pause (its `disabled` clipboard setting), so nothing reaches DMS's history at all. Shelf notes that the pause is its own and lifts it at the end, on reload and after a crash; a pause you set yourself is never lifted. While it is on, pasting or copying from Shelf fails too, since DMS has no clipboard to give. Drops on the Shelf tab are not affected.
- **Compare two texts.** With two texts ticked (a shelf text file counts), *Compare* in the ticked bar or the row menu shows a diff as GitHub does: removed lines in red, added ones in green, both line numbers, the changed words marked, and "−N +M lines" on top. One column in the pane, side by side after <kbd>Space</kbd>, *Identical* when nothing differs. Long runs of unchanged lines fold into *⋯ N unchanged lines*, keeping 3 lines around each change; a click opens one. Each text is cut past about 1 MB, and it says so. Never for a secret.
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
- **Convert and Shrink a copied picture** from the Clipboard tab: the picture goes to a private file in the cache, the action runs on it, the file is deleted, and only the result lands on the shelf.
- **Ready to share**, in a picture's menu: a JPG copy at most 1920 pixels wide, its metadata cleaned, then sent with Cloud's first choice. Greyed with an install while `exiftool` or `rclone` is missing.
- **Several files at once.** A drop of several files on a tile, or *Apply to all…* in the ticked bar (the actions the ticked files share), runs one action over each file, two at a time, each result landing on the shelf. One card counts *3 of 8* with one wavy bar and *Cancel*, then says how it went and names the files that failed under *Details*. A checksum batch reads the copied hash once and never writes the clipboard. A tile that gives no file (*Text*, *Mount*) runs on the first file only, a Cloud fix is done once, and *Cancel* also stops a cloud send that has not started yet.
- **A file that went missing** since it was put on the shelf shows greyed, *File not found*: it cannot be opened, copied, renamed, dragged or acted on, and its menu keeps only *Remove from the shelf*. Shelf checks every item with one `stat` each time the panel opens, never in the background.
- **Tick several rows** with the check on a row's icon (shown on hover, and on every row once one is ticked), <kbd>Ctrl</kbd>+click or <kbd>Ctrl</kbd>+<kbd>Space</kbd>. A bar at the foot of the panel says how many and offers what they can do together: *Drag all* into another app, *ZIP* (files and folders), *Merge PDFs* in tick order (two PDFs or more), and on the Clipboard tab *Join texts*, one per line (texts only, never a secret). A ZIP or a merged PDF lands on the shelf like any result. Ticks belong to one tab: switching tabs or <kbd>Esc</kbd> clears them, and a row that leaves loses its tick.
- **Sweep to tick a run of rows**: hold a row still for 0.4 s and it lights up as ticked; moving up or down then ticks every row from it to the pointer, on top of the rows already ticked, and moving back unticks only what the sweep added. Near the list's top or bottom edge it scrolls on. Release ends it; a hold released in place ticks only that row. A quick press and move still drags the row out. Both tabs.
- **The paste queue.** The queue button in the header (Clipboard tab) starts it: the clipboard rows ticked at that moment come first, then every copy you make, in order, even with the panel closed. <kbd>Enter</kbd> on the Clipboard tab or `dms ipc call shelf queue next` pastes the next one into the app you are in, and the button counts "2 of 5"; it ends after the last one, or when you press it again. A deleted entry or a secret whose time is up leaves the queue. The copy the queue's own paste makes is not queued again.
- **A menu on each row**: the three dots in the pane, a right click on the row, or <kbd>Menu</kbd> / <kbd>Shift</kbd>+<kbd>F10</kbd> on the current row (then <kbd>↑</kbd> <kbd>↓</kbd>, <kbd>Enter</kbd>, <kbd>Esc</kbd>). On the Shelf tab: pin, *Save a copy…* into a folder you pick (never over a file), rename, show in folder, every action of the kind including the ones without a tile (*Clean metadata*, *Resize*, *Pandoc ›*...), send to a device, remove. On the Clipboard tab: pin, *Mark sensitive*, the text actions, send to a device or the QR code, delete.
- **Submenus in the row menu.** An entry with several choices ends with › and opens them in place, after a back row: *Convert ›* its formats, *Cloud ›* its accounts; one choice stays one line. <kbd>→</kbd> or <kbd>Enter</kbd> opens a submenu, <kbd>←</kbd> or <kbd>Esc</kbd> goes back; a click opens it and its back row returns. A level that would run past the panel puts its last entries into *More ›*, so *Remove from the shelf* stays in view.
- **Open with ›** on a shelf file: the apps DMS knows for its type, with their icons, the default first, read each time the menu opens. Picking one opens the file in it and closes the panel, as <kbd>Enter</kbd> does.
- **Copy as ›** on a shelf file: *Copy path*, *Copy name*, *Copy contents* (a Markdown, text or code file, its first 64 KiB as the preview reads them) and *Copy image* (a picture as picture data, so a web page takes the paste; the file itself on a DMS without that). <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>C</kbd> copies the current shelf file's path as text.
- **Favourite folders**: up to five, picked in Settings, General, with DMS's folder picker (only their paths are saved). A shelf file gets *Copy to ›* in its menu and, while it is dragged, a *Copy to* tile with the folders as choices. It always copies, never moves, and never writes over a file: the copy is numbered on a name clash. The toast names the folder (*Copied to Documents*). Without favourites, neither shows.
- **Send to a device** with KDE Connect: when `kdeconnect-cli` is installed, the menu lists the reachable devices; a file goes as a file, a text or a link as its text.
- **A QR code in the pane** for a text or a link when no device is reachable, made on this machine (no network, no new dependency). A secret shows one only when you pick it from its own menu.
- **Mark sensitive**: a text from the history (or dropped on the shelf) leaves it and is held in memory as a secret, with its countdown.
- **A settings page** in DMS's Settings, Plugins, Shelf, laid out like orbitBluetooth's: a rail of six categories (General, Secrets, Actions, Cloud, Tools, Advanced), a search over every setting with a count per category, a list of the programs behind the actions, and a reset. Every key and default lives in `settings/Keys.js`, which the daemon reads at load and again at each change: the lifetime, the two shelf switches, the secret detectors and delays, the clipboard click, the first choice of a quick drop, the quality, where results go and where Shelf opens.
- **Under the panel**: reading DMS's clipboard history (at most two pictures read at a time); a memory-only secret store with deadlines, which deletes a secret from DMS's history only when it arrived after Shelf loaded and is not pinned; the shelf's own store in `~/.cache/dms-shelf/`; a watch that catches password-manager copies; the runner for actions and tool installs; detection of an entry's kind, of secrets, of link trackers and of risky commands; the command lines of every planned action; readers for the progress of ffmpeg, 7z, Ghostscript, pdftoppm, rclone and the checksum helper (`scripts/hash.py`, three hashes in one read).

- **Cloud sending from the Cloud tile** and the Cloud button of a shelf file: the remotes from `rclone listremotes`, read only the first time you rest on the tile or send a file; *send* for each remote and *send and share* for those that can make a public link (first with *Share by default*); the upload into `Shelf/` with its wavy progress on the row and the tile, a cancel button, then *Retry* or *Dismiss* after a failure; the link copied through DMS with a *Link copied* toast that never shows it, and never kept on a row; a remote name that cannot leave `Shelf/`; one plain sentence on the tile, the row and a toast when rclone is missing, no account is set up, the upload fails or no link comes, with *Install rclone* and *Set up in a terminal* (`rclone config`) offered.
- **A cloud send never replaces a file**: a file of the same name already in `Shelf/` stays, and the send says so.
- **Copied code, shown as in a terminal.** When a Clipboard entry is code (Python, shell, JavaScript, TypeScript, QML, C, C++, Rust, Go, Java, HTML, CSS, SQL, TOML, Lua, YAML, JSON or a diff), the pane shows it on a dark card with line numbers and `bat`'s colours. Above the card: the language, the number of lines and characters, the indentation (*4 spaces*, *Tabs*, or a warning when tabs and spaces are mixed), and for JSON and YAML *Valid JSON* / *Valid YAML* or the line where it breaks. *Format* puts a tidy copy on the clipboard: JSON with a 2-space indent, YAML through PyYAML. A long text shows its first 500 lines (64 KiB). Without `bat` the card shows the text uncoloured. A secret, a 2FA code or an entry marked sensitive keeps its masked pane and is never handed to a program.
- **The action card.** Selecting a shelf item an action ran on, or the result it made, shows a card in the pane: the action and its choice; while it runs, the percent and the time left (DMS's spinning ring and no percent when the tool tells none); once done, the outcome. A checksum shows a large check or cross against the hash you copied, the hash cut in the middle and a *Copy* button; with no hash copied, only the computed hash. An ISO image's checksum also shows its volume label, its creation date and whether it is bootable (`file -b` and the volume descriptor). Other actions show before and after: size and its change in percent, file type, pixels, length, only what is known. A failure says what went wrong in plain words. A *Details* fold, closed at first, holds the tool, each command as its list of arguments, the time taken and the last 10 lines the tool printed on stderr. Kept in memory only, at most a few KB per action, and gone with the item.
- **SHA-512**: a copied hash of 128 hex digits is compared with the file's SHA-512.
- **A toast when an action ends with the panel closed**, naming the item and the outcome (*report.zip: Extracted 12 files*). DMS's toasts take no click, so it cannot open the panel on the item.
- **Real previews of shelf files**, read only when you select the row and stopped when you move on: Markdown rendered (its HTML and pictures shown as text, a link opened only on a click and only a web or mail one), text and code files on the dark card of copied code with `bat` reading the file itself (500 lines, 64 KiB at most), a PDF page by page through `pdftoppm` and `pdfinfo`, and DOCX, ODT, RTF and EPUB files through `pandoc --sandbox` (XLSX and PPTX with pandoc 3.8.3 or newer). The last 20 previews stay in memory; a PDF's pages live in `~/.cache/dms-shelf/preview/` and go with the row. Without `pdftoppm` or `pandoc`, the usual preview stays with a greyed *Install* of the package.
- **Rename several files at once.** With several shelf rows ticked, <kbd>F2</kbd> or the bar's *Rename…* opens one field: the typed name goes to every file with a number, in row order, each keeping its extension. `x` gives `x1`, `x2`... (`x01`... from ten files); a number typed at the end is where the count starts (`trip 05`); `#` places the number elsewhere. The first names and the last show under the field before <kbd>Enter</kbd>; a name that already exists is said there and nothing moves. No file is ever replaced; one that cannot be renamed keeps its name and stays ticked while the others are renamed; a row without a file is skipped.
- **Name a pinned clipboard entry.** <kbd>F2</kbd> on a pinned entry, or *Name…* in its menu, gives it a name that becomes the row's title, the content under it; the search finds it by that name. An empty name, unpinning or deleting the entry removes it. Only the name and the entry's number are saved, never its content, and a secret cannot be named.
- **Text in pictures, selectable on the picture.** Selecting a picture row, on the Shelf tab or the Clipboard tab, reads its text with `tesseract` (French and English) 0.3 s later, and lays the words over the picture where they are drawn. Drag selects from word to word across lines, a double click a word, a triple click a line, <kbd>Shift</kbd>+click stretches the selection; <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it, <kbd>Ctrl</kbd>+<kbd>A</kbd> selects everything, <kbd>Esc</kbd> lets it go, and a button under the picture copies all the text. A line under the picture says *Reading the text…*, *Text found: drag over it to select* or *No text in this picture*; the lines glow once when the words arrive (never with DMS's animations off). It works in the wide preview too. Rows only passed are not read, and selecting another row, closing the panel or 20 s without an answer stops `tesseract`. The words of the last 8 pictures stay in memory only and go with their row; a copied picture is written to a private file in `~/.cache/dms-shelf/` only while it is read. A held secret, a missing file and made-up rows are never read. Without `tesseract`: a greyed button, *Text selection needs tesseract*, which installs it. Built and tested with a stand-in for `tesseract`; not run on a real picture yet.
- **Undo a removal for 5 s**, on both tabs: <kbd>Delete</kbd>, *Remove*, *Clear all* and a missing file's *Remove* take the rows away at once, and the foot says *Removed · Ctrl+Z undo*; <kbd>Ctrl</kbd>+<kbd>Z</kbd> or a click on those words puts them back in their place. On the Shelf tab a copy in `~/.cache/dms-shelf/` is deleted only when the time is over; on the Clipboard tab nothing reaches DMS before then, so a pinned entry comes back pinned. A held secret comes back masked; the undo never shows it. A second removal ends the first one's wait.
- **The keys that matter, at the foot.** The hints follow what you do: *Enter rename · Esc cancel* while renaming, *Delete remove* on a missing file, *Enter paste 2 of 3* while the paste queue waits, *F2 name* on a pinned clipboard entry; *Tab* names the tab it goes to. <kbd>F1</kbd> opens a sheet of every key over the list (<kbd>↑</kbd> <kbd>↓</kbd> scroll it); <kbd>F1</kbd>, <kbd>Esc</kbd> or its close button hide it.
- **Empty tabs say how to fill them**: an empty shelf, an empty history and a search with no result (*Nothing for “invoice”*, <kbd>Esc</kbd> clears it) show a Material shape and one sentence. The shape turns into the next one every few seconds, only while the panel is shown, DMS's animations are on and *Reduce motion* is off.
- **A missing file's pane** shows where the file was last, *Find…* (DMS's file picker: the picked file takes the row's place) and *Remove*, instead of figures that no longer mean anything.
- **"expires in 1 h"**: in its last 2 hours, an unpinned shelf row says when it leaves; a click on those words pins it.
- **Flash an ISO to a USB stick.** *Flash to USB…* in an ISO's row menu, its pane tile, or a drop on that tile while dragging an `.iso`, lists the USB sticks it may be written to where the preview was: name, size and `/dev/sdX`, with the drives it will not write to greyed and why. Never the drive the system runs from, never the one holding the image, never a read-only or too small one; a drive above 128 GB is offered with a warning. *Flash…* asks first in DMS's confirmation, Cancel selected: *Erase SanDisk Ultra 30.8 GB (/dev/sda)? Everything on it will be lost.* The card shows the drive, the percent, the speed and the time left; *Cancel* stops the write and says the stick is unusable until it is flashed again. *Verify* then reads back exactly the image's length and compares its SHA-256 with the image's: *Verified* or *Does not match*. Built and tested with made-up drives only, not yet run on a real stick.

### Security

- Before taking an Island's clipboard view, Shelf checks every DMS internal it needs; an Island that lacks one keeps DMS's own view.
- If Shelf's panel fails to appear within 1.5 s, DMS's own view comes back with a toast, so the clipboard never stays dead.
- On a plugin reload, DMS's original view is always the one given back, never a previous Shelf panel; Islands that went away are forgotten.
- The 1.5 s check also covers <kbd>Mod</kbd>+<kbd>V</kbd>, and waits once more before giving up, so a slow first build is not taken for a failure.
- With made-up rows on (`mock on`), the panel shows only made-up rows, so a check picture never holds your data.
- A system drag starts after the row's own handler has returned.
- A dragged row no longer crashes the shell when the Island closes mid-drag: the drag belongs to the plugin, not to the row.
- The *Pasted* toast no longer shows the row's text: toasts can reach the journal.
- *Flash to USB* writes only a whole USB disk from the list `lsblk` gave, named `/dev/sdX` or `/dev/mmcblkN`; any other device is refused before a command is built. Right before writing, the drive is looked at again, before and after unmounting: a different model, size or serial, a drive no longer on USB, or an image that changed stops the write before a byte is written. `dd` runs through `pkexec`, with its arguments as a list, never a shell.
- *Flash to USB* writes to the stick's `/dev/disk/by-id/` name, which carries its serial, never to `/dev/sdX`: a stick swapped during the password prompt could take the same `/dev/sdX`. Right after the password, `scripts/flash.py --guard` checks as root that the name still leads to a whole disk of the confirmed size and serial, then starts `dd` onto that disk; otherwise nothing is written and the card says the drive is not the one you chose any more. A stick with no by-id name is refused. The password prompt now names `python3`.
- A long copied text with no dot (a ruler line of dashes, a run of letters) no longer freezes the shell for seconds while Shelf looks for a JWT in it.
- A copied command with a carriage return in it asks before it runs: the carriage return could make the terminal show a different command from the one that runs.
- *Pandoc* conversions run with `--sandbox`, like the preview: a downloaded document can no longer pull your local files, or a remote picture, into the result.
- *Flash to USB* refuses an image whose name holds a newline, and keeps a trailing space in the name: either could make it write and verify another file than the one shown.
- `dms ipc call shelf grab` takes a bare `NAME.png` and saves only into `~/.cache/dms-shelf/grab-NAME.png`, printing the path: a path given to it could overwrite any of your files, and a bare name a shelved picture's copy.
- *Run* hands a copied command to your terminal through its environment, not its command line: other accounts on the computer could read a terminal's command line, with any token in the command, while its window stayed open.
- An action's leftover files go through the same delete as the shelf's own, which removes only what resolves inside a folder named `dms-shelf`; the two checks had drifted apart.

### Fixed

- A clipboard text dragged out of the panel left as its preview, about 100 characters; it now leaves whole. A link or text dropped on the shelf left as the `file://` address of its private cache file; it now leaves as its text, and a link also as a link. A copied picture dragged out left as an empty text; it now leaves as its picture data.
- **A cloud send says how it ended with the panel closed.** A send that failed or ended while the panel was closed gave no toast; it now names the item and the outcome, as every other action does.
- **A folder's Open and ZIP run.** A folder on the shelf offered *Open* and *ZIP* that only said *Not available yet*; they now open it in your file manager and make one ZIP of it. *Apply to all…* on ticked folders offers ZIP and Cloud.
- **Search acts on what it shows.** Typing a search makes the first row it keeps the current one, and <kbd>Up</kbd>/<kbd>Down</kbd> skip the rows it hides, so <kbd>Enter</kbd>, <kbd>F2</kbd>, <kbd>Ctrl</kbd>+<kbd>S</kbd> and the menu key never act on a file you cannot see; a search that keeps no row leaves them nothing to act on.
- The running tile's progress fill and the settings page's fades and highlight follow DMS's animation speed: with animations off, the fill no longer glides.
- **Tiles keep their names.** An ISO dragged with a favourite folder keeps five tiles at 650 px: each tile is as wide as its name needs, so *Flash to USB…* fits and only *Folder* goes. The Cloud tile and its choices name the account (*Proton Drive*), on one line, not *Send to Pro…*.
- **One progress line.** The tiles' bar, the row, the pane and a running card write progress the same way (*Convert · JPG · 2 %*), from the same value.
- **Cleaner motion.** <kbd>Space</kbd> hides the list at once while the diff widens, instead of showing it through; the *Leave the Island* note goes as soon as the drop lands, never over the progress line.
- **Alignment.** A row with no subtitle centres its name; the private footer sits on its keys' line; a long file name is cut in the middle, so its extension stays.
- In the light theme, a page preview is a light sheet with a thin edge, no longer a near-black slab, and the code card takes the theme's surface with darker `bat` colours instead of a black block.
- Code lines longer than the card fade out at its right edge instead of stopping dead.
- Added lines in a comparison are clearly green in the light theme, no longer grey.
- A command's preview wraps at spaces only: `--force-with-lease` no longer breaks at a hyphen.
- The row menu ends inside the panel's card instead of running past its right edge.
- Closing the panel while copied code is shown no longer leaves a TypeError in the journal.
- A copied snippet of several lines shows its first line on its row, no longer every line spilling over the rows below.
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

- The plugin's description in DMS's plugin list is one plain sentence; it no longer says the rows are made up.
- The Clipboard tab's list takes 55 % of the panel's width, for longer texts; the Shelf tab keeps 44 % for its preview. On a tab switch the list's edge moves with the shared surface.
- The **+** button shows on the Shelf tab only: nothing is added to the Clipboard tab that way.
- A plain click on *Drag all* says *Drag me to an app* in a toast, instead of doing nothing.
- A greyed tile says *Install*, whole, instead of a cut *Install ffmpeg-f…*; aimed, the line under the tiles names the package.
- Tile names are never cut: a panel too narrow for them all drops the *Folder* tile first, then *Copy to* (both stay in the row menu or on <kbd>Ctrl</kbd>+<kbd>Enter</kbd>). A dragged ISO with favourite folders had six tiles with cut names at 650 px; it now shows four there, all six from about 860 px.
- Looping motions (the preview's glow, the tile icon, the sheen) stop when the panel is hidden and when DMS's animations are off, so an idle Shelf redraws nothing.
- A copied JSON row says *Valid JSON* and offers *Format* once, at the pane's top, no longer again in the code card's header. Copied code says *Code* in the kind pill, and the words and characters under the card are hidden while the card shows its own figures; a JSON row keeps its count of keys.
- The Tools page of the settings says what `poppler-utils`, `pandoc-cli` and `bat` now also do for previews.
- *Install tesseract* also installs `tesseract-langpack-fra` and `tesseract-langpack-eng`, in the same password prompt: the *Text* action and the text over pictures both read French and English.
- The Tools page of the settings says that Live Text also needs `tesseract-langpack-fra` and `tesseract-langpack-eng` next to `tesseract`; a long line there wraps instead of being cut by *Install*.
- The README says what `dev` holds today: Live Text, one action over several files, *Ready to share*, *Convert* and *Shrink* on a copied picture, folded *Compare*, private mode, their keys, every program Shelf starts, and more troubleshooting. The roadmap ticks what is done.
- Every size is said one way: binary units with a dot (*412 KiB*, *2.1 MiB*), never four digits (*1 MiB*, not *1020 KiB*). *Flash to USB* now says *29 GiB* and *39 MiB/s* where it said *30.8 GB* and *41 MB/s*. A cut *Copy contents* says *Copied the first 64 KiB*, as the docs did.
- A shelf row says its format before its size (*PNG · 2.1 MiB*), as the made-up rows of the mockup already did; a folder's row says nothing there.
- A colour's HSL figure in the pane gives its lightness too: *30°, 97 %, 73 %*.

### Known

- On the Clipboard tab, a text action's pane button applies its first choice; the row menu has a line for each of the others.
- A dropped link or text is named after its file in the cache (`text-<date>.txt`).
