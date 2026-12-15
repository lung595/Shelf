# Shelf: user guide

Everything Shelf will do, in detail. To install it and bind the keys, see the [README](../README.md#getting-started).

> [!IMPORTANT]
> This guide describes the `dev` branch. What is not in the last release (1.2.0) yet is under *Unreleased* in the [changelog](../CHANGELOG.md); what comes next is in the [roadmap](../ROADMAP.md). Some sections start with a **Status** line saying what was tested how.

## Contents

- [The panel](#the-panel)
- [The Shelf tab](#the-shelf-tab) · [Previews of files](#previews-of-files) · [Music](#music) · [Text in pictures](#text-in-pictures) · [How long items stay](#how-long-items-stay)
- [The Clipboard tab](#the-clipboard-tab) · [Copied code](#copied-code) · [Markdown notes](#markdown-notes) · [Translation](#translation) · [The paste queue](#the-paste-queue)
- [Ticking several rows](#ticking-several-rows)
- [Dropping onto the Island](#dropping-onto-the-island) · [Actions by kind](#actions-by-kind) · [The action card](#the-action-card) · [Several files at once](#several-files-at-once) · [Missing tools](#missing-tools)
- [Dragging out](#dragging-out)
- [The row menu](#the-row-menu) · [Send to a device](#send-to-a-device)
- [The palette](#the-palette)
- [Writing an ISO to a USB stick](#writing-an-iso-to-a-usb-stick)
- [Formatting a USB drive](#formatting-a-usb-drive)
- [Secrets](#secrets)
- [Places](#places) · [Typing a path](#typing-a-path)
- [Cloud](#cloud)
- [Keys and command line](#keys-and-command-line) · [Add from a file manager](#add-from-a-file-manager)
- [When the Island cannot host Shelf](#when-the-island-cannot-host-shelf)
- [Settings](#settings)
- [Report a problem](#report-a-problem)
- [Privacy](#privacy)

## The panel

**Status:** works on `dev`.

Shelf replaces the clipboard view of DMS's Island while it is enabled. The panel has one header line: the two tabs as a pill (**Shelf** and **Clipboard**), a search icon with its <kbd>/</kbd> key that unfolds into a field when you press <kbd>/</kbd> or start typing, and **+** to add files. Below, the list on the left and the preview of the current row on the right, drawn as one surface in the item's own colour: the row flows into the pane.

- The pane follows the current row: rest the pointer on a row for a moment, or move with <kbd>↑</kbd> <kbd>↓</kbd>. <kbd>Space</kbd> (or <kbd>→</kbd>) widens the preview over the list; held, <kbd>Space</kbd> shows it only until you let go, as Quick Look does (<kbd>Space</kbd>, <kbd>←</kbd> or the mouse's back button narrows it again; its forward button then widens it again, as long as the same row is chosen): it fills the pane between two slim bars (back, the name and the actions on top; the pages, the zoom and the size and age at the foot). A portrait PDF page fills the width and scrolls, on to the next page past its end; a picture fits whole. Shelf's own window grows to fit it, up to 92 % of the screen; the Island keeps its size. Typing brings the search back.
- The row's tab of the surface goes to the row under the pointer at once and follows the pointer over the rows; the pane's content waits until the pointer rests, so a sweep over the list loads nothing. For that short moment <kbd>Enter</kbd>, <kbd>F2</kbd>, <kbd>Delete</kbd>, <kbd>Space</kbd> and the menu key still act on the row the pane shows. The new preview slides in over the old one; a picture stays until the next one is read, and a copied picture shows a small copy first.
- All of this lands at once, without motion, when DMS's animations are off or *Reduce motion* is on.
- The kind's actions sit at the top right of the pane; its figures (size, pages, duration, pixels...) and any running action at the bottom.
- A shelf row says its format and size under its name (*PNG · 2.1 MiB*); a folder's pane counts its entries. Every size, in rows, panes, listings, results and *Flash to USB*, is in binary units with a dot (B, KiB, MiB, GiB), never with four digits: *1 MiB*, not *1020 KiB*.
- A line of key hints sits at the foot of the panel, with <kbd>Ctrl</kbd> <kbd>K</kbd> *Actions* at its right: a click there opens the palette too. The hints follow what you do: renaming, a missing file, the paste queue, a pinned clipboard entry (*F2 name*); <kbd>F1</kbd> opens a sheet of every key over the list, <kbd>↑</kbd> <kbd>↓</kbd> (<kbd>PgUp</kbd> <kbd>PgDn</kbd>, <kbd>Home</kbd> <kbd>End</kbd>) scroll it, <kbd>F1</kbd> or <kbd>Esc</kbd> hide it.
- Hold <kbd>Shift</kbd>, <kbd>Ctrl</kbd> or <kbd>Ctrl</kbd>+<kbd>Alt</kbd> alone for a moment (about a quarter of a second) and that line says what the next key would do for the current row, and only that: <kbd>Shift</kbd> on a file of yours shows *Del · to the Trash* and tints its row in the error colour; on the Clipboard tab, *↵ · copy only*. <kbd>Ctrl</kbd> shows *↵ folder*, *C copy*, *V paste here*, *S pin* (and *Z undo* while a removal waits, *Space tick* where there is room, *V to the shelf* on the Clipboard tab, before the pin); <kbd>Ctrl</kbd>+<kbd>Alt</kbd>, *C copy path*. The words go when you let go or press any other key. Nothing moves and nothing is covered; a quick shortcut never shows them, and in the row menu <kbd>Shift</kbd> only fills the file's card.
- On the Shelf tab the list takes 44 % of the width and the preview the rest; on the Clipboard tab the list takes 55 %, for longer texts.
- An empty tab says how to fill it, under a Material shape: drop or **+** on the Shelf tab, copy something on the Clipboard tab, and *Nothing for “…”* when the search finds nothing (<kbd>Esc</kbd> clears it). The shape turns into the next one every few seconds, only while the panel shows, DMS's animations are on and *Reduce motion* is off.
- **Undo**: a removal (<kbd>Delete</kbd>, *Remove*, *Clear all*) takes the rows away at once and the foot says *Removed · Ctrl+Z undo* for 5 seconds. <kbd>Ctrl</kbd>+<kbd>Z</kbd> or a click on those words puts them back in their place. Nothing is deleted before the time is over: a cache copy stays on disk, DMS's history is not told. A second removal ends the first one's wait.
- The panel's size is DMS's *clipboard size* setting (micro, compact, medium, large); Shelf lays out at all four.
- Colours, sizes and motion follow your DMS theme, light or dark. With DMS's animations off, nothing moves.

## The Shelf tab

**Status:** drops, **+**, dragging out, opening, renaming, copying, the listings of folders and archives, private copies, how long items stay and the greyed *file not found* row and the [previews of files](#previews-of-files) and <kbd>Ctrl</kbd>+<kbd>V</kbd> work on `dev`, newest first.

The shelf holds what you put aside for a moment: files, folders, links, text and pictures.

- **Drop** anything on the Island; dropping outside the drop pane puts it on the shelf.
- **+** opens DMS's file picker; pick one file or several. It shows on the Shelf tab only.
- A file already on the shelf is never added twice. Dropped or picked again, its row is tinted for a moment and says *Already on the shelf* under its name for a second and a half, with no toast. When nothing new came with it, the list goes to that row; when something new landed too, the list stays on what landed.
- <kbd>Ctrl</kbd>+<kbd>V</kbd> on the Shelf tab puts the newest entry of your clipboard history on the shelf, as dropping it would: a text or a picture becomes a private copy, a [secret](#secrets) is held in memory instead. DMS's history is only read. With words typed in the search, the key pastes into the search.
- Shelf points at your original file. It makes a private copy in `~/.cache/dms-shelf/` only when there is no stable file: a picture dragged from a browser, a file under `/tmp` or `/run`.
- A file that was moved or deleted since shows greyed, *File not found*: it cannot be opened, copied, renamed or dragged, its actions are greyed, and its menu keeps only *Remove from the shelf*. Its pane says where the file was last and offers *Find…*, DMS's file picker: the file you pick takes the row's place, pin and lifetime kept. *Remove* there takes the row off. Shelf checks each time the panel opens, never in the background.
- A click selects a row and holds the preview on it until the pointer leaves the list. A double-click or <kbd>Enter</kbd> opens the file in its default app, a dropped link in your browser; <kbd>Ctrl</kbd>+<kbd>Enter</kbd> shows it in its folder; <kbd>Ctrl</kbd>+<kbd>C</kbd> copies the file, so a file manager can paste it (a link or a text is copied as text).
- <kbd>F2</kbd> renames the file: the name without its extension comes selected, <kbd>Enter</kbd> renames, <kbd>Esc</kbd> keeps the old name. The new name stays in the same folder and never replaces another file: *A file with that name already exists* says so.
- <kbd>F2</kbd> with several rows ticked (or *Rename…* in the bar) renames them together: type one name and each file gets it with a number, in row order, keeping its own extension. `x` gives `x1`, `x2`, `x3` (`x01`... once there are ten); a number typed at the end is the first one (`trip 05` gives `trip 05`, `trip 06`); `#` puts the number elsewhere (`# - trip`), `##` asks for two digits.
  The line under the field shows the first names and the last before anything moves. A name that already exists is said there and nothing is renamed; an empty field or <kbd>Esc</kbd> keeps every name. A ticked row without a file (missing, or busy with an action) is skipped. If one file cannot be renamed, the others are, and that one stays ticked.
- A folder or an archive lists its entries in the preview: a folder's own folders first, then its files, each lot by name (an archive's entries stay by name, each folder above what it holds), hidden ones last, 500 at most with the total. Past 20 000 entries the rest are only counted, so the 500 are the first by name among the first 20 000 read. <kbd>Space</kbd> shows them all with their sizes; a folder then opens in columns (below). An archive's entries are only listed.

#### Folders in columns

<kbd>Space</kbd> on a folder (a shelf row, a folder of a [place](#places), a folder of the drive) shows what it holds, as a file manager's column view (<kbd>→</kbd> does too, from the list). Nothing changes until you go in: <kbd>↑</kbd> <kbd>↓</kbd> still move between the rows of the list behind, <kbd>←</kbd>, <kbd>Space</kbd> or <kbd>Esc</kbd> closes the preview, <kbd>Enter</kbd> opens the folder.

- <kbd>→</kbd> goes in: the first entry is chosen. <kbd>↑</kbd> <kbd>↓</kbd> (<kbd>Home</kbd>, <kbd>End</kbd>, <kbd>PgUp</kbd>, <kbd>PgDn</kbd>) choose another.
- <kbd>→</kbd> or <kbd>Space</kbd> opens the chosen entry to the right: a folder lists what it holds in the next column; a file shows its preview beside the list, the same one the pane draws for a shelf file (a picture, a PDF page, code, music, a video, an archive), with its name, its format and its size. The preview follows <kbd>↑</kbd> <kbd>↓</kbd> once the arrows rest.
- <kbd>←</kbd> closes the file's preview, then goes back up one folder, onto the one just left; from the folder previewed itself it closes the wide preview. <kbd>Space</kbd> closes the file's preview too.
- <kbd>Enter</kbd> opens the chosen entry in its app, as the button beside its name does. <kbd>Esc</kbd> closes the whole preview from any depth.
- <kbd>F2</kbd> (or *Rename* in its menu) renames the chosen entry, in its line: the name without its extension comes selected, <kbd>Enter</kbd> renames, <kbd>Esc</kbd> keeps the old name. The folder previewed keeps its own name, the preview stays open and the entry stays chosen under its new name. It never replaces another file; on the drive the new name shows at once and the drive is read again once it moved.
- Below the folder previewed, a line on top says where you are from it; a click on a folder of it goes back there. A click chooses an entry, a double click opens it to the right, the wheel scrolls.
- Hidden files are not listed (in a place, <kbd>Ctrl</kbd>+<kbd>H</kbd> shows them here too). A folder is read only when you go into it, a file only when its preview opens. An empty folder, one you may not read and one that went since each say so; <kbd>←</kbd> always goes back.
- On the drive, a file that is not downloaded shows its name and size only (*Online only*): <kbd>Enter</kbd> takes the place to its folder, where it comes down as usual. Dragged, it comes down first, its icon ringed (<kbd>Esc</kbd> stops it), and leaves with your next drag; a folder comes down whole.
- **Clear the shelf**: press the sweep icon in the header, then *Clear all?* within 4 seconds. Pinned items stay. Only the rows go: your files stay where they are, and only Shelf's private copies in the cache are deleted, once the 5 seconds of <kbd>Ctrl</kbd>+<kbd>Z</kbd> are over.
- Previews show the item itself: the picture, the first lines of a text or code file, a PDF's first page and page count, a video frame and its duration, audio duration and tags, an archive's listing, a folder's item count.
- **Several at once**: see [Ticking several rows](#ticking-several-rows).

### Previews of files

**Status:** works on `dev`. PDF pages, their text and office documents are tried only with stand-ins for `pdftoppm`, `pdftotext` and `pandoc` so far.

Select a file row and its preview is read then, never before and never in the background. Move to another row and whatever still runs for the last one stops.

| File | Preview |
| --- | --- |
| Markdown (`.md`, `.markdown`) | Rendered, with headings, lists, tables and code, scrollable |
| Text and code (`.txt`, `.log`, `.conf`, `.py`, `.sh`, `.json`, `Makefile`...) | The code card of [Copied code](#copied-code), coloured by `bat`, line numbers and language |
| PDF | One page as a picture, with **‹** and **›** and *page / pages* (wide, <kbd>PgUp</kbd> <kbd>PgDn</kbd> turn it too, <kbd>Home</kbd> <kbd>End</kbd> go to the first or the last); it zooms, and its text is selectable on it |
| DOCX, ODT, RTF, EPUB | Its text through `pandoc`, shown as Markdown |

- Shelf reads at most the first 64 KiB of a file, and `bat` its first 500 lines. A longer file says so: *First 64 KiB* under a document, *First N lines* in the card's header.
- The language of a code file comes from its extension, else Shelf guesses it from the text, as for copied code. A file in no language Shelf knows still shows in the card, uncoloured, with its extension as the badge.
- A rendered document shows its HTML and its pictures as text: nothing is loaded from the network or from disk. A link opens only when you click it, and only a web (`http`, `https`) or mail (`mailto`) link, in its app; a link to a file or a script does nothing.
- A PDF page is drawn at 96 dpi by `pdftoppm` into `~/.cache/dms-shelf/preview/`, one folder per row. The page count comes from `pdfinfo`; without it the arrows go on until the last page. The pages go when the row leaves the shelf.
- A PDF page zooms as a picture does: a pinch, or <kbd>Ctrl</kbd> and the wheel, about the fingers or the pointer, a drag once zoomed in, the percent pill, the loupe with <kbd>Alt</kbd> held (the gestures of [Text in pictures](#text-in-pictures)). It goes up to 800 % of the pixels `pdftoppm` drew (twice the fitted page at least), crisp past 400 %. Another page starts fitted.
- A video zooms the same way, paused or playing: a pinch, <kbd>Ctrl</kbd> and the wheel, or <kbd>+</kbd> <kbd>-</kbd> <kbd>0</kbd> wide, up to 800 % of the video's own pixels, a drag once zoomed in. The percent counts the video's pixels, not its smaller poster's.
- **A video seen wide has a video player's keys**, as on YouTube: <kbd>F</kbd> widens it (and narrows it again), <kbd>K</kbd> plays or pauses, <kbd>J</kbd> <kbd>L</kbd> go 10 s back or on, <kbd>Shift</kbd>+<kbd>←</kbd> <kbd>→</kbd> 5 s, <kbd>M</kbd> mutes, <kbd>↑</kbd> <kbd>↓</kbd> set the volume, <kbd>,</kbd> <kbd>.</kbd> step one frame while paused, <kbd>&lt;</kbd> <kbd>&gt;</kbd> change the speed, <kbd>1</kbd> … <kbd>9</kbd> jump to 10 … 90 %. They work before the first Play too. A short badge on the picture says what each did. Any other letter does nothing there, so it never starts a search that would close the video: <kbd>/</kbd> or <kbd>Ctrl</kbd>+<kbd>F</kbd> search. In an Island, the wide preview keeps the panel's size; Shelf's own window grows to the video.
- The text a PDF holds lies over its page, selectable as the text of a picture is: a click on a word takes its block, a second click all the text, a drag goes from word to word, <kbd>Ctrl</kbd>+<kbd>C</kbd> copies, and the page has the picture's **Text** button and selection bubble. It is read with `pdftotext`, which came with `pdftoppm`, 0.3 s after the page shows; `tesseract` is not needed, and the *Text languages* do not matter. Only the page shown is read, at most 3000 words. A scanned PDF holds no text: its page has no **Text** button, and Shelf does not read it by OCR. *Live Text* off (Settings, Actions) reads no page either.
- XLSX and PPTX need `pandoc` 3.8.3 or newer. Fedora's is older: the pane then says *pandoc cannot read this file*, greyed, and keeps its usual preview.
- Without `pdftoppm` (`poppler-utils`) or `pandoc` (`pandoc-cli`), the usual preview stays, with a greyed button and *Preview needs <package>*. Pressing it installs the package, as for [missing tools](#missing-tools); the preview comes once the install is done.
- The last 20 previews stay in memory, so a row selected again shows at once, unless its file changed.
- Folders and archives keep their listing, pictures their picture, and a file gone missing shows no preview.

### Music

**Status:** tried with a real `mpv` 0.41 and `mpv-mpris` on a made-up album (queue, seek, shuffle, repeat, volume, MPRIS); the card itself only in the offscreen previews so far.

Select a song (`.mp3`, `.flac`, `.ogg`, `.opus`, `.m4a`, `.wav`...) and its preview is a player.

- **The card.** The cover, on a soft glow of its own colour; the title and *artist — album · year*; a wavy progress bar, with the time played on its left and the song's length on its right (a click or a drag seeks); then previous, Play, next, shuffle, repeat (off, all, one) and the volume (its button opens a short slider; the wheel moves it by 5). The cover grows while the song plays and steps back when it pauses, and the glow breathes with the song's loudness. A song with no cover gets a wash of two hues made from its title; a song with no tags shows its file name. In a short pane the cover sits beside the title; a narrow column keeps previous, Play, next and the volume. The pane shows no large size figure under a song: the size is in the technical sheet.
- **The queue.** Play queues every song of the same folder, from the one you played: by disc then track number when every file says its track, else by name (`2` before `10`), 500 songs at most. Previous in the first three seconds goes to the song before; later it starts the song again.
- **It plays on.** The music is `mpv`'s, kept by Shelf's daemon: closing Shelf does not stop it, and ten minutes after the queue ended `mpv` is let go. Selecting another file never interrupts it: the card then shows that file with a Play button, and a *Now playing* line that pauses the music or brings the card back to it. Pressing Play there replaces the queue. While the card shows the song that plays, it follows the album from track to track. A video's Play pauses the music.
- **Keys.** <kbd>Shift</kbd>+<kbd>Space</kbd> plays or pauses, in the pane or wide. Seen wide, the song takes a video's keys where a song has them: <kbd>K</kbd> plays or pauses, <kbd>J</kbd> <kbd>L</kbd> go 10 s back or on and <kbd>Shift</kbd>+<kbd>←</kbd> <kbd>→</kbd> 5 s, <kbd>1</kbd> to <kbd>9</kbd> jump to 10 to 90 %, <kbd>M</kbd> mutes, <kbd>↑</kbd> <kbd>↓</kbd> set the volume by 5 (<kbd>Ctrl</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> change rows). Other letters do nothing there; <kbd>/</kbd> searches, <kbd>F</kbd> or <kbd>Esc</kbd> narrows. Only the song the card plays seeks.
- **Media keys.** With `mpv-mpris` installed, the song shows in DMS's media widget and bar, with its cover, and answers the media keys. Without it the music plays and a warning in the card's corner says *Media keys are off*; a click on it installs `mpv-mpris`.
- **Lyrics.** Timed lyrics scroll with the song: the sung line large and bright, its words lighting up one by one, the others small and dim; three dots fill during a long silence; a click on a line goes there. The wheel browses freely, and five seconds later (or with *Follow*) the view follows the song again. Lyrics with no times are plain lines. They come, in this order, from the song's own tag (`LYRICS`, `UNSYNCEDLYRICS`), from a `.lrc` file of the same name beside it (word stamps `<mm:ss.xx>` are read), then from [LRCLIB](https://lrclib.net) online. An ID3 file whose only lyrics are timed `SYLT` frames shows none from its tag: `ffprobe` does not read them.
- **Online lyrics** send the title, artist, album and length to lrclib.net, never the file or its name; a song without a title or an artist tag asks nothing. An answer, or *not found*, is kept under `~/.cache/dms-shelf/lyrics/`, so a song is asked once. *Online lyrics* off (Settings, Actions) asks nothing.
- **The technical sheet.** The chip between the two times (*FLAC · 44.1 kHz · 24 bit*) opens it: format, codec, bitrate, sample rate, bit depth, channels, length, track, disc, genre, year, ReplayGain (shown, not applied), size, where the lyrics came from, and the path (a click copies it). In the wide preview (<kbd>Space</kbd>) the waveform, a lane per channel, and the spectrogram sit at its foot; a click there seeks.
- **Without `mpv`** the card shows the tags, cover and lyrics, with **Install mpv to play**, which brings `mpv` and `mpv-mpris` in one password prompt.
- `mpv` starts without your own `mpv.conf` and scripts, so a sound device set there is not used: the system's default is. Its socket lives in `$XDG_RUNTIME_DIR/dms-shelf/`, a folder of yours alone.
- With DMS's animations off, the cover changes size at once, the bar is flat, the glow holds still and the lyrics change line without a sweep.

### Text in pictures

**Status:** built on `ocr-premium`, checked with stand-ins for `tesseract`, `zbarimg` and `ffmpeg` and on four made-up pictures a real `tesseract` 5 read (a desktop, an app window in small letters, a photographed page, a poster). `zbarimg` is missing on the machine Shelf is built on: its answer is played from a hand-written file.

Select a picture row, on the Shelf tab or the Clipboard tab, and Shelf reads the text in it with `tesseract`, in the picture's own language (see *Languages* below). *Live Text* off, in the same place, reads no picture unasked: only the *Text* action does. At rest nothing is painted over the picture: a small **Text** button sits in a corner of it that holds no text and no QR code (the lower right one first), and the words are there to select as you would in a document.

| Gesture | What it does |
| --- | --- |
| Point at a paragraph | Highlights that paragraph alone, and underlines the link, address, date or number under the pointer |
| The **Text** button | Shows every paragraph found, each as one soft rounded shape with no line around it, every underline and every QR code; again for the clean picture |
| Drag over the text | Selects from letter to letter, across lines, in reading order |
| Pull a handle of the selection | Moves that end alone, from letter to letter; pulled past the other end, the two swap |
| Pinch (touchpad or touchscreen), <kbd>Ctrl</kbd>+wheel, or <kbd>+</kbd> <kbd>-</kbd> <kbd>0</kbd> in the wide preview | Zooms the picture in and out about the fingers or the pointer (the keys about its middle), up to 800 % of its own pixels (twice the fit at least), its pixels crisp past 400 %; <kbd>0</kbd> fits it again |
| Double click or double tap beside the text | Goes from the fit to the picture's own pixels (twice the fit for a small one), and back |
| Two fingers, one finger on a touchscreen beside the text, a drag beside the text, or the middle button | Moves a zoomed picture a little past its edges, more the closer you zoom, and from twice the fit until any point of it, its edges too, is in the middle; it glides on after the fingers and springs back past that. A PDF page goes up and down only to its top and foot, under the bars' edges. Fitted, two fingers leave a picture still and slide a PDF's page, which turns one page when you let go a little way on; pulled on past a zoomed page's edge, it turns too |
| The percent pill | Says how large the picture is shown; a click fits it again |
| <kbd>Alt</kbd> held | A round loupe, twice as large; its pointer goes half as far as yours, to aim at something small |
| Click on an underlined link, address, date or number | Selects it alone; the bubble then opens or copies it |
| Click on a word | Selects its block |
| Click on a block already selected | Selects all the text |
| <kbd>Shift</kbd>+click | Stretches the selection to that word |
| Click beside the text | Lets the selection go |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> | Copies the selection |
| <kbd>Ctrl</kbd>+<kbd>A</kbd> | Selects all the text of the picture, while its text is shown or some is selected (with nothing typed in the search) |
| <kbd>Shift</kbd>+<kbd>←</kbd> <kbd>→</kbd>, <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> | Stretch the selection by a word, or by a line |
| <kbd>Esc</kbd> | Lets the selection go, then hides the text, before anything else closes |
| Typing in the search | Tints the words of the picture that hold what you typed |

- The keys above are the picture's only while its text is shown (the **Text** button is on) or some of it is selected. With neither, every key is the row's as before: <kbd>Ctrl</kbd>+<kbd>A</kbd> ticks the rows, <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>↓</kbd> tick on, <kbd>Esc</kbd> closes.
- The **Text** button says where things stand in its tooltip: *Reading the text…* with a ring that turns, then what was found (*Show text · 2 blocks · 84 words*). A picture where nothing was read has no button. Nothing is added under the picture, so it does not move when its text arrives.
- A selection is one rounded outline around its lines, with a handle at each end: its knob stands above the first line and under the last, never on a letter, and is smaller on small text. When it rests, a bubble floats by it, inside the picture: **Copy**, **Select all**, **Search the web** (the engine is set in Settings, Actions, *Web search*: DuckDuckGo at first), and its number of characters. **Translate** shows the translation under the buttons, with its own copy button and the two languages (*FR → EN*): it is the offline [translation](#translation), asked by hand, so even a short line is translated from its most likely language. Where the engine or the language's model is missing, the bubble says so with a button that installs it, and the translation shows once it is there; a text in your language, or in none Shelf can tell, says there is nothing to translate. With *Offer translations* off (Settings, Translation) the button is not there. The bubble stays off the selection, so what is translated is still in sight: a long translation scrolls, and the original is said again over it, on one line, only in the wide preview. The **Text** button stands down while the bubble covers its corner. A selection that reads as a secret (a token, a key) is neither searched nor translated.
- A link (`http`, `https`, or a bare domain such as `example.org/page`), an e-mail address, a phone number, a date or a postal address among the words is underlined when its paragraph shows. A click selects it alone, and the bubble shows it as it was read, without the punctuation around it, with what it does: **Open link** in your browser, **Write e-mail** in your mail app, **Copy number**, **Add to calendar** (a one-event file handed to your calendar app: the whole day, or one hour from the time written beside the date), **Open in Maps** (your maps app, or OpenStreetMap in the browser). Nothing opens before you press the button, so you can check what was read first.
- Dates are read in French and English: `3 décembre 2026`, `jeudi 3 décembre`, `December 3, 2026`, `03/12/2026` (day first), `2026-12-03`, with a time after them (`14:30`, `14 h 30`, `à 14h`, `at 2:30 pm`). A date without its year is the next one to come. Postal addresses are a number and a street word as French, English and German write them (*12 rue de la Paix*, *221B Baker Street*, *Musterstraße 12*), with the postal code and the town when they follow, on the same line or the next; a postal code alone is not one.
- Only what reads cleanly counts. A link with a character no address may hold, a host without a dot, or a link cut at a space stays plain text, and so does the word after the cut. A bare domain needs a common ending (`.com`, `.org`, `.net`, `.fr`, `.io` and a few more) or `www.`; any other needs its `http://`. A link that goes on to the next line is not joined: only its first line would open, so check the bubble before you press.
- A QR code is found by `zbarimg` (package `zbar`; the **Text** button offers to install it when it is missing). Point at the code, or turn the text on, and a chip by it (under the code, or wherever it covers no text and not the **Text** button) shows what it holds, with **Open** and **Copy**. A Wi-Fi network, a sign-in key or anything that reads as a secret is named (*Wi-Fi network*) and never shown: it is only copied. Up to 8 codes a picture.
- Words `tesseract` is unsure of are left out, so a blurred background or an icon does not leave stray boxes: a word under 50 % sure, or far taller or smaller than its line; an icon read as one or two characters beside a label; a line whose words are mostly unsure (three Vietnamese words or more are kept all the same: a display font reads unsure) or less than half of which is left; a block where most of what `tesseract` saw was dropped; one character alone. The punctuation French sets apart (` : `, ` ? `, a dash) stays in the text you copy.
- Languages. Where `tesseract` has its script detection (`tesseract-osd`, which comes with it when Shelf installs it), it first names the script of the picture's text, before its words are read: a tenth of a second for a screenshot, half a second for a 4K picture. Japanese is then read with the Japanese packs alone (`jpn`, and `jpn_vert` for text in columns), Chinese with `chi_sim` and `chi_tra` (and their `_vert` packs), Korean, Cyrillic, Greek, Arabic, Hebrew, Thai or Devanagari text with theirs: Latin words in those pictures are still found. Latin letters are read in your languages (your system's language and English, then those of the *Text languages* setting) and Vietnamese's pack when it is there, not every pack of Latin letters `tesseract` has: each one slows every read. Without the script detection, a picture read in your languages whose words are mostly unsure (a script it has no pack for) is read once more in the packs of the other scripts it has; so is a picture with too few letters for the script detection to tell (a few Japanese labels), when less than half of its words were kept.
- Text in columns. Japanese, Chinese or Korean written vertically is read once more as one block of columns, the right-hand one first, when most of its letters stand in columns; small columns are read in a copy drawn two or three times larger, as small text is (below). It copies in that order, Select all takes every column, the selection runs down the columns and its handles lie across them.
- A missing pack is offered. A picture that kept no word for want of its script's pack shows the **Text** button greyed: *Install tesseract-langpack-jpn tesseract-langpack-jpn_vert to read Japanese*; a click installs them in one password prompt, and the picture is read again. Words that were read but need a pack (Vietnamese read without its marks) get a small button beside **Text**, in text mode. Without the script detection, a picture that reads as nonsense offers `tesseract-osd` first, and the packs of its script once that is there: two installs for a first Japanese picture. A picture with no text offers nothing, whatever script the detection names for it. Settings, Tools, lists the script detection, the packs of the languages you typed and those of every script met since Shelf started, each with *Install*.
- Japanese, Chinese and Vietnamese words are kept as such: kana and Han characters are never mistaken for icons or junk, two of them side by side are joined without a space in the text you copy, the Japanese comma (、) and full stop (。) are kept, and the stacked marks of Vietnamese (*người*, *được*) are letters.
- Small text is read twice. When the words of a picture are under 14 pixels tall (a screenshot of a window), `ffmpeg` draws a copy two or three times larger in `~/.cache/dms-shelf/`, `tesseract` reads that copy, and the copy is deleted; the two reads make one. Without `ffmpeg`, the second read is `tesseract`'s sparse mode on the picture itself. A row read as one line across two columns is cut in two, and two labels side by side (*Ctrl* and *K*) make one shape.
- What you type in the search is also looked for in the picture: each word that holds one of the typed words, case and accents aside, is tinted, at rest too, and the **Text** button counts them (*3 matches in this picture*). The search still filters the list as before, so the picture stays shown only while its row matches too.
- While `tesseract` reads, a soft slanted sheen crosses the picture; nothing dims it. The first time a picture's words arrive, its paragraphs light up one after the other in reading order, then fade. With DMS's animations off, or *Reduce motion* on, there is no sweep and no glint: the button simply appears.
- It works the same in the wide preview (<kbd>Space</kbd>), where small text is easier to aim at.
- A picture is read 0.3 s after its row is selected, so rows you only pass are not read. Selecting another row, closing the panel, or 20 s without an answer stops `zbarimg` and `tesseract`.
- Copied text keeps the picture's layout: a space between two words, a new line for each line, an empty line between two blocks. It goes to the clipboard through DMS like any copy, with a *Text copied* toast that never shows it.
- While text is selected, <kbd>Ctrl</kbd>+<kbd>C</kbd> copies that text, not the file; <kbd>Esc</kbd> lets it go and gives the key back to the row.
- Read: PNG, JPG, WebP, BMP, GIF, TIFF and PNM pictures up to 25 MiB. At most 3000 words are laid out.
- The words of the last 8 pictures stay in memory, so a row selected again shows them at once. They go when the row leaves, and are never written to disk. A copied picture is written to a private file in `~/.cache/dms-shelf/` for the time `zbarimg` and `tesseract` read it, then deleted.
- Never read: a held secret, a file gone missing, and the made-up rows of `mock on`.
- Without `tesseract`, the **Text** button is greyed and says *Text selection needs tesseract*. Pressing it installs `tesseract` with the language packages of your languages and its script detection, as for [missing tools](#missing-tools); the picture is read once the install is done.

### How long items stay

By default an item stays 24 hours and the shelf empties when the session ends. A pinned item stays until you remove it, also across reboots. Settings: the lifetime, *empty an item once it is dropped elsewhere* (off), *keep everything across reboots* (off). Private copies in the cache go with their items.

In its last 2 hours an unpinned row says so under its name: *expires in 2 h*, then *expires in 1 h* (hours rounded up). A click on those words pins it. The line is worked out when the panel opens or the row redraws, so it can lag by up to an hour while the panel stays open. Only the lifetime counts: the end of the session has no clock.

## The Clipboard tab

**Status:** works on `dev`, with the held [secrets](#secrets) on top.

The Clipboard tab is your DMS clipboard history, pinned entries first, 100 at a time and more as you scroll. Search is sent to DMS's history. Each entry gets a kind, a badge and its figures:

| Kind | Figures | Actions |
| --- | --- | --- |
| Link | Site, trackers found | Open, strip trackers, QR code |
| Colour (`#hex`, `rgb()`, `hsl()`) | The swatch | To RGB, HSL or hex |
| Command | Danger badge on risky ones | Run in your terminal |
| JSON | Keys | Pretty, minify |
| Path | | Open, reveal |
| Timestamp | | To a date |
| Base64 | Size | Decode (Base64 or URL) |
| Text | Words, characters | Paste without formatting, change case, trim, sort lines, URL or Base64 encode |
| Markdown | Words, characters | As a text; edited in live preview (below) |
| Picture | Size, pixels | Convert (WebP, PNG, JPG, AVIF), Shrink: the result lands on the shelf. Its text can be selected on it: see [Text in pictures](#text-in-pictures) |

A text action that changes the text (strip trackers, change case, trim, sort, encode, decode, convert a colour or a date, pretty or minify JSON, the code view's *Format*) never pastes and never changes the entry: its result becomes a new entry on top of the history, which becomes the current row with a check, and the panel stays open. <kbd>Enter</kbd> then pastes it. Paste without formatting, Open, reveal and Run still act at once and close the panel. On the Shelf tab, a dropped text's result goes to the clipboard and its row says *Copied*.

A copied picture's *Convert* or *Shrink* (pane buttons, row menu, or a drag of the row onto the drop pane) first writes the picture to a private file in `~/.cache/dms-shelf/` (0600), runs the action on that file, then deletes it: only the result stays on the shelf, and a toast says *Result on the shelf*. The history entry is never changed. A missing tool installs first, as on the Shelf tab.

**Search by type**: start the search with `is:` and a type to see that type only, the rest of the words searched as usual: `is:link github`, `is:image`. DMS filters `is:image`, `is:text` (short texts) and `is:long` (long texts) over the whole history; `is:link`, `is:color`, `is:code`, `is:md` (Markdown notes), `is:json`, `is:path`, `is:email` and `is:command` are Shelf's kinds, so Shelf reads on through the history, a page at a time, until a page's worth matches or it ends. French names work too: `is:texte`, `is:lien`, `is:couleur`, `is:chemin`, `is:commande`. The type shows as a small pill in the search field. Only a leading `is:` with one of these names filters: any other search is sent as typed. *Type filters in search* (Settings, General) turns it off.

**Name a pinned entry**: <kbd>F2</kbd> on a pinned entry (or *Name…* in its menu) gives it a name, such as *address* or *signature*. The name becomes the row's title, with the content under it, and the search finds it. <kbd>Enter</kbd> keeps the name, <kbd>Esc</kbd> cancels, an empty name removes it; unpinning or deleting the entry removes it too. An entry that is not pinned says *Pin it first (Ctrl+S)*; a secret cannot be named.

To clear the history, press the sweep icon in the header, then *Clear all?* within 4 seconds. Pinned entries stay. The same thing from a terminal: `dms clipboard clear`.

A command is marked risky when it holds `rm -rf`, `sudo`, `curl | sh`, `dd`, `mkfs`, `--force`, or hidden or bidirectional characters (a carriage return counts). Shelf never runs a command by itself: *Run* opens your terminal with it, handing the command over in the environment, never on the command line other accounts can read.

### Copied code

**Status:** works on `dev`.

When an entry is code, the pane shows it as a terminal would: a card on the theme's surface with line numbers, coloured by [`bat`](https://github.com/sharkdp/bat), its long lines fading at the right edge (scroll sideways to read them). Shelf knows Python, shell, JavaScript, TypeScript, QML, C, C++, Rust, Go, Java, HTML, CSS, SQL, TOML, Lua, YAML, JSON and diffs. Prose, a link, a single word or a one-line command keep their usual preview.

Above the card:

- the language, the number of lines and characters, and the indentation: *4 spaces*, *2 spaces*, *Tabs*, or *Tabs and spaces mixed* in orange;
- for JSON: *Valid JSON*, or the line where it breaks and why (*Line 4: Expected a comma*);
- for YAML, when `python3` and PyYAML (`python3-pyyaml`) are installed: *Valid YAML*, or the line PyYAML stops at;
- *Format*, on valid JSON or YAML: a tidy copy goes on the clipboard as a new entry, as a text action does. JSON gets a 2-space indent. YAML is rewritten by PyYAML, which drops comments and may change quotes.

A JSON entry (its kind pill says *JSON*) has its *Valid JSON* pill and its *Format* button at the pane's top, so the card's header leaves them out, and it keeps its count of keys under the card. Other code says *Code* in the kind pill, and the words and characters under the card give way to the header's own figures.

A text longer than 500 lines or 64 KiB shows its first lines, and says so. Without `bat`, the card shows the same text in monospace, uncoloured. A [secret](#secrets), a 2FA code or an entry marked sensitive never gets this view: its pane stays masked and no program sees it.

`bat` runs once per entry you look at, only while the pane shows it, and stops when you move to another row; an entry shown again uses the colours it got the first time.

### Markdown notes

**Status:** works on `dev`; the look is a first pass.

A copied text written in Markdown says *Markdown* on its row and in its pill: a heading over prose, a list with `code` in it, a fenced block, a table, a task, a callout, a link, a wiki link or a footnote. A shell script's `# comment`, a YAML file, a plain list or a command keeps its own kind. Until a row is selected, DMS gives Shelf only its first 100 characters, on one line: a note says *Markdown* there when that line keeps a sign of it (a task, a callout, a fence, a table's rule, a link, a wiki link, a heading over **bold**), any other once you select it, from its whole text. `is:md` finds both. Its pane is the editor in live preview, as a `.md` file on the shelf is: the marks hide where the cursor is not and come back, faint, on the element the cursor touches, as in Obsidian.

- Headings (`#` and underlined), **bold**, *italic*, ~~struck~~, ==highlighted==, `code`, links (`[text](url)`, bare addresses, `<https://…>`; <kbd>Ctrl</kbd>+click opens a web or mail link), `[[wiki links]]`, nested and ordered lists, task boxes (a click ticks them), quotes with a bar per level, rules (`---`, `***`, `___`).
- Tables are grids as wide as the text, with thin lines, a tinted header and each column aligned as its `:---:` says; the cursor in a table shows its raw lines. There, as in Obsidian, <kbd>Tab</kbd> selects the next cell's text (<kbd>Shift</kbd>+<kbd>Tab</kbd> the one before) and adds a row after the last cell; <kbd>Enter</kbd> adds an empty row under the cursor's, and on an empty last row ends the table.
- Callouts (`> [!note] Title`) are cards in their type's colour with its icon: note, abstract, info, todo, tip, success, question, warning, failure, danger, bug, example, quote, and their other names. `[!faq]-` starts folded and `+` open; the chevron after its title folds or opens it in the view only, the text stays as written. The cursor in a callout shows its source.
- Footnotes: `[^1]` is a small raised number, `[^1]: …` its text, small under a short rule. `%%comments%%` hide until the cursor is in them; `#tags` are pills and `code` sits on a rounded chip; `<u>`, `<mark>`, `<kbd>`, `<sub>`, `<sup>` and their kind style their text, any other tag (JSX too) shows faint.
- A fenced block is a card coloured by `bat` in its language, named in its corner, its fences hidden until the cursor is in it.
- A picture alone on its line (`![alt](picture.png)`, Obsidian's `![[picture.png]]`) shows under it, as wide as the text at most, its source hidden until the cursor is on its line. A `.md` file finds it next to itself or at an absolute path; a copied note, at an absolute path only. A picture on the web is never fetched: it stays a link.

A note over 256 KiB is edited as plain text. Dropped on the shelf, a Markdown note is kept as a `.md` file.

### Translation

**Status:** works on `dev`.

A copied text that is not in your language carries a small chip with its language on its row: `EN`, `DE`, `JA`... Shelf guesses the language by itself, from the text's script and its most common words; a text too short to be sure of, code, a link, a path and a [secret](#secrets) get no chip.

Select such a row and the pane shows the text, a few lines of it, and its translation under it. The first translation takes a few seconds, while the translator starts; the next ones come in about a second, a paragraph at a time. A text longer than 5 000 characters has its start translated, and the card says so.

| Key or button | What it does |
| --- | --- |
| <kbd>Ctrl</kbd>+<kbd>T</kbd> | Chooses the translation: <kbd>Enter</kbd> pastes it and <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it. Again, and the original is back |
| The arrows button | Puts the translation on top |
| The copy button | Copies the translation as a new entry |
| The close button | Gives the row its plain preview back; in a narrow panel it is *Close the translation* in the row's menu. <kbd>Ctrl</kbd>+<kbd>T</kbd> brings the card again |
| <kbd>Esc</kbd> | Closes a card you asked for (*Translate*, <kbd>Ctrl</kbd>+<kbd>T</kbd>); on a card that came by itself it closes Shelf as usual |
| <kbd>Space</kbd> | Shows both texts whole, wide |

*Translate*, in a row's menu and in the palette, does the same for a text or Markdown file on the shelf and for the first five pages of a PDF (with `pdftotext`). A short line whose language Shelf is not sure of gets no chip; *Translate* on it still translates, from its best guess.

The translator is [Argos Translate](https://github.com/argosopentech/argos-translate). It is not part of Shelf: the first time a translation is offered, *Install translation* downloads it into `~/.local/share/dms-shelf/translate/` (about 1.4 GB, with `python3`), then the model of the language at hand (60 to 150 MB each; a pair without a model of its own goes through English, with two). After that everything works offline: the translator runs without network access, nothing you copy is sent anywhere, and translations are kept in memory only.

Settings, **Translation**: *Offer translations* (on), *My language* (your system's), *Never translate* (languages you read well enough: *Add a language* finds one by its name), and the engine with its size and a *Remove* button.

### The paste queue

**Status:** works on `dev`.

Copy several things, then paste them one after the other. Press the queue button in the header of the Clipboard tab: the rows you had ticked come first, then every copy you make from now on, in the order you copy, also while the panel is closed. Each <kbd>Enter</kbd> on the Clipboard tab, or `dms ipc call shelf queue next` from a key binding, pastes the next one into the app you were in. The button counts *2 of 5*; the queue ends after the last paste, or when you press the button again.

- A deleted entry, or a [secret](#secrets) whose time is up, leaves the queue. A secret in the queue only ever shows masked.
- The copy that a paste from the queue makes is not queued again.
- A click on a row still pastes that row, outside the queue.

### Private mode

**Status:** works on `dev`.

The eye button in the Clipboard tab's header, or `dms ipc call shelf private on`, keeps nothing you copy for 10 minutes (*Private mode lasts*, in Settings, Secrets: 5, 10, 30 or 60). The button shows the minutes left; a click on it, or `private off`, ends it. The foot of the panel says *Private · nothing copied is kept*.

- It uses DMS's own pause (the `disabled` clipboard setting, which DMS saves in its config file), so a copy never reaches DMS's history, not even for a moment. Deleting each copy as it arrives was ruled out: the copy would touch DMS's database first.
- While it is on, Shelf cannot paste or copy either (DMS holds no clipboard while paused): pasting from the history, a text action's result, *Join texts* and the paste queue fail until it ends.
- Shelf notes that the pause is its own and lifts it at the end, when the plugin reloads, and after a crash on the next load. A pause you set in DMS's settings is never lifted.
- Drops on the Shelf tab are not affected.

## Ticking several rows

**Status:** works on `dev`, on both tabs.

Tick a row with the check on its icon (it shows on hover, and on every row once one is ticked), with <kbd>Ctrl</kbd>+click or with <kbd>Ctrl</kbd>+<kbd>Space</kbd>. To tick a run of rows, sweep: hold the button on a row without moving for about 0.4 s, until it lights up as ticked, then move up or down. Every row from it to the pointer is ticked, on top of the rows ticked before; moving back unticks only the rows the sweep added. Near the top or bottom edge the list scrolls on. Release to stop; a hold released in place ticks only that row. Pressing and moving at once still drags the row out. A plain click still selects (Shelf tab) or pastes (Clipboard tab). While rows are ticked, a bar at the foot of the panel says how many and offers what they can do together:

| Action | When | What it does |
| --- | --- | --- |
| *Drag all* | Always | Drag the bar's button into another app: the files go as one list, the texts as one text, in tick order. The button shows the first ticked items as a small hand of cards and how many leave (*Drag 7*); the pointer carries the same hand with the count. A plain click only says *Drag me to an app* |
| *ZIP* | Files and folders only | One ZIP on the shelf (`Shelf.zip` for several items) |
| *Merge PDFs* | Two PDFs or more | One PDF on the shelf, pages in tick order |
| *Join texts* | Clipboard tab, two texts or more | One new clipboard entry, one text per line; never a secret |
| *Compare* | Two texts (a shelf text file counts) | A diff as on GitHub in the pane: removed lines in red, added in green, both line numbers, changed words marked, *−N +M lines* on top; side by side after <kbd>Space</kbd>. Long runs of unchanged lines fold to *⋯ N unchanged lines* (3 lines kept around each change); a click opens one. Each text is cut past about 1 MB; never a secret. Also in the row menu |
| *Rename…* | Shelf tab, two rows or more, one with a file | One name for all, numbered (as <kbd>F2</kbd>, see [The Shelf tab](#the-shelf-tab)) |
| *Apply to all…* | Shelf tab, two files or more, all on disk, sharing an action | A menu of the actions the ticked files share (a choice only when all of them have it); one action then runs over each file on its own, as a [batch](#several-files-at-once) |

Ticks belong to the open tab: switching tabs clears them, <kbd>Esc</kbd> or the bar's cross too, and a row that leaves loses its tick. On a narrow panel the bar's buttons keep only their icons; their names show as tooltips.

## Dropping onto the Island

**Status:** works on `dev`.

While something is dragged over the Island, the panel opens on the Shelf tab and the drop pane takes the preview's place, beside the rows. It says, in the [palette](#the-palette)'s words, what a drop can do, one line per family:

- **Actions**: the kind's own actions (see the table below).
- **Image** for a picture, **More** for another file: its other actions, those of the row menu. With several rows, **Group** comes in its place: *ZIP*, *Merge* for PDFs, *Join* for texts on the Clipboard tab.
- **Send to**: every place once. For a file: Downloads, your favourite folders ([Settings](#settings), General) and your accounts, the first three; then Proton Drive with its quota, your other rclone accounts and your phones (KDE Connect); then *Other…*, which opens the palette on *Copy to* or *Move to*. Opened, it starts with a *Copy* | *Move* switch for the folders and accounts: rest on a side to pick it, or press <kbd>Alt</kbd>+<kbd>M</kbd>. It copies until you pick *Move*; phones and links always send a copy.

Each line says what a drop on it does now: its first choice, the one you used last.

- **Drop on a line**: its first choice runs. *Send to* with *Move* picked moves the file itself; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings it back.
- **Rest on a line** (about half a second; a fill shows the wait, none when DMS's animations are off): its choices open under it and the other lines step back to one thin line each. Drop on a choice. Moving off it for about half a second closes it again.
- **Drop anywhere else**: a plain deposit on the shelf, marked by a light dashed outline.

A file dropped from outside lands on the shelf first, then the choice runs on its new row. Several files dropped on an action run it over each of them, as a [batch](#several-files-at-once).

Grabbing a ticked row drags every ticked row. While you drag a shelf row, rest on another file's row for half a second: it is ringed and joins the drag, and a drop on it makes one ZIP of them.

Hold <kbd>Alt</kbd> on a row, or on ticked rows, and the same pane shows with a digit on each line: <kbd>Alt</kbd>+a digit runs a line that has one choice, or opens it, and a second digit picks its choice. On an AZERTY keyboard the digit keys work without <kbd>Shift</kbd>.

Only the result lands on the shelf; your original stays where it was and is never changed. An action whose tool tells how far it is shows a percent; one that does not (a mount, a still picture) shows a spinning ring and no percent. A failed action gets a red seal and one plain sentence. Actions keep running when the Island closes.

### Actions by kind

| Kind | Actions | In the menu |
| --- | --- | --- |
| Picture | Convert (WebP, PNG, JPG, AVIF), Text (OCR), Shrink | Clean metadata, resize, Ready to share, Print |
| PDF | Shrink, To images (PNG, JPG), Text | Clean metadata, extract pages (first, last, odd, even), Print (merging is for [several ticked PDFs](#ticking-several-rows)) |
| Document | To PDF, ZIP, Checksum | Convert with pandoc (Markdown, HTML, DOCX), sandboxed: the document cannot pull in your files or a web picture; Print |
| ISO | Checksum, Mount (read-only), Folder, [Flash to USB…](#writing-an-iso-to-a-usb-stick) | |
| Archive | Extract, Contents, Checksum | |
| Video | GIF, Shrink, Audio | |
| Audio | Convert (MP3, FLAC, OGG, WAV), ZIP, Checksum | |
| Other file | Checksum, ZIP, Open | |
| Folder | Open, ZIP | |

Every kind can also be sent with **Share**.

**Ready to share** (a picture's menu) does three steps in a row: a JPG copy at most 1920 pixels wide, its metadata cleaned (`exiftool`, on that copy only), then that copy sent with Cloud's first choice. It needs `exiftool` and `rclone`; while one is missing the entry is greyed and the menu offers its install. Your original is never changed. In a batch, a file is done once its copy is sent.

**Checksum** gives SHA-256, SHA-1, MD5 or SHA-512 with a progress bar. When the clipboard holds a hash, its length picks the algorithm (32 hex digits MD5, 40 SHA-1, 64 SHA-256, 128 SHA-512) and Shelf says *Checksum verified* in green or *Does not match* in red; otherwise it says *SHA-256 computed* and copies the hash. Shelf never looks for a `SHA256SUMS` file next to the image.

### The action card

Select a shelf item an action ran on, or the result it made, and the pane shows a card for that action:

- On top, while it runs or after a failure, the action and its choice (*Convert · WebP*, *Checksum · SHA-512*); once done, the outcome alone (*Converted to WebP*, *Checksum verified*).
- While it runs: the percent and the time left with a wavy bar. A tool that tells no progress gets DMS's spinning ring, no percent and no time.
- Once done, the outcome:
  - **Checksum**: a check or a cross against the copied hash, then the hash on one line, cut in the middle where the pane is too narrow for it, with its copy button at the end of the line. With no copied hash, only the hash. For an ISO image, its volume label, creation date and whether it is bootable.
  - **Other actions**: before and after, each only when known: size, file type, pixels, length; the size's change in percent in a pill beside the outcome.
  - **A failure**: what went wrong in plain words.
- **Details**, closed at first and opened at the card's bottom right, beside the tool and the time it took: each command as its list of arguments and the last 10 lines the tool printed on stderr.

The card lives in memory only: nothing is written to disk, and it goes when the item leaves the shelf. When an action ends with the panel closed, a short toast names the item and the outcome; DMS's toasts take no click, so it cannot open the panel.

### Several files at once

A drop of several files on an action of the drop pane, or *Apply to all…* in the ticked bar, runs one action over each file: two at a time, each file giving its own result on the shelf. An action that gives no file (*Text*, *Mount*, *Flash to USB…*) runs on the first file only, and a Cloud fix (*Install rclone*, *Set up in a terminal*) is done once. The pane shows one card for the whole batch, on any shelf item while it runs and on its files after: the action, *3 of 8* with the file being worked on, one wavy bar for the batch and *Cancel*. Cancel stops the two running files and skips the rest, a cloud send not started yet included; files already done keep their result. Once over, one line says how it went (*8 files done*, *2 of 8 failed*) and *Details* names the files that failed; each one's own card says why. *Close* puts the cards back.

A missing tool for any of the files greys the action and offers its install first, as for one file. One batch runs at a time. A checksum batch reads the copied hash once, when it starts, and compares every file with it; it never copies a hash, so your clipboard stays as it was. Files of a batch give no toast each; with the panel closed, one toast gives the count at the end.

### Missing tools

**Status:** works on `dev`.

Shelf checks which programs are installed when it loads, and again after each install. Until that first check answers, nothing is greyed.

- An action whose program is missing is greyed out, in DMS's disabled look: its choices in the drop pane, its button in the pane, its entry in the row menu. A greyed choice says *Install*; a line whose first choice is greyed names the package it needs, as your package manager calls it (*Install ffmpeg-free* on Fedora, *Install ffmpeg* on Debian).
- Dropping on that choice, or pressing its pane button, installs the package instead of running the action. The row menu adds one *Install <package>* entry per missing package, after the actions.
- `pkexec` with your package manager (`dnf`, `apt-get`, `pacman` or `zypper`, the first found) asks for your password, then Shelf checks again: the action comes back if the program is now there. Run it again yourself; the drop is not replayed.
- While a package installs, its line says *Installing <package>…* and its button *Installing <package>…*, and no second install starts.
- Refusing the password, or a failed install, gives one toast and changes nothing.
- Settings, Tools greys a package with a missing program and offers *Install* next to it, the same way. With two or more missing, *Install all* on top installs every one in a single run of the package manager, with one password prompt; if it cannot find one of them, nothing is installed and the buttons one by one remain.
- The [preview of a file](#previews-of-files) that needs `pdftoppm` or `pandoc` shows a greyed button with *Preview needs <package>*; pressing it installs that package the same way.
- A picture's **Text** button is greyed and says *Text selection needs tesseract* ([Text in pictures](#text-in-pictures)). Installing `tesseract`, from there or from the *Text* action, also brings the language packages of your languages (the *Text languages* setting, or your system's and English: `tesseract-langpack-fra` and `tesseract-langpack-eng` on a French Fedora) and `tesseract-osd`, in the same password prompt. The pack of another script is offered by a picture that needs it ([Text in pictures](#text-in-pictures)).
- A package your package manager has no name for, or no package manager Shelf knows: Settings, Tools says *Install <package> with your package manager*, and there is no *Install* button.

The tools and their packages are listed in the [README](../README.md#requirements).

## Dragging out

**Status:** works on `dev` for shelf rows.

Any row can be dragged to another app: files, links, text, secrets too. The same drop pane appears for a row you grab. The Island folds when the drag leaves it, and a brief check marks the row afterwards; the row stays.

- Files leave as file links that other apps read back whole, even with `#`, `?` or `%` in their name, plus the list file managers paste from.
- Flatpak apps receive the file through the document portal, so they can open it despite their sandbox.
- <kbd>Ctrl</kbd>+<kbd>C</kbd> instead of a drag puts the file on the clipboard for every kind of app at once: a file manager pastes the file, a terminal its full path, an app that takes pictures a picture's own bytes (and PNG when it is another format, which needs `python3-gobject`). A video is never offered as a picture. Claude Code attaches a copied picture with <kbd>Ctrl</kbd>+<kbd>V</kbd>; a video or another file goes there as its path, with <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>V</kbd>.
- A clipboard text leaves whole, not as the short preview its row shows. A copied picture leaves as the picture itself (its data, no file), for an app that takes a pasted picture; a picture whose thumbnail has not shown yet does not move.
- A link or a text you dropped on the shelf leaves as itself (a link as a link too), never as the private file Shelf keeps it in; pressed before its words are read, it does not move.

## The row menu

**Status:** works on `dev`; sending to a device is not yet tried with a real phone; *Open with ›*, *Copy as ›* and *Copy to ›* are tested with stand-ins for DMS, not yet in a live session.

Every row has a menu. Open it with the three dots at the top right of the pane, a right click on the row, or <kbd>Menu</kbd> or <kbd>Shift</kbd>+<kbd>F10</kbd> on the current row. From the keyboard the first entry comes selected: <kbd>↑</kbd> <kbd>↓</kbd> move, <kbd>Enter</kbd> picks, <kbd>Esc</kbd> closes. While it is open it takes every key, so nothing reaches the search.

An entry with several choices ends with **›** and opens a submenu in place of the menu, with a back row on top: *Convert ›* lists its formats, *Cloud ›* its accounts. <kbd>→</kbd> or <kbd>Enter</kbd> opens it, <kbd>←</kbd> or <kbd>Esc</kbd> goes back up; with the mouse, click it, then its back row. An action with one choice stays one line. When a level would run past the bottom of the panel, its last entries move into *More ›*, so *Remove from the shelf* always stays in view.

- **Shelf tab**: *Pin* or *Unpin*; *Save a copy…* for a file (pick a folder; the copy keeps its name, or gets `-2`, `-3`..., and never replaces a file); *Rename* (as <kbd>F2</kbd>); *Show in folder* (as <kbd>Ctrl</kbd>+<kbd>Enter</kbd>); for a file, *Open with ›*, *Copy as ›* and *Copy to ›* (below); every action of the kind, including the ones the drop pane does not list; the devices; *Remove from the shelf*, which only takes the row away (the file stays where it is, so the entry is neither red nor a bin); then, for a file or folder of yours, never one Shelf copied in, a card of its own at the foot of the menu: *Move file to Trash…* (*Move folder to Trash…*), the folder the file sits in under it, and a <kbd>Shift</kbd> keycap. Hold <kbd>Shift</kbd> while the menu is open and the card fills and becomes *Delete file permanently…*, *Cannot be undone*; the menu keeps its width. <kbd>↓</kbd> from *Remove from the shelf* (or <kbd>↑</kbd> from the first entry) reaches the card and <kbd>Enter</kbd> picks it, as a click does. On the list, <kbd>Shift</kbd>+<kbd>Delete</kbd> moves the current file to the Trash. Each asks first: the file's name in the title (*Move “notes.md” to the Trash?*), its folder under it (*In ~/Documents*), then what happens. *Move to the Trash* is an ordinary button, since the Trash gives the file back; only *Delete permanently* is red. Once the file is gone, its row leaves the shelf. Never the root, your home folder or a folder that holds it.
- **Open with ›** (a shelf file): the apps DMS knows for the file's type, read each time the menu opens, the default one first, each with its icon. Picking one opens the file in it and closes the panel, as <kbd>Enter</kbd> does.
- **Copy as ›** (a shelf file): *Copy path* and *Copy name* as text (<kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>C</kbd> copies the path); *Copy contents* for a Markdown, text or code file, its first 64 KiB as the preview reads them (the toast says when it was cut); *Copy image* for a picture, as picture data, so a web page takes the paste. A DMS too old for that, or a picture too large for its clipboard, copies the file instead, which still offers its picture.
- **Copy to ›** (a shelf file, not a folder): your favourite folders, set in [Settings](#settings), General. The file is copied there as *Save a copy…* does it: never a move, never over a file, `-2`, `-3`... on a name clash; the toast names the folder (*Copied to Documents*). With no favourites, the entry is not there.
- **Clipboard tab**: *Pin* or *Unpin*; *Name…* on a pinned entry (as <kbd>F2</kbd>); *Mark sensitive*; the text actions; the devices, or the QR code; *Delete*.
- **Mark sensitive** (a text, on either tab): the entry leaves DMS's history, or the shelf, and is held in memory as a [secret](#secrets), masked, with its countdown.

### Send to a device

With KDE Connect installed (`kdeconnect-cli`) and a paired device reachable, the menu lists *Send to* and the device's name. A file goes as a file; a text or a link goes as its text, which every account on this machine can read while it is sent. A [secret](#secrets) is never offered a device: its QR code stands in. The list is read again each time the menu opens.

Without a reachable device, a text or a link gets *QR code*: the code is drawn in the pane, on this machine, with nothing sent over the network. <kbd>Esc</kbd> or the cross closes it. A right click on the code, or <kbd>Menu</kbd> or <kbd>Shift</kbd>+<kbd>F10</kbd> while it shows, opens its own menu, in the palette too: *Copy image*, *Save as PNG…*, *Copy text*, *Open link* (when the text is a link), *Put on the shelf*, and *Send to* a device KDE Connect reaches (its text). The picture is black on white, about 600 pixels wide. A secret's code has no menu: nothing of it leaves memory. A secret's QR code shows only when you pick it from that secret's own menu. A text too long for a QR code says *This text does not fit in a QR code*.

## The palette

<kbd>Ctrl</kbd>+<kbd>K</kbd> lists every action of the current row, or of the ticked rows, and the panel's own, in one list: type a few letters to keep the ones that hold them (accents and case do not count), <kbd>↑</kbd> <kbd>↓</kbd> to pick one, <kbd>Enter</kbd> to run it, <kbd>Esc</kbd> to close. It takes the preview's place, beside the list; in the narrowest panel it takes the whole body.

| Group | What it holds |
| --- | --- |
| *Move to* | Downloads, your favourite folders, the USB drive, each cloud account and the drive's recent folders, then *another folder…* (DMS's folder picker). <kbd>Ctrl</kbd>+<kbd>M</kbd> opens the palette on this group alone |
| *Copy to* | The same places; the file stays on the shelf. <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd> opens it alone |
| *Open with*, *Actions*, *Share*, *File* | The [row menu](#the-row-menu)'s entries, a submenu's choices as *Convert › JPG*; a missing tool offers its *Install* entry. A picture, a PDF or a document can be printed (`lp`); a PDF gives its first, last, odd or even pages as a new PDF |
| *Share* | *Copy the link again*, for a file sent to an account that makes links |
| *Clipboard*, *Row* | What a key already does, with its key: copy, copy the path, open or paste, expand, show in folder, rename, pin, remove |
| *Panel* | Eject the USB drive, [format it](#formatting-a-usb-drive) (inside the drive, or with the keys on its tile), private mode and the paste queue (Clipboard tab), clear the tab, Shelf's settings |

*Move to* moves at once. A folder of this computer takes the file, never over another one, and the row follows it; an account gets it by an upload, then the file goes to the Trash (Shelf's own copy is only let go) and its row leaves. On the way the row is outlined in dashes; the foot then says *Moved · Ctrl+Z undo* for 5 seconds. <kbd>Ctrl</kbd>+<kbd>Z</kbd> moves the file back to its folder, or takes it out of the Trash and deletes the copy the account received.

A copy that leaves the panel open (<kbd>Ctrl</kbd>+<kbd>C</kbd> on a row of either tab, <kbd>Shift</kbd>+click on the Clipboard tab, the preview's Copy button, a click on a contact card's address) says *Copied* on the row itself, with a sheen across it, in place of a notification.

## Writing an ISO to a USB stick

**Status:** built and tested on `dev` with made-up drives only; not yet run on a real stick.

> [!WARNING]
> *Flash to USB* erases the **whole** stick you pick: every file and every partition on it. Nothing can bring them back. Before you confirm, check the name, the size and the `/dev/sdX` line against the stick in your hand; unplug any other USB drive if you are unsure. Try it first with a spare stick that holds nothing you need.

*Flash to USB…* is in an ISO row's menu and among its actions in the drop pane; dropping an `.iso` on it there does the same. The pane shows the drives where the preview was, read again each time it opens and when you press *Look again*:

- Only a whole USB disk that is removable or hot-pluggable is offered, with its name, size and device (*SanDisk Ultra · 29 GiB · /dev/sda*).
- Never the drive the system runs from, never the drive the image is on, never a read-only drive (check its write-protect switch) and never one smaller than the image. These stay listed, greyed, with why.
- A drive above 128 GB (119 GiB as the list shows it) is offered with a warning: it is more likely an external disk than a stick.

*Flash…* asks first, in DMS's confirmation: *Erase SanDisk Ultra 29 GiB (/dev/sda)? Everything on it will be lost.* *Cancel* is selected; <kbd>Enter</kbd> on it, or <kbd>Esc</kbd>, writes nothing. *Erase and flash* starts the write:

1. Shelf looks at the drive again. A different model, size or serial, a drive no longer on USB, or an image that changed stops it there.
2. Each mounted partition of the stick is unmounted (no password: they are your own mounts).
3. Shelf looks once more, then `dd` writes the image through `pkexec`, which asks for your password (the prompt names `python3`: Shelf's relay). `dd` names the stick by its `/dev/disk/by-id/` link, which carries its serial, not by `/dev/sdX`, and right after the password the relay checks, as root, that the link still leads to a disk of the size and serial you confirmed. A stick swapped while the prompt was open, even one that took the same `/dev/sdX`, is never written: the card says the drive is not the one you chose any more, and nothing was written.

The card shows the drive, the percent, the speed and the time left. *Cancel* stops the write: before `dd` starts, nothing was written; after, the stick is unusable until it is flashed again. A failure says what went wrong in plain words (password prompt closed, drive busy, drive unplugged, no space) and whether anything was written.

Once written, *Verify* reads back exactly the image's length from the stick (one more password prompt), computes its SHA-256 and the image's, and says *Verified* or *Does not match*.

With [*Format…*](#formatting-a-usb-drive), this is one of the two places Shelf writes outside `~/.cache/dms-shelf/`: the stick you confirmed, and nothing else.

## Formatting a USB drive

**Status:** built and tested on `dev` with a made-up drive and a played UDisks only; not yet run on a real drive.

> [!WARNING]
> *Format…* erases what you format: the partition, or with *Whole drive* every partition of the drive. Nothing can bring the files back. Before you confirm, check the name, the size and the `/dev/sdX` line against the drive in your hand.

*Format…* is in three places, and each opens the same sheet:

- the menu of the drive's tile in [Places](#places): right-click it, or press <kbd>Menu</kbd> with the keys on it;
- the [palette](#the-palette) (<kbd>Ctrl</kbd>+<kbd>K</kbd>), while you are inside the drive or the keys are on its tile;
- the card the Island shows when a drive is plugged, as its last button.

Only a removable drive on USB is offered. An internal disk, a built-in card reader and the drive the system runs from never are; a read-only drive and one in an LVM or a RAID get the sheet, which says why it will not format them.

The sheet names the drive (*SanDisk Ultra · 29 GiB · /dev/sda*) and offers:

| Choice | What it does |
| --- | --- |
| Format | exFAT (selected first), FAT32, NTFS, ext4 or btrfs. A format whose `mkfs` tool is missing is greyed; the line under it names the package and has *Install* |
| Name | The volume's name, filled with the current one. Only what the format keeps stays as you type: 11 plain capitals on FAT32, 15 characters on exFAT, 32 on NTFS, 16 bytes on ext4, 255 on btrfs |
| *Encrypt with a passphrase (LUKS)* | The volume is encrypted (LUKS2); the passphrase is typed twice, masked. Only Linux unlocks such a drive, and a lost passphrase cannot be recovered |
| *Full erase* | Zeros are written over everything first. Slow: minutes on a small stick, hours on a large drive |
| *Whole drive (new partition table)* | The drive gets a new GPT table and one partition (typed *Microsoft basic data* for exFAT, FAT32 and NTFS, so Windows and macOS read it). Off, only the partition the tile shows is formatted and the rest of the drive stays. It is on at first for a drive that does not have exactly one partition, such as a stick an installer was written to |

*Format…* asks first, in DMS's confirmation in its danger style: *Format “VACANCES”?*, then the drive's make, size and device and what will be erased. *Cancel* is selected; <kbd>Enter</kbd> on it, or <kbd>Esc</kbd>, erases nothing and leaves the sheet as it was. *Format* starts:

1. The drive is checked again, through UDisks: removable, on USB, not a system drive, of the size and behind the `/dev/disk/by-id` name you confirmed, nothing of the running system mounted from it. Anything else stops there, and nothing was changed.
2. What is mounted from it is unmounted, and an unlocked encrypted volume locked.
3. UDisks formats it, as GNOME Disks does. polkit decides whether a password is asked: for a removable drive in your own session it usually asks none. There is no `pkexec`.
4. The new volume is unlocked if it is encrypted, with the passphrase you just typed, then mounted (read-write, no program runs from it), and opens in the panel. A toast says *Formatted as exFAT*.

Meanwhile the sheet shows the step, and for a full erase the percent done. Closed, it shows them again when you open *Format…* again. *Cancel* stops a full erase; a file system being made runs to its end. A failure says what went wrong in one sentence (password prompt closed, drive busy, drive unplugged) and whether the drive must be formatted again; the sheet stays open to try again.

The passphrase goes to the script on its standard input and to UDisks over D-Bus. It is never in a command line, a log, a toast or a file, and Shelf does not keep it: the two fields are emptied when the format starts.

Shelf does not unlock an encrypted drive when you plug it again: your file manager asks for its passphrase. A btrfs drive is mounted right after its format, but is not among the file systems Shelf mounts when a drive is plugged.

## Secrets

**Status:** works on `dev`, with the settings at their defaults.

Shelf spots these, in the clipboard and on the shelf:

- API keys and tokens shaped like GitHub's, GitLab's, Slack's, Stripe's, AWS's, Google's and OpenAI's; JWTs; PEM private keys;
- payment cards (with the Luhn check) and IBANs (with the mod 97 check);
- 2FA codes: 6 to 8 digits alone;
- passwords: a single word of 8 to 128 characters that mixes three or four of lower case, upper case, digits and symbols and does not read as words, like `hT7pVxa3QmK9dE` or `x7#Kq!2mPz9L`; also the word-digits-symbol shape `Summer2024!`. Names, file names, versions, hashes, UUIDs, links, paths, e-mail addresses, phone numbers, colours, dates and code are left alone ([how](research/password-detection.md));
- copies from password managers that mark themselves (`x-kde-passwordManagerHint`): held as a secret, never shown in the history.

The password guess misses about 4 generated passwords in 100 made only of letters and digits (fewer with symbols), and a human password made of words such as `correct-horse-battery`. It can hold a random-looking id, such as a video id or `i7-13700K`: **Not sensitive** puts it back, and the *Passwords* switch (Settings, Secrets) turns the guess off.

- **Masked**: a row shows `••••••••x7Q`, eight dots then the secret's last three characters, and under it the app it was copied in when Shelf knows it (*from Proton Pass*, *from Firefox*: the window that had the focus). A 2FA code and a secret shorter than 12 characters are fully masked. Hold the eye to reveal it; it hides again when you let go.
- **Deleted by itself**: a countdown ring runs down, 60 s for a 2FA code and 5 minutes for the rest (both settings), then the secret is gone.
- **Memory only**: never in the state file, the settings, a toast, the search or a log; gone when the session ends.
- **Never on disk** (on by default): DMS saves its clipboard history to its database. When a new entry turns out to be a secret, Shelf deletes it from DMS's history and keeps it in memory instead. It sat in DMS's database for that moment, but the Clipboard tab never lists it unmasked: it shows once held. Only entries that arrive while Shelf runs are deleted, never one that was already there and never a pinned one.
- **Ignore copies from** (empty by default; Settings, Secrets): app ids such as `org.keepassxc.KeePassXC` or `kitty`, typed and added with *Add* (case aside). A copy made while one of them has the focus is deleted from DMS's history as it arrives, text or picture, and Shelf keeps nothing of it, not even as a secret. Like *never on disk*, it sat in DMS's database for that moment; a pinned entry, or one there before Shelf started, is never deleted. Shelf cannot see which app made a copy, only which window has the focus when DMS announces it: a copy an app makes in the background is judged by the focused window, and an ignored app focused while another copies makes that copy leave too. Find an app id with `niri msg focused-window` or `hyprctl activewindow`.
- **Not sensitive** puts a false alarm back into DMS's history; **Mark sensitive**, in a text row's [menu](#the-row-menu), does the opposite.
- A secret pastes and drags like any text. Pasting it does not leave it in DMS's history: the new entry is moved out again.
- Held secrets sit on top of the Clipboard tab, newest first, each with its countdown ring. A search keeps only those whose text holds its words, matched in memory.
- A secret text dropped on the shelf is held the same way, never kept as a file.

## Places

**Status:** on `dev`. Proton Drive was run against a real account for reading only (remote, quota, listing); downloads, uploads to a chosen folder, *Send back*, a USB drive, eject and a phone were run on programs played by hand, not on real hardware.

Under the header of the Shelf tab sits a row of places: **Recents** (the 20 newest files of Downloads, of Screenshots and of the files your apps opened lately), **Downloads**, **Screenshots**, **Proton** when rclone has a Proton Drive remote (with its quota), a **USB drive** while one is mounted (with *Eject*) and a **phone** while KDE Connect reaches one. <kbd>↑</kbd> from the first row gives the tiles the keys; <kbd>F5</kbd> reads them again. A right click on the drive's tile, or <kbd>Menu</kbd> with the keys on it, opens its menu: *Open*, [*Format…*](#formatting-a-usb-drive) and *Eject*.

A click opens the place in the panel: its folder in the list, a breadcrumb in the tabs' place, the pane beside it.

| Key | Does |
| --- | --- |
| <kbd>Enter</kbd> | Opens the folder, or the file in its app (a file of the drive comes down first) |
| <kbd>←</kbd>, <kbd>Backspace</kbd>, <kbd>Alt</kbd>+<kbd>←</kbd> | Up one folder, onto the one just left; from the place's root, back to the shelf |
| <kbd>→</kbd> | Open the folder, or widen the file's preview as <kbd>Space</kbd> does |
| <kbd>Alt</kbd>+<kbd>→</kbd> | Forward again, down the folders just left |
| <kbd>Del</kbd> | Deletes the file or folder after one confirmation: from the drive on Proton, to the Trash elsewhere |
| <kbd>F2</kbd> | Renames the file or folder |
| <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd> | Makes a new folder, its name ready to type |
| <kbd>Ctrl</kbd>+<kbd>X</kbd>, then <kbd>Ctrl</kbd>+<kbd>V</kbd> | Cuts the file, then moves it into the folder shown. With nothing cut, <kbd>Ctrl</kbd>+<kbd>V</kbd> only says so: the clipboard is put on the shelf from the Shelf and Clipboard tabs |
| <kbd>Esc</kbd> | Stops the current row's download, then back to the shelf |
| <kbd>Space</kbd> | The preview; a file of the drive comes down for it up to 5 MiB, a larger one says *Too large for a preview* |
| <kbd>Ctrl</kbd>+<kbd>S</kbd> | Puts the file or folder on the shelf, or every ticked one (one of the drive comes down first). <kbd>Ctrl</kbd>+<kbd>Enter</kbd> does it too while a path is typed |
| <kbd>Menu</kbd>, <kbd>Shift</kbd>+<kbd>F10</kbd> or right click | The row's menu: *Open*, *Open with*, *Show in folder*, *Copy*, *Copy path*, *Keep on the shelf*, *Rename*, *Send to*, and *Move file to Trash…* (*Delete from the drive…* on Proton) |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> | Copies the file |
| <kbd>Ctrl</kbd>+<kbd>H</kbd> | Shows hidden files |
| <kbd>F5</kbd> | Reads the folder again |
| typing | Filters the folder shown |

A single click opens a folder. Drag a row into another app to give it the file; with rows ticked, the drag carries every ticked file. Ticked rows that are on the drive only come down first, each with its ring, and a toast asks you to drag again once they are here. A folder of the drive comes down whole first (its row wears a ring, <kbd>Esc</kbd> stops it), then leaves with your next drag. The rows of a folder's wide preview (its columns) are dragged the same way, have the same menu, and <kbd>Ctrl</kbd>+<kbd>S</kbd> puts the chosen one on the shelf. A file kept sends its icon to the **Shelf** pill, back for that moment with a count of what landed (*+1*), and its row wears a small check on its icon from then on, as does every row whose file is already on the shelf. The header shows where you are: each folder of the path is a button, the arrows beside it go back and forward, and the mouse's side buttons do the same. With the [Swipe Back](https://github.com/lung595/swipeBack) plugin, two fingers across the touchpad do it too.

- **Proton Drive.** A folder's first listing takes a few seconds (*Reading Proton…*); the drive's root is read ahead while the places show, and when the pointer rests on its tile. A folder read before shows at once and is read again behind, unless it was read less than 30 s ago. Nothing tells Shelf when the drive changes: it is read when you open a folder and on <kbd>F5</kbd>. Its file names stay in memory, never on disk. A file you open, keep, copy or drag comes down to `~/.cache/dms-shelf/drive/`; it then wears a small check, and opens at once. If you change that copy, its row says *Changed here* and the pane offers **Send back to Proton**, which replaces the online file only after you confirm. There is no public link on Proton Drive: the globe opens drive.proton.me. Offline, the last list stays, greyed but for what was downloaded. A session that ended turns the tile into *Reconnect*: it asks the drive again (*Connecting…*), and if the session is still refused opens a terminal on `rclone config update REMOTE --all`, where you type your password or a new 2FA code (Enter keeps a value).
- **New files.** With *Show new files above the shelf* on (Settings, Places; on by default), a file you just made in Pictures, Videos, one of the folders right in them (Screenshots, a recorder's own folder) or Downloads is offered on one line between the places and the shelf: the three newest, newest first. A click on one, or <kbd>↑</kbd> from the first row then <kbd>Enter</kbd>, puts it on the shelf as a drop would; <kbd>Shift</kbd> with either opens it instead; <kbd>Del</kbd> or its cross dismisses it; it can be dragged straight into another app. An offer nobody takes goes after ten minutes, and none survives a restart. A file shows only once it is whole (its size stopped changing), so a recording or a download in progress waits. Never offered: hidden and temporary files (`.part`, `.crdownload`, `.tmp`, `~`…), empty files, folders, anything deeper than those folders, a file already on the shelf, a file Shelf wrote itself, and files that come more than three within ten seconds in one folder (a script, a build, an archive being unpacked). The line never moves the rows under a pointer on its way: it waits for it to rest. Each folder has its switch, and up to five folders of your own can be added; they are watched without the folders in them.
- **New screenshots on the shelf.** With *Put new screenshots on the shelf* on (Settings, General; off by default), each picture saved to the Screenshots folder from then on lands on the shelf by itself, as a reference to the file, a second after it is written. Pictures already there and files renamed by hand are left alone; one already on the shelf is not added again. Shelf watches the folder with `gio monitor` only while the switch is on.
- **Dropping on a place.** While you drag a file, Downloads, the USB drive and the phone are chips over the drop pane: a drop copies the file there (never over another: it takes the next free name) or sends it to the phone. A drop on the folder you are browsing goes into that folder, or into the folder's row you let go on.
- **Putting a file in a folder of the drive.** The drive is in the drop pane's *Send to*: it wears its name and its quota. Rest on it and the drive opens under the drag; rest on a folder and it opens too (its ring fills first); rest on the header's back arrow and it goes up a folder, or out of the drive from its root; let go to send. Or let go on the drive at once: the drive opens and the file waits in a bar at the bottom. The folders you sent to lately come first; typing searches them and the folders already opened since the shell started. <kbd>Enter</kbd> or <kbd>→</kbd> opens a folder, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> or *Put here* sends to the folder shown, <kbd>Esc</kbd> cancels. The same file already there counts as sent; another of that name is replaced. Not there yet: making a new folder, and sending later when offline.

### Typing a path

On the Shelf tab, a search that starts with `/`, `~` (your home folder) or `file://` (decoded) is read as an address bar: the list shows the entries of the folder it names whose names match the last part you typed, the best first: the exact name, then those that start with it, then those that hold it, then those that hold its letters in order, folders before files, case aside. Hidden entries show only once that part starts with a dot. The header's path says where you are, from *Computer*. <kbd>Tab</kbd> completes the chosen name (a folder's gets its `/`, so you type on inside it), <kbd>Enter</kbd> goes into a folder (after a `/`, the folder you typed itself), which is then browsed as any place, or widens a file's preview, <kbd>Ctrl</kbd>+<kbd>Enter</kbd> puts the entry on the shelf, a folder too. A folder that is not there says *No folder “…”*. <kbd>Esc</kbd> clears the path and the shelf is back. The folder is read once your typing rests in it, one level only; typing on in it reads nothing again. The best match is the chosen row, but its file is not read for a preview until you choose it yourself (<kbd>↑</kbd> <kbd>↓</kbd>, the pointer or <kbd>Enter</kbd>). A path typed in a folder you browse leaves it only while it is there: erase it and that folder is back. With the search closed, <kbd>/</kbd> only opens it: type <kbd>/</kbd> again, or start with `~`.

## Cloud

**Status:** works on `dev`, from the drop pane's *Share* and from the Cloud button of a shelf file.

Cloud sends a file with [rclone](https://rclone.org) to one of your remotes, into a `Shelf` folder. *Share*'s choices are your remotes, each as **send** and, when the remote can make public links, **send and share**, which copies the link to the clipboard and says so. A wavy progress bar shows the upload on the row; the button beside the pane's bar cancels it. After a failure, the pane offers *Retry* and *Dismiss*.

- Shelf asks rclone for your remotes the first time you rest on *Share* or send a file, not before; *Share* says *Looking for your accounts…* meanwhile. A remote whose details cannot be read is still offered, for *send* only.
- A file dropped straight on *Share* only passes through the shelf: its row wears a dashed edge and the cloud in its wavy ring while it is sent, says it is up, then leaves upward. A send that failed stays as an ordinary row, for *Retry* or *Dismiss*; a row you pin meanwhile stays too.
- A shelf file with a copy on an account wears a small cloud on the corner of its icon and names the account after its size (*ISO · 2.4 GiB · Proton Drive*). Its pane says *On Proton Drive* beside the format while every button still fits, else the cloud alone. It only says so: a click does nothing.
- The file keeps its name in `Shelf/`. The same file already there counts as sent; another file of that name is replaced (Proton Drive and Google Drive keep the old one as a revision).
- *Retry* sends the file again. When the file arrived but the link could not be made, it asks only for the link.
- The link goes to the clipboard and nowhere else: not on the row, not in a log. The *Link copied* toast does not show it.
- With the panel closed, a toast names the item and how its send ended (*photo.webp: Sent to proton*, or why it failed); a shared one says *Link copied* instead.
- With no rclone, or no remote yet, *Share*, the row and a toast say so, and *Share*'s choices and the pane offer *Install rclone* or *Set up in a terminal* (`rclone config`). Shelf never sets up an account for you. After the setup, the next rest on *Share* lists your remotes again.
- Some remotes cannot make public links (Proton Drive, for example): they only offer *send*.
- The network is used only for these gestures.

## Keys and command line

| Key | Action |
| --- | --- |
| <kbd>Mod</kbd>+<kbd>S</kbd> / <kbd>Mod</kbd>+<kbd>V</kbd> | Open the Shelf or Clipboard tab; the other key switches tabs, the same key again closes (once bound, see the [README](../README.md#3-bind-the-keys)) |
| <kbd>↑</kbd> <kbd>↓</kbd> | Move between rows |
| <kbd>Home</kbd> <kbd>End</kbd> | With nothing typed in the search: the first or last row (with words typed, the field's own) |
| <kbd>PgUp</kbd> <kbd>PgDn</kbd> | A page of rows up or down |
| <kbd>Shift</kbd>+<kbd>↑</kbd> <kbd>Shift</kbd>+<kbd>↓</kbd> | Tick on from the current row, as a file manager extends a selection; going back unticks what the run added |
| <kbd>Enter</kbd> or click | Clipboard tab: paste into the app you were in; while the [paste queue](#the-paste-queue) waits, <kbd>Enter</kbd> pastes its next entry |
| <kbd>Shift</kbd>+<kbd>Enter</kbd> or <kbd>Shift</kbd>+click | Clipboard tab: copy only |
| Click | Shelf tab: select the row and hold its preview |
| <kbd>Enter</kbd> or double-click | Shelf tab: open the file in its default app. With a [path typed](#typing-a-path) in the search: go into the folder, or widen the file's preview |
| <kbd>Ctrl</kbd>+<kbd>Enter</kbd> | Shelf tab: show the file in its folder. Clipboard tab, on a copied path: show it in its folder. A file waiting for a folder of the drive: put it in the folder shown (*Put here*). With a [path typed](#typing-a-path) in the search: put the chosen entry on the shelf, a folder too |
| <kbd>Ctrl</kbd>+<kbd>C</kbd> | Shelf tab: copy the file (a link or a text as text); with rows ticked, their files together, for a file manager to paste. With text selected on a picture, on both tabs: copy that text |
| <kbd>Ctrl</kbd>+<kbd>Alt</kbd>+<kbd>C</kbd> | Shelf tab: copy the file's path as text (the row menu's *Copy as* has its name, its text and its picture too) |
| <kbd>Ctrl</kbd>+<kbd>V</kbd> | Either tab, with the search closed: put what the clipboard holds on the shelf: copied files (a video too, never read), a picture or a text (a secret is never added). With the search open, it pastes into the search |
| <kbd>Ctrl</kbd>+<kbd>A</kbd> | On a picture with text, with nothing typed in the search: select all its text (see [Text in pictures](#text-in-pictures)). Otherwise tick every row shown (the search applies; with words typed, the first press selects them in the field); again when all are ticked, untick them |
| <kbd>Ctrl</kbd>+<kbd>E</kbd> | Clipboard tab, a copied command: edit it in its terminal card, the caret at the end (a click on the card does the same). <kbd>Ctrl</kbd>+<kbd>Enter</kbd> or a click outside the card saves it to the same entry, <kbd>Esc</kbd> puts the text back, <kbd>Tab</kbd> reaches the card's copy button |
| <kbd>Ctrl</kbd>+<kbd>T</kbd> | A text in another language (a copied text, a `.txt` or Markdown file, a PDF): translate it into your language, on this computer. Once translated: choose the translation, so <kbd>Enter</kbd> pastes it and <kbd>Ctrl</kbd>+<kbd>C</kbd> copies it; again to go back to the original |
| <kbd>Ctrl</kbd>+<kbd>D</kbd> | Shelf tab, a file of yours: duplicate it beside the original as *name (copy).ext*, then *(copy 2)*, never over a file; the copy's row comes right under the original's |
| <kbd>Ctrl</kbd>+<kbd>O</kbd> | Shelf tab: add files with the file picker, as **+** does |
| Click, click again, drag, <kbd>Shift</kbd>+click on a picture | Select its text: a block, all of it, from letter to letter, up to a word |
| <kbd>F2</kbd> | Shelf tab: rename the file, or the ticked files together with a number each. Clipboard tab: name a pinned entry. In a folder's wide preview, an entry chosen: rename that entry. <kbd>Enter</kbd> confirms, <kbd>Esc</kbd> cancels |
| <kbd>Space</kbd>, <kbd>→</kbd> <kbd>←</kbd> | Widen or narrow the preview: <kbd>→</kbd> widens it as <kbd>Space</kbd> does, <kbd>←</kbd> narrows it (in a place, with the preview narrow, <kbd>←</kbd> and <kbd>→</kbd> are the place's, below). With words typed in the search, <kbd>→</kbd> moves in them; in an editor, both move the caret |
| <kbd>→</kbd> <kbd>←</kbd> | In a folder's wide preview: <kbd>→</kbd> enters it, <kbd>↑</kbd> <kbd>↓</kbd> choose an entry, <kbd>→</kbd> or <kbd>Space</kbd> opens it beside the list, <kbd>←</kbd> goes back, and from the first column narrows the preview (see [Folders in columns](#folders-in-columns)) |
| <kbd>Shift</kbd>+<kbd>←</kbd> <kbd>Shift</kbd>+<kbd>→</kbd> | A video or a song seen wide: 5 s back or on, played or not. On a picture's selected text, they stretch the selection instead |
| <kbd>Shift</kbd>+<kbd>Space</kbd> | A video or a song: play or pause it, in the pane or wide, as its round button (and a click on a video's picture, its poster too) does |
| <kbd>F</kbd> | A video, a picture, a PDF or office page: widen the preview as <kbd>Space</kbd> does; <kbd>F</kbd> again, in any wide preview, or <kbd>Esc</kbd> narrows it. On any other row, on the Clipboard tab or with the search open, <kbd>F</kbd> types |
| <kbd>K</kbd> | A video or a song seen wide: play or pause it |
| <kbd>J</kbd> <kbd>L</kbd> | A video or a song seen wide: 10 s back or on; on a video, pressed again while the badge shows, they add up |
| <kbd>M</kbd> | A video or a song seen wide: mute or unmute it. A video's volume and mute stay for the next video until Shelf restarts; a song's are the music's own |
| <kbd>↑</kbd> <kbd>↓</kbd>, <kbd>Ctrl</kbd>+<kbd>↑</kbd> <kbd>Ctrl</kbd>+<kbd>↓</kbd> | A video or a song seen wide: louder or quieter by 5 %, <kbd>↑</kbd> unmutes; <kbd>Ctrl</kbd>+<kbd>↑</kbd> <kbd>Ctrl</kbd>+<kbd>↓</kbd> move between rows |
| <kbd>,</kbd> <kbd>.</kbd> | A video seen wide: pause, then one frame back or on |
| <kbd>&lt;</kbd> <kbd>&gt;</kbd> | A video seen wide: slower or faster, from 0.25× to 2×, the pitch kept; each video starts at 1× |
| <kbd>1</kbd> … <kbd>9</kbd> | A video or a song seen wide: jump to 10 % … 90 % of it (<kbd>0</kbd> still fits a video's zoom) |
| <kbd>PgUp</kbd> <kbd>PgDn</kbd> <kbd>Home</kbd> <kbd>End</kbd> | A PDF or office page seen wide: the page before or after, the first or the last (narrow, they move between rows) |
| <kbd>+</kbd> <kbd>-</kbd> <kbd>0</kbd> | A picture, a PDF or office page, or a video seen wide: zoom in or out about the middle (a pinch or <kbd>Ctrl</kbd> and the wheel zoom about the fingers or the pointer); <kbd>0</kbd> fits it again |
| <kbd>Enter</kbd> | In a folder's wide preview, an entry chosen: open that entry in its app (<kbd>F2</kbd> renames it) |
| <kbd>Ctrl</kbd>+click or <kbd>Ctrl</kbd>+<kbd>Space</kbd> | Tick or untick the row (see [Ticking several rows](#ticking-several-rows)) |
| Hold still 0.4 s, then move up or down | Sweep: tick the row and every row up to the pointer (see [Ticking several rows](#ticking-several-rows)) |
| <kbd>Ctrl</kbd>+<kbd>K</kbd> | Open the [palette](#the-palette): every action of the row, or of the ticked rows, and the panel's own, filtered as you type |
| <kbd>Ctrl</kbd>+<kbd>M</kbd>, <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>M</kbd> | Shelf tab: the palette on *Move to* alone, or on *Copy to* |
| <kbd>Alt</kbd>+<kbd>1</kbd> … <kbd>Alt</kbd>+<kbd>9</kbd> | With <kbd>Alt</kbd> held, the [drop pane](#dropping-onto-the-island) of the row or the ticked rows: a digit runs a line, or opens it and then picks its choice |
| <kbd>Menu</kbd>, <kbd>Shift</kbd>+<kbd>F10</kbd> or right click | Open the [row menu](#the-row-menu), or the QR code's own menu while it shows; <kbd>↑</kbd> <kbd>↓</kbd> move, <kbd>Enter</kbd> picks, <kbd>→</kbd> or <kbd>Enter</kbd> opens a submenu, <kbd>←</kbd> or <kbd>Esc</kbd> goes back |
| <kbd>/</kbd> or <kbd>Ctrl</kbd>+<kbd>F</kbd> | Search (or just type; in a video or a song seen wide, typing does not search: only <kbd>/</kbd> or <kbd>Ctrl</kbd>+<kbd>F</kbd>) |
| <kbd>Tab</kbd> | Switch tabs. With a [path typed](#typing-a-path) in the search: complete the chosen name. In a Markdown note's table: the next cell (<kbd>Shift</kbd>+<kbd>Tab</kbd>, the one before), a new row after the last |
| <kbd>Ctrl</kbd>+<kbd>1</kbd> <kbd>Ctrl</kbd>+<kbd>2</kbd> | Go to the Shelf or the Clipboard tab |
| <kbd>Delete</kbd> | Remove the row, or every ticked row as one removal |
| <kbd>Backspace</kbd> | With the search closed, as <kbd>Delete</kbd>; with words typed, it edits them |
| <kbd>Shift</kbd>+<kbd>Delete</kbd> | Shelf: move the file itself to the Trash, after a confirmation; with rows ticked, every file of yours among them after one confirmation that counts them (permanent delete: the row menu, <kbd>Shift</kbd> held). Clipboard tab: as <kbd>Delete</kbd> |
| <kbd>Ctrl</kbd>+<kbd>Z</kbd> | Bring back the row, the ticked rows, or the rows of *Clear all*, removed in the last 5 seconds; after a move to the Trash, the files come back from the Trash too; after a *Move to*, the files go back where they were |
| <kbd>Ctrl</kbd>+<kbd>S</kbd> | Pin or unpin the row; in a [place](#places) or a folder's wide preview, put the file or folder, or the ticked ones, on the shelf |
| <kbd>Esc</kbd> | Close the row menu, then the palette, then the key sheet, then let the text selected on a picture go, then the QR code, then the preview, then the comparison, then the search, then untick the rows, then close the Island; in a note's editor, first give the keys back to the list (the next Esc goes on); in a place, first stop the row's download |
| <kbd>←</kbd> <kbd>→</kbd> | On the row of [places](#places), which <kbd>↑</kbd> from the first row reaches: the next place; <kbd>Enter</kbd> opens it, <kbd>↓</kbd> or <kbd>Esc</kbd> gives the rows the keys back |
| <kbd>←</kbd>, <kbd>Backspace</kbd>, <kbd>Alt</kbd>+<kbd>←</kbd> | In a place: up one folder, onto the one just left; from the place's root, back to the shelf |
| <kbd>→</kbd> | In a place: open the folder, or widen the file's preview as <kbd>Space</kbd> does |
| <kbd>Alt</kbd>+<kbd>→</kbd> | In a place: forward again, down the folders just left; the mouse's side buttons go back and forward too |
| <kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd> | In a place: make a new folder |
| <kbd>Ctrl</kbd>+<kbd>X</kbd>, <kbd>Ctrl</kbd>+<kbd>V</kbd> | In a place: cut the file, then move it into another folder |
| <kbd>F5</kbd> | In a place: read the folder again. On the shelf: read the places again |
| <kbd>Ctrl</kbd>+<kbd>H</kbd> | In a place: show or hide hidden files |
| <kbd>F1</kbd> | Show or hide every key of the panel; <kbd>Esc</kbd> hides it too |

```sh
dms ipc call shelf toggle shelf       # open the Shelf tab, or close it if it is shown
dms ipc call shelf toggle clipboard   # same for the Clipboard tab
dms ipc call shelf open shelf         # open on a tab, never close
dms ipc call shelf status             # JSON, counts and states only
dms ipc call shelf queue start        # the paste queue: start, stop, paste the next entry,
dms ipc call shelf queue next         # or its counts as JSON (status), never an entry
dms ipc call shelf add "$PWD/file"    # shelve a file or folder: an absolute path, as a drop would
dms ipc call shelf paste 2            # paste the 2nd newest entry into the focused app
dms ipc call shelf paste sig          # paste the pinned entry named "sig" (F2 names one)
dms ipc call shelf private on         # private mode: nothing copied is kept for 10 min (off ends it)
```

The `shelf` target has more commands, for working on Shelf only: see [Developer commands](DEBUGGING.md#developer-commands).

`paste N` counts newest first, 1 the newest: the held secrets first, then the history by the time it was copied, a pinned entry in its place (not on top, as the tab lists it). A held secret goes back as a new text, as a click on its row does. `paste NAME` takes the pinned entry with that name, case aside; a part of a name works when only one name holds it. Bind either to a key in your compositor, as `queue next` above. An unknown or ambiguous name answers `SHELF_NOT_FOUND` and pastes nothing.

### Add from a file manager

`add` takes one absolute path. A file already on the shelf is not added twice, and one that does not exist shows *Could not add to the shelf*. A file manager can call it on the selected files.

Nautilus: save this as `~/.local/share/nautilus/scripts/Add to Shelf` and make it executable (`chmod +x`). It is then in the right-click menu, under *Scripts*.

```sh
#!/bin/sh
# Nautilus gives the selected files one per line
printf '%s\n' "$NAUTILUS_SCRIPT_SELECTED_FILE_PATHS" | while IFS= read -r f; do
    [ -n "$f" ] && dms ipc call shelf add "$f"
done
```

Dolphin: save this as `~/.local/share/kio/servicemenus/shelf-add.desktop` and make it executable. It is then in the right-click menu, under *Actions*.

```ini
[Desktop Entry]
Type=Service
MimeType=all/all;
Actions=add

[Desktop Action add]
Name=Add to Shelf
Icon=list-add
Exec=dms ipc call shelf add %f
```

DMS's own `dms ipc call clipboard toggle`, the bar's clipboard button, a bar popout, a screenshot, a click outside and <kbd>Esc</kbd> still close an open Island.

## When the Island cannot host Shelf

**Status:** works on `dev`.

Shelf uses DMS internals that are not a plugin interface. It checks every one of them before taking an Island's clipboard view, and an Island that lacks one keeps DMS's own view (`"incompatible"` in `dms ipc call shelf status`). If Shelf's panel fails to appear, DMS's view comes back within 1.5 s with a toast.

Shelf then opens its own window instead of the Island. It does so when:

- no Island passed the check,
- DMS does not send the request to an Island (no Island on the focused screen shows the clipboard, for example),
- or the *Advanced* setting asks for the window even where an Island could host Shelf.

The window holds the same panel, with the same keys and the same drop pane. It opens centred just under the top bar (at the top edge when the bar is elsewhere), at the size of DMS's *clipboard size* setting: 500 × 480, 650 × 550, 720 × 720 or 860 × 860. A click outside it or <kbd>Esc</kbd> closes it. Shelf builds the panel only while the window is open, so a closed window runs nothing.

Without an Island nothing at the top of the screen takes a drag, so Shelf puts a thin see-through strip just under the bar, centred and as wide as the window, on every screen. Drag something across it: the window opens on that screen at the Shelf tab, and you drop onto the window. The strip never takes the keyboard; it catches clicks only inside its few pixels. A shelf row dragged out of the window closes the window and does not reopen it on its way past the strip.

## Settings

Every setting applies as soon as it is saved.

Open DMS's Settings, then Plugins, then Shelf. A rail on the left lists seven categories; the search field above it (<kbd>Ctrl</kbd>+<kbd>F</kbd> or <kbd>/</kbd>, <kbd>Esc</kbd> clears) filters every page at once and the rail counts the matches.

- **General**: on top, **Keyboard shortcuts**: *Bind* puts <kbd>Super</kbd>+<kbd>S</kbd> or <kbd>Super</kbd>+<kbd>V</kbd> in DMS's keybinds (niri, Hyprland, mango), *Bind all* both, and a key bound already shows its keycaps; then how long an unpinned item stays (1 hour to 1 week, or *Unlimited*, which keeps it until you remove it; 1 day by default; after a restart only with the next setting on), removing an item once it is dropped elsewhere (off), keeping the shelf across reboots (off), putting new screenshots on the shelf (off, see [Places](#places)), what a click on a clipboard row does (paste, or copy only; <kbd>Shift</kbd> does the other), **type filters in search** (on: a search that starts with `is:image`, `is:link`... shows that type only; off, `is:` is searched as words), and up to five **favourite folders** for *Copy to* (*Add a folder* opens DMS's folder picker; only the paths are saved).
- **Secrets**: one switch per kind of secret (API keys and tokens, private keys, web tokens, payment cards, IBANs, 2FA codes, passwords that look generated, password-manager copies; all on), how long a 2FA code (1 min) and the other secrets (5 min) stay, *never on disk* (on), *ignore copies from* (no app), and how long private mode lasts (10 min).
- **Actions**: what a quick drop does before you pick a choice: the picture format (WebP), the audio format (MP3), the hash (SHA-256), the quality (balanced; *smaller* or *better* changes the WebP, JPG, AVIF, MP3 and Ogg settings, the video and PDF shrink), and where results go (on the shelf, or next to the original file: `photo.webp`, else `photo-2.webp`, never over another file; a private copy's result and a PDF's pages stay on the shelf), the **Text languages** `tesseract` always reads (empty at first: your system's language and English, then each picture's own; type `tesseract`'s codes to add some beside those, `jpn vie`: one whose pack is missing is left out of the read and offered in Tools, and a language's name, `french`, is no code) and **Live Text** (on; off, no picture is read on its own, the *Text* action still reads). Then *Online lyrics* (on; lrclib.net gets a song's title, artist, album and length only) and the *Music volume* the player starts at (100 %).
- **Translation**: offer translations (on), your language (the system's), languages never to translate, and the engine: install or remove it. See [Translation](#translation).
- **Cloud**: share by default (off), and where your accounts come from: Shelf uses your rclone remotes.
- **Tools**: the programs behind the actions and the package of each, as your package manager names it. A package with a missing program has an *Install* button next to it (`pkexec` with `dnf`, `apt-get`, `pacman` or `zypper`, which asks for your password), and *Install all* on top installs every missing one at once; its action's choice in the drop pane and its pane button install it too. Live Text also needs the language packages of your languages, which *Install* brings with `tesseract`, and its script detection (`tesseract-osd`); once `tesseract` is there, the list ends with the script detection, the packs of the languages typed in *Text languages* and those of each script Live Text met, each with *Install*.
- **Advanced**: where Shelf opens (automatic, the Island or a window) and a **Reset** button that puts every setting back to its default.

The panel's size is not a Shelf setting: it is DMS's *clipboard size*, in Settings, Clipboard, Appearance.

## Report a problem

Open a [bug report](https://github.com/lung595/Shelf/issues/new?template=bug.yml) with the output of `dms ipc call shelf status` and your DMS version. The status holds counts and states only, never clipboard content. Never paste clipboard content, a secret or a file path into an issue. How to look further yourself: [DEBUGGING.md](DEBUGGING.md).

## Privacy

The full list of programs Shelf starts is in the [README](../README.md#privacy).

- **No network access, no telemetry.** The network is used only by rclone, when you send to the cloud or ask for its remotes, and, once rclone has a Proton Drive remote, when the Shelf tab opens (its quota, at most every ten minutes), when you browse the drive and when a drag of a file starts over the panel (its root is read ahead); and by KDE Connect, when you send to a device or when the Shelf tab opens (which devices are reachable). Links open in your browser only when you click them. The QR code is made by Shelf itself.
- **Programs Shelf starts**, each with a fixed list of arguments (never a shell string):
  - when you press a file row, in case you drag it: `python3 -I` with `scripts/portal.py`, which hands the file to the document portal, so a Flatpak app can open it; it ends after 60 s;
  - when you copy a file: `python3 -I` with `scripts/clip.py`, the file's path, its URI and nothing else on its standard input. It holds the clipboard and stays until the next copy replaces it, even after the shell ends; it opens a file only when it is one picture, to hand its bytes to the app that pastes it, and passes the files to the document portal for Flatpak apps. Where it cannot run: DMS's own `clipboard.copyFile`, or `wl-copy --type text/uri-list` for several files;
  - when you press <kbd>Ctrl</kbd>+<kbd>V</kbd> in the panel: `timeout 5 wl-paste --list-types`, then one read of the clipboard, never both: `timeout 10 wl-paste --type TYPE | head -c` for a text or a list of files (1 MiB at most), or `timeout 30 wl-paste --type image/…` straight into a new file (0600) of `~/.cache/dms-shelf/` for a picture. For copied files, one `sh` loop of `[ -r FILE ]` that tells which ones can be read, and `python3 -I` with a three-line built-in script that reads the real path behind a document portal's path (its `user.document-portal.host-path` attribute). A password manager's copy is not read;
  - from a row's menu, when `kdeconnect-cli` is installed: `kdeconnect-cli -a --id-name-only` each time the menu opens, to list the reachable devices; `kdeconnect-cli --device=… --share=FILE` or `--share-text=TEXT` when you pick *Send to*. The text sent is in that program's arguments while it runs, where every account on this machine can read it, so a secret is never offered a device. *Save a copy…* and *Copy to ›* run `test -e`, then `cp -n -T`, never over a file; *Copy contents* runs `stat -L`, then `head -c 65536`; *Open with ›* asks DMS for the file's type and its apps, and DMS starts the app you pick, with the file;
  - when you run an action: that action's tool (`ffmpeg`, `ffprobe`, `7z`, `python3` with `scripts/hash.py`, `tesseract`, `gs`, `pdftoppm`, `pdftotext`, `qpdf`, `exiftool`, `soffice`, `pandoc`, `udisksctl`, `gdbus`, `xdg-open`, `kdeconnect-cli`, `lp`);
  - <kbd>Ctrl</kbd>+<kbd>D</kbd>: `test -e`, then `cp -n -T` beside the file; *Move to*: `mv -n -T` into the folder, or `rclone copyto` to an account and then `dms trash put` on the file, and on <kbd>Ctrl</kbd>+<kbd>Z</kbd> `mv -n -T` back or `rclone deletefile` of the account's copy; after a move to the Trash, <kbd>Ctrl</kbd>+<kbd>Z</kbd> runs `dms trash list --json`, then `dms trash restore`, never over a file;
  - when you run a copied command: your terminal, only after you press *Run*;
  - when you compare two ticked texts: `python3 -I` with a short built-in script (difflib), both texts as JSON on its standard input, each cut past about 1 MB; never for a secret. A shelf text file is read first with `head -c 4000000`;
  - for translation ([Translation](#translation)), only while *Offer translations* is on: at load, `unshare -rn true` (can a program run without network?) and Shelf's own Python with `scripts/translate.py status`, which lists the language models on the disk. When you press *Install translation* or *Download*: `python3 -I` with `scripts/translate.py install` or `model`, which uses the network to fetch Argos Translate from PyPI (and PyTorch's CPU build from download.pytorch.org) and the language models from Argos's index, into `~/.local/share/dms-shelf/translate/`; no text of yours is part of it. When the pane shows a text in another language, and only then: that Python with `scripts/translate.py serve`, inside `unshare -rn` (a network of its own, with no way out) where the kernel allows it, the text on its standard input (its first 5 000 characters), never in an argument; it is let go after two idle minutes. Never for a secret, code, a link or a path. Translations are kept in memory only. *Remove* in Settings: `rm -rf` of that one folder;
  - when the Clipboard tab's pane shows an entry that is [code](#copied-code): `bat` with fixed arguments and the entry's text on its standard input (its first 500 lines, 64 KiB at most), once per entry; the same for each code block of a Markdown note open in the editor (20 blocks at most), once per block and again only when you change it; for YAML also `python3 -I` with a short built-in script that checks it with PyYAML, the text on its standard input; the same script prints a tidy copy when you press *Format*. Never for a secret, a 2FA code or an entry marked sensitive;
  - for the places of the Shelf tab, each time their row shows (the panel opens on that tab, a place closes) and on <kbd>F5</kbd>, at most every 2 s: `find -H` one level of your Downloads and of `Pictures/Screenshots` (names, sizes and dates, never a content), `cat` of `~/.local/share/recently-used.xbel` then one `find` on the files it names, `lsblk -J` for a mounted USB drive, `kdeconnect-cli -a --id-name-only` when it is installed (5 s at most), `rclone listremotes --long` until a Proton Drive remote is known, then `rclone about REMOTE: --json` at most every ten minutes. When you go into a folder of a folder's wide preview (<kbd>→</kbd>): `stat` then `find -H` of that one folder on this computer, or the `rclone lsjson` below for a folder of the drive not read yet; a file there is read only once you open its preview, as a shelf file is. When you open a place: `find -H` of the folder shown, or `rclone lsjson REMOTE:FOLDER` (60 s at most) with one `find` of that folder's downloads in `~/.cache/dms-shelf/drive/`; the same `rclone lsjson` of the drive's root when a drag of a file starts over the panel. When you open, keep, copy, drag or preview (<kbd>Space</kbd>, up to 5 MiB) a file of the drive: `install -d -m 700`, then `rclone copyto REMOTE:FILE` into that folder. `rclone copyto` back to the drive only after you confirm *Send back to Proton*, or when you put a file in one of its folders. `test -e` then `cp -n -T` when you drop a file on Downloads or a USB drive, `kdeconnect-cli --share=FILE` on the phone; `udisksctl mount -b PARTITION -o ro,noexec,nosymfollow` when you click *Mount* on a USB drive (without `ro` for a drive you trusted, and without the click when *Mount trusted drives when plugged* is on; only FAT, exFAT, NTFS and ext4), `udisksctl unmount` then `power-off` when you eject; `rclone about` again, then your terminal with `rclone config update REMOTE --all` if the session is still refused, when you press *Reconnect*. The drive's file names are kept in memory only, until the shell ends;
  - when you type a path in the Shelf tab's search (one that starts with `/`, `~` or `file://`): `find -H` one level of the folder it names (names, sizes and dates, never a content), once the typing has rested 150 ms in that folder, and again only when it reaches another one; never deeper. The entries are only matched in memory, and none is read for a preview until you choose it (<kbd>↑</kbd> <kbd>↓</kbd>, the pointer or <kbd>Enter</kbd>). <kbd>Enter</kbd> on a folder browses it as a place, read the same way;
  - for the cloud: `rclone listremotes` and `rclone backend features` the first time you rest on *Share* or send a file, `rclone copyto` and `rclone link` when you send, and your terminal with `rclone config` when you press *Set up in a terminal*;
  - for *Flash to USB…* on an ISO: `realpath -e`, `stat -L`, `findmnt` and `lsblk` (read only) each time the drive list opens and twice more before writing; after you confirm, `udisksctl unmount` for each mounted partition of the stick, then `python3 -I` with `scripts/flash.py`, which runs `pkexec /usr/bin/python3 -I scripts/flash.py --guard`: as root, `lsblk` checks the stick's size and serial, then `/usr/bin/dd` writes onto it; *Verify* reads it back the same way and hashes the image with `scripts/hash.py`. The [README](../README.md#privacy) has each argument;
  - for *Format…* on a USB drive: `lsblk` (read only) each time its sheet opens; after you confirm, `python3 -I` with `scripts/format.py`, its job on its standard input, which asks UDisks2 over D-Bus to unmount, format, unlock and mount the drive you confirmed. No `pkexec`: polkit decides. The [README](../README.md#privacy) has each step;
  - when you press *Install*: `pkexec` with your package manager (`dnf install -y`, `apt-get install -y`, `pacman -S --needed --noconfirm` or `zypper --non-interactive install`) and that tool's package (for `tesseract`, with the language packages of your languages and `tesseract-osd`); a language pack offered by Live Text or in Tools installs the same way; *Install all*, in Settings, Tools, runs it once with every missing package, so one password prompt;
  - at load and after an install: a check of which tools exist (`command -v` for each), then `tesseract --list-langs` for the languages it has;
  - on the Shelf tab: `gio open` (or `xdg-open` where `gio` is missing) when you open a row or a folder's entry; `gdbus call` to your file manager's `org.freedesktop.FileManager1.ShowItems` for <kbd>Ctrl</kbd>+<kbd>Enter</kbd> and *Show in folder*; `stat` (the file's device and inode, never its content), `mv -n -T`, then `stat` again when you rename a row's file with <kbd>F2</kbd>, and before a rename of several files one `find` that tells which of the new names exist; `cat` reads a dropped link or text back from its file in `~/.cache/dms-shelf/` when you open, copy or run an action on it; `stat` and `find` (one level, through a symlinked folder) to list a folder, `7z l` to list an archive, for the preview;
  - on the Shelf tab, when you select a Markdown, text, code, PDF or office file, and only then ([Previews of files](#previews-of-files)): `stat -L` for its date and size, then `head -c 65536` (Markdown and text), `bat` with the file's path (its first 500 lines), `pandoc --sandbox` (office documents, its answer cut at 64 KiB), or `pdfinfo` and `pdftoppm` (one PDF page). What still runs stops when you select another row.
  - on both tabs, when you select a picture and `tesseract` is installed, and only then ([Text in pictures](#text-in-pictures)): 0.3 s later, where `tesseract-osd` is there, `tesseract PICTURE stdout --psm 0` for the script of its text, then `tesseract PICTURE stdout -l LANGUAGES tsv`, LANGUAGES being that script's packs or your languages (`fra+eng`) with Vietnamese's pack when it is there; a doubtful read with no script named is read once more in the other scripts' packs; text in columns is read once more with `tesseract PICTURE stdout -l LANGUAGES --psm 5 tsv`. A shelf picture is read from its own file; a copied one from a private file written for that read and deleted after it. A picture whose text is small is read once more: `ffmpeg -i PICTURE -frames:v 1 -vf scale=iw*3:ih*3:flags=lanczos COPY` draws a larger copy in `~/.cache/dms-shelf/`, `tesseract` reads it and it is deleted; without `ffmpeg`, `tesseract PICTURE stdout -l LANGUAGES --psm 11 tsv`. What still runs stops when you select another row or close the panel, and after 20 s. Never for a held secret. A link or an address read in a picture opens with `gio open` (or `xdg-open`), only when you press its button;
  - on the Shelf tab, when a PDF's page is shown, *Live Text* is on and `pdftotext` is installed, and only then ([Previews of files](#previews-of-files)): 0.3 s later, `pdftotext -bbox-layout -f N -l N FILE -`, for the words of that page and where they are. It stops the same way. Never for a file gone missing;
- **Clipboard history**: read through DMS's own backend, page by page, only while the panel is open. Each new entry is also read once when it arrives, to catch a secret; a picture, a pinned entry or one over 64 KiB is never read. Shelf keeps no copy of it.
- **Secrets**: kept in memory only, never in the state file, the settings, a toast or a log, and gone when the session ends. An entry of DMS's history that is detected as a secret is deleted from that history a moment after it arrives (a setting, on by default): it sat in DMS's database for that moment. Only entries that arrive while Shelf runs are deleted, never an older one and never a pinned one. An entry you mark sensitive from its menu is deleted from that history the same way.
- **Files**: Shelf points at your original file and copies it only when there is no stable one, into `~/.cache/dms-shelf/` (folder 0700, files 0600). Every result is written under a new name in that folder. A PDF preview's pages are PNG files in its `preview/` folder, deleted when the row leaves the shelf, when they fall out of the 20 last previews, and at each load. Shelf deletes or overwrites files only inside it. The changes to an original are your own: <kbd>F2</kbd> rename (same folder, never over another file); *Move to* (to a folder, or sent to an account and then put in the Trash; <kbd>Ctrl</kbd>+<kbd>Z</kbd> within 5 s brings it back); and, after you confirm, *Move to Trash…* or <kbd>Shift</kbd>+<kbd>Delete</kbd> (`dms trash put`), or *Delete permanently…* (the row menu with <kbd>Shift</kbd> held: `rm -rf --one-file-system`). <kbd>Ctrl</kbd>+<kbd>D</kbd> and *Copy to ›* write a new file, never over one.
- **Written to disk** by DMS, on this machine only: your settings, the names and places of the shelf's items, the choice each action used last, and the names you gave to pinned clipboard entries (each with the entry's number, never its content), in `~/.local/state/dms/plugins/shelf_state.json`. Never the content of a row.
- **Toasts and logs** never hold the content of a row.
