import QtQuick
import QtQuick.Shapes
import QtQuick.Templates as T
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import "../core/Actions.js" as Actions
import "../core/Batch.js" as Batch
import "../core/Catalogue.js" as Catalogue
import "../core/Drag.js" as Outgoing
import "../core/Feed.js" as Feed
import "../core/Files.js" as FileRules
import "../core/Help.js" as Help
import "../core/Hover.js" as Hover
import "../core/Menu.js" as Menu
import "../core/Palette.js" as Palette
import "../core/Path.js" as Typed
import "../core/Queue.js" as Queue
import "../core/Qr.js" as Qr
import "../core/Stack.js" as Stack
// ui/Row.qml is shadowed by QtQuick's Row positioner: reach it by this name
import "." as Ui

// What the Island shows in its clipboard slot: two tabs, a list on the left and
// the preview of the current row on the right. The current row and the preview
// are drawn as one surface, in the item's own colour: the row flows into the pane.
// While something is dragged over the Island, the drop pane (ui/DropPane.qml) opens under the
// pane's header with what a drop can do, family by family, the preview making room; anywhere else is a plain drop on the shelf.
// Alt held shows the same pane for the current row, a digit on each line. Each row has a menu
// (ui/RowMenu.qml).
// On the Shelf tab a row of places sits under the header (ui/Places.qml); a click on one opens
// it here: its folder's rows take the list, the breadcrumb takes the tabs' place (ui/Crumbs.qml)
// and ui/PlacePane.qml the pane, until Esc gives the shelf back.
// It follows the contract of the face it replaces (ClipboardExpanded.qml).
FocusScope {
    id: root

    required property var daemon
    // What hosts the face outside an Island (window/ShelfWindow.qml): anything with close()
    property var host: null
    readonly property var controller: {
        for (let p = parent; p; p = p.parent)
            if (p.clipboardExpandedComponent !== undefined)
                return p.controller;
        return null;
    }
    // The controller as last known: the Loader unparents the face before destroying it
    property var held: null
    readonly property bool onShelf: daemon.tab === "shelf"
    // The places source, and whether one of its places is open here in the shelf's stead
    readonly property var places: daemon.places
    readonly property bool browsing: onShelf && places.at !== ""
    // A path typed in the search ("/", "~" or "file://", core/Path.js parse), on the shelf or in a
    // folder one opened: that folder is browsed as a place (PlaceStore.address), its rows the
    // entries the last name typed matches, as an address bar lists them; null for any other search.
    // pathTyped reads the words alone: what it opens must not change what it reads (a binding loop)
    readonly property var pathTyped: onShelf && places.ready && places.carry === null ? Typed.parse(search.text, daemon.store.home) : null
    readonly property var address: places.at === "" || places.at === "folder" ? pathTyped : null
    // The typing opened that folder from the shelf: the shelf comes back once the words are no
    // path any more (Esc, another word, the other tab). Enter into a folder makes it a place as any
    property bool typedPlace: false
    // The folder browsed when a path was typed in it (Enter went into it before): the words gone,
    // it is back, wherever they led meanwhile; null while no path is typed there
    property var addressFrom: null
    // The current row is only the best match of the path typed, not one chosen: its file is not
    // read (its preview, a folder's listing) until ↑ ↓, the pointer or Enter choose it, as the
    // Privacy section says. Each letter typed guesses again; widened, the row is chosen
    property bool guessed: false
    readonly property bool guessing: guessed && !previewing
    onPathTypedChanged: {
        if (pathTyped && (places.at === "" || places.at === "folder")) {
            if (places.at === "") {
                typedPlace = true;
                wentWay = 0;
                // As openPlace: the shelf's ticks are not the place's rows
                daemon.ticks = [];
            } else if (!typedPlace && addressFrom === null)
                addressFrom = places.path.slice();
            places.address(pathTyped.parts, pathTyped.name);
            // The best match is the current row, as each letter typed sorts them anew
            list.currentIndex = 0;
            guessed = true;
            whole(0);
        } else if (!pathTyped)
            leaveAddress();
    }
    // The words are no path any more: a folder they opened from the shelf closes, one browsed
    // before them is back, with every entry
    function leaveAddress() {
        guessed = false;
        if (typedPlace) {
            typedPlace = false;
            previewing = false;
            places.close();
        } else if (addressFrom !== null) {
            places.address(addressFrom, "");
            addressFrom = null;
        }
    }
    // Inside the drive while it is formatted: its files are going, a card says how far it is. A
    // format cancelled or failed there keeps the card, with what that left and the way on, until
    // the drive is left: its folder is empty or gone, and saying so would hide why
    readonly property bool formatting: browsing && places.at === "usb" && (daemon.formatter.working || formatFailed)
    property bool formatFailed: false
    // The ticks of the rows shown: a place's, by their file (places.mark), or the shelf's
    readonly property var ticks: browsing ? places.ticks : daemon.ticks
    // The tile of the row of places the keys are on (↑ from the first row); -1 when the list has them
    property int tileFocus: -1
    readonly property var items: browsing ? places.rows : onShelf ? daemon.shelfItems : daemon.clipItems
    // The real clipboard history: the backend searches it and gives it page by page
    readonly property bool remote: items === daemon.feed.rows
    readonly property bool dropHot: daemon.dragging
    // A shelf row is being dragged, not something from outside
    readonly property bool leaving: daemon.grabbed !== null && places.carry === null
    // A file is being put in a folder of the drive (store/PlaceStore.qml, carry): held over
    // the panel, the folders open under it; dropped first, it waits for its folder
    readonly property bool placing: browsing && places.carry !== null

    // The foot's keys, lower than DMS's own (two lines of small text): the hints stay discreet
    component FootKey: DKeycap {
        implicitHeight: Theme.fontSizeSmall + Theme.spacingXS + Theme.spacingXXS
    }
    // The drive of the places stands for the cloud in the drop pane's Share: resting on it opens
    // the drive, a drop on it too
    readonly property bool driveTile: places.ready && (places.proton === "ok" || places.proton === "offline")
    // What the pane says after the drive's name: what its place says (the quota, or "Offline")
    readonly property string driveLine: driveTile ? strip.detail(places.tiles.find(tile => tile.id === "proton") ?? {}) : ""
    // The drop pane (ui/DropPane.qml, core/Palette.js map): what a drop on it does, by family.
    // It shows while something is dragged over the Island (not into a place being browsed), and
    // while Alt alone is held over a row, a digit on each line (Alt+1…9)
    readonly property bool mapByKey: holding.mods.length === 1 && holding.mods[0] === "alt" && !dropHot && it !== null && !browsing && !kbar.shown && renaming === null
    // What it acts on (as acting()): the dragged row, the ticked ones when they are dragged, the
    // rows that joined the drag; something from outside has no row yet (ids empty, the rows it
    // makes on landing take the drop). Under Alt: the ticked rows, else the current one.
    readonly property var mapWho: dropHot && (!browsing || leaving) || mapByKey ? mapSubject() : null
    readonly property var dropMap: mapWho ? mapFamilies(mapWho) : []
    readonly property bool mapOn: dropMap.length > 0 && mapWho !== null
    // The family under the pointer, the one sprung open, the choice under the pointer in it; -1 for none
    property int mapHot: -1
    property int mapOpen: -1
    property int mapChoice: -1
    // 0 to 1 while the pointer rests on a family that is about to open (or on the drive, about
    // to open it)
    property real mapDwell: 0
    // The ids of the rows that joined the drag (the pointer rested on them), and the row it is on now
    property var mapMates: []
    property var mapOver: null
    // The pane names its target itself: the line at the foot steps back
    readonly property bool mapQuiet: mapOn && mapHot >= 0
    readonly property alias dropPane: dropPane
    // The folder row a held drag rests on ("a/b", "" for none), its index and how far its ring
    // is; where the pointer was when a folder last opened under it
    property string springKey: ""
    property int springAt: -1
    property real springT: 0
    property point sprungAt: Qt.point(-99, -99)
    // Send to's Copy | Move switch: a place there moves the file when on. Memory only
    property bool sendMove: false
    // The place last left, { at, ahead }: the mouse's forward button opens it again
    property var lastPlace: null
    // The title of the current row while its folder is read again: it stays the current one
    property string heldTitle: ""
    readonly property int rowHeight: Theme.listItemHeight
    // Space widens the pane over the list
    property bool previewing: false
    // The row whose wide preview was last closed by hand (Esc, Space, ←, its back arrow, the
    // mouse's back button), by id: the mouse's forward button widens it again while that row is
    // still the current one. Another row, folder, place or tab forgets it, so forward never
    // opens a preview that was not open on the row chosen
    property var narrowed: null
    readonly property bool reopens: narrowed !== null && !previewing && it !== null && it.id === narrowed
    // The way of the last move in a place (PlaceStore went): -1 up, 0 straight, 1 down
    property int wentWay: 0
    // What the wide preview shows (the pane's `shown`), and the size of the face that would show
    // it best: a portrait page at the full width, a landscape picture whole at the full height, a
    // document as tall as its text; 0 keeps the size the host gave. ui/ShelfWindow.qml grows to it, within the screen;
    // the Island keeps its sheet, which only DMS's clipboardSize sets.
    readonly property Item wideShown: previewing ? paneOn?.shown ?? null : null
    // The pane on show, the shelf's (ui/Pane.qml) or a place's (ui/PlacePane.qml): the same members
    // (shown, stage, columns, edit()); what it shows, wide or not, plays or pauses on Shift+Space
    readonly property Item paneOn: placePane.visible ? placePane : pane.visible ? pane : null
    // The columns of a folder seen wide (ui/Columns.qml), null when the wide preview has none
    readonly property Item columns: previewing ? paneOn?.columns ?? null : null
    readonly property real wideAspect: {
        const stage = previewing ? paneOn?.stage ?? null : null;
        // Its own pixels: a video's, not its smaller poster's (Zoomable.pixels)
        if (stage && stage.pixels.width > 0 && stage.pixels.height > 0)
            return stage.pixels.width / stage.pixels.height;
        return 0;
    }
    // A Markdown or office document: as tall as its text, past which it scrolls
    readonly property real wideNatural: wideShown?.natural ?? 0
    property real wantWidth: 0
    property real wantHeight: 0
    // F1 and Space held down: the key sheet, or the wide preview, stays for as long as the key
    // is down and goes when it is let go; a short press still switches it on or off. The key
    // whose press opened something and when, null otherwise; a press shorter than holdMs is a tap.
    property var heldKey: null
    property int holdMs: 350
    // Shift, Ctrl or Ctrl+Alt held alone for hintMs: the foot says what the next key would do for
    // the current row (core/Help.js hold(), chord() and held()), until the modifier is let go or
    // another key is pressed. Nothing moves and nothing is covered: the words take the place of
    // the foot's own hints. Not in the row menu (Shift fills the file's card there), nor while the
    // key sheet or a rename has the keys.
    property var holding: Help.idle
    property int hintMs: 280
    // (nor while a place is browsed: those keys act on the shelf's rows)
    readonly property string chord: menu.renderActive || keysShown || renaming !== null || batching || browsing ? "" : Help.chord(holding)
    // The chord the foot speaks for, "" before hintMs and after
    property string hinted: ""
    readonly property var heldHints: hinted === "" ? [] : Help.held(hinted, {
        "shelf": onShelf,
        "row": it !== null,
        "file": onShelf && it !== null && it.missing !== true && Actions.files.includes(kind),
        "own": onShelf && it !== null && it.missing !== true && daemon.own(items, list.currentIndex),
        "path": !onShelf && kind === "path",
        "typed": search.text !== "",
        "searching": searching,
        "undo": undoing,
        "queue": onShelf ? null : Queue.counter(daemon.queue),
        "copyFirst": daemon.copyFirst,
        "pinned": it?.pinned === true,
        "ticked": it !== null && daemon.ticks.includes(it.id),
        "video": onShelf && (kind === "video" || kind === "audio") && typeof paneOn?.shown?.toggle === "function"
    }, s => I18n.trFor("shelf", s))
    // The foot says a key takes the current file away: its row is tinted meanwhile (ui/Row.qml)
    readonly property bool heldWarn: hint.free && heldHints.some(h => h[2] === "warn")
    // Another chord joins one already spoken for at once (Alt after Ctrl); a first one waits
    onChordChanged: {
        if (chord === "" || hinted !== "") {
            holdWait.stop();
            hinted = chord;
        } else
            holdWait.restart();
    }
    // This face's session began: a second start while it shows is only the keyboard coming
    property bool started: false
    // Hidden with a modifier down, its release never comes
    onVisibleChanged: visible || (started = false, holding = Help.idle)
    // A click on a shelf row pins the pane on it: resting the pointer on another row no longer
    // moves it, until the pointer leaves the list or another row is clicked
    property bool pinned: false
    // The motions of the hover, one switch each, all on. Off, that part behaves as it did before
    // them. How they work together: fxShapeFirst says which row the tab aims at; fxFollow moves
    // that aim towards the pointer while it moves; fxSpring and fxLiquid are how the tab's two
    // edges get there; fxGlide is the pane's content.
    // - fxShapeFirst: the tab goes to the row under the pointer at once and follows every row
    //   of a sweep; the pane's content waits for the pointer to rest (70 ms instead of 120 ms),
    //   and a row no longer has a hover background of its own.
    // - fxSpring: a spring carries the tab, DMS's own preset, in place of the curve: a new
    //   target mid-flight keeps the speed.
    // - fxLiquid: the edge ahead goes faster than the edge behind, so the tab stretches the way
    //   it goes (2.4 rows at most), then is the row again.
    // - fxFollow: while the pointer moves the tab leans to it, up to centred on it at speed,
    //   and the row takes it back as the pointer slows (core/Hover.js, magnet).
    // - fxGlide: the preview slides in from the side the list was travelled to, over the old
    //   one fading out, with no pop; a copied picture shows its small copy until the sharp one came.
    property bool fxShapeFirst: true
    property bool fxSpring: true
    property bool fxLiquid: true
    property bool fxFollow: true
    property bool fxGlide: true
    // fxShapeFirst: the row the pointer is on while the pane still shows another one; -1 once
    // they are the same. Until then, 70 ms at most, Enter, F2, Delete, Space and the menu key
    // act on the row the pane shows (list.currentIndex), not on the row under the tab; a click
    // or a right click acts on the row it is on, which becomes the current one at once.
    property int lead: -1
    // The current row was last chosen by a pointer at rest: the list then does not scroll to
    // show it whole (see whole()). A key, a click or a search choose it with the list following.
    property bool byPointer: false
    // A row the pointer chose was cut by the list's edge and has just been scrolled whole: the
    // pointer picks no other row until it moves again, or the list would scroll row after row
    property bool settled: false
    // Where the pointer was (in the scene) when the wide preview narrowed: the list comes back
    // under a still pointer, and the row there is no choice either (or forward could not widen
    // the preview again); null when it was not over the face, and once it moved over a pixel
    property var stillAt: null
    // fxFollow: the pointer's height in the list and its speed there, px per ms; 0 once it
    // rests. `mark` is the height and the time (ms) the speed was last measured from.
    property real pointerY: 0
    property real pointerSpeed: 0
    property var mark: [0, 0]
    // The pointer's trail in the list, [x, y, ms, on a trip]: on its way to the pane it crosses
    // rows that are not what it goes to (core/Hover.js, trip)
    property var trail: [0, 0, 0, false]
    // The id of the row whose title is a field (F2): a shelf file's name, a pinned clipboard
    // entry's, "column" for the chosen entry of a folder's columns; null when none
    property var renaming: null
    // The batch rename's field is open at the foot (ui/BatchName.qml): F2 with several shelf rows ticked
    property bool batching: false
    // The search field stays folded into its icon until it is asked for or typed in
    property bool wantSearch: false
    readonly property bool searching: wantSearch || search.text !== ""
    // The indexes of the rows the search keeps (core/Stack.js, as Row.shown): the backend's answer
    // as it is, else the titles that match. While a file waits for its folder the places search
    // for it (places.seek) and every row they give is kept. Counted on the list, which follows a removal after the
    // model: the current row is never read before its delegate went.
    readonly property var kept: Stack.kept(Array.from({
            "length": list.count
        }, (_, i) => remote ? "" : items.get(i)?.title ?? ""), placing || address ? "" : search.text, remote)
    readonly property int found: kept.length
    // The search field, kept in the header
    readonly property alias search: head.search
    // Where the drag is, in this item's coordinates
    property point dragPos: Qt.point(-1, -1)
    // The QR code the row menu made of a row's text, { id, rows, text } (core/Qr.js): the pane
    // shows it instead of the preview until Esc, its close button or another row; a right click
    // on it, Menu or Shift+F10 open its own menu (qrMenu())
    property var qr: null
    // Its menu is on while it shows; a secret's code has none, so its text and its picture never
    // leave memory (no file, no copy, no device)
    readonly property bool qrMenuOn: qr !== null && qr.id === it?.id && !qr.secret
    // The row menu's Translate on a row: { id, text }, its whole text (a file's start). The pane
    // shows the translation card instead of the preview until Esc, its close button or another
    // row. useTranslation: Ctrl+T, or a click on the translation, chose it for Enter and Ctrl+C
    // on this row; the row's own text is never replaced
    property var translating: null
    property bool useTranslation: false
    // The copied texts whose card the user sent away (Esc, its close button), by id: their plain
    // preview stays, the editor with it, until Ctrl+T or the menu's Translate asks again
    property var untranslated: ({})
    readonly property alias menu: menu
    // A sweep (ui/Row.qml: hold a row, then move): the row it started on, the ticks it started
    // from, the ids it can tick, the pointer's height in the list then and now; null when none runs
    property var sweep: null
    // F1: the sheet of every key covers the body until F1 or Esc
    property bool keysShown: false
    // Shift+Up or Down ticking from a row, as a file manager extends a selection: the row it
    // started on and the ticks there were then (core/Stack.js sweep()); null when none runs
    property var extending: null
    // Ctrl+A with words in the search went to the field (it selects them): the next one ticks the rows
    property bool textAll: false
    // A removal on this tab waits 5 s for Ctrl+Z (daemon.undo): the hint line says so
    readonly property bool undoing: daemon.undo !== null && daemon.undo.tab === daemon.tab
    // A file manager's cut: the ids of the shelf rows whose files wait for a paste elsewhere
    // (ui/Row.qml draws them dashed and half there).
    // shortcut: nothing fills it yet; Ctrl+X waits for DMS's clipboard to put several files as a
    // cut (copyFile takes one, and no cut), then sets it and clears it on the paste
    property var cuts: []
    readonly property alias kbar: kbar
    // The pane's translation card (ui/TranslateCard.qml): the keys and the tests reach it
    readonly property alias translation: pane.translate
    // Where the pane rests (the palette takes its place there), not where it is drawn on the way
    readonly property real paneEdge: body.side

    // The row the pane describes, read through its delegate so every change shows
    // null too when the search kept no row: the current one is hidden then
    readonly property var it: found > 0 ? list.currentItem?.entry ?? null : null
    readonly property string kind: it?.kind ?? ""
    readonly property bool busy: (it?.op ?? "") !== ""
    readonly property color accent: accentOf(it)
    // The current folder or archive of the shelf, and its entries once the daemon read them:
    // { total, entries } or { error }; null until then
    readonly property string listPath: onShelf && !guessing && (kind === "folder" || kind === "archive") && it?.missing !== true ? Outgoing.pathOf(it?.url ?? "") : ""
    readonly property var listing: listPath === "" ? null : daemon.files.listings[listPath] ?? null
    // The current clipboard row's whole text, once the backend gives it; "" until then
    property string full: ""
    readonly property real bend: Math.min(rowHeight / 2, Theme.cornerRadiusL)
    // Weight of the pane's figures: they swell in when another row is shown
    property real heft: 700
    // The ongoing motions (glow, sway, sheen, liquid) run only while the face shows and
    // DMS lets things move: animation speed above 0 and Reduce motion off.
    // SettingsData is DMS's; the preview stand-ins have none, hence typeof.
    readonly property bool moving: visible && Window.visibility !== Window.Hidden && Theme.currentAnimationBaseDuration > 0 && !(typeof SettingsData !== "undefined" && SettingsData.reduceMotion)

    clip: true

    function focusFace() {
        search.forceActiveFocus();
        return true;
    }

    // DMS's buttons take the keyboard on a click (StrongFocus): Space would then press the button
    // again instead of widening the preview, and the face's keys would stop. A button of the face
    // gives the keys back once let go (taking them on the press would cancel the click): to the
    // field of the face it took them from (the editor's text or find, a rename), else to the
    // search, also when it took them from another button. A click that hands them on (a field
    // it opens) keeps its choice. DMS's slider takes them on a press or a drag too: it gives them
    // back once the drag ends.
    readonly property Item focused: Window.activeFocusItem
    property Item keysWere: null
    property Item lent: null
    property Item back: null
    function holds(outer, item) {
        for (let p = item; p; p = p.parent)
            if (p === outer)
                return true;
        return false;
    }
    function typable(item) {
        return (item instanceof TextInput || item instanceof TextEdit) && !item.readOnly;
    }
    function giveBack() {
        const b = lent, to = back;
        Qt.callLater(() => b === lent && b && !b.pressed && !b.isDragging && b.activeFocus && (to && to.visible && to.enabled ? to.forceActiveFocus() : focusFace()));
    }
    onFocusedChanged: {
        // A button reached with Tab (the terminal card's Copy, from its edited text) keeps the keys
        lent = (focused instanceof T.AbstractButton || focused instanceof T.Control && "isDragging" in focused) && focused.focusReason !== Qt.TabFocusReason && holds(root, focused) ? focused : null;
        if (lent)
            back = typable(keysWere) && holds(root, keysWere) ? keysWere : null;
        keysWere = focused;
        if (lent)
            giveBack();
    }
    Connections {
        target: root.lent
        // A button has no isDragging, a slider no pressed
        ignoreUnknownSignals: true
        function onPressedChanged() {
            root.giveBack();
        }
        function onIsDraggingChanged() {
            root.giveBack();
        }
    }

    // An item's colour: its kind's accent slot from the theme (Theme.accents: its fill reads on a
    // dark surface, its glyph on a light one), else the slot nearest its own hue (the copied
    // colour, a dropped picture's dominant colour), so text and icons read on the surface.
    // Kinds with neither take the theme's. A hue a kind with a slot kept from before is not read.
    // The swatches draw a copied colour as it is, from the row's tint, not from here.
    function accentOf(entry) {
        if (!entry)
            return Theme.primary;
        const slot = Theme.accents?.[Actions.hue[entry.kind] ?? ""];
        const wear = s => Theme.isLightMode ? s.onContainer : s.container;
        if (slot)
            return wear(slot);
        const raw = entry.tint || entry.hue || "";
        const own = raw === "" ? null : Qt.tint(raw, "transparent");
        if (!own || own.hslSaturation < 0.08)
            return entry.kind === "secret" || entry.kind === "otp" ? Theme.tertiary : onShelf ? Theme.primary : Theme.secondary;
        // The hue's distance round the wheel (0 to 1, both ends one colour) to each slot's fill
        const far = s => {
            const d = Math.abs(Qt.color(s.container).hslHue - own.hslHue);
            return Math.min(d, 1 - d);
        };
        const near = Object.values(Theme.accents ?? {}).reduce((best, s) => best && far(best) <= far(s) ? best : s, null);
        return near ? wear(near) : Theme.primary;
    }

    // A running action's line, the same on the tile, the row and the pane: "Convert · JPG · 40 %";
    // progress -1 when the tool tells none
    function progressText(op, progress) {
        return op + (progress < 0 ? "" : " · " + Math.round(progress * 100) + " %");
    }

    // The current row's whole text: from the backend, or a text dropped on the shelf from its cache file
    function fetchFull() {
        full = "";
        if (!it || browsing || it.kind === "image" || !remote && !daemon.dropped(items, it))
            return;
        const id = it.id;
        const done = text => {
            if (root.it?.id === id)
                root.full = text ?? "";
        };
        remote ? daemon.feed.fullText(id, done) : daemon.store.textOf(id, done);
    }

    // Where the row menu opens on screen, as DMS's clipboard menu works it out: the top left
    // of the window, else of the Island surface, plus the point in the face. null with neither
    // (the preview, the tests): the stand-in menu draws at the point in the face.
    // Called as root.surface(): a bare surface() is the item of that id below, not this
    function surface() {
        if (host)
            return {
                "tracker": host.transientSurfaceTracker,
                "screen": host.effectiveScreen,
                "x": host.alignedX,
                "y": host.alignedY
            };
        for (let p = parent; p; p = p.parent)
            if (p.launcherTransientSurfaceTracker !== undefined)
                return {
                    "tracker": p.launcherTransientSurfaceTracker,
                    "screen": p.effectiveScreen,
                    "x": p.targetScreenX,
                    "y": p.targetScreenY
                };
        return null;
    }

    // The row menu of row `at`, its corner at x, y in the face; from the keyboard its first
    // entry is selected. The devices are read again on each open and join the menu when known.
    // into: a submenu's key ("act:music_note:Audio"), to open on that one action's choices
    function menuAt(at, x, y, keyboard, into) {
        if (at < 0 || at >= list.count)
            return;
        if (browsing)
            return placeMenuAt(at, x, y, keyboard);
        select(at);
        daemon.listDevices();
        const row = items.get(at);
        const where = root.surface();
        menu.model = items;
        menu.row = {
            "id": row.id,
            "kind": row.kind,
            "name": row.title ?? "",
            "pinned": row.pinned === true,
            "held": daemon.held(items, row),
            "missing": row.missing === true,
            "own": daemon.own(items, at),
            // The folder the file sits in, for the card of its Trash entry
            "where": FileRules.folderOf(daemon.fileOf(items, at), daemon.store.home)
        };
        menu.transientSurfaceTracker = where?.tracker ?? null;
        // Its levels stay inside the panel: the top and bottom of the face on the screen
        const top = where?.y ?? 0;
        menu.show(where?.screen ?? null, (where?.x ?? 0) + x + Theme.spacingXS, top + y + Theme.spacingXS, keyboard === true, top, top + root.height, into);
    }

    // A place's row: a file manager's menu (core/Menu.js placeEntries). The place does what
    // changes its folder or needs the drive; the daemon the rest, on the row's own file
    function placeMenuAt(at, x, y, keyboard) {
        const r = items.get(at);
        // A recent destination while a file waits for its folder has nothing to offer
        if (!r || r.dest !== "")
            return;
        select(at);
        const id = r.id;
        fileMenu(items, id, placeRow(r), entry => placeDo(id, entry), x, y, keyboard);
    }

    // What core/Menu.js placeEntries reads of a place's row
    function placeRow(r) {
        return {
            "kind": r.kind,
            "name": r.title,
            "folder": r.folder === true,
            "online": places.online(r),
            "keep": places.keepable(r),
            "rename": places.changeable(r),
            "trash": places.changeable(r),
            "drive": places.at === "proton"
        };
    }

    // An entry of a place's menu, or of the palette in a place: true when the place did it (what
    // changes its folder or needs the drive); the rest is the daemon's (menuDo)
    function placeDo(id, entry) {
        const i = daemon.indexOf(places.rows, id);
        if (i < 0)
            return true;
        if (entry.id === "open")
            openRow(i);
        else if (entry.id === "keep")
            keepRows([i]);
        else if (entry.id === "rename") {
            previewing = false;
            renaming = id;
        } else if (entry.id === "trash")
            places.remove([i], false);
        // A folder's copy is the daemon's: the place copies a file, one of the drive once down
        else if (entry.id === "copyfile" && !places.rows.get(i).folder)
            places.copy(i);
        else
            return false;
        return true;
    }

    // The row menu on a file that is no shelf row (a place's row, a column's entry): pick(entry)
    // does what is its owner's and says so (true); the daemon does the rest (menuDo)
    function fileMenu(model, id, row, pick, x, y, keyboard) {
        const where = root.surface();
        daemon.listDevices();
        menu.model = model;
        menu.row = Object.assign({
            "id": id,
            "place": true,
            "pick": pick
        }, row);
        menu.transientSurfaceTracker = where?.tracker ?? null;
        const top = where?.y ?? 0;
        menu.show(where?.screen ?? null, (where?.x ?? 0) + x + Theme.spacingXS, top + y + Theme.spacingXS, keyboard === true, top, top + root.height);
    }

    // Ctrl+S, the menu's Keep, the pane's button: those rows of the place go on the shelf, a
    // folder too. The files of this computer land at once and leave their rows together (flew);
    // one of the drive follows once it came down
    function keepRows(indexes) {
        const now = [];
        let together = true;
        indexes.forEach(i => places.keep(i, true, (id, added) => {
            // On the shelf already: nothing leaves, the row's check says so again
            if (!added)
                list.itemAtIndex(daemon.indexOf(places.rows, id))?.nod();
            else if (together)
                now.push(id);
            else
                flew([id]);
        }));
        together = false;
        flew(now);
    }

    // Those rows of the place just went on the shelf: the icon of one of them, the current row's
    // when it is among them, flies there for all
    function flew(ids) {
        const at = ids.map(id => daemon.indexOf(places.rows, id)).filter(i => i >= 0);
        // A drive file may land once its folder, or the place, was left: nothing to show from
        if (at.length === 0 || !browsing)
            return;
        const lead = at.includes(list.currentIndex) ? list.currentIndex : at[0];
        const r = items.get(lead);
        // Only a row on view lets its icon fly: the wide preview hides the list, and a row built
        // past the list's edge is out of sight; the pill then only counts
        const row = previewing ? null : list.itemAtIndex(lead);
        const seen = !!row && row.y + row.height > list.contentY && row.y < list.contentY + list.height;
        shelved(seen ? row.leadRect() : Qt.rect(0, 0, 0, 0), r.src || (Actions.glyph[r.kind] ?? "draft"), ids.length, accentOf(r));
    }

    // THE hook of the confirmation that files went on the shelf from a place or a folder's columns:
    // from (a rect in the face: the icon they leave from, empty when it is not on view), look (a
    // picture's url, else a Material icon's name), count (how many), tint (the icon's colour).
    // ui/Shelved.qml plays it
    function shelved(from, look, count, tint) {
        shelvedFx.play(from, look, count, tint ?? Theme.primary);
    }

    // Where the Shelf pill comes back for that moment, its tab being away (ui/Shelved.qml): the
    // middle of a pill `width` wide. In the header, where it has room (ui/Head.qml shelfSpot);
    // with the header folded for the wide preview, on the preview's own bar, in the room
    // between its name and its buttons
    function shelfSpot(width) {
        const wide = browsing ? placePane : pane;
        const spot = head.folded ? wide.barSpot : head.shelfSpot(width);
        const at = (head.folded ? wide : head).mapToItem(root, spot.x, spot.y);
        return Qt.point(at.x, at.y);
    }

    // "Apply to all…": the actions the ticked files share, under the bar it was pressed in
    function batchMenu() {
        const where = root.surface();
        menu.model = daemon.shelfItems;
        menu.row = {
            "id": "batch",
            "batch": true,
            "kinds": daemon.batchKinds
        };
        menu.transientSurfaceTracker = where?.tracker ?? null;
        const top = where?.y ?? 0;
        menu.show(where?.screen ?? null, (where?.x ?? 0) + root.width / 2, top + root.height - Theme.spacingXL, false, top, top + root.height);
    }

    // An entry of the row menu, on the row it was opened on: the face renames and draws the QR
    // code, the daemon does the rest
    function picked(model, id, entry) {
        if (id === "batch")
            return daemon.batchPick(entry);
        if (menu.row?.place && menu.row.id === id)
            return menu.row.pick(entry) || daemon.menuDo(model, id, entry);
        if (id === "qr")
            return qrMenuOn && daemon.qrDo(entry, qr);
        const at = daemon.indexOf(model, id);
        if (at < 0)
            return;
        if (entry.id === "rename") {
            previewing = false;
            renaming = id;
        } else if (entry.id === "qr") {
            daemon.textOf(model, model.get(at), text => showQr(id, text));
        } else if (entry.id === "translate") {
            translateRow(id);
        } else if (entry.id === "untranslate") {
            closeTranslation();
        } else {
            daemon.menuDo(model, id, entry);
        }
    }

    // Whether the current row's menu offers Translate (core/Menu.js decides)
    function canTranslate() {
        return !browsing && Menu.entries(Object.assign({}, it), {
            "shelf": onShelf,
            "translate": daemon.translator.on,
            "pdf": daemon.tools.has("pdftotext")
        }).some(e => e.id === "translate");
    }

    // The translation card on a row of the open tab (the menu's Translate, Ctrl+K, Ctrl+T): a
    // copied text whole, the start of a .txt or Markdown file, the first pages of a PDF. The
    // text is read here; the daemon's translator is asked by the card (ui/TranslateCard.qml)
    function translateRow(id) {
        const at = daemon.indexOf(items, id);
        if (at < 0)
            return;
        const row = items.get(at);
        const show = text => {
            if (it?.id !== id)
                return;
            qr = null;
            // Asked again: the card this row was sent away from may come by itself once more
            if (untranslated[id]) {
                const left = Object.assign({}, untranslated);
                delete left[id];
                untranslated = left;
            }
            translating = {
                "id": id,
                "text": String(text ?? "").trim()
            };
        };
        const path = onShelf ? daemon.fileOf(items, at) : "";
        if (path !== "")
            daemon.translator.readFile(path, row.kind === "pdf", show);
        else
            daemon.textOf(items, row, show);
    }

    // The translation card gives the row its plain preview back (its close button, and Esc on a
    // card the user asked for or chose): what the menu asked is let go, and a copied text's own
    // card does not come again by itself
    function closeTranslation() {
        if (!translation.shows)
            return false;
        if (it && !onShelf)
            untranslated = Object.assign({}, untranslated, {
                [it.id]: true
            });
        translating = null;
        useTranslation = false;
        return true;
    }

    // The QR code of a row's text, drawn in the pane on this machine (the menu's, the pane's button)
    function showQr(id, text) {
        const rows = text === "" ? null : Qr.encode(text);
        if (!rows)
            return ToastService.showInfo(I18n.trFor("shelf", "This text does not fit in a QR code"));
        previewing = false;
        const row = items.get(daemon.indexOf(items, id));
        qr = {
            "id": id,
            "rows": rows,
            "text": text,
            "secret": !row || daemon.held(items, row) || row.kind === "secret" || row.kind === "otp"
        };
    }

    // The QR code's menu (core/Menu.js qrEntries), its corner at x, y in the face; from the
    // keyboard its first entry is selected. The devices are read again, as for a row's menu
    function qrMenu(x, y, keyboard) {
        if (!qrMenuOn)
            return;
        daemon.listDevices();
        const where = root.surface();
        menu.model = items;
        menu.row = {
            "id": "qr",
            "qr": true,
            "text": qr.text
        };
        menu.transientSurfaceTracker = where?.tracker ?? null;
        const top = where?.y ?? 0;
        menu.show(where?.screen ?? null, (where?.x ?? 0) + x + Theme.spacingXS, top + y + Theme.spacingXS, keyboard === true, top, top + root.height);
    }

    // What a command acts on, the ticked rows else the current one:
    // { shelf, file, kind, title, count (ticked), ids }
    function acting() {
        const picked = daemon.picked;
        const rows = picked.length > 0 ? picked : it ? [it] : [];
        return {
            "shelf": onShelf,
            "file": rows.length > 0 && rows.every(r => Actions.files.includes(r.kind)),
            "kind": rows[0]?.kind ?? "",
            "title": rows[0]?.title ?? "",
            "count": picked.length,
            "ids": rows.map(r => r.id)
        };
    }

    // Where "Move to" and "Copy to" go, in this order (core/Palette.js: the first is Ctrl+M's):
    // Downloads, the favourite folders, the plugged drive, then each cloud account and the
    // drive's recent folders. { key, name, icon, cloud, dir | remote, path }
    function destinations() {
        const out = [{
                "key": "downloads",
                "name": I18n.trFor("shelf", "Downloads"),
                "icon": "download",
                "dir": places.downloadsDir
            }];
        for (const f of Menu.folders(daemon.settings.favourites))
            out.push({
                "key": "dir:" + f.path,
                "name": f.name,
                "icon": "folder",
                "dir": f.path
            });
        if (places.usb && places.usbBare === "")
            out.push({
                "key": "usb",
                "name": places.usb.name,
                "icon": "usb",
                "dir": places.usb.mount
            });
        for (const c of daemon.cloud.choices.filter(c => !c.share)) {
            const proton = c.remote === places.remote;
            out.push({
                "key": "cloud:" + c.remote,
                "name": proton ? I18n.trFor("shelf", "Proton") : c.remote,
                "icon": "cloud",
                "cloud": true,
                "remote": c.remote
            });
            if (proton)
                for (const r of places.recent.filter(r => r.length > 0).slice(0, 3))
                    out.push({
                        "key": "cloud:" + c.remote + ":" + r.join("/"),
                        "name": [I18n.trFor("shelf", "Proton")].concat(r).join(" › "),
                        "icon": "history",
                        "cloud": true,
                        "remote": c.remote,
                        "path": r.join("/")
                    });
        }
        return out;
    }

    // What the palette lists now (core/Palette.js)
    function commands() {
        const s = acting();
        const one = s.count <= 1 && it !== null;
        const model = items;
        return Palette.commands({
            "shelf": onShelf,
            "file": s.file && onShelf && !browsing,
            "many": s.count > 1,
            "kind": s.kind,
            "video": one && onShelf && s.kind === "video" && typeof paneOn?.shown?.toggle === "function",
            "places": s.file && onShelf && !browsing ? destinations() : [],
            "browse": browsing,
            // In a place, its row's own menu (placeDo does what is the place's)
            "menu": one && browsing ? Menu.placeEntries(placeRow(it), {
                "apps": kbar.apps ?? [],
                "devices": daemon.devices
            // Only the roles the menu reads: the whole row would tie the palette to its countdown
            // and progress, rebuilt and its choice reset at each tick
            }) : one ? Menu.entries({
                "kind": it.kind,
                "name": it.name,
                "title": it.title,
                "pinned": it.pinned,
                "held": it.held,
                "missing": it.missing,
                "own": onShelf && daemon.own(model, list.currentIndex)
            }, {
                "translate": daemon.translator.on,
                "translated": translation.shows,
                "pdf": daemon.tools.has("pdftotext"),
                "shelf": onShelf,
                "real": remote,
                "clouds": daemon.clouds,
                "devices": daemon.devices,
                "lacks": (action, choice) => daemon.lacking(model, it.kind, action, choice),
                "installing": daemon.tools.installing,
                "apps": kbar.apps ?? [],
                "folders": []
            }) : [],
            "link": one && onShelf ? it.cloud ?? "" : "",
            "qr": qrMenuOn ? Menu.qrEntries(qr.text, daemon.devices) : [],
            "usb": places.usb?.name ?? "",
            // Nothing is mounted from a blank or locked drive, nor from one being formatted: no Eject for it
            "bare": places.usbBare !== "" || daemon.formatter.working,
            // Only inside the drive, or with the keys on its tile
            "format": places.usb?.tran === "usb" && (places.at === "usb" || places.tiles[tileFocus]?.id === "usb"),
            "priv": daemon.privateOn,
            "queue": daemon.queue.on
        });
    }

    // A command of the palette, on every row it acts on. A key the face already has is pressed
    // for it; the row menu's entries go through daemon.menuDo, as the menu's own do.
    function command(c) {
        const ids = acting().ids;
        if (c.id === "key")
            return press(c.keys);
        if (c.id === "copy")
            return key({
                "key": Qt.Key_C,
                "modifiers": Qt.ControlModifier
            });
        if (c.id === "do")
            return panelDo(c.what);
        if (c.id === "menu" && browsing)
            return placeDo(it.id, c.entry) || daemon.menuDo(items, it.id, c.entry);
        if (c.id === "qr")
            return qrMenuOn && daemon.qrDo(c.entry, qr);
        if (c.id === "menu")
            return c.entry.id === "translate" ? translateRow(it.id) : c.entry.id === "untranslate" ? closeTranslation() : daemon.menuDo(items, it.id, c.entry);
        if (c.id === "link")
            return daemon.relink(items, list.currentIndex);
        if (c.pick)
            return daemon.pickFolder(items, ids, c.id === "move");
        if (c.id === "move")
            return daemon.carryTo(items, ids, c.place);
        if (c.id === "copyto")
            return daemon.copyInto(items, ids, c.place);
    }

    // The palette's commands that need no row
    function panelDo(what) {
        if (what === "eject")
            places.eject();
        else if (what === "format")
            daemon.formatAsk();
        else if (what === "private")
            daemon.privateOn ? daemon.privateEnd() : daemon.privateStart();
        else if (what === "queue")
            daemon.queue.on ? daemon.stopQueue() : daemon.startQueue();
        else if (what === "clear")
            daemon.clearTab();
        else if (what === "settings") {
            daemon.close();
            // Shelf's own settings, on its Places page (ShelfSettings.qml reads settingsPage once)
            PluginService.savePluginData("shelf", "settingsPage", "places");
            if (typeof PopoutService.openSettingsWithTab === "function")
                PopoutService.openSettingsWithTab("plugin:shelf");
        }
    }

    // A key the face already has, pressed by a command
    function press(keys) {
        const k = ({
                "↵": [Qt.Key_Return, Qt.NoModifier],
                "Ctrl+↵": [Qt.Key_Return, Qt.ControlModifier],
                [I18n.trFor("shelf", "Space")]: [Qt.Key_Space, Qt.NoModifier],
                [I18n.trFor("shelf", "Shift+Space")]: [Qt.Key_Space, Qt.ShiftModifier],
                "F2": [Qt.Key_F2, Qt.NoModifier],
                "Ctrl+S": [Qt.Key_S, Qt.ControlModifier],
                [I18n.trFor("shelf", "Del")]: [Qt.Key_Delete, Qt.NoModifier],
                "Ctrl+Alt+C": [Qt.Key_C, Qt.ControlModifier | Qt.AltModifier]
            })[I18n.trFor("shelf", keys)];
        if (k)
            key({
                "key": k[0],
                "modifiers": k[1]
            });
    }

    // Ctrl+K opens the palette, Ctrl+M on "Move to" alone (Ctrl+Shift+M: "Copy to"); while it
    // shows, it takes every key. True when the key was taken.
    function paletteKey(event) {
        const k = event.key;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        if (kbar.shown) {
            event.accepted = kbar.key(event);
            return true;
        }
        if (!paletteFree)
            return false;
        if (k === Qt.Key_K && ctrl)
            openPalette();
        else if (k === Qt.Key_M && ctrl && onShelf && !browsing && acting().file)
            kbar.open(shift ? "copyto" : "move");
        else
            return false;
        event.accepted = true;
        return true;
    }

    // Ctrl+K, or a click on the foot's "Actions": the palette on everything, unless a field or the
    // F1 sheet has the keys or a file is being carried to a folder. True when it opened.
    readonly property bool paletteFree: renaming === null && !batching && !keysShown && !placing
    function openPalette() {
        if (!paletteFree)
            return false;
        kbar.open("");
        return true;
    }

    // Mockup only: makes that row the current one, as resting the pointer on it does
    function show(index) {
        list.currentIndex = index;
    }

    // Ctrl+Z or a click on "Removed": the rows come back and the first one is current again
    function undoRemoval() {
        const id = daemon.restore();
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return show(i);
    }

    // A row the pointer rests on becomes the current one, unless it moves on first. scene: where
    // the pointer is
    function rest(at, scene) {
        // The list just moved under a still pointer (settled), or came back under it: the row that
        // slid under it is not a choice
        if (pinned || settled || still(scene))
            return;
        // Back on the row the pane shows before the wait ended: the row left meanwhile is forgotten
        if (at === list.currentIndex) {
            dwell.stop();
            lead = -1;
            return;
        }
        // A row crossed on the way to the pane: the tab stays, and the wait lasts as long as the trip
        lead = Hover.heading(trail, Date.now()) ? -1 : at;
        dwell.at = at;
        dwell.restart();
    }

    // Within a pixel of stillAt: a compositor may send a still pointer back a fraction off
    // under fractional scaling as the window narrows
    function still(scene) {
        return stillAt !== null && scene !== undefined && Math.abs(scene.x - stillAt.x) <= 1 && Math.abs(scene.y - stillAt.y) <= 1;
    }

    // fxFollow: the pointer moved to height y of the list, at `now` ms. The speed is measured
    // over 8 ms at least; `calm` brings it to 0 when no move follows.
    function follow(y, now) {
        settled = false;
        if (!fxFollow || pinned || !moving)
            return;
        pointerY = y;
        const dt = now - mark[1];
        if (dt < 8)
            return;
        // The first move after a rest starts from no speed
        pointerSpeed = Hover.pace(dt > 100 ? 0 : pointerSpeed, y - mark[0], dt);
        mark = [y, now];
        calm.restart();
    }

    // The pointer moved to (x, y) of the list, at `now` ms: on a trip to the pane, on its right, or not
    function aim(x, y, now) {
        trail = Hover.trip(trail, x, y, now, list.width, 0, list.height);
    }

    // The pointer left the list: a clicked row no longer holds the pane, and the tab
    // is its row's again. The row it was crossing was not rested on: it is not chosen.
    function leave() {
        pinned = false;
        pointerSpeed = 0;
        dwell.stop();
        lead = -1;
    }

    // A click on a shelf row: it becomes the current one and holds the pane
    function select(at) {
        if (renaming !== null)
            finishRename(null);
        guessed = false;
        dwell.stop();
        lead = -1;
        pointerSpeed = 0;
        pinned = true;
        // A row just inserted above: the list moves its current row only at its next layout,
        // which would push this one down a row after it is set
        list.forceLayout();
        list.currentIndex = at;
        whole(at);
    }

    // A clicked row shows whole: half of it under the list's edge left its tab of the pane's
    // surface cut by the edge's shade. Never for a row the pointer only rests on: the list
    // would move under the pointer, which then rests on another row, and so on.
    function whole(at) {
        if (at >= 0 && list.height > 0)
            list.positionViewAtIndex(at, ListView.Contain);
    }

    // The held row lights up as ticked; moves then tick every row from it to the pointer
    function sweepFrom(at, y) {
        // The rows Row.shown keeps: a sweep never ticks one the search hides
        const ids = Array.from({
            "length": items.count
        }, (_, i) => kept.includes(i) ? items.get(i).id : null);
        sweep = {
            at,
            "before": daemon.ticks,
            ids,
            "from": y,
            y,
            "to": at
        };
        daemon.ticks = Stack.sweep(sweep.before, ids, at, at);
    }

    // y is the pointer's height in the list. Between two rows, or under the last one, the row
    // last swept over stays the end.
    function sweepTo(y) {
        if (!sweep)
            return;
        sweep.y = y;
        const top = y + list.contentY;
        const at = top < list.originY ? 0 : top >= list.originY + list.contentHeight ? sweep.ids.length - 1 : list.indexAt(list.width / 2, top);
        if (at < 0 || at === sweep.to)
            return;
        sweep.to = at;
        daemon.ticks = Stack.sweep(sweep.before, sweep.ids, sweep.at, at);
    }

    function sweepEnd() {
        sweep = null;
    }

    // Enter in the rename field gives the new name, Esc or a lost focus null. The keyboard goes
    // back to the face either way. "column": the chosen entry of a folder's columns
    function finishRename(name) {
        const id = renaming;
        renaming = null;
        focusFace();
        if (id !== null && name !== null)
            id === "column" ? columns?.rename(name) : browsing ? places.rename(id, name) : onShelf ? daemon.rename(items, id, name) : daemon.feed.name(id, name);
    }

    // One name for the ticked shelf files (F2, the bar's "Rename…"): the field opens at the foot
    function startBatch() {
        if (daemon.batchFiles().length === 0)
            return ToastService.showInfo(I18n.trFor("shelf", "The ticked items have no file to rename"));
        if (renaming !== null)
            finishRename(null);
        previewing = false;
        batching = true;
    }

    // The keyboard goes back to the face, renamed or not
    function endBatch() {
        batching = false;
        focusFace();
    }

    // Called by the daemon's DropArea, the only drop target of the Island
    function dragAt(x, y) {
        dragPos = Qt.point(x, y);
        springAim();
    }

    // The drag rested on the drive in the drop pane's Share, still held: the drive takes the
    // whole panel, and its folders open under the drag
    function spring() {
        places.take(daemon.dragFiles(null), true);
        openDrive();
    }

    function openDrive() {
        const i = places.tiles.findIndex(tile => tile.id === "proton");
        if (i < 0)
            return;
        const at = dropPane.spot(dropMap.findIndex(f => f.id === "send"), mapChoice);
        const from = at.x >= 0 ? Qt.rect(at.x - width / 8, at.y - Theme.buttonHeightM / 2, width / 4, Theme.buttonHeightM) : Qt.rect(width - Theme.spacingM - width / 4, body.y, width / 4 - Theme.spacingM, Theme.buttonHeightM);
        tileFocus = -1;
        // As openPlace: no shelf tick stays under the place's rows (the drag keeps its own stack)
        daemon.ticks = [];
        places.open("proton");
        if (moving)
            hop.go(from, crumbRect(), true, "cloud", strip.name(places.tiles[i]), i, true);
    }

    // The folder under a drag held over a place: after 700 ms on it, it opens (Finder's
    // spring-loaded folders), and a drop there goes into it
    function springAim() {
        if (!browsing || !dropHot || leaving || places.loading)
            return springTo(-1, null);
        // A folder just opened under the drag: its rows arm only once the pointer has moved, or
        // a pointer at rest would fall through folder after folder
        if (Math.abs(dragPos.x - sprungAt.x) + Math.abs(dragPos.y - sprungAt.y) < Theme.spacingM)
            return springTo(-1, null);
        sprungAt = Qt.point(-99, -99);
        // The header's back arrow: held on, it goes up a folder (out of the place from its root)
        const b = head.crumbs.backButton;
        const bp = b.mapFromItem(root, dragPos.x, dragPos.y);
        if (bp.x >= 0 && bp.x < b.width && bp.y >= 0 && bp.y < b.height)
            return springTo(-2, places.path.length > 0 ? places.path.slice(0, -1) : null);
        const p = list.mapFromItem(root, dragPos.x, dragPos.y);
        const i = p.x >= 0 && p.x < list.width && p.y >= 0 && p.y < list.height ? list.indexAt(p.x, p.y + list.contentY) : -1;
        const row = i >= 0 ? items.get(i) : null;
        // The pane says what the row under the drag holds
        if (i >= 0)
            list.currentIndex = i;
        const into = row !== null && row.folder && !row.denied;
        springTo(into ? i : -1, into ? (row.dest !== "" ? row.dest.split("/") : places.path.concat([row.title])) : null);
    }

    // i is the folder row aimed at, or -2 for the back arrow (to: the parent folder, or null
    // out of the place)
    function springTo(i, to) {
        const key = i === -2 ? "<" + places.at + "/" + places.path.join("/") : to ? to.join("/") : "";
        places.aim = to;
        if (key === springKey)
            return;
        springKey = key;
        springAt = i;
        wind.stop();
        springT = 0;
        if (to || i === -2)
            wind.start();
    }

    NumberAnimation {
        id: wind

        target: root
        property: "springT"
        from: 0
        to: 1
        // shortcut: fixed 700 ms; read a setting, as Finder's spring-loading speed, if it is asked for
        duration: 700
        onFinished: {
            const to = root.places.aim;
            const back = root.springAt === -2;
            root.sprungAt = root.dragPos;
            root.springKey = "";
            root.springAt = -1;
            root.places.aim = null;
            // As a click on the arrow, so forward comes back down
            if (back)
                root.places.path.length > 0 ? root.places.up() : root.closePlace();
            else if (to)
                root.places.goto(to);
        }
    }

    // What the drop pane acts on: shaped as acting(), plus kinds, rows and outside (something
    // dragged in from another app: no row yet)
    function mapSubject() {
        const g = daemon.grabbed;
        if (dropHot && (!g || g.model !== items))
            return {
                "shelf": true,
                "outside": true,
                "kind": daemon.dragKind,
                "kinds": [daemon.dragKind],
                "count": 0,
                "rows": [],
                "ids": []
            };
        const row = id => items.get(daemon.indexOf(items, id));
        const rows = (dropHot ? (g.stack ?? [g.id]).concat(mapMates).map(row) : daemon.picked.length > 1 ? daemon.picked : [it]).filter(r => r);
        return {
            "shelf": onShelf,
            "outside": false,
            "kind": rows[0]?.kind ?? "",
            "kinds": rows.map(r => r.kind).filter((k, i, all) => all.indexOf(k) === i),
            "count": rows.length,
            rows,
            "ids": rows.map(r => r.id)
        };
    }

    // The drop pane's families for s (mapSubject()): the kind's own actions (those every kind
    // shares that make something, for several), a single shelf file's other ones (Image for a
    // picture, More else), what several rows make together, Move to and Copy to (shelf files),
    // Share (the account, the drive, the phones)
    function mapFamilies(s) {
        if (s.kind === "")
            return [];
        // A file of a place held over its panel: Send to its other places, straight from where it
        // is (places.receive), never through the shelf
        if (browsing)
            return s.kinds.includes("folder") ? [] : Palette.map({
                "share": places.tiles.filter(t => t.id !== places.at && (t.drop || t.id === "proton" && places.proton === "ok")).map(t => ({
                            "label": strip.name(t),
                            "icon": t.icon,
                            "tile": t.id
                        }))
            });
        const shelf = s.outside || onShelf;
        const model = s.outside ? daemon.shelfItems : items;
        const real = model === daemon.feed.rows;
        const files = s.kinds.every(k => Actions.files.includes(k));
        const many = s.count > 1 || s.kinds.length > 1;
        const acts = many ? (files ? Batch.offer(s.kinds, daemon.clouds) : []) : Actions.tiles(s.kind, real, daemon.clouds);
        const cloud = acts.find(a => a.icon === "cloud_upload");
        const first = a => daemon.chosen(s.kind, a);
        const share = [];
        if (cloud && driveTile && !many)
            share.push({
                "label": places.names.proton,
                "icon": "cloud",
                "act": cloud,
                "choice": "",
                "drive": true
            });
        else if (cloud)
            share.push(...Palette.choices([cloud], first).map(c => Object.assign(c, {
                "icon": "cloud_upload"
            })));
        if (!s.outside && !many)
            share.push(...daemon.devices.map(d => ({
                        "label": d.name,
                        "icon": "phonelink",
                        "device": d
                    })));
        const own = Palette.choices(acts.filter(a => a !== cloud), first);
        // Catalogue's actions, as the row menu has them (core/Menu.js act): a choice's label, or ""
        const image = [];
        for (const a of shelf && files && !many ? Catalogue.menu(s.kind).filter(a => a.id !== "merge") : [])
            for (const c of a.choices.length > 1 ? a.choices.map(c => c.label) : [""])
                image.push({
                    "label": c === "" ? a.label : c,
                    "icon": a.icon,
                    "act": a,
                    "choice": c
                });
        const group = s.count > 1 ? Stack.actions(s.rows).filter(a => a.id === "zip" || a.id === "merge" || a.id === "join" && !onShelf).map(a => ({
                    "label": a.label,
                    "icon": a.icon,
                    "stack": a.id
                })) : [];
        // Each place once in Send to: the drive as the place that opens it, not also as its
        // Shelf folder; an account as a place, its plain send not again among the shares
        const drive = share.some(c => c.drive);
        const to = shelf && onShelf && files && s.kind !== "folder" ? destinations().filter(p => !drive || p.key !== "cloud:" + places.remote) : null;
        const plain = daemon.cloud.choices.filter(c => !c.share).map(c => c.label);
        return Palette.map({
            own,
            image,
            "more": s.kind !== "image",
            group,
            "share": to ? share.filter(c => c.act !== cloud || !plain.includes(c.choice)) : share,
            "places": to,
            "most": dropPane.most
        });
    }

    // The pointer is on family `family` (-1: none) and, in the open one, on its choice `choice`.
    // Resting on a closed family with choices opens it (the gauge fills, 550 ms, as macOS's
    // spring-loaded folders); resting on the drive opens the drive. Away from every family for a
    // moment, the open one closes, as a sprung folder does when the file leaves it.
    function mapAim(family, choice) {
        if (!mapOn || mapByKey)
            return;
        const was = mapHot;
        const wasChoice = mapChoice;
        mapHot = family;
        mapChoice = family >= 0 && family === mapOpen ? choice : -1;
        if (family >= 0)
            shut.stop();
        else if (mapOpen >= 0 && !shut.running)
            shut.start();
        if (family === was && mapChoice === wasChoice)
            return;
        spring.stop();
        mapDwell = 0;
        const fam = dropMap[family];
        if (fam && (family !== mapOpen && fam.choices.length > 1 || mapAimed()?.drive || mapUnlisted()))
            spring.start();
    }

    // The accounts are listed the first time a drag rests on Share: rclone may reach each
    // remote, so a drag only passing over it starts nothing
    function mapUnlisted() {
        return dropMap[mapHot]?.id === "send" && !daemon.cloud.loaded && !daemon.cloud.loading;
    }

    // What a choice of family fam does, in the palette's words: Send to's places and Other…
    // copy, or move while its switch says Move; its devices and accounts share
    function famOf(fam, c) {
        return fam.id !== "send" ? fam.id : c?.place || c?.pick ? (sendMove ? "move" : "copyto") : "share";
    }

    // The choice a drop would take now: the one under the pointer, else the family's first
    function mapAimed() {
        const fam = dropMap[mapHot];
        return fam ? fam.choices[mapChoice >= 0 ? mapChoice : 0] : null;
    }

    // The pointer moved: the pane takes its aim; a file row of the list rested on joins the drag,
    // or leaves it (iOS: more items tapped into a drag session)
    function mapMoved() {
        if (!mapOn || !dropHot)
            return;
        dropPane.aim();
        const p = list.mapFromItem(root, dragPos.x, dragPos.y);
        const at = leaving && mapHot < 0 && p.x >= 0 && p.x < list.width && p.y >= 0 && p.y < list.height ? list.indexAt(p.x, p.y + list.contentY) : -1;
        const row = at >= 0 ? items.get(at) : null;
        const over = row && Actions.files.includes(row.kind) && (mapMates.includes(row.id) || !mapWho.ids.includes(row.id)) ? row.id : null;
        if (over !== mapOver) {
            mapOver = over;
            over === null ? join.stop() : join.restart();
        }
    }

    // What a drop does now, { family, choice, ids }: the choice under the pointer, a family's
    // first one on a quick drop, ZIP (Group's first) on a row that joined; null for a plain drop
    function mapTarget() {
        if (!mapOn)
            return null;
        const fam = mapHot >= 0 ? dropMap[mapHot] : mapOver !== null && mapMates.includes(mapOver) ? dropMap.find(f => f.id === "group") : null;
        // The map may have changed under a pointer at rest (the accounts came): its first choice then
        const choice = fam ? fam.choices[mapHot >= 0 && mapChoice >= 0 ? mapChoice : 0] ?? fam.choices[0] : null;
        return choice ? {
            "family": famOf(fam, choice),
            "label": fam.label,
            choice,
            "ids": mapWho.ids
        } : null;
    }

    // A choice in the user's words: "Convert · JPG", "Proton", "Pixel 8"
    function mapChoiceText(c) {
        if (!c)
            return "";
        if (c.act && c.choice !== "")
            return I18n.trFor("shelf", c.act.label) + " · " + (c.act.icon === "cloud_upload" ? c.choice : I18n.trFor("shelf", c.choice));
        if (c.drive)
            return driveLine !== "" ? c.label + " · " + driveLine : c.label;
        return c.place || c.device || c.tile ? c.label : I18n.trFor("shelf", c.label);
    }

    // A target in the palette's own words, so a drop reads as its command does:
    // "Move to Downloads", "Group · ZIP"
    function mapSaid(t) {
        const to = t.family === "move" ? I18n.trFor("shelf", "Move to %1") : t.family === "copyto" ? I18n.trFor("shelf", "Copy to %1") : "";
        if (to !== "")
            return to.arg(t.choice.pick ? I18n.trFor("shelf", "another folder…") : t.choice.label);
        if (t.choice.device || t.choice.tile)
            return I18n.trFor("shelf", "Send to %1").arg(t.choice.label);
        return t.family === "group" ? I18n.trFor("shelf", t.label) + " · " + I18n.trFor("shelf", t.choice.label) : mapChoiceText(t.choice);
    }

    // The line at the foot of the body while the pane shows: { icon, text }, null for the plain one
    function mapPill() {
        if (!mapOn || !dropHot)
            return null;
        const t = mapTarget();
        if (t)
            return {
                "icon": t.choice.icon,
                "text": (t.ids.length > 1 ? I18n.trFor("shelf", "%1 items").arg(t.ids.length) + " · " : "") + mapSaid(t)
            };
        if (mapOver !== null && !mapMates.includes(mapOver))
            return {
                "icon": "stacks",
                "text": I18n.trFor("shelf", "Hold still to group with %1").arg(items.get(daemon.indexOf(items, mapOver))?.title ?? "")
            };
        return null;
    }

    // "Other…": the palette on Move to or Copy to, for these rows
    function mapPick(family, ids) {
        const at = daemon.indexOf(items, ids[0]);
        if (at >= 0)
            show(at);
        if (ids.length > 1)
            daemon.ticks = ids;
        kbar.open(family);
    }

    // Alt+digit: a family with one choice runs it; one with more opens, and its choices take the digits
    function mapPress(n) {
        const fam = dropMap[mapOpen >= 0 ? mapOpen : n];
        const choice = mapOpen >= 0 ? fam?.choices[n] : fam?.choices.length === 1 ? fam.choices[0] : null;
        if (choice) {
            mapOpen = -1;
            daemon.dropDo(items, mapWho.ids, famOf(fam, choice), choice);
        } else if (fam && mapOpen < 0)
            mapOpen = n;
    }

    // What a drop would do now: null for a plain drop, else the drop pane's choice under the pointer
    function target() {
        // The folder being browsed takes the files dropped on it, where a place can take any;
        // at rest, so does an aimed place
        if (browsing && leaving) {
            const t = mapTarget();
            return t?.choice.tile ? {
                "place": t.choice.tile
            } : null;
        }
        if (browsing)
            return !["proton", "downloads", "usb"].includes(places.at) ? null : {
                "place": places.at
            };
        if (strip.hot >= 0)
            return {
                "place": strip.all[strip.hot].id
            };
        const t = mapTarget();
        if (!t)
            return null;
        // Let go on the drive before it opens: the drive opens all the same, and the file waits
        // there for its folder. (A text has no file: it is sent as before, through the shelf,
        // which is why the action stays in the answer.)
        if (t.choice.drive)
            return {
                "place": "cloud",
                "action": t.choice.act,
                "choice": "",
                "mapped": t
            };
        // An action is also what a drop from outside waits with for its row (daemon.waiting)
        return t.choice.act ? {
            "action": t.choice.act,
            "choice": t.choice.choice,
            "mapped": t
        } : {
            "mapped": t
        };
    }

    // A dropped thing flies from the pointer to the top of the list, where its row appears.
    // Nothing that would hide that row stays: the wide preview, a search, a QR code
    function land() {
        previewing = false;
        search.text = "";
        wantSearch = false;
        qr = null;
        const to = body.mapToItem(root, Theme.spacingS, (rowHeight - flyer.height) / 2);
        flyX.from = dragPos.x - flyer.width / 2;
        flyX.to = to.x;
        flyY.from = dragPos.y - flyer.height / 2;
        flyY.to = to.y;
        fly.restart();
    }

    // Where tile i of the row of places stands at rest, in the face
    function tileRect(i) {
        const at = strip.restOf(i);
        return Qt.rect(strip.x + at.x, head.y + head.height + Theme.spacingS, at.width, Theme.buttonHeightM);
    }

    // Where the breadcrumb's first pill stands, in the face
    function crumbRect() {
        const p = head.crumbs.mapToItem(root, head.crumbs.rootX, 0);
        return Qt.rect(p.x, p.y, head.crumbs.rootWidth, Theme.buttonHeightS);
    }

    // A click or Enter on a tile: the place opens here and its tile hops to the header, where
    // it is the breadcrumb's first pill. Proton with its session over reconnects instead.
    function openPlace(i) {
        const tile = places.tiles[i];
        if (!tile)
            return;
        // A drive with nothing to open: its menu, where "Format…" is; one being formatted: its sheet
        if (tile.does === "menu" || tile.id === "usb" && daemon.formatter.working)
            return strip.menuAt(i, strip.lefts[i], strip.height, tileFocus === i);
        tileFocus = -1;
        if (tile.does === "reconnect")
            return places.reconnect();
        // shortcut: a phone has nothing to browse: it only says how to send; open a file picker
        // on it if sending from the keys is asked for
        if (tile.does === "send")
            return places.said(I18n.trFor("shelf", "Drop a file on %1 to send it").arg(tile.label));
        const from = tileRect(i);
        const lit = strip.open === i;
        // Ticks are the shelf's rows: none is kept while a place's rows are shown
        daemon.ticks = [];
        places.open(tile.id);
        if (moving)
            hop.go(from, crumbRect(), true, tile.icon, strip.name(tile), i, lit);
    }

    // The wide preview closed by hand: forward may widen it again (narrowed)
    function narrow() {
        previewing = false;
        narrowed = it?.id ?? null;
    }

    // The mouse's side buttons. With a preview wide, back narrows it first; forward then widens
    // it again while its row stays the current one. Otherwise back goes up a folder (out of the
    // place from its root) and forward back down; on the shelf, forward opens the place last left
    function sideButton(ahead) {
        if (previewing)
            return ahead || narrow();
        if (ahead && reopens) {
            // As Space: a small file of the drive comes down for its preview
            if (browsing)
                places.glimpse(list.currentIndex);
            return previewing = true;
        }
        if (browsing)
            return ahead ? places.forward() : places.path.length > 0 ? places.up() : closePlace();
        if (!ahead || lastPlace === null)
            return;
        const was = lastPlace;
        lastPlace = null;
        openPlace(places.tiles.findIndex(tile => tile.id === was.at));
        if (browsing && was.ahead.length > 0)
            places.ahead = was.ahead;
    }

    // Esc or the header's arrow: the shelf is back, and the pill hops down to its tile
    // A folder a path opened has no tile: the shelf comes back without the hop
    function closePlace() {
        const i = places.tiles.findIndex(tile => tile.id === places.at);
        if (i < 0 && places.at !== "folder")
            return;
        const from = crumbRect();
        const tile = places.tiles[i];
        lastPlace = i < 0 ? null : {
            "at": places.at,
            "ahead": places.canForward ? places.ahead : places.path
        };
        places.close();
        daemon.ticks = [];
        arrived(0);
        if (moving && i >= 0)
            hop.go(from, tileRect(i), false, tile.icon, strip.name(tile), i, false);
    }

    // Enter or a double click on a place's row: a folder opens, a file too (a cloud one downloads first)
    // When a click last opened a folder: the second click of a double click lands on a row of
    // the folder just opened, and must not open that one too
    property real enteredAt: 0

    function openRow(at) {
        if (at >= 0 && at < list.count) {
            enteredAt = Date.now();
            places.enter(at);
        }
    }

    // A folder just made (Ctrl+Shift+N) is listed: it is the current row, its name in F2's field
    function nameFresh() {
        const name = places.fresh;
        if (name === "")
            return;
        for (let i = 0; i < items.count; i++)
            if (items.get(i).title === name) {
                places.fresh = "";
                list.currentIndex = i;
                whole(i);
                previewing = false;
                renaming = items.get(i).id;
                return;
            }
    }

    // The folder shown changed: nothing typed or widened stays, the row left is the current one
    // again on the way up, and the rows come in from the side the path went
    // Going up, the folder just left is the current row; 0 otherwise or while it is not listed
    function childRow(way) {
        for (let i = 0; way < 0 && i < items.count; i++)
            if (items.get(i).title === places.child)
                return i;
        return 0;
    }

    function arrived(way) {
        // A folder entered from a path typed stays open as any place once its words go
        typedPlace = false;
        // Another folder: forward never widens a preview of the one left
        narrowed = null;
        addressFrom = null;
        guessed = false;
        search.text = "";
        wantSearch = false;
        previewing = false;
        pinned = false;
        lead = -1;
        wentWay = way;
        const at = childRow(way);
        list.currentIndex = at;
        whole(at);
        body.arrive(way);
    }

    // The keys of the places: true when the key was theirs. On the row of tiles (↑ from the
    // first row): ← → choose, Enter opens, ↓ or Esc gives the list the keys back. In a place:
    // Enter or → opens, ←, Backspace or Alt+← goes up (out of the place from its root), Alt+→ back down,
    // Esc back to the shelf, F5 reads again, Ctrl+H shows hidden files, Ctrl+C copies, Ctrl+S
    // keeps on the shelf; as a file manager: Del deletes, F2 renames, Ctrl+Shift+N makes a
    // folder, Ctrl+X then Ctrl+V moves a row to another folder of the place.
    function placeKey(event) {
        const k = event.key;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const alt = (event.modifiers & Qt.AltModifier) !== 0;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        if (tileFocus >= 0) {
            const n = places.tiles.length;
            if (k === Qt.Key_Left || k === Qt.Key_Right)
                tileFocus = (tileFocus + (k === Qt.Key_Right ? 1 : n - 1)) % n;
            else if (enter)
                openPlace(tileFocus);
            else if (k === Qt.Key_Down || k === Qt.Key_Escape)
                tileFocus = -1;
            // The drive's menu, from the keys
            else if (k === Qt.Key_Menu || k === Qt.Key_F10 && shift)
                strip.menuAt(tileFocus, 0, 0, true);
            // A modifier alone moves nothing: Ctrl+K still finds the keys on the tile
            else if ([Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Meta].includes(k))
                return false;
            else {
                // Any other key is the list's or the search's again
                tileFocus = -1;
                return false;
            }
            return true;
        }
        if (!browsing) {
            // F5 on the shelf: what the tiles say is read again (a drive just plugged, the quota)
            if (k === Qt.Key_F5 && strip.shown) {
                places.refresh();
                return true;
            }
            if (k === Qt.Key_Up && strip.shown && !dropHot && search.text === "" && !previewing && (found === 0 || list.currentIndex === 0)) {
                tileFocus = 0;
                return true;
            }
            return false;
        }
        const quiet = search.text === "";
        // A path typed (address): Tab completes the chosen entry's name (a folder's with its "/",
        // so the typing goes on inside it), Enter goes into a folder as in any place or widens a
        // file's preview, Ctrl+Enter puts the entry on the shelf, a folder too. With nothing
        // listed Tab stays here: it would change the tab under the words. Enter after a "/" (Tab
        // left one) opens the folder typed itself, not its first entry
        if (address && !previewing && (enter || k === Qt.Key_Tab && !ctrl && !alt)) {
            const at = list.currentIndex;
            if (enter && !ctrl && address.name === "" && !places.fault) {
                places.goto(address.parts);
                return true;
            }
            if (found === 0 || !it)
                return true;
            if (k === Qt.Key_Tab)
                search.text = Typed.complete(search.text, address.dir, it.title, it.folder);
            else if (ctrl)
                keepRows([at]);
            else if (it.folder)
                openRow(at);
            else {
                places.glimpse(at);
                previewing = true;
            }
            return true;
        }
        // A file dropped first waits for its folder: Ctrl+Enter puts it in the folder shown,
        // ← and → go through the folders as below
        if (placing && enter && ctrl) {
            places.put(places.path);
            return true;
        }
        // As in a file manager: ← goes up (out of the place from its root), → opens a folder or
        // widens a file's preview as Space does. With the preview wide, ← narrows it again (key()).
        // An arrow the place's editor let pass (at the text's start or end) stays the text's:
        // it neither leaves the folder nor moves the row. Held ← stops at the folder above, as ⌫ does
        const plain = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier)) === 0;
        if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k) && typable(focused) && holds(placePane.shown, focused))
            return true;
        if ((k === Qt.Key_Left || k === Qt.Key_Right) && plain && quiet && !previewing && !places.ask) {
            if (k === Qt.Key_Left)
                event.isAutoRepeat || (places.path.length > 0 ? places.up() : closePlace());
            else if (it?.folder)
                openRow(list.currentIndex);
            else if (found > 0) {
                places.glimpse(list.currentIndex);
                previewing = true;
            }
            return true;
        }
        // Space on a file that is on the drive only: a small one comes down for its preview
        if (k === Qt.Key_Space && !ctrl && quiet && !previewing && found > 0)
            places.glimpse(list.currentIndex);
        // "Send back to Proton" waits for its yes: Enter gives it, Esc takes it back, nothing else moves
        if (places.ask) {
            if (enter || k === Qt.Key_Escape)
                places.answer(enter);
            return true;
        }
        if (enter)
            found > 0 && openRow(list.currentIndex);
        else if (k === Qt.Key_Left && alt)
            places.path.length > 0 ? places.up() : closePlace();
        else if (k === Qt.Key_Right && alt)
            places.forward();
        // ⌫ alone goes up as ←, unless the search field is open: a press after its last letter
        // went must not leave the folder
        else if (k === Qt.Key_Backspace && !shift && !ctrl && !alt && !searching && !event.isAutoRepeat)
            places.path.length > 0 ? places.up() : closePlace();
        // A place's rows are the disk's own files, not the shelf's: Del alone takes nothing
        // away and says how; with Shift they go to the Trash, after one confirmation
        else if ((k === Qt.Key_Delete || k === Qt.Key_Backspace) && quiet && !event.isAutoRepeat)
            found > 0 && (shift ? places.remove(places.chosen(list.currentIndex), false) : places.said(I18n.trFor("shelf", "These are the folder's own files: Shift+Del moves them to the Trash")));
        else if (k === Qt.Key_F2) {
            if (found > 0 && places.changeable(it)) {
                previewing = false;
                renaming = it.id;
            }
        } else if (k === Qt.Key_N && ctrl && shift)
            places.makeFolder();
        else if (k === Qt.Key_X && ctrl && quiet)
            found > 0 && places.cutRow(list.currentIndex);
        else if (k === Qt.Key_V && ctrl && quiet && places.cut)
            places.pasteCut();
        // Nothing cut: the clipboard goes on the shelf from the two tabs only, never into a
        // folder of a place. The key says so, where it used to do nothing at all.
        else if (k === Qt.Key_V && ctrl && quiet)
            event.isAutoRepeat || places.said(I18n.trFor("shelf", "Nothing is cut: here Ctrl+V only moves a cut file"));
        else if (k === Qt.Key_F5 && !formatting)
            places.refresh();
        else if (k === Qt.Key_H && ctrl)
            places.toggleHidden();
        else if (k === Qt.Key_C && ctrl && quiet)
            found > 0 && places.copyAll(places.chosen(list.currentIndex));
        else if (k === Qt.Key_S && ctrl)
            found > 0 && keepRows(places.chosen(list.currentIndex));
        // Esc first stops the current row's download, then lets the ticks go
        else if (k === Qt.Key_Escape && !previewing && !searching && places.cancel(list.currentIndex))
            return true;
        else if (k === Qt.Key_Escape && !previewing && !searching && places.ticks.length > 0)
            places.ticks = [];
        else if (k === Qt.Key_Escape && !previewing && !searching)
            closePlace();
        // The row's menu, under the row
        else if ((k === Qt.Key_Menu || k === Qt.Key_F10 && shift) && found > 0) {
            const row = list.itemAtIndex(list.currentIndex);
            const at = row ? row.mapToItem(root, Theme.spacingXL, row.height) : Qt.point(Theme.spacingXL, root.height / 2);
            placeMenuAt(list.currentIndex, at.x, at.y, true);
        } else
            // The shelf's own keys have no row to act on here: the menu with no row, Ctrl+Z
            return k === Qt.Key_Menu || k === Qt.Key_F10 && shift || ctrl && k === Qt.Key_Z;
        return true;
    }

    // A layer of key() took the key: it goes no further
    function took(event) {
        event.accepted = true;
        return true;
    }

    // The row menu takes every key while it is open
    function menuKey(event) {
        if (!menu.renderActive)
            return false;
        const k = event.key;
        event.accepted = true;
        if (k === Qt.Key_Down)
            menu.move(1);
        else if (k === Qt.Key_Up)
            menu.move(-1);
        else if (k === Qt.Key_Right)
            menu.openSelected();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            menu.pick();
        else if (k === Qt.Key_Escape || k === Qt.Key_Left)
            menu.back(true);
        else if (k === Qt.Key_Menu)
            menu.hide();
        else if (k === Qt.Key_Shift)
            menu.shift = true;
        return true;
    }

    // The drive tile's menu takes the keys while it is open, as the row menu does
    function stripMenuKey(event) {
        if (!strip.menu.renderActive)
            return false;
        const k = event.key;
        event.accepted = true;
        if (k === Qt.Key_Down)
            strip.menu.selectNext();
        else if (k === Qt.Key_Up)
            strip.menu.selectPrevious();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            strip.menu.activateSelected();
        else if (k === Qt.Key_Escape || k === Qt.Key_Menu)
            strip.menu.hide();
        return true;
    }

    // Alt and a digit: that line of the drop pane, or that choice of the family it opened. An
    // AZERTY keyboard gives & é " ' ( - è _ ç for them without Shift. Alt+M: Send to's Copy | Move switch
    function mapKey(event) {
        const k = event.key;
        const digit = Math.max([Qt.Key_1, Qt.Key_2, Qt.Key_3, Qt.Key_4, Qt.Key_5, Qt.Key_6, Qt.Key_7, Qt.Key_8, Qt.Key_9].indexOf(k), [Qt.Key_Ampersand, Qt.Key_Eacute, Qt.Key_QuoteDbl, Qt.Key_Apostrophe, Qt.Key_ParenLeft, Qt.Key_Minus, Qt.Key_Egrave, Qt.Key_Underscore, Qt.Key_Ccedilla].indexOf(k));
        if (mapByKey && mapOn && digit >= 0)
            mapPress(digit);
        else if (mapByKey && mapOn && k === Qt.Key_M && dropMap.some(f => f.verbs))
            sendMove = !sendMove;
        else
            return false;
        event.accepted = true;
        return true;
    }

    // A held key repeats: F1 and Space would open and close without end. Any other key down ends
    // the hold that opened the sheet or the wide preview (keyUp)
    function repeatKey(event) {
        const k = event.key;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (event.isAutoRepeat && (k === Qt.Key_F1 || (k === Qt.Key_Space && !ctrl && (previewing || search.text === "")))) {
            event.accepted = true;
            return true;
        }
        heldKey = null;
        return false;
    }

    // The key sheet covers the body: its arrows, PgUp PgDn, Home End scroll it, Esc or F1 closes it, other keys wait
    function sheetKey(event) {
        if (!keysShown)
            return false;
        const k = event.key;
        event.accepted = true;
        if (k === Qt.Key_Escape || k === Qt.Key_F1)
            keysShown = false;
        else if (k === Qt.Key_Down || k === Qt.Key_Up)
            sheet.scroll(k === Qt.Key_Down ? 1 : -1);
        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
            sheet.scroll((k === Qt.Key_PageDown ? 1 : -1) * Math.max(1, Math.floor(sheet.height / Theme.buttonHeightS) - 1));
        else if (k === Qt.Key_Home || k === Qt.Key_End)
            sheet.scroll(k === Qt.Key_End ? Infinity : -Infinity);
        return true;
    }

    // The rename field has the keyboard: what it lets through is for no row, and Esc only
    // ends the rename, never the Island
    function renameKey(event) {
        if (renaming === null && !batching)
            return false;
        event.accepted = true;
        if (event.key === Qt.Key_Escape)
            batching ? endBatch() : finishRename(null);
        return true;
    }

    // The search field keeps the keyboard; it hands every key here first. On the shelf, Enter
    // opens the file, Ctrl+Enter shows it in its folder, Ctrl+C copies it, Ctrl+Alt+C its path, Ctrl+V puts
    // the clipboard on the shelf (from either tab, search folded), F2 renames it (the
    // ticked files together when several are). On the clipboard, Enter gives the paste queue's
    // next entry while one waits, F2 names a pinned entry. Ctrl+Space ticks the
    // current row into the stack (as in GNOME's Files), Esc lets the stack go before the Island.
    // Menu or Shift+F10 opens the row menu, which then takes every key until it closes: Right or
    // Enter opens a submenu, Left or Esc goes back a level. With rows ticked, Delete, Shift+Delete
    // and Ctrl+C act on all of them; Ctrl+A ticks every row shown, Shift+Up or Down ticks on from
    // the current row. Words in the search keep their field's Home, End, Backspace and first Ctrl+A.
    function key(event) {
        const k = event.key;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        modKey(event, true);
        // Not an arrow the pane's editor let pass (at the text's start or end): the caret stays in the text
        const passed = [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(k) && typable(focused) && holds(pane, focused);
        // The layers over the rows, first come first: each takes the whole event and is true when
        // the key was its own, event.accepted set. A new layer is one more entry
        const layers = [menuKey, stripMenuKey, paletteKey, mapKey, repeatKey, sheetKey, renameKey,
            // The line of new files has the keys, or takes them on the way up to the places
            e => !passed && news.key(e) && took(e),
            // The wide preview's view has the keys first, before a place's own arrows and Enter: a
            // folder's columns (ui/Columns.qml) take their plain keys, at rest only →; a video
            // (ui/peek/MediaPeek.qml through ui/FilePreview.qml) its own. Each takes the whole event
            e => previewing && (paneOn?.shown?.key?.(e) ?? false) && took(e),
            e => placeKey(e) && took(e),
            // Text shown or selected on a picture (run/Ocr.qml): Ctrl+C copies it, Esc lets it go, Ctrl+A
            // takes it all, Shift and an arrow stretch it; with neither, every key stays the face's
            e => daemon.ocr.key(e, search.text === "")];
        if (layers.some(take => take(event)))
            return;
        event.accepted = true;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const plain = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier)) === 0;
        const typed = search.text !== "";
        // The ticked rows, when there are: Delete, Shift+Delete and Ctrl+C act on all of them
        const ticked = daemon.picked.map(r => r.id);
        // Another key ends a Shift+arrow run (the next one starts from the row it lands on) and
        // the field's Ctrl+A; a modifier alone ends neither
        if (![Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta].includes(k)) {
            if (!(shift && (k === Qt.Key_Down || k === Qt.Key_Up)))
                root.extending = null;
            if (!(ctrl && k === Qt.Key_A))
                root.textAll = false;
        }
        // A row moved to is a row chosen: a path's best match is read from then on (guessing)
        if ([Qt.Key_Down, Qt.Key_Up, Qt.Key_PageDown, Qt.Key_PageUp].includes(k))
            root.guessed = false;
        // A place's rows tick too (places.ticks): Shift+↑↓, Ctrl+A and Ctrl+Space work there as on the shelf
        if ((k === Qt.Key_Down || k === Qt.Key_Up) && shift && root.it)
            root.extend(k === Qt.Key_Down ? 1 : -1);
        else if (k === Qt.Key_Down || k === Qt.Key_Up)
            list.currentIndex = Stack.step(kept, list.currentIndex, k === Qt.Key_Down ? 1 : -1);
        else if ((k === Qt.Key_Home || k === Qt.Key_End) && !typed)
            list.currentIndex = Stack.page(kept, list.currentIndex, k === Qt.Key_End ? 1 : -1, Infinity);
        else if (k === Qt.Key_PageDown || k === Qt.Key_PageUp)
            list.currentIndex = Stack.page(kept, list.currentIndex, k === Qt.Key_PageDown ? 1 : -1, Math.max(1, Math.floor(list.height / root.rowHeight) - 1));
        else if (k === Qt.Key_A && ctrl && typed && !root.textAll) {
            // The field's own Ctrl+A first: it selects the words typed
            root.textAll = true;
            event.accepted = false;
        } else if (k === Qt.Key_A && ctrl) {
            // The clipboard's history comes a page at a time: every page first, so all are ticked
            const all = () => root.setTicks(Stack.tickAll(root.ticks, root.kept.map(i => root.tickOf(root.items.get(i)))));
            // Answered later: not on the shelf's rows if the tab changed meanwhile
            root.remote && !root.browsing ? root.daemon.feed.loadAll(() => root.remote && !root.browsing && all()) : all();
        }
        else if ((k === Qt.Key_F && ctrl || k === Qt.Key_Slash && !ctrl) && !root.searching)
            root.wantSearch = true;
        // An AZERTY keyboard's 1 and 2 keys give & and é without Shift
        else if ([Qt.Key_1, Qt.Key_Ampersand].includes(k) && ctrl)
            root.daemon.tab = "shelf";
        else if ([Qt.Key_2, Qt.Key_Eacute].includes(k) && ctrl)
            root.daemon.tab = "clipboard";
        else if (k === Qt.Key_O && ctrl && root.onShelf)
            root.daemon.browse();
        else if (k === Qt.Key_D && ctrl && root.onShelf && root.found > 0)
            root.daemon.duplicate(root.items, list.currentIndex);
        // The translation was chosen (Ctrl+T): it is what Enter pastes, Shift only copies, and Ctrl+C copies it
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !ctrl && root.translation.chosen)
            root.daemon.pasteText(root.translation.translated, ((event.modifiers & Qt.ShiftModifier) !== 0) !== root.daemon.copyFirst);
        else if (k === Qt.Key_C && ctrl && !typed && root.translation.chosen)
            root.translation.copy();
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && ctrl && !root.onShelf && root.kind === "path")
            root.daemon.use(root.items, list.currentIndex, Actions.actions("path").find(a => a.key === "reveal"));
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && root.onShelf)
            root.found > 0 && (ctrl ? root.daemon.locate(root.items, list.currentIndex) : root.daemon.launch(root.items, list.currentIndex));
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && root.daemon.queued)
            root.daemon.queueNext();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            root.found > 0 && root.daemon.paste(root.items, list.currentIndex, ((event.modifiers & Qt.ShiftModifier) !== 0) !== root.daemon.copyFirst);
        else if (k === Qt.Key_F2 && root.onShelf && root.daemon.picked.length > 1)
            root.startBatch();
        else if (k === Qt.Key_F2 && root.it && (root.onShelf ? !root.it.missing : root.daemon.naming(root.items, root.it))) {
            root.previewing = false;
            root.renaming = root.it.id;
        } else if (k === Qt.Key_C && ctrl && (event.modifiers & Qt.AltModifier) && root.onShelf && root.found > 0)
            root.daemon.copyAs(root.items, list.currentIndex, "path");
        else if (k === Qt.Key_C && ctrl && root.onShelf && !typed && ticked.length > 0)
            root.daemon.copyAll(root.items, ticked);
        else if (k === Qt.Key_C && ctrl && root.onShelf && search.text === "" && list.count > 0)
            root.daemon.copy(root.items, list.currentIndex);
        // The clipboard: a copied command's terminal card edited in place; the shelf or a place: a
        // code file's card turned into its editor; any other row lets Ctrl+E go
        else if (k === Qt.Key_E && ctrl && (root.paneOn?.edit() ?? false)) {}
        // The clipboard: the entry goes back on the clipboard, the face stays open
        // The clipboard: the entry goes back on the clipboard, the face stays open; the terminal
        // card ticks as its own Copy does, the keys' way to it
        else if (k === Qt.Key_C && ctrl && !root.onShelf && !typed && root.found > 0) {
            const id = root.items.get(list.currentIndex).id;
            root.daemon.paste(root.items, list.currentIndex, true, true, () => pane.confirmCopy(id));
        }
        // Ctrl+V on either tab, the search folded: the clipboard lands on the shelf. An opened
        // search, even empty, keeps the key: it pastes into the field. A held key pastes once.
        else if (k === Qt.Key_V && ctrl && !root.searching) {
            if (!event.isAutoRepeat)
                root.daemon.pasteHere();
        }
        else if (k === Qt.Key_Delete && shift && root.onShelf && !typed && ticked.length > 0)
            root.daemon.discardAll(root.items, ticked);
        else if (k === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier) && root.onShelf && search.text === "" && root.found > 0)
            root.daemon.discard(root.items, list.currentIndex, false);
        // Backspace too, with the search folded: a held one that just emptied the search removes nothing
        else if ((k === Qt.Key_Delete || k === Qt.Key_Backspace && !shift && !event.isAutoRepeat && !root.searching) && !typed && ticked.length > 0)
            root.daemon.removeAll(root.items, ticked);
        else if ((k === Qt.Key_Delete || k === Qt.Key_Backspace && !shift && !event.isAutoRepeat && !root.searching) && search.text === "" && list.count > 0)
            root.daemon.remove(root.items, list.currentIndex);
        // Ctrl+S on ticked rows pins them all, or unpins them all when every one is pinned already
        else if (k === Qt.Key_S && ctrl && !typed && ticked.length > 0) {
            // A held secret or a missing file takes no pin: it must not keep the others from unpinning
            const rows = root.daemon.picked.filter(r => r.missing !== true && !root.daemon.held(root.items, r));
            const pin = rows.some(r => !r.pinned);
            for (const r of rows)
                if (r.pinned !== pin)
                    root.daemon.togglePin(root.items, root.daemon.indexOf(root.items, r.id));
        } else if (k === Qt.Key_S && ctrl && root.found > 0)
            root.daemon.togglePin(root.items, list.currentIndex);
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
            root.daemon.tab = root.onShelf ? "clipboard" : "shelf";
        else if ((k === Qt.Key_Menu || k === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)) && root.qrMenuOn) {
            // The QR code shows: its own menu, from its middle
            const at = pane.qrCode.mapToItem(root, pane.qrCode.width / 2, pane.qrCode.height / 2);
            root.qrMenu(at.x, at.y, true);
        } else if ((k === Qt.Key_Menu || k === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)) && root.it) {
            const at = pane.more.mapToItem(root, 0, pane.more.height);
            root.menuAt(list.currentIndex, at.x, at.y, true);
        } else if (k === Qt.Key_Z && ctrl && root.undoing)
            root.undoRemoval();
        else if (k === Qt.Key_F1) {
            root.keysShown = true;
            root.heldKey = [k, Date.now()];
        }
        else if (k === Qt.Key_Escape && root.qr)
            root.qr = null;
        // Ctrl+T: the translation becomes what Enter pastes, or stops being it; on a row with no
        // card yet, it asks for one, as the menu's Translate does
        else if (k === Qt.Key_T && ctrl && root.translation.translated !== "")
            root.useTranslation = !root.useTranslation;
        else if (k === Qt.Key_T && ctrl && root.it && !root.translation.shows && root.canTranslate())
            root.translateRow(root.it.id);
        // Esc sends away only a card the user asked for (the menu, Ctrl+T) or chose for Enter:
        // one that came by itself on a foreign text must not cost a press before Shelf closes
        else if (k === Qt.Key_Escape && root.translation.shows && !root.previewing && (root.translating !== null || root.useTranslation))
            root.closeTranslation();
        else if (k === Qt.Key_Escape && root.previewing)
            root.narrow();
        else if (k === Qt.Key_Escape && root.daemon.diff)
            root.daemon.diff = null;
        else if (k === Qt.Key_Escape && root.searching) {
            // Typed words too: the search closes before the ticks go or the Island closes
            search.text = "";
            root.wantSearch = false;
        }
        else if (k === Qt.Key_Escape && root.daemon.ticks.length > 0)
            root.daemon.ticks = [];
        else if (k === Qt.Key_Escape)
            root.host ? root.host.close() : root.controller?.requestCollapse();
        else if (k === Qt.Key_Space && ctrl && root.it)
            root.tick(root.it);
        // F, as in a video player: the wide preview of a video, a picture or a page (a row whose
        // preview zooms), as Space; F again, in any wide preview, closes it. On any other row, on
        // the Clipboard tab, or with the search open, F types: a word that starts with F needs no
        // / first. Held, it does it once. Shift+F (or Caps Lock) closes too: a capital typed would close it anyway
        else if (k === Qt.Key_F && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0 && !root.searching && root.previewing)
            event.isAutoRepeat || root.narrow();
        else if (k === Qt.Key_F && plain && !root.searching && !typed && root.onShelf && root.found > 0 && (root.kind === "video" || (root.paneOn?.shown?.stage ?? null) !== null))
            event.isAutoRepeat || (root.previewing = true);
        // ← closes the wide preview, → opens it as Space does, on both tabs and on a place's file (a
        // place's own ← and →, and a folder's columns, had the key first). Not an arrow the pane's
        // editor let pass, nor → with words typed: those stay the text's. Held, the key does it once
        else if (k === Qt.Key_Left && plain && root.previewing && !passed)
            event.isAutoRepeat || root.narrow();
        else if (k === Qt.Key_Right && plain && !root.previewing && !typed && root.found > 0 && !passed)
            event.isAutoRepeat || (root.previewing = true);
        // The wide preview: +, - and 0 zoom its picture or page in, out, or fit it again (an
        // AZERTY keyboard gives à for 0 without Shift)
        else if (root.previewing && !ctrl && [Qt.Key_Plus, Qt.Key_Equal, Qt.Key_Minus, Qt.Key_0, Qt.Key_Agrave].includes(k) && (root.paneOn?.shown?.stage ?? null) !== null)
            root.paneOn.shown.stage.key(k);
        // Shift+Space plays or pauses the video shown, in the pane or wide (ui/peek/MediaPeek.qml);
        // on anything else it is Space
        else if (k === Qt.Key_Space && shift && !ctrl && (root.previewing || search.text === "") && (root.paneOn?.shown?.toggle?.() ?? false)) {}
        else if (k === Qt.Key_Space && root.previewing)
            root.narrow();
        else if (k === Qt.Key_Space && search.text === "") {
            root.previewing = list.count > 0;
            if (root.previewing)
                root.heldKey = [k, Date.now()];
        }
        else
            event.accepted = false;
    }

    // What the wide preview asks of the host, measured once the face settled (regrow): the
    // content's own box grows by what it lacks, the rest of the face stays as it is
    // shortcut: only the shelf's window (window/ShelfWindow.qml) reads it. In an Island the sheet keeps
    // IslandController.clipboardExpandedTarget, a readonly binding on SettingsData.clipboardSize with no
    // runtime hook; upgrade when DMS exposes a content size for the clipboard slot, as it does for powermenu
    function regrow() {
        const box = wideShown;
        if (!box || wideAspect <= 0 && wideNatural <= 0 || box.width <= 0 || box.height <= 0) {
            wantWidth = wantHeight = 0;
            return;
        }
        // A picture or a page fits between the bars (the stage's room above and below it)
        const stage = paneOn?.stage ?? null;
        const bars = stage ? stage.roomTop + stage.roomBottom : 0;
        // A picture is never blown up past its own pixels (stage.upscale)
        const most = stage && !stage.upscale ? stage.pixels.width : Infinity;
        const w = wideAspect >= 1 ? Math.round(width + Math.max(0, Math.min(most, (box.height - bars) * wideAspect) - box.width)) : 0;
        const h = wideNatural > 0 ? Math.round(height + wideNatural - box.height) : wideAspect > 0 && wideAspect < 1 ? Math.round(height + Math.min(most, box.width) / wideAspect + bars - box.height) : 0;
        if (Math.abs(w - wantWidth) >= 1)
            wantWidth = w;
        if (Math.abs(h - wantHeight) >= 1)
            wantHeight = h;
    }
    // Space let go: the host shrinks back at once; opened, the face first settles into its wide
    // layout, then the host grows, so the two motions never fight
    onWideAspectChanged: regrowing.restart()
    onWideNaturalChanged: regrowing.restart()
    onPreviewingChanged: {
        // Widened, a path's best match is a row chosen: narrowed again, its preview stays
        if (previewing) {
            guessed = false;
            narrowed = null;
        } else
            stillAt = pointer.hovered ? Qt.point(pointer.point.scenePosition.x, pointer.point.scenePosition.y) : null;
        // The pane is drawn scaled to the surface until it has grown or shrunk (body.zoom); with
        // nothing to move (motion off), not at all once the bindings have followed
        body.zooming = true;
        Qt.callLater(body.settle);
        previewing ? regrowing.restart() : regrow();
    }
    onWidthChanged: regrowing.restart()
    onHeightChanged: regrowing.restart()
    // The columns closed or were built again (their place read again) under a rename of their
    // entry: its field went with them, so the rename ends and the keys are the face's again
    onColumnsChanged: {
        if (renaming === "column")
            finishRename(null);
    }

    Timer {
        id: regrowing

        interval: Theme.expressiveDurations.expressiveDefaultSpatial
        onTriggered: root.regrow()
    }

    // Shift+Up or Down: the next row, and every row from the one the run started on ticked on top of
    // the ticks there were then; going back toward it unticks what the run added
    function extend(way) {
        const ids = Array.from({
            "length": list.count
        }, (_, i) => kept.includes(i) ? tickOf(items.get(i)) : null);
        if (extending === null || ids.indexOf(extending.id) < 0)
            extending = {
                "id": tickOf(it),
                "before": ticks
            };
        list.currentIndex = Stack.step(kept, list.currentIndex, way);
        setTicks(Stack.sweep(extending.before, ids, ids.indexOf(extending.id), list.currentIndex));
    }

    // A row's tick: its id on the shelf, its file in a place (a place's ids change on each read)
    function tickOf(r) {
        return browsing ? places.mark(r) : r.id;
    }

    function setTicks(t) {
        if (browsing)
            places.ticks = t;
        else
            daemon.ticks = t;
    }

    function tick(r) {
        setTicks(Stack.toggle(ticks, tickOf(r)));
    }

    // A key went down or up: the modifiers held alone (Help.hold). A plain key that comes with no
    // modifier says none is down any more, whatever release was missed.
    function modKey(event, down) {
        if (event.isAutoRepeat)
            return;
        const mod = ({
                [Qt.Key_Shift]: "shift",
                [Qt.Key_Control]: "ctrl",
                [Qt.Key_Alt]: "alt",
                [Qt.Key_Meta]: "meta",
                [Qt.Key_Super_L]: "meta",
                [Qt.Key_Super_R]: "meta",
                [Qt.Key_AltGr]: "meta"
            })[event.key] ?? "";
        holding = mod === "" && down && event.modifiers === Qt.NoModifier ? Help.idle : Help.hold(holding, mod, down);
    }

    // The key that opened the sheet or the wide preview is let go after a hold: it closes again
    function keyUp(event) {
        modKey(event, false);
        if (event.key === Qt.Key_Shift)
            menu.shift = false;
        if (event.isAutoRepeat || heldKey === null || event.key !== heldKey[0])
            return;
        const long = Date.now() - heldKey[1] > holdMs;
        heldKey = null;
        if (!long)
            return;
        if (event.key === Qt.Key_F1)
            keysShown = false;
        else
            narrow();
    }

    onOnShelfChanged: {
        Qt.callLater(focusFace);
        // M3E's shared axis X: the other tab's list comes in from its side (Shelf left, Clipboard right)
        body.arrive(onShelf ? -1 : 1);
        previewing = false;
        narrowed = null;
        pinned = false;
        lead = -1;
        tileFocus = -1;
        renaming = null;
        batching = false;
        extending = null;
        menu.hide();
    }
    // A search that hides the current row moves it to the first row it keeps: what Enter, F2,
    // Ctrl+S or Menu act on is always shown
    onKeptChanged: {
        if (search.text !== "" && kept.length > 0 && !kept.includes(list.currentIndex))
            list.currentIndex = kept[0];
    }
    // Typed while a file waits for its folder: the places search the folders it can go to
    readonly property string sought: placing ? search.text.trim() : ""
    onSoughtChanged: {
        places.seek(sought);
        if (placing)
            list.currentIndex = 0;
    }
    // The current row's id once every handler of its change ran: the list's own, which runs
    // first, tells a row that only moved from another one by it
    property var shownId: undefined

    onItChanged: {
        const id = it?.id;
        Qt.callLater(() => shownId = id);
        fetchFull();
        if (narrowed !== null && it?.id !== narrowed)
            narrowed = null;
        if (qr && qr.id !== it?.id)
            qr = null;
        if (translating && translating.id !== it?.id)
            translating = null;
        useTranslation = false;
    }
    onListPathChanged: {
        if (listPath !== "")
            daemon.files.list(listPath, kind === "archive");
    }
    onDropHotChanged: {
        if (dropHot)
            return;
        dragPos = Qt.point(-1, -1);
        // A folder or the back arrow winding under the drag opens nothing now
        springTo(-1, null);
        // The pane forgets the drag
        spring.stop();
        shut.stop();
        join.stop();
        mapHot = mapOpen = mapChoice = -1;
        mapDwell = 0;
        mapMates = [];
        mapOver = null;
    }
    onDragPosChanged: mapMoved()
    // Alt let go: the family it opened closes
    onMapByKeyChanged: mapByKey || dropHot || (mapOpen = -1)
    // Ready as soon as the controller is known: at creation when the Loader parents the
    // face first, else when it is parented. A second call is harmless (nothing pending).
    onControllerChanged: {
        if (!controller)
            return;
        held = controller;
        controller.markVisualsReady("clipboard");
    }
    Component.onCompleted: {
        daemon.faces = daemon.faces.concat([root]);
        daemon.face = root;
        if (controller)
            held = controller;
        controller?.markVisualsReady("clipboard");
    }
    // As the stock face does: give the keyboard back and say the visuals are gone
    // Another face still on screen (the window, an Island on another screen) takes the slot back
    Component.onDestruction: {
        // The next face opens with an empty search: no folder stays sorted by words it cannot show
        leaveAddress();
        daemon.faces = daemon.faces.filter(f => f !== root);
        if (daemon.face === root)
            daemon.face = daemon.faces[daemon.faces.length - 1] ?? null;
        if (held)
            held.keyboardYielded = false;
        held?.setVisualsReady("clipboard", false);
    }

    Keys.onPressed: event => root.key(event)
        Keys.onReleased: event => root.keyUp(event)

    // The search goes to the backend, which looks through the whole history
    Binding {
        target: root.daemon.feed
        property: "query"
        value: root.remote ? root.search.text : ""
    }

    Item {
        id: keys

        Keys.onPressed: event => root.key(event)
        Keys.onReleased: event => root.keyUp(event)
    }

    // The daemon asks its newest face (daemon.face) for a row or a QR code
    Connections {
        target: root.daemon

        function onSelectAsked(at) {
            if (root.daemon.face === root)
                root.select(at);
        }
        function onQrAsked(id, text) {
            if (root.daemon.face === root)
                root.showQr(id, text);
        }
    }

    // The format's words come after its end (run/Format.qml exit); a new start empties them
    Connections {
        target: root.daemon.formatter

        function onErrorChanged() {
            root.formatFailed = root.daemon.formatter.error !== "" && root.browsing && root.places.at === "usb";
        }
    }

    Connections {
        target: root.places

        function onAtChanged() {
            root.formatFailed = false;
        }
    }

    // Typing closes the wide preview: the header comes back and the search takes over
    Connections {
        target: root.search

        function onTextChanged() {
            if (root.search.text !== "")
                root.previewing = false;
        }
    }

    Connections {
        target: root.controller

        function onSessionStarted(activityId) {
            if (activityId !== "clipboard")
                return;
            // The Island starts the session again when a panel opened with the pointer takes the
            // keyboard at its first key: the row, the wide preview and the search stay as they are
            if (root.started && root.visible)
                return Qt.callLater(root.focusFace);
            root.started = true;
            root.previewing = false;
            root.wantSearch = false;
            root.pinned = false;
            root.lead = -1;
            root.renaming = null;
            root.batching = false;
            root.qr = null;
            root.keysShown = false;
            search.text = "";
            list.currentIndex = 0;
            Qt.callLater(root.focusFace);
        }
    }

    // The modifier has been held alone long enough: the foot speaks for it
    Timer {
        id: holdWait

        interval: root.hintMs
        onTriggered: root.hinted = root.chord
    }

    // A sweep moved near the list's top or bottom edge scrolls it, faster the closer it gets, and
    // sweeps on over the rows that come in. A row held in the edge zone scrolls nothing until the
    // pointer heads for that edge. Stops with the sweep.
    Timer {
        interval: 16
        repeat: true
        running: root.sweep !== null
        onTriggered: {
            const edge = root.rowHeight;
            const y = root.sweep.y;
            const by = y < edge && y < root.sweep.from ? y - edge : y > list.height - edge && y > root.sweep.from ? y - list.height + edge : 0;
            if (by === 0)
                return;
            const end = Math.max(list.originY, list.originY + list.contentHeight - list.height);
            list.contentY = Math.max(list.originY, Math.min(end, list.contentY + Math.max(-edge, Math.min(edge, by)) / 6));
            root.sweepTo(y);
        }
    }

    // A row becomes the current one when the pointer rests on it, not when it passes over.
    // With fxShapeFirst the tab is already there, so the wait is shorter.
    Timer {
        id: dwell

        property int at: -1

        // True while it sets the current row
        property bool choosing: false

        interval: root.fxShapeFirst ? 70 : 120
        onTriggered: {
            // Still on its way to the pane: the row waits for the pointer to slow, turn or stop
            if (Hover.heading(root.trail, Date.now())) {
                root.lead = -1;
                return restart();
            }
            // Before the row changes: the list follows the current row as soon as it does
            root.byPointer = choosing = true;
            root.guessed = false;
            list.currentIndex = at;
            choosing = false;
            root.lead = -1;
            // Cut by the list's edge: its tab stood beside it, under the edge's shade. It comes whole.
            const row = list.itemAtIndex(at);
            if (row && (row.y < list.contentY || row.y + row.height > list.contentY + list.height)) {
                root.settled = true;
                root.whole(at);
            }
            // A row the pointer rests on may be dragged next: its portal key starts now
            if (!root.browsing || !root.daemon.mock)
                root.daemon.prepare(root.items, at);
        }
    }

    // fxFollow: no move for this long is a pointer at rest, and the row takes the tab back.
    // Started by a move only.
    Timer {
        id: calm

        interval: 60
        onTriggered: root.pointerSpeed = 0
    }

    // The gap over the places and over the new files: it closes as they fold, so the body does
    // not jump as they go
    function gapOver(h) {
        return Theme.spacingS * Math.min(1, h / Theme.buttonHeightS);
    }

    Head {
        id: head

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        face: root
        forward: keys
        // The wide preview takes its room: its own bar goes back, but for words typed in its
        // search, which bring it back. Never hidden nor disabled, so the search field keeps the
        // keyboard; clipped, nothing of it takes a click meanwhile
        readonly property bool folded: root.previewing && search.text === ""
        // Its height once folded or unfolded: the body is laid out under that at once (body.lift)
        readonly property real room: folded ? 0 : Theme.buttonHeightS

        height: room
        opacity: folded ? 0 : 1
        clip: folded

        Behavior on height {
            Motion.Resize {}
        }
        Behavior on opacity {
            Motion.Effect {}
        }
    }

    // A family rested on for this long springs open (macOS's spring-loading delay is about as
    // long); the drive opens. The gauge only fills where motion is on (DropPane). Interaction
    // timing, not motion: DMS's animation speed leaves it as it is.
    NumberAnimation {
        id: spring

        target: root
        property: "mapDwell"
        from: 0
        to: 1
        duration: 550
        onFinished: {
            root.mapDwell = 0;
            if (root.mapUnlisted())
                root.daemon.cloud.load();
            if (root.mapAimed()?.drive && root.dropHot)
                return root.spring();
            if (root.dropMap[root.mapHot]?.choices.length > 1)
                root.mapOpen = root.mapHot;
            root.dropPane.aim();
        }
    }

    Timer {
        id: shut

        interval: 450
        onTriggered: root.mapOpen = -1
    }

    // A file row held on for this long joins the drag, or leaves it
    Timer {
        id: join

        interval: 500
        onTriggered: {
            if (root.mapOver !== null)
                root.mapMates = root.mapMates.includes(root.mapOver) ? root.mapMates.filter(id => id !== root.mapOver) : root.mapMates.concat([root.mapOver]);
        }
    }

    Places {
        id: strip

        anchors.top: head.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        // Its gap closes with it, so the body does not jump as the row goes
        anchors.topMargin: root.gapOver(height)
        face: root
    }

    // New files (ui/Arrivals.qml): the files just made, one line between the places and the list.
    // It waits for a pointer on its way somewhere in the face to rest before it moves the rows.
    HoverHandler {
        id: pointer

        onPointChanged: {
            news.stirred();
            if (root.stillAt !== null && !root.still(point.scenePosition))
                root.stillAt = null;
        }
        onHoveredChanged: news.pointed = hovered
    }
    Ui.Arrivals {
        id: news

        anchors.top: strip.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        // Its gap closes with it, as the places' does
        anchors.topMargin: root.gapOver(height)
        face: root
        reachable: !root.dropHot && search.text === "" && (root.found === 0 || list.currentIndex === 0)
    }

    // The mouse's side buttons (sideButton()): back narrows the wide preview, then goes up a
    // folder (out of the place from its root), forward widens the preview just narrowed again,
    // else goes back down, as the header's arrows do; on the shelf, forward opens the place last
    // left again. On press, not as a tap: a click that moves a little is still taken. Other
    // buttons and the wheel go through to what is under it
    MouseArea {
        anchors.fill: parent
        z: 1000
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        enabled: root.renaming === null && !menu.renderActive && (root.previewing || root.reopens || root.browsing || root.lastPlace !== null && root.onShelf)
        onPressed: mouse => root.sideButton(mouse.button === Qt.ForwardButton)
    }

    // The place's folders changed: the body follows (arrived)
    Connections {
        target: root.places

        function onWent(way) {
            root.arrived(way);
        }
        function onPicking() {
            root.openDrive();
        }
        // The folder shown was read again and changed: the current row stays the current one
        function onRenewing() {
            root.heldTitle = root.it?.title ?? "";
        }
        function onRenewed() {
            for (let i = 0; i < root.items.count; i++)
                if (root.items.get(i).title === root.heldTitle)
                    list.currentIndex = i;
            root.nameFresh();
        }
        // A first listing came: its rows rise into the place the waiting shapes held
        // A parent never listed before answers late: the folder just left is still the one chosen
        function onListed() {
            list.currentIndex = root.childRow(root.wentWay);
            body.arrive(0);
            root.nameFresh();
        }
    }

    // Ctrl+V still at work past a moment (a large picture streamed from the clipboard): the
    // thin line below says the key was heard. A paste that lands at once never flashes it.
    property bool pasteSlow: false
    readonly property bool pasteBusy: root.daemon.pasting
    onPasteBusyChanged: {
        pasteSlow = false;
        pasteBusy ? pasteWait.restart() : pasteWait.stop();
    }
    Timer {
        id: pasteWait

        interval: 200
        onTriggered: root.pasteSlow = true
    }

    // A folder listed before is shown at once and read again behind: a thin line says so, just
    // above the list. Its light travels only while the face moves. A slow Ctrl+V wears it too.
    Item {
        id: reading

        // Held still, the light stands in the middle
        property real phase: 0.5

        anchors.left: body.left
        anchors.right: body.right
        anchors.bottom: body.top
        anchors.leftMargin: root.bend
        anchors.rightMargin: root.bend
        anchors.bottomMargin: Theme.spacingXXS - body.lift
        height: Theme.spacingXXS
        clip: true
        opacity: root.browsing && root.places.refreshing || root.pasteSlow ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Motion.Effect {}
        }

        FrameAnimation {
            running: reading.visible && root.moving
            // One pass in 1.4 s at DMS's medium speed (extraLongDuration 1 s), scaled with it
            onTriggered: reading.phase = (reading.phase + frameTime * 1000 / (Theme.extraLongDuration * 1.4)) % 1
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.withAlpha(Theme.primary, 0.16)
        }

        Rectangle {
            x: reading.phase * (reading.width + width) - width
            width: reading.width * 0.3
            height: parent.height
            radius: height / 2
            color: Theme.primary
        }
    }

    Item {
        id: body

        // Where the list ends and the pane starts; the pane takes it all while previewing. A clipboard
        // row is a line of text: its list gets more room than the shelf's names and icons
        // A folder's names want more room than the shelf's: half each
        readonly property real split: Math.round(width * (root.browsing ? 0.5 : root.onShelf ? 0.44 : 0.55))
        // Where the pane starts at rest: it is laid out there at once, never again on the way.
        // `edge` is where the surface draws it meanwhile, and the pane's window follows it
        readonly property real side: root.previewing ? 0 : split
        property real edge: side
        // The list's width as drawn: it moves with the edge when a tab switch moves the split, so
        // no row runs under the pane meanwhile; previewing leaves it as it is (the list only fades).
        // The list itself is laid out at the split at once
        property real cut: split
        // How far the surface's top still is below the body's: the header, the places and the new
        // files fold or unfold above it (their heights on the way to their `room`). The body is
        // laid out at its new top at once; only the surface and the window on what it holds follow
        // them. 0 at rest, below 0 while they unfold
        readonly property real lift: head.height - head.room + root.gapOver(strip.height) - root.gapOver(strip.room) + strip.height - strip.room + root.gapOver(news.height) - root.gapOver(news.room) + news.height - news.room
        // The room the docked bar of a waiting file takes under the body, at once; `docking` on its way
        readonly property real dock: stow.docked ? stow.dock : 0
        property real docking: dock
        // How far the surface's foot still is below the body's: the foot and the docked bar grow or
        // shrink under it (on their way to their room), the body laid out over their room at once.
        // 0 at rest, below 0 while they shrink
        readonly property real sink: foot.room - foot.height + dock - docking
        // The surface's height as drawn
        readonly property real tall: height - lift + sink
        // How far below the surface's top what the body holds is drawn: while they unfold it stays
        // where it rests, its foot on the surface's, and only the surface's top comes down to it.
        // As they fold it glides up with the surface's top (0)
        readonly property real rest: Math.max(0, -lift)
        // Nothing moves: the window on the body is the body again
        readonly property bool still: lift === 0 && sink === 0 && edge === side && cut === split
        // Space opened or closed the wide preview: the pane, laid out at its new size at once, is
        // drawn scaled to the surface on its way (zoom), as it grows or shrinks; until all is still
        property bool zooming: false
        readonly property real zoom: zooming ? (width - edge) / (width - side) : 1
        // Closing, the edge's overshoot draws the pane smaller while the header still unfolds: it is
        // drawn at least as tall as the surface, so its top and foot never part from the surface's
        readonly property real zoomY: zooming && !root.previewing ? Math.max(zoom, tall / height) : zoom

        function settle() {
            if (still)
                zooming = false;
        }

        onStillChanged: settle()
        // The row the tab joins to the pane: the one under the pointer (fxShapeFirst), else the current one
        readonly property Item aimed: root.fxShapeFirst && root.lead >= 0 ? list.itemAtIndex(root.lead) ?? list.currentItem : list.currentItem
        // Where the top of the tab goes, counted in the list's content so that it scrolls with
        // its row and the wheel never leaves it behind: the row's top, or nearer the pointer
        // while it moves (fxFollow)
        readonly property real rowTop: aimed ? aimed.y : 0
        // Below the last row the pointer is on no row: the tab stays on its own
        readonly property real goal: root.fxFollow && root.pointerSpeed > 0 && root.pointerY + list.contentY < list.contentHeight ? Hover.magnet(root.pointerY + list.contentY, rowTop, root.rowHeight, root.pointerSpeed) : rowTop
        // The tab's two edges on their way there, each as the top it stands for, and their
        // speeds in px per second (the spring's). Without fxLiquid both go as one.
        property real e0: 0
        property real e1: 0
        property real v0: 0
        property real v1: 0
        // The tab goes down the list: its bottom edge is the one ahead
        property bool down: true
        // The spring still has somewhere to go: its frames run only then
        property bool live: false
        // DMS's springs ({ stiffness, damping }), null where DMS has none or motion is off: the curve then
        readonly property var quick: root.fxSpring && typeof Theme.springPreset === "function" && !Theme.springMotionDisabled ? Hover.lively(Theme.springPreset("fastSpatial", Theme.currentAnimationBaseDuration), 2, 0.55) : null
        readonly property var slow: quick && root.fxLiquid ? Hover.lively(Theme.springPreset("defaultSpatial", Theme.currentAnimationBaseDuration), 0.9, 0.6) : quick
        // The tab as drawn: from its edges (never over 2.4 rows), as far as it shows
        readonly property var span: Hover.stretch(e0, e1 + root.rowHeight, goal, root.rowHeight, 2.4)
        readonly property real tab: Math.max(0, Math.min(tall - root.rowHeight, span[0] - list.contentY + rest))
        readonly property real tabEnd: Math.max(tab + root.rowHeight, Math.min(tall, span[1] - list.contentY + rest))
        // A new goal: at once when nothing may move, else the spring takes it (it keeps its
        // speed), else the curve starts again, slower for the edge behind (fxLiquid)
        function chase() {
            if (!root.moving) {
                ease0.stop();
                ease1.stop();
                live = false;
                v0 = v1 = 0;
                e0 = e1 = goal;
                return;
            }
            const mid = (e0 + e1) / 2;
            if (Math.abs(goal - mid) > 0.5)
                down = goal > mid;
            ease0.stop();
            ease1.stop();
            if (quick) {
                live = true;
                return;
            }
            const lag = root.fxLiquid ? 1.5 : 1;
            ease0.duration = Theme.expressiveDurations.expressiveDefaultSpatial * (down ? lag : 1);
            ease1.duration = Theme.expressiveDurations.expressiveDefaultSpatial * (down ? 1 : lag);
            ease0.to = ease1.to = goal;
            ease0.restart();
            ease1.restart();
        }

        // One frame of the two springs, the stiffer one for the edge ahead
        function step(dt) {
            if (!quick) {
                // The spring was switched off mid-flight
                live = false;
                return chase();
            }
            const a = Hover.spring(e0, v0, goal, (down ? slow : quick).stiffness, (down ? slow : quick).damping, dt);
            const b = Hover.spring(e1, v1, goal, (down ? quick : slow).stiffness, (down ? quick : slow).damping, dt);
            v0 = a[1];
            v1 = b[1];
            e0 = a[0];
            e1 = b[0];
            live = v0 !== 0 || v1 !== 0 || e0 !== goal || e1 !== goal;
        }

        // A folder's rows come in from the side the path went (way 1 deeper, -1 up); a place
        // opened, or the shelf back, rises into place (way 0). `fade` and `drift` go from the
        // start of that motion (0, 1) to rest (1, 0); nothing moves with motion off.
        property int way: 0
        property real fade: 1
        property real drift: 0

        function arrive(way) {
            if (!root.moving)
                return;
            body.way = way;
            come.restart();
        }

        ParallelAnimation {
            id: come

            Motion.Effect {
                target: body
                property: "fade"
                from: 0
                to: 1
            }
            Motion.Spatial {
                target: body
                property: "drift"
                from: 1
                to: 0
            }
        }

        opacity: fade
        transform: Translate {
            x: body.way * body.drift * Theme.spacingXL
            y: body.way === 0 ? body.drift * Theme.spacingL : 0
        }

        // The tests find it by this name
        objectName: "body"
        // Where it rests under the header, the places and the new files, and over the foot and the
        // docked bar (their `room`), at once: `lift` and `sink` draw it from where they are on their way
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: Theme.spacingM + head.room + root.gapOver(strip.room) + strip.room + root.gapOver(news.room) + news.room + Theme.spacingS
        // The bar of a file that waits for its folder docks under the body
        anchors.bottomMargin: foot.anchors.bottomMargin + foot.room + Theme.spacingS + dock

        Behavior on docking {
            Motion.Spatial {}
        }

        onGoalChanged: chase()

        // Hidden, or motion switched off mid-flight: the tab is on its row at once
        Connections {
            target: root

            function onMovingChanged() {
                body.chase();
            }
        }

        // A hitch gives one long frame: the spring is told a short one
        FrameAnimation {
            running: body.live && root.moving
            onTriggered: body.step(Math.min(frameTime, 0.05))
        }

        Motion.Spatial {
            id: ease0

            target: body
            property: "e0"
        }
        Motion.Spatial {
            id: ease1

            target: body
            property: "e1"
        }

        Behavior on edge {
            Motion.Spatial {}
        }
        Behavior on cut {
            Motion.Spatial {}
        }

        // The shared surface, in the colour of what it shows, drawn where the motion is: the current
        // row's tab flows into the pane, the two inner corners curved the other way. Pieces that the
        // motion only moves and sizes (one outline would be traced again at each frame), drawn opaque
        // and overlapping in one layer, faded as a whole: each at its own alpha, their edges showed a
        // lighter or darker hairline where they met off the pixel grid
        Item {
            id: surface

            // The pane's left edge; too narrow to hold its inner corners, the surface is one rounded card
            readonly property real p: body.edge
            readonly property bool joined: p >= root.bend * 2
            // The pane's corners over and under the tab bend no more than half the room they have
            readonly property real a: Math.min(root.bend, body.tab / 2)
            readonly property real b: Math.min(root.bend, (height - body.tabEnd) / 2)
            // How far the tab and the inner corners run under the pane and the tab
            readonly property real overlap: 2
            property color tint: Theme.withAlpha(root.accent, 1)

            // The tests find it by this name
            objectName: "surface"
            y: body.lift
            width: parent.width
            height: body.tall
            visible: root.it !== null
            opacity: 0.1
            layer.enabled: true

            Behavior on tint {
                Motion.Tint {}
            }

            Rectangle {
                x: surface.joined ? surface.p : 0
                width: parent.width - x
                height: parent.height
                color: surface.tint
                radius: root.bend
                topLeftRadius: surface.joined ? surface.a : root.bend
                bottomLeftRadius: surface.joined ? surface.b : root.bend
            }

            // The tab
            Rectangle {
                y: body.tab
                width: surface.p + surface.overlap
                height: body.tabEnd - body.tab
                visible: surface.joined
                color: surface.tint
                radius: root.bend
                topRightRadius: 0
                bottomRightRadius: 0
            }

            Ui.Fillet {
                x: surface.p - size
                y: body.tab - size
                full: root.bend
                size: surface.a
                overlap: surface.overlap
                visible: surface.joined
                color: surface.tint
            }

            Ui.Fillet {
                x: surface.p - size
                y: body.tabEnd
                full: root.bend
                size: surface.b
                overlap: surface.overlap
                under: true
                visible: surface.joined
                color: surface.tint
            }
        }

        // The body as drawn while the header, the places or the new files fold or unfold above it
        // (lift): a window on the body laid out at rest, gliding with the surface's top and cut at its
        // foot. What it holds is laid out once, at its new size, and only moves meanwhile (rest):
        // nothing in it is laid out again frame by frame. Clipped only while something moves
        Item {
            y: body.lift
            width: body.width
            height: body.tall
            clip: !body.still || body.zooming

            Item {
                id: laid

                y: body.rest
                width: body.width
                height: body.height

                // The list's window, as wide as the list is drawn (cut): the list is laid out at the
                // split at once
                Item {
                    width: body.cut
                    height: parent.height
                    clip: body.cut !== body.split

                    EdgeFade {
                        id: listEdges

                        target: list
                    }

                    DListView {
                        id: list

                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        width: body.split
                        // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
                        fadeEdges: false
                        // Gone at once on Space: the pane grows over it and its text would show through the
                        // pane's tint; it fades back in when the pane shrinks
                        visible: !root.previewing
                        opacity: root.previewing ? 0 : 1
                        enabled: !root.previewing
                        clip: true
                        model: root.items
                        delegate: row
                        // The list scrolls to its current row by itself, which a row taken by a pointer
                        // at rest must not do
                        highlightFollowsCurrentItem: !root.byPointer

                        HoverHandler {
                            onHoveredChanged: hovered || root.leave()
                            onPointChanged: {
                                root.aim(point.position.x, point.position.y, Date.now());
                                root.follow(point.position.y, Date.now());
                            }
                        }

                        Behavior on opacity {
                            Motion.Effect {}
                        }
                        // Motion off (DMS's None) or reduced: no transitions at all, as 0 ms remove and displaced
                        // ones never finish and leave every other removed row drawn (Theme.snapListModelChanges)
                        add: root.moving ? addIn : null
                        remove: root.moving ? removeOut : null
                        displaced: root.moving ? displacedBy : null
                        // The new row waits, unseen, until the rows it pushes have left its place (they
                        // slide over the spatial time, most of the way in its first third), then fades in:
                        // two names are never drawn on top of each other
                        Transition {
                            id: addIn
                            SequentialAnimation {
                                PropertyAction {
                                    property: "opacity"
                                    value: 0
                                }
                                PauseAnimation {
                                    duration: Theme.expressiveDurations.expressiveDefaultSpatial / 3
                                }
                                Motion.Effect {
                                    property: "opacity"
                                    to: 1
                                }
                            }
                            Motion.Spatial {
                                property: "scale"
                                from: 0.8
                                to: 1
                            }
                        }
                        // The row says what shrink and rise mean for it (ui/Row.qml): one that only passed
                        // through leaves upward while the rows under it close the gap, any other shrinks away
                        Transition {
                            id: removeOut
                            Motion.Fade {
                                property: "opacity"
                                to: 0
                                out: true
                            }
                            Motion.Effect {
                                property: "shrink"
                                to: 1
                            }
                            Motion.Spatial {
                                property: "rise"
                                to: 1
                            }
                        }
                        // A row pushed down while it still fades in loses its add transition: finish the fade
                        // here, or it stays see-through (Qt's ViewTransition docs, interrupted animations)
                        Transition {
                            id: displacedBy
                            Motion.Spatial {
                                properties: "y"
                            }
                            Motion.Effect {
                                property: "opacity"
                                to: 1
                            }
                            Motion.Spatial {
                                property: "scale"
                                to: 1
                            }
                        }
                        onCurrentIndexChanged: {
                            root.byPointer = dwell.choosing;
                            // A row that came above the current one (a file kept from its own
                            // folder's columns) only moved it down: the pane shows it still, and
                            // does not blink
                            const id = root.items.get(currentIndex)?.id;
                            if (id !== undefined && id === root.shownId)
                                pane.before = currentIndex;
                            else
                                pane.freshen(currentIndex);
                        }
                        // The next page comes while three screens of rows are still ahead
                        onContentYChanged: {
                            if (root.remote && contentY + height * 3 >= originY + contentHeight)
                                root.daemon.feed.loadMore();
                        }
                    }
                }

                // The pane's window, from where the surface draws the pane's edge (edge) and over all
                // of the surface's height: the pane is laid out where it rests (side) at once. Space
                // scales it meanwhile (zoom), so it grows or shrinks with the surface instead of
                // being laid out again at each frame
                Item {
                    x: body.edge
                    y: -body.rest
                    width: parent.width - x
                    height: body.tall
                    clip: body.edge !== body.side

                    Item {
                        x: -body.edge
                        width: body.width
                        height: body.height
                        // From the pane's right edge, centred on the surface as drawn; else where
                        // the rest of the body is drawn
                        transform: [
                            Scale {
                                origin.x: body.width
                                xScale: body.zoom
                                yScale: body.zoomY
                            },
                            Translate {
                                y: body.zooming ? (body.tall - body.height * body.zoomY) / 2 : body.rest
                            }
                        ]

                        Pane {
                            id: pane

                            anchors.fill: parent
                            anchors.leftMargin: body.side
                            face: root
                            current: list.currentIndex
                            // Its own `visible` hides it while formatting and while a place is browsed: setting
                            // it here would replace that binding and draw it under ui/PlacePane.qml
                            // The palette takes the pane's place, on the row's own surface; the drop
                            // pane sits under its header and its content makes room (Pane.push)
                            opacity: kbar.shown && kbar.inPane ? 0 : 1

                            Behavior on opacity {
                                Motion.Effect {}
                            }
                        }

                        // A place's row has its own pane
                        PlacePane {
                            id: placePane

                            anchors.fill: parent
                            anchors.leftMargin: body.side
                            face: root
                            current: list.currentIndex
                        }
                    }
                }

                // Two ticked texts compared, in the pane's place while it shows
                Compare {
                    anchors.fill: parent
                    anchors.leftMargin: body.side
                    face: root
                }

                // No row: how to fill the shelf, the empty history, or a search that found nothing
                Empty {
                    anchors.fill: parent
                    // Under the palette's glass it would show through it (Ctrl+K on an empty shelf)
                    visible: root.found === 0 && !root.dropHot && !(root.remote && root.daemon.feed.loading) && !(root.browsing && root.places.loading) && !root.formatting && !kbar.shown
                    face: root
                }

                // The drive being formatted, in the list's place: the whole body, as the list and its
                // pane (both hidden meanwhile) share it; body.side is where the pane rests, not a margin
                FormatCard {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    face: root
                }

                // A cloud folder's first listing is on its way
                Loading {
                    anchors.fill: parent
                    face: root
                    split: body.split
                }

                KeySheet {
                    id: sheet

                    anchors.fill: parent
                    face: root
                }

                KeyPalette {
                    id: kbar

                    // The tests find it by this name
                    objectName: "palette"
                    anchors.fill: parent
                    face: root
                }

                // What a drop or Alt and a digit can do, in the pane's place
                DropPane {
                    id: dropPane

                    anchors.fill: parent
                    // Wide (Space), in line with the glass bars
                    anchors.leftMargin: body.side + (root.previewing ? pane.gap - Theme.spacingS : 0)
                    anchors.rightMargin: root.previewing ? pane.gap - Theme.spacingS : 0
                    // Under the header of the pane shown (its icon, name and pill), never over it
                    anchors.topMargin: placePane.visible ? placePane.head : pane.visible ? pane.head : 0
                    spare: (placePane.visible ? placePane.floor : pane.visible ? pane.floor : height + anchors.topMargin) - anchors.topMargin
                    face: root
                }

                // The rows that joined the drag, and the one about to, ringed in the list
                Repeater {
                    model: !root.mapOn || !root.dropHot ? [] : root.mapMates.concat(root.mapOver === null || root.mapMates.includes(root.mapOver) ? [] : [root.mapOver])

                    Rectangle {
                        required property var modelData
                        readonly property Item row: list.itemAtIndex(root.daemon.indexOf(root.items, modelData))
                        readonly property bool joined: root.mapMates.includes(modelData)

                        y: (row?.y ?? 0) - list.contentY
                        width: list.width
                        height: root.rowHeight
                        visible: row !== null
                        radius: root.bend
                        color: Theme.withAlpha(Theme.primary, joined ? 0.12 : 0.05)
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.primary, joined ? 0.9 : 0.4)

                        Behavior on color {
                            Motion.Tint {}
                        }

                        DIcon {
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            name: "stacks"
                            size: Theme.fontSizeLarge
                            color: Theme.primary
                            scale: parent.joined ? 1 : 0

                            Behavior on scale {
                                Motion.Spatial {}
                            }
                        }
                    }
                }
            }
        }

        // Says where a drag lands when it is not on the drop pane. Light on purpose.
        Item {
            id: land

            // On the drop pane the drop goes to its line, which says so: the plain landing steps back
            readonly property bool here: !root.mapQuiet
            // What a drop does, in the palette's words (a row that joined, a quick drop); null for the plain line
            readonly property var said: root.mapPill()

            // On the surface as drawn: a drag over the places folds their row a little (rail)
            anchors.fill: parent
            anchors.topMargin: body.lift
            anchors.bottomMargin: -body.sink
            opacity: root.dropHot ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                Motion.Effect {}
            }

            Shape {
                anchors.fill: parent
                visible: !root.leaving
                opacity: land.here ? 1 : 0.3
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Theme.withAlpha(Theme.primary, 0.7)
                    strokeWidth: 1
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [4, 3]
                    fillColor: Theme.withAlpha(Theme.primary, 0.05)

                    PathRectangle {
                        x: 1
                        y: 1
                        width: body.width - 2
                        height: body.tall - 2
                        radius: root.bend
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingM
                width: landing.width + Theme.spacingM * 2
                height: Theme.buttonHeightS - Theme.spacingS
                radius: Math.min(height / 2, Theme.cornerRadiusFull)
                color: Theme.primary
                // Gone as the drop lands: it would fade out over the progress the drop starts
                visible: root.dropHot
                opacity: land.here ? 1 : 0

                Behavior on opacity {
                    Motion.Effect {}
                }

                Row {
                    id: landing

                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: land.said ? land.said.icon : root.leaving ? "north_east" : "south"
                        size: Theme.fontSizeLarge
                        color: Theme.primaryText
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: land.said ? land.said.text : root.leaving && strip.hot < 0 ? I18n.trFor("shelf", "Leave the Island to drop it elsewhere") : strip.hot >= 0 ? strip.aim : root.browsing ? I18n.trFor("shelf", "Let go to put it in %1").arg(root.places.aim ? root.places.aim[root.places.aim.length - 1] : root.places.path[root.places.path.length - 1] ?? root.places.names[root.places.at]) : I18n.trFor("shelf", "Let go here to drop it")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: Theme.primaryText
                    }
                }
            }
        }
    }

    // The foot of the face: the keys that matter, the stack's bar once a row is ticked, or the
    // batch rename's field. Its height follows the one shown; the body is laid out over its room
    // at once and only the surface follows it (body.sink).
    Item {
        id: foot

        // Its height once grown or shrunk
        readonly property real room: batch.shown ? batch.implicitHeight : bar.shown && !root.undoing ? bar.implicitHeight : hint.implicitHeight

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.bottomMargin: Theme.spacingS
        height: room

        Behavior on height {
            Motion.Resize {}
        }
    }

    Bar {
        id: bar

        anchors.fill: foot
        face: root
        // The batch rename's field takes its place; a removal's undo hint too, for its 5 s
        opacity: shown && !batch.shown && !root.undoing ? 1 : 0
    }

    BatchName {
        id: batch

        anchors.fill: foot
        face: root
    }

    // The keys that matter, shown as keys
    Row {
        id: hint

        objectName: "restHint"
        anchors.bottom: foot.bottom
        anchors.left: foot.left
        // Narrow, the hints give way to "Actions", never the other way round
        width: Math.min(implicitWidth, foot.width - (actions.visible ? actions.width + Theme.spacingL : 0))
        clip: true
        spacing: Theme.spacingL
        // The batch field and the stack's bar have the foot, except while a removal waits for Ctrl+Z
        readonly property bool free: !(batch.shown || bar.shown && !root.undoing)
        property real shown: free ? 1 : 0

        // A held modifier's keys take its place meanwhile (heldHint): these words are gone before
        // those come, the two lines are never read through each other
        opacity: shown * Math.max(0, 1 - heldHint.swap * 2)
        visible: opacity > 0

        Behavior on shown {
            Motion.Effect {}
        }

        Repeater {
            // What the keys do now (core/Help.js): renaming, a missing file, the paste queue, a removal to undo
            model: root.placing && root.places.carry.held ? [["", I18n.trFor("shelf", "Rest on a folder to open it · let go to send")]] : root.placing ? [["↵", I18n.trFor("shelf", "open")], ["Ctrl+↵", I18n.trFor("shelf", "put here")], ["⌫", I18n.trFor("shelf", "back")], [I18n.trFor("shelf", "Esc"), I18n.trFor("shelf", "cancel")]] : Help.hints({
                "shelf": root.onShelf,
                "empty": root.found === 0,
                "previewing": root.previewing,
                // Only once the video's facts (a song's tags) are read: before, its keys are not taken (MediaPeek.key, AudioPeek.key)
                "video": root.onShelf && (root.kind === "video" || root.kind === "audio") && root.columns === null && (root.wideShown?.keyed ?? false),
                "paged": root.columns === null && (root.wideShown?.paged ?? false),
                "zooms": root.columns === null && (root.paneOn?.stage ?? null) !== null,
                "column": root.columns?.hint ?? "",
                "depth": root.columns?.hintDepth ?? 0,
                "renaming": root.renaming !== null,
                "gone": root.it?.missing === true,
                "undo": root.undoing && root.daemon.undo.carry !== "" ? "moved" : root.undoing && root.daemon.undo.trashed?.length > 0 ? "trash" : root.undoing,
                "queue": root.onShelf ? null : Queue.counter(root.daemon.queue),
                "nameable": root.remote && root.it !== null && Feed.nameable(root.it),
                "private": !root.onShelf && root.daemon.privateOn,
                "tiles": root.tileFocus >= 0,
                "browse": root.browsing ? {
                    // After a path's "/", ↵ opens the folder typed (placeKey)
                    "folder": root.it?.folder === true || root.address?.name === "",
                    "offline": root.places.offline,
                    "stuck": root.it !== null && (root.it.lock === true && !root.it.folder && root.it.cloud !== "online" || root.it.denied === true),
                    "asking": root.places.ask !== null,
                    "typing": root.search.text !== "",
                    "address": root.address !== null,
                    "formatting": root.formatting
                } : null,
                "cut": root.cuts.length,
                "qr": root.qrMenuOn
            }, s => I18n.trFor("shelf", s))

            Row {
                required property var modelData
                required property int index

                // A hint without a key ("Private · nothing copied is kept") is shorter: centred, it
                // sits on the keys' line
                anchors.verticalCenter: parent.verticalCenter
                // One that does not fit whole is left out rather than cut; the first is only clipped
                opacity: index === 0 || x + width <= hint.width ? 1 : 0
                spacing: Theme.spacingXS

                // One keycap per key: two keys that do the same (← and Space) are a list
                Repeater {
                    model: parent.modelData[0] === "" ? [] : [].concat(parent.modelData[0])

                    FootKey {
                        required property string modelData

                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // A modifier held alone: its keycap, then what each key does with it for the current row, where
    // the foot's hints were (same line, same height). The key that takes the file away is in the
    // error colour, as its card in the row menu.
    Row {
        id: heldHint

        readonly property bool on: root.heldHints.length > 0 && hint.free
        // What it says stays while it fades out, the modifier already let go
        property string chord: ""
        property var keys: []

        objectName: "heldHint"
        anchors.bottom: foot.bottom
        anchors.left: foot.left
        width: Math.min(implicitWidth, foot.width - (actions.visible ? actions.width + Theme.spacingL : 0))
        clip: true
        spacing: Theme.spacingL
        // 0: the foot's own hints, 1: these; each has its half of the way
        property real swap: on ? 1 : 0
        opacity: Math.max(0, swap * 2 - 1)
        visible: opacity > 0
        function keep() {
            if (!on)
                return;
            heldHint.chord = root.hinted;
            heldHint.keys = root.heldHints;
        }
        onOnChanged: keep()

        Behavior on swap {
            Motion.Effect {}
        }

        Connections {
            target: root

            function onHeldHintsChanged() {
                heldHint.keep();
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            FootKey {
                anchors.verticalCenter: parent.verticalCenter
                text: heldHint.chord === "shift" ? I18n.trFor("shelf", "Shift") : heldHint.chord === "ctrl" ? "Ctrl" : "Ctrl+Alt"
                textColor: Theme.primary
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: "+"
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.outline
            }
        }

        Repeater {
            model: heldHint.keys

            Row {
                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                opacity: x + width <= heldHint.width ? 1 : 0
                spacing: Theme.spacingXS

                FootKey {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    font.pixelSize: Theme.fontSizeSmall
                    color: parent.modelData[2] === "warn" ? Theme.error : Theme.surfaceVariantText
                }
            }
        }
    }

    // The palette's keys, at the right of the foot whatever the hints say: a click opens it too.
    // Its hover layer reaches a little past the keys, as a button's would.
    Rectangle {
        anchors.fill: actions
        anchors.margins: -Theme.spacingXS
        visible: actions.visible
        opacity: actions.opacity
        radius: Theme.cornerRadiusS
        color: Theme.withAlpha(Theme.surfaceText, open.pressed ? Theme.stateLayerPressed : open.containsMouse ? Theme.stateLayerHover : 0)
    }

    Row {
        id: actions

        objectName: "actionsHint"
        anchors.bottom: foot.bottom
        anchors.right: foot.right
        spacing: Theme.spacingXS
        opacity: hint.shown
        visible: opacity > 0 && root.paletteFree

        FootKey {
            anchors.verticalCenter: parent.verticalCenter
            text: "Ctrl"
        }
        FootKey {
            anchors.verticalCenter: parent.verticalCenter
            text: "K"
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: Theme.spacingXXS
            text: I18n.trFor("shelf", "Actions")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    MouseArea {
        id: open

        objectName: "actionsOpen"
        anchors.fill: actions
        anchors.margins: -Theme.spacingXS
        enabled: actions.visible
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openPalette()
    }

    // "Removed · Ctrl+Z undo" takes a click too
    MouseArea {
        objectName: "undo"
        anchors.fill: hint
        visible: root.undoing && hint.visible
        cursorShape: Qt.PointingHandCursor
        onClicked: root.undoRemoval()
    }

    // What flies from the pointer to the list when something is dropped
    Rectangle {
        id: flyer

        width: Theme.buttonHeightS
        height: width
        radius: Theme.cornerRadiusM
        color: Theme.primary
        opacity: 0

        DIcon {
            anchors.centerIn: parent
            name: Actions.glyph[root.daemon.dragKind] ?? "draft"
            size: Theme.iconSizeMedium
            color: Theme.primaryText
        }

        ParallelAnimation {
            id: fly

            Motion.Spatial {
                id: flyX

                target: flyer
                property: "x"
            }
            Motion.Spatial {
                id: flyY

                target: flyer
                property: "y"
            }
            SequentialAnimation {
                PropertyAction {
                    target: flyer
                    property: "opacity"
                    value: 1
                }
                PauseAnimation {
                    duration: Theme.expressiveDurations.expressiveDefaultSpatial * 0.6
                }
                Motion.Effect {
                    target: flyer
                    property: "opacity"
                    to: 0
                }
            }
        }
    }

    Stow {
        id: stow

        anchors.left: body.left
        anchors.right: body.right
        anchors.top: body.bottom
        // Under the surface's foot as drawn
        anchors.topMargin: Theme.spacingS + body.sink
        face: root
    }

    // Files kept on the shelf from a place or a column land (shelved)
    Shelved {
        id: shelvedFx

        face: root
    }

    Hop {
        id: hop

        strip: strip
        crumbs: head.crumbs
    }

    Component {
        id: row

        Ui.Row {
            face: root
        }
    }

    RowMenu {
        id: menu

        face: root
    }
}
