import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modals.Common
import qs.Modals.FileBrowser
import "core/Actions.js" as Actions
import "core/Arrivals.js" as NewRules
import "core/Batch.js" as Batch
import "core/Catalogue.js" as Catalogue
import "core/Clip.js" as Clip
import "core/Code.js" as Code
import "core/Cloud.js" as CloudRules
import "core/Detect.js" as Detect
import "core/Details.js" as Details
import "core/Diff.js" as Diff
import "core/Drag.js" as Outgoing
import "core/Drive.js" as Drive
import "core/Feed.js" as Feed
import "core/Files.js" as FileRules
import "core/Flash.js" as FlashRules
import "core/Host.js" as Host
import "core/Menu.js" as Menu
import "core/Ocr.js" as OcrRules
import "core/Peek.js" as Peek
import "core/Parse.js" as Parse
import "core/Private.js" as Private
import "core/Qr.js" as Qr
import "core/Queue.js" as Queue
import "core/Rename.js" as Rename
import "core/Stack.js" as Stack
import "core/Store.js" as Store
import "core/Translate.js" as TranslateRules
import "settings/Keys.js" as Keys
import "run"
import "store"
import "ui"
import "window"

// The shelf: what the user dropped, kept by store/ShelfStore.qml, whose file actions run
// through run/Jobs.qml; and the clipboard tab: DMS's clipboard history through
// store/ClipFeed.qml, whose text actions are real, under the secrets store/Secrets.qml holds.
// `dms ipc call shelf mock on` swaps in made-up rows for previews and checks.
//
// The Island has no plugin entry, so the daemon swaps the Island's clipboard
// face for its own (clipboardExpandedComponent, an undocumented internal of
// IslandContentHost) and gives the original back when it unloads. A DropArea
// added over the Island opens the shelf when a drag reaches it, and is the only
// drop target: the face works out which line of its drop pane the pointer is on.
Item {
    id: root

    property var pluginService: null
    property string pluginId: "shelf"

    property string tab: "shelf"
    property bool dragging: false
    // True from the shelf's own request for the Island until the Island opens; Mod+V (DMS's own clipboard call) finds it false
    property bool asked: false
    property var face: null
    // The ids of what a drag just dropped on the shelf: the first of them to become a row is made
    // the current one (landed), so Space widens what was dropped, not the row that was current
    property var justDropped: []
    // Every face alive, newest last: two can show at once (the window and an Island, two Islands)
    property var faces: []
    // Kind of what is being dragged over the Island, to offer that kind's actions
    property string dragKind: ""
    // The shelf row being dragged out, { model, id }; null when the drag comes from outside.
    // By id, not index: a drop or a countdown can move the rows during the drag.
    property var grabbed: null
    // The pressed row's whole text, { model, id, text }, read before its drag starts (text null until
    // it comes): a drag's data is fixed when it starts, and a row holds only its preview
    property var outgoing: null
    // The action a drop just started, { model, id, icon, label }
    property var acted: null
    // How far it is, 0..1; -1 while its tool tells none
    property real actedProgress: 0
    property string actedDone: ""
    property bool actedOk: true
    // A row has a running action or a countdown: the tick runs. Set by whatever starts one,
    // cleared by the tick once a pass finds none.
    property bool working: false
    // Of that, a made-up action or a countdown: state the tick moves with no face open. A real
    // job's or send's progress only goes onto rows a face shows, so the tick skips it then.
    property bool ticking: false
    // The last removal, held 5 s so Ctrl+Z (restore()) can bring it back: null, or { tab, rows, ids, floor }.
    // rows: the shelf's (or a made-up tab's) rows taken out, { model, at, row }; ids: the clipboard rows
    // hidden meanwhile (a held secret's negative id, or a history entry's); floor: after Clear all, every
    // unpinned history entry up to that id is hidden too. A cache copy is erased, a secret forgotten and a
    // history entry deleted only at commit(): undo sends nothing, and an entry keeps its pin, picture and place
    property var undo: null
    // Rows on their way to a place, moved by the palette or the drop pane ("Move to"), id ->
    // { name, icon, cloud, there }: they wear the dashed Outline look (ui/Row.qml) on the way,
    // then a solid one while Ctrl+Z can still bring them back
    property var carried: ({})
    // Rows copied while a face shows and stays (Ctrl+C, Shift+click, the pane's Copy): { model,
    // ids, n }. ui/Row.qml's light crosses them and says Copied, in place of the toast; n counts,
    // so the same row copied twice plays twice
    property var copied: null
    // "Move to" or "Copy to" another folder…: { model, ids, move } until DMS's picker gives it
    property var bound: null
    // The last row id given out; every row of the shelf's own models gets the next one
    property int serial: 0
    // One entry per Island: { host, content, original, drop, controller }
    property var taken: []
    // Open, in the Island or in its window. The face goes back and forward with the mouse's side
    // buttons, so the swipeBack plugin, which reads this, swipes here although no app has the keyboard
    readonly property bool takesSideButtons: fallback.shouldBeVisible || taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard")
    // Islands left alone because an internal the shelf needs is missing (a DMS update)
    property int incompatible: 0
    // The face failed to open once: the Islands keep DMS's own until the plugin reloads
    property bool gaveUp: false
    // Every setting, typed (settings/Keys.js), read again whenever the settings page saves one
    property var settings: Keys.read(null)
    // The Advanced setting: the shelf's own window even where an Island could host the face
    readonly property bool windowForced: settings.host === "window"
    // The user's text languages, as tesseract's codes: the system's language and English, then
    // those typed in Actions (core/Catalogue.js own). Live Text adds each picture's own
    readonly property string ocrLangs: Catalogue.own(settings.ocrLangs, Qt.locale().name)
    // Islands hosting the face now; with none, every open goes to the shelf's window
    property int hosted: 0
    // The plugged drive the Island's card shows (ui/UsbCard.qml), null when none
    property var usbCard: null
    // The file just made the Island's card shows (ui/NewCard.qml), null when none:
    // { path, name, size, more (how many others came with it), shelved (on the shelf already),
    //   trashed ("going" while gio runs, "done" once in the Trash, "back" while it is restored),
    //   moving (its rename runs) }
    property var newCard: null
    // How that card stands (core/Arrivals.js cardState): "trashed" while its file can still come
    // back from the Trash, "gone" once it cannot: the card folds then
    readonly property string newState: NewRules.cardState(newCard, undo?.trashed ?? [])
    // Its name is being typed or its menu is open: it does not fold by itself meanwhile
    property bool newHeld: false
    // `dms ipc call shelf renameNew`: the card shown turns its name into a field
    signal renameAsked
    // The newest face (face) makes that row current, or shows the QR code of a text: it listens, so
    // a face that closed meanwhile is never called
    signal selectAsked(int at)
    signal qrAsked(var id, string text)
    // How long a removal waits for Ctrl+Z, or for the card's Undo
    readonly property int undoMs: 5000
    // The pointer is on the card that says "Moved to Trash": its Undo must not go from under it
    readonly property bool undoPaused: newCard?.trashed === "done" && usbLent?.t.controller.pointerInside === true
    // A click on the card is mounting it
    property bool usbBusy: false
    // The partition a click here mounted read-only, "" for none: only then is it said to be
    property string usbRo: ""
    // The Island whose power menu slot the card borrows, { t (its entry of taken), original, face }:
    // the one slot whose sheet takes its size from its content. null when none is lent
    property var usbLent: null
    // That Island's sheet is open on the card
    property bool usbShown: false
    // The Islands whose clipboard pill shows the format or the flash running (ui/FormatPill.qml),
    // [{ t (its entry of taken), original }]: empty when none is lent
    property var pillLent: []
    // A "Flash to USB" or its Verify running (run/Flash.qml), as the pill shows it:
    // { label, drive (its name), progress }, null when none runs
    property var flashing: null
    // Something the pill shows runs: a format, else a flash
    readonly property bool pillOn: formatter.working || flashing !== null
    // How long the card rests with the pointer away: longer while it still asks
    // A new file's is a word in passing: gone sooner
    readonly property int usbRest: newCard ? 6000 : usbCard && usbCard.mount !== "" ? 8000 : 20000
    // The shelf's own window, where no Island hosts the face
    readonly property alias shelfWindow: fallback
    // The General setting: a click or Enter on a clipboard row copies, Shift pastes
    readonly property bool copyFirst: settings.clipboardClick === "copy"
    // Made-up rows; on only in the offscreen preview and tests, whose stand-ins have no Island.
    // shortcut: the harness is told apart by its platform; upgrade when its files set mock themselves.
    property bool mock: Qt.platform.pluginName === "offscreen"
    // The document portal's key for the row that was last pressed (portalFor), "" until it answers
    property string portalKey: ""
    property string portalFor: ""
    property var portal: null
    // Hands a drag's files to the document portal (scripts/portal.py)
    readonly property string portalPy: decodeURIComponent(Qt.resolvedUrl("scripts/portal.py").toString().replace(/^file:\/\//, ""))
    // DMS's services, or the fakes a test hands; the preview stand-ins have none, hence typeof
    property var dms: typeof DMSService !== "undefined" ? DMSService : null
    property var clipboard: typeof ClipboardService !== "undefined" ? ClipboardService : null
    property var session: typeof SessionService !== "undefined" ? SessionService : null
    // Asks for confirmation in the terminal when the command looks risky ($1), then runs the command
    // ($SHELF_RUN, dropped from the shell left open) and leaves a shell open on its output
    readonly property string runScript: 'c=$SHELF_RUN; unset SHELF_RUN; printf "$ %s\\n" "$c"; if [ -n "$1" ]; then printf "%s " "$1"; read -r a; case "$a" in [yYoO]*) ;; *) exec "${SHELL:-sh}" ;; esac; fi; eval "$c"; exec "${SHELL:-sh}"'
    readonly property alias feed: feed
    readonly property alias store: store
    readonly property alias secrets: secrets
    readonly property alias jobs: jobs
    readonly property alias usb: usb
    readonly property alias os: os
    readonly property alias formatter: formatter
    readonly property alias formatSheet: formatSheet
    readonly property alias confirm: confirm
    readonly property alias tools: tools
    readonly property alias cloud: cloud
    readonly property alias files: files
    readonly property alias selection: selection
    readonly property alias ocr: ocr
    readonly property alias translator: translator
    // The music player and the lyrics finder (run/Player.qml, run/Lyrics.qml), for the card
    // of a sound's preview (ui/peek/AudioPeek.qml)
    readonly property alias player: player
    // A video's sound in the panel (ui/peek/Player.qml): its level, 0 to 100, and whether it is
    // muted, kept for the session so the next video plays as the last one was left (M, ↑, ↓)
    property int videoLevel: 100
    property bool videoMuted: false
    readonly property alias lyrics: lyrics
    // What the face shows: with mock on, only made-up rows, so a grab never pictures real data
    readonly property var shelfItems: mock ? mockShelf : store.items
    readonly property var clipItems: mock ? mockClips : feed.rows
    // The files on the shelf, path -> true: a place's row and a column's entry whose file is
    // among them wear a check (ui/Row.qml, ui/ColumnList.qml). A copy the shelf took (of the
    // drive's, of one under /tmp) checks its source too. Set anew only when a path came or went
    property var shelfPaths: ({})

    function readShelfPaths() {
        const now = {};
        for (let i = 0; i < shelfItems.count; i++) {
            const it = shelfItems.get(i);
            for (const path of [it.path ?? "", it.origin ?? ""])
                if (path !== "")
                    now[path] = true;
        }
        if (Object.keys(now).sort().join("\n") !== Object.keys(shelfPaths).sort().join("\n"))
            shelfPaths = now;
    }

    // A file of a place or of a folder's columns goes on the shelf (Ctrl+S, the menu's Keep):
    // false when it was there already. own: a copy the cache holds, the shelf's to delete with
    // its row. row: { kind, title, size, src }, for the mockup's made-up row
    function shelve(path, own, row) {
        if (shelfPaths[path] === true)
            return false;
        if (mock) {
            shelfItems.insert(0, item({
                "kind": row.kind,
                "title": row.title,
                "sub": Actions.fileLine(row.kind, row.title, row.size),
                "src": row.src ?? "",
                "path": path
            }));
            return true;
        }
        // On the shelf, or still on its way (the store looks at the file, or copies it, first)
        if (store.idOfPath(path) !== "" || store._probing[path])
            return false;
        return store.addFile(path, "", own) !== "";
    }

    onShelfItemsChanged: readShelfPaths()

    Connections {
        target: root.shelfItems

        function onCountChanged() {
            root.readShelfPaths();
        }
        // A rename gives a row another path
        function onDataChanged() {
            Qt.callLater(root.readShelfPaths);
        }
    }
    // Shelf row id -> { job }: the job running on it
    property var jobOf: ({})
    // Shelf row id -> the record of the last action on it (run/Jobs.qml, core/Details.js), under
    // the item's id and its result's: what the pane's action card shows. Memory only; a record goes
    // with the ids that leave the shelf. Replaced whole, like jobOf.
    property var details: ({})
    // Rows on their way to the shelf, [{ ids, action, choice, fromTile }]: a drop on a tile, a
    // copied picture's private copy, a Ready to share result to send. The action starts once all
    // its rows are there: one row runs it, several make a batch. A row that never comes
    // (store.failed) leaves its entry, so nothing waits forever.
    property var waiting: []
    // Ctrl+V is at work, reading the clipboard or waiting for its rows (a large picture still
    // being written): a second press waits for the first, and the face says so past a moment
    readonly property bool pasting: reading || waiting.some(w => w.said !== undefined)
    property bool reading: false
    // The last Ctrl+V that landed, { serial, types, ids }: the same selection pasted again only
    // points at its rows (a picture or a text has no path to know it by)
    property var pasted: null
    // The batch (core/Batch.js): one action over several shelf files, two at a time, plus
    // { action, choice, label, fromTile, against, said, ok }; the pane's card follows it. null when
    // none; it stays once over, with what it says, until another starts or the card is closed.
    property var batch: null
    // A Ready to share result being sent -> the file it came from: that file's batch entry ends
    // with the send, not with the job
    property var sharing: ({})
    // Copied pictures' private copies on the shelf (ids): each leaves once its action ended
    property var temps: []
    // Files dropped from another app straight on the Cloud tile (ids): each row is on the shelf
    // only while it is sent, and leaves once it is up; one that failed stays for Retry, until
    // Dismiss. A row pinned meanwhile stays.
    property var passing: []
    // Rows of passing that are up and seen by a face, [{ id, said, at }]: each says so for
    // passBeat ms (ui/Row.qml), then leaves
    property var leaving: []
    property int passBeat: 700
    // Files dropped again while on the shelf: their rows say so a moment (here: their ids, none
    // once it faded)
    property var here: []
    // Shelf row id -> { id }: the cloud send on it (cloud.items), kept while it runs or failed;
    // id "" when no account could be offered, so the pane shows the fix. Replaced whole, like jobOf.
    property var cloudOf: ({})
    // Sends waiting for the accounts to be listed, [{ id, fromTile }]
    property var cloudNext: []
    // What mends cloud.error: rclone installed while the probe still misses it, then an account set up
    readonly property string cloudInstall: I18n.trFor("shelf", "Install %1").arg(Catalogue.pkgs.rclone)
    readonly property var cloudFixes: cloud.error === "" ? [] : (cloud.error === I18n.trFor("shelf", CloudRules.errors.rclone) && !tools.has("rclone") && tools.can(Catalogue.pkgs.rclone) ? [cloudInstall] : []).concat([I18n.trFor("shelf", "Set up in a terminal")])
    // The Cloud tile as the face shows it (Actions.tiles): the accounts, else the fix and a note why
    readonly property var clouds: ({
            "choices": cloudFixes.length > 0 && !cloud.loading ? cloudFixes : cloud.choices.map(c => c.label),
            "note": cloud.loading ? I18n.trFor("shelf", "Looking for your accounts…") : cloud.error
        })
    // Picture rows whose colour is being read, so each is read once
    property var tinting: []
    // The selection stack (core/Stack.js): ids of the open tab's ticked rows, in tick order. A stack
    // is one tab's rows: a tab switch clears it.
    property var ticks: []
    readonly property var tabItems: tab === "shelf" ? shelfItems : clipItems
    // The ticked rows that are still there, and what they can do together. Join only on the
    // clipboard tab. shortcut: a text dropped on the shelf is a cached file there, never joined;
    // offer it once the shelf reads its texts back
    readonly property var picked: ticks.length ? Stack.picked(ticks, rowsOf(tabItems)) : []
    // The ticked files one action can run over, each on its own (Apply to all…): two or more, all
    // on disk, on the shelf tab
    readonly property var batchable: tab === "shelf" && picked.length > 1 && picked.every(Stack.onDisk) ? picked : []
    readonly property var batchKinds: batchable.map(r => r.kind).filter((k, i, all) => all.indexOf(k) === i)
    readonly property var stackActions: Stack.actions(picked).filter(a => a.id !== "join" || tab === "clipboard").concat(batchKinds.length > 0 && Batch.offer(batchKinds, clouds).length > 0 ? [Stack.apply] : [])
    // Full texts of the ticked clipboard rows, read when "Drag all" is pressed: id -> text
    property var stackTexts: ({})
    // The paste queue (core/Queue.js): while it is on, each new clipboard entry joins it and each
    // paste gives the next one. queueSince is when it started (ms, whole seconds as the history
    // stamps them); gave is the last paste's mark, to know its copy coming back; fresh, the ids of
    // rows that just arrived, read once the feed settles.
    property var queue: Queue.off()
    readonly property bool queued: Queue.peek(queue) !== null
    property real queueSince: 0
    property var gave: null
    property var fresh: []
    // When a transform put its result on the clipboard (offer()), until the history lists it; 0 for none
    property real offered: 0
    // Private mode (core/Private.js): until its deadline (ms, 0 when off) DMS's clipboard history
    // keeps nothing, paused with DMS's own "disabled" setting; privateNow ticks each second while it
    // is on, for the header's minutes. pausedByUs, kept in the plugin state too ("privateOurs"), says
    // the pause is Shelf's: a reload or a crash never leaves the history paused, and a pause the
    // user set in DMS's settings is never lifted.
    property real privateUntil: 0
    property real privateNow: 0
    property bool pausedByUs: false
    readonly property bool privateOn: privateUntil > 0
    readonly property int privateMinutes: Private.minutes(privateUntil, privateNow)
    // Two ticked texts compared (compare(), core/Diff.js), drawn over the pane by ui/Compare.qml: null
    // when none, { busy } while python3 works, else Diff.rows()'s answer with cut (a text was cut
    // to its first MB) and endings (the texts differ, if only by their line endings)
    property var diff: null
    property int diffRun: 0
    property var diffJob: null
    // Reachable KDE Connect devices for the row menu, [{ id, name }]: read again on each open
    property var devices: []
    // The file the row menu's "Save a copy…" copies once its folder is picked
    property string saving: ""
    // What follows the save of `saving` (saveCopy's saved), null for none
    property var savedThen: null
    // The shelf row whose missing file the pane's "Find…" looks for, while the picker is open
    property string finding: ""
    readonly property alias saver: saver

    ListModel {
        id: mockShelf
    }
    ListModel {
        id: mockClips
    }

    ClipFeed {
        id: feed

        service: root.dms
        // The queue hears new copies with the face closed too
        active: (root.face !== null || root.queue.on) && !root.mock
        hides: entry => secrets.claims(entry) || root.holds(entry)
        typeFilters: root.settings.typeFilters
        onFailed: reason => ToastService.showError(reason)
        // Ids and typed names only, never an entry's content
        onRenamed: {
            if (typeof root.pluginService?.savePluginState === "function")
                root.pluginService.savePluginState(root.pluginId, "names", names);
        }
    }

    ShelfStore {
        id: store

        pluginService: root.pluginService
        pluginId: root.pluginId
        lifetime: root.settings.lifetime
        emptyAfterDrop: root.settings.emptyAfterDrop
        keepAcrossReboots: root.settings.keepAcrossReboots
        isSecret: text => secrets.detected(text) !== null
        onSecret: text => secrets.hold(text)
        onFailed: id => {
            ToastService.showError(I18n.trFor("shelf", "Could not add to the shelf"));
            root.waiting = root.waiting.map(w => Object.assign({}, w, {
                    "ids": w.ids.filter(i => i !== id)
                })).filter(w => w.ids.length > 0);
            root.shared(id, false);
            root.justDropped = root.justDropped.filter(i => i !== id);
            root.landed();
        }
    }

    Timer {
        id: hereFade

        interval: 1500
        onTriggered: root.here = []
    }

    Timer {
        id: passOut

        onTriggered: root.passOff()
    }

    Secrets {
        id: secrets

        service: root.dms
        otpSeconds: root.settings.otpSeconds
        otherSeconds: root.settings.otherSeconds
        neverOnDisk: root.settings.neverOnDisk
        ignoreApps: root.settings.ignoreApps
        detects: type => Keys.detects(root.settings, type)
        onReleased: feed.refetch()
    }

    // A password manager's copy never reaches DMS's history: it is held as a secret straight away
    Watch {
        id: selection

        // Always on: it also counts the selections, which is how Ctrl+V knows a picture or a
        // text pasted twice (pasteHere()). The setting only stops the read of a secret.
        enabled: !root.mock
        secrets: root.settings.detectPasswordManagers
        onSensitive: text => secrets.hold(text, secrets.focused())
    }

    Tools {
        id: tools

        langs: Catalogue.langs("", Qt.locale().name)
        typed: root.settings.ocrLangs

        // An install that failed says why, in one toast; the probe that follows un-greys what it brought
        onInstalled: (pkg, ok) => {
            if (!ok)
                ToastService.showError(installError);
            else if (pkg === Catalogue.pkgs.rclone || pkg === all)
                cloud.load(true); // the Cloud tile's note: now an account to set up, not rclone
        }
    }

    Jobs {
        id: jobs

        tools: tools
        onFinished: (id, ok, out, error) => root.finish(id, ok, out, error)
        onNoted: root.details = Object.assign({}, root.details)
    }

    // "Flash to USB": the drives an ISO may be written to, and the write and Verify jobs
    Flash {
        id: usb

        tools: tools
        jobs: jobs
    }

    // Which system an ISO holds and which one runs here, for their logos (ui/OsLogo.qml)
    Os {
        id: os

        tools: tools
    }

    // "Format…" on the plugged drive: the look at it for the sheet, then the format itself
    Format {
        id: formatter

        tools: tools
        places: places
        busy: () => usb.busy(null)
        onDone: (drive, name, mount) => root.formatted(name)
    }

    // The accounts are listed on the first aim at the Cloud tile or the first send, never at load
    Cloud {
        id: cloud

        tools: tools
        // Only with the real programs, as the places' own asks
        rcd: places.runner === null ? root.rcd : null
        proton: places.remote
        shareFirst: root.settings.cloudShare
        // The link goes to the clipboard through DMS; the toast never shows it
        onLinked: (id, url) => feed.put(url, () => ToastService.showInfo(I18n.trFor("shelf", "Link copied")))
        onFinished: (id, ok, error) => root.sent(id, ok, error)
        onLoadingChanged: {
            if (loading)
                return;
            const waiting = root.cloudNext;
            root.cloudNext = [];
            waiting.forEach(w => {
                if (!root.unsent(w.id))
                    return root.cloudTo(w.id, choices[0], w.fromTile);
                root.cloudForget(w.id);
                root.cloudSaid(w.id, I18n.trFor("shelf", "Cancelled."), false);
            });
        }
    }

    // The text in the selected picture, for the pane to lay over it. What is copied of it goes
    // to the clipboard through DMS; the toast never shows it
    Ocr {
        id: ocr

        tools: tools
        store: store
        shelf: store.items
        clips: feed.rows
        on: root.settings.liveText
        langs: root.ocrLangs
        engine: root.settings.webSearch
        onCopied: text => feed.put(text, () => ToastService.showInfo(I18n.trFor("shelf", "Text copied")))
        // A link or an address read in a picture, clicked there: in its app, as a dropped link
        onOpened: url => {
            root.close();
            files.open(url);
        }
        // The selection searched on the web: the engine's page, in the browser
        onSearched: url => {
            root.close();
            files.open(url);
        }
        // A date read in a picture: its event as a calendar file of the private cache (0600),
        // handed to the calendar app, and deleted a minute later, once that app has read it.
        // cache.sh, not FileView: the file must be 0600 and never replace one, which FileView cannot promise
        onFiled: text => {
            const name = "event-" + Date.now() + ".ics", file = store.cacheRoot + "/" + name;
            if (text === "")
                return;
            tools.spawn(["install", "-d", "-m", "700", "--", store.cacheRoot], {
                "exit": code => code === 0 && tools.spawn(["sh", store.cacheScript, store.cacheRoot, name], {
                        "input": text,
                        "exit": wrote => {
                            if (wrote !== 0)
                                return;
                            root.close();
                            files.open("file://" + encodeURI(file));
                            eventGone.files = eventGone.files.concat([file]);
                            eventGone.restart();
                        }
                    })
            });
        }
    }

    Timer {
        id: eventGone

        property var files: []

        interval: 60000
        // By its id: a bare `files` is the daemon's Files (run/Files.qml), which the id hides
        onTriggered: {
            const gone = eventGone.files;
            eventGone.files = [];
            gone.forEach(file => store.erase(file));
        }
    }

    // A text in another language, in the user's own: asked by the pane's card, the row menu's
    // Translate and the Live Text selection (run/Translate.qml says how). A secret Shelf holds
    // or would hold is refused there before anything else, whatever the Secrets switches say
    Translate {
        id: translator

        tools: tools
        on: root.settings.translate
        my: TranslateRules.my(root.settings, Qt.locale().name)
        never: root.settings.neverTranslate
        isSecret: text => Detect.secret(text) !== null || secrets.heldAs(text) !== null
    }

    // Music played from a sound's preview: mpv, kept here so it plays on when the face closes
    Player {
        id: player

        tools: tools
        store: store
        startVolume: root.settings.musicVolume
    }

    Lyrics {
        id: lyrics

        tools: tools
        store: store
        online: root.settings.onlineLyrics
        mock: root.mock
    }

    // The Shelf tab's file keys: open, copy as a file, rename, and the folder and archive listings
    Files {
        id: files

        service: root.dms
        onFailed: reason => ToastService.showError(reason)
        onWrote: path => arrivals.mine(path)
    }

    // The places of the Shelf tab (ui/Places.qml), browsed in the face: folders of this
    // computer, the cloud drive, a USB drive, a phone
    readonly property alias places: places

    // The rclone rcd the drive's lists and changes go through, started by the first of them
    readonly property alias rcd: rcServer

    Rclone {
        id: rcServer

        tools: tools
    }

    PlaceStore {
        id: places

        daemon: root
        // Only with the real programs: a test's runner plays plain rclone
        rcd: places.runner === null ? root.rcd : null
        onFailed: reason => ToastService.showError(reason)
        onSaid: words => ToastService.showInfo(words)
        onPlugged: drive => root.plugged(drive)
        // rclone asks its own questions (the password, the second factor) in a terminal
        onMend: Quickshell.execDetached(Drive.reconnect(SessionData.resolveTerminal(), places.remote))
    }

    // "Put new screenshots on the shelf": each picture written there since lands as a drop of it would
    readonly property alias shotWatch: shotWatch

    ShotWatch {
        id: shotWatch

        enabled: !root.mock && root.settings.autoShots
        dir: places.shotsDir
        // The row is the sign: never a chip of the same picture too (store/ArrivalWatch.qml);
        // the Island's card says it is on the shelf
        onLanded: paths => {
            paths.forEach(path => {
                arrivals.mine(path);
                arrivals.drop(path);
            });
            root.accept({ "urls": paths });
            root.newSay({
                "path": paths[paths.length - 1],
                "name": NewRules.nameOf(paths[paths.length - 1]),
                "size": 0,
                "shelved": true
            }, paths.length);
        }
    }

    // "New files": what the user just made (a recording, a screenshot, a download) is offered
    // above the shelf (ui/Arrivals.qml), never added by itself; what is on the shelf already is not
    readonly property alias arrivals: arrivals

    ArrivalWatch {
        id: arrivals

        enabled: !root.mock && root.settings.newFiles
        settings: root.settings
        run: store.run
        known: path => store.idOfPath(path) !== ""
        onLanded: paths => root.showNew(paths)
        // The file the card shows is no offer any more (kept, dismissed, part of a burst): it goes
        onListChanged: {
            // (not while its file goes to the Trash or gets a new name: the card says that itself)
            if (root.newCard && !root.newCard.shelved && !root.newCard.trashed && !root.newCard.moving && !list.some(e => e.path === root.newCard.path))
                root.hideUsb();
        }
    }

    // Files just offered: the Island opens a little on the newest (ui/NewCard.qml), as it does
    // for a drive plugged, without the keyboard. One card: files that land while it shows are
    // counted on it. Never over a drive's card, a drag, or an Island open on something (the
    // shelf itself, a notification of DMS's own screenshot tool), nor in Do Not Disturb; the line
    // above the shelf has them all anyway.
    function showNew(paths) {
        const file = arrivals.list.find(e => e.path === paths[paths.length - 1]);
        return !!file && newSay(file, paths.length);
    }
    // file: { path, name, size, shelved (on the shelf already) }, the newest of `count`
    function newSay(file, count) {
        if (settings.newNotify === false || usbCard || dragging || grabbed !== null || SessionData.doNotDisturb === true)
            return false;
        // Never beside the shelf open on another screen (its row or chip says it already), nor
        // over a notification or an OSD an Island shows (a screenshot's "saved", a download's
        // "complete"), which the card would replace for good
        if (takesSideButtons || taken.some(t => t.controller.transientActive === true))
            return false;
        // Its name is being typed, its menu is open, or it says its file went to the Trash:
        // the card stays that file's, or the name typed, the entry picked or Undo would land
        // on another. The new ones are only counted on it; the line above the shelf has them.
        if (newCard && (newHeld || newCard.trashed || newCard.moving)) {
            newCard = Object.assign({}, newCard, {
                "more": newCard.more + count
            });
            return true;
        }
        const more = (newCard ? newCard.more + 1 : 0) + count - 1;
        const shown = lend(newFace, false, () => newCard = Object.assign({
                "more": more
            }, file));
        // Each file gets its rest
        if (shown && usbRester.running)
            usbRester.restart();
        return shown;
    }
    // The card's buttons, one connected group (ui/ActionGroup.qml): the kind's own with their
    // words, then the bin, red, and the three dots, both an icon alone. The words are short
    // ones, so that three of them are equal parts of the card in any language; the whole
    // phrase is the button's tooltip (the line above "Remove" says "On the shelf" already)
    function newChoices(name, shelved) {
        const words = {
            "trash": ["delete", I18n.trFor("shelf", "Move to Trash")],
            "more": ["more_horiz", I18n.trFor("shelf", "More actions")],
            "remove": ["playlist_remove", I18n.trFor("shelf", "Remove"), I18n.trFor("shelf", "Remove from shelf")],
            "keep": ["shelves", I18n.trFor("shelf", "Keep on shelf")],
            "open": ["open_in_new", I18n.trFor("shelf", "Open")],
            "copy": ["content_copy", I18n.trFor("shelf", "Copy")],
            "reveal": ["folder_open", I18n.trFor("shelf", "Folder"), I18n.trFor("shelf", "Show in folder")]
        };
        return NewRules.cardChoices(name, shelved).map(id => ({
                    "id": id,
                    "icon": words[id][0],
                    "words": words[id][1],
                    "hint": words[id][2] ?? "",
                    "compact": id === "trash" || id === "more",
                    "tone": id === "trash" ? "danger" : ""
                }));
    }
    // A click on the card. Kept or dismissed, the file is no offer any more; opened, copied or
    // shown, it stays one in the line above the shelf. The bin and Undo keep the card open.
    function newAct(id, path) {
        if (id === "trash")
            return newTrash(path);
        if (id === "undo")
            return newUndo();
        if (id === "keep")
            return keepNew(path);
        if (id === "dismiss")
            arrivals.drop(path);
        hideUsb();
        // As Delete on its row: Ctrl+Z on the shelf brings it back
        const at = id === "remove" ? store.indexOf(store.idOfPath(path)) : -1;
        if (at >= 0)
            remove(store.items, at);
        if (id === "open")
            files.open(Outgoing.uri(path));
        else if (id === "copy")
            files.copyFile(path, () => ToastService.showInfo(I18n.trFor("shelf", "Copied")));
        else if (id === "reveal")
            reveal(path);
    }

    // The card's bin: the file goes to the Trash at once, never for good (gio trash, as the row
    // menu's), and the card says so with Undo for as long as Ctrl+Z would bring it back. Its
    // rows leave the shelf with it. A file the Trash refuses stays, and the card as it was.
    function newTrash(path) {
        const mark = how => {
            if (newCard?.path === path)
                newCard = Object.assign({}, newCard, {
                    "trashed": how
                });
        };
        // (once: a second click while it goes would find no file and say the first one failed)
        if (newCard?.path === path && newCard.trashed)
            return;
        mark("going");
        trash([path], () => {
            arrivals.drop(path);
            mark("done");
        }, () => mark(""));
    }
    // Its Undo: the file comes back where it was, its rows too, offered again (restore), and
    // the card is as it was
    function newUndo() {
        const card = newCard;
        if (!card || card.trashed !== "done" || newState !== "trashed")
            return;
        newCard = Object.assign({}, card, {
            "trashed": "back"
        });
        restore(back => {
            if (newCard?.path !== card.path)
                return;
            // The Trash did not give it back (said by restore): nothing to offer
            if (!back.includes(card.path))
                return hideUsb();
            newCard = Object.assign({}, newCard, {
                "trashed": ""
            });
            if (usbRester.running)
                usbRester.restart();
        });
    }
    // The name typed on the card: the file is renamed in its folder, never over another
    // (run/Files.qml rename). Its offer and its row on the shelf follow, and the card with them.
    // done(trouble): "" once renamed or with nothing to do, else why not, in words
    function newRename(path, name, done) {
        const mark = fields => {
            if (newCard?.path === path)
                newCard = Object.assign({}, newCard, fields);
        };
        mark({
            "moving": true
        });
        // The watcher can see the new name before the rename has answered: it is the card's
        // own file, never said as one more
        const to = FileRules.renameTarget(path, name);
        if (to.ok)
            arrivals.expect(to.path, true);
        files.rename(path, name, r => {
            if (!r.ok && to.ok)
                arrivals.expect(to.path, false);
            if (r.ok) {
                // A copy the shelf took of it keeps its own path
                const at = store.indexOf(store.idOfPath(path));
                if (at >= 0 && store.items.get(at).path === path)
                    moved(store.items, at, r.path);
                arrivals.renamed(path, r.path, newCard?.path === path ? newCard.size : 0, newCard?.shelved === true);
            }
            mark({
                "moving": false,
                "path": r.path,
                "name": r.path.slice(r.path.lastIndexOf("/") + 1)
            });
            done(r.ok ? "" : r.error);
        });
    }
    // An entry of the card's menu (core/Menu.js cardEntries; Rename is the card's own). The
    // kind's actions run on shelf rows: the file is kept first, and its action starts once its
    // row landed, as a file dropped on a tile does.
    function newDo(path, entry) {
        if (["open", "copy", "reveal"].includes(entry.id))
            return newAct(entry.id, path);
        if (entry.id === "send")
            return sendFile(path, entry.device);
        if (entry.id === "install")
            return tools.install(entry.pkg);
        if (entry.id !== "act")
            return;
        // "Install rclone", "Set up in a terminal": nothing of the file is needed
        if (cloudFixes.includes(entry.choice))
            return toCloud(-1, entry.choice, false);
        const ids = keepNew(path);
        hideUsb();
        if (ids.length === 0)
            return;
        waiting = waiting.concat([{
                ids,
                "action": entry.action,
                "choice": entry.choice,
                "fromTile": false
            }]);
        landed();
        ToastService.showInfo(I18n.trFor("shelf", "On the shelf: %1").arg(I18n.trFor("shelf", entry.action.label)));
    }

    // A new file's chip, clicked: on the shelf as a drop of it would land
    function keepNew(path) {
        arrivals.drop(path);
        return accept({
            "urls": [path]
        });
    }
    // Its press and its drag, as a row's (prepare, grab): the file leaves for another app without
    // ever being a row. The model is an empty one: nothing on the shelf follows the drop.
    function prepareNew(path) {
        prepareFiles([path]);
    }
    // picture: what the drag carries under the pointer (the card's badge), none for a chip
    function grabNew(path, picture) {
        grabFiles([path], picture);
    }
    // Files that are no shelf row leave the same way, one or several in one drag: a place's
    // ticked rows, a column's entry. Known to the portal by their uri, or their paths' list
    function prepareFiles(paths) {
        hand(paths.length === 1 ? Outgoing.uri(paths[0]) : paths.join("\n"), paths);
    }
    function grabFiles(paths, picture) {
        const key = paths.length === 1 ? Outgoing.uri(paths[0]) : paths.join("\n");
        grabbed = {
            "model": {
                "count": 0,
                "get": () => undefined
            },
            "id": ""
        };
        carrier.Drag.mimeData = Outgoing.mime(paths.map(p => Outgoing.uri(p)), key === portalFor ? portalKey : "");
        carrier.Drag.imageSource = picture ?? "";
        carrier.Drag.hotSpot = carrier.spot;
        lift.restart();
    }

    function item(fields) {
        return Object.assign({
            "id": ++serial,
            "kind": "text",
            "title": "",
            "sub": "",
            "plain": "",
            "tint": "",
            "src": "",
            "url": "",
            "hue": "",
            "label": "",
            "ttl": 0,
            "left": 0,
            "op": "",
            "progress": 0,
            "next": "",
            "nextOk": true,
            "done": "",
            "ok": true,
            "why": "",
            "revealed": false,
            "missing": false,
            "lang": "",
            "from": ""
        }, fields);
    }

    // A made-up clipboard row's status line, worded as Row.status() words a real one: "Link · 5 min ago"
    function mockLine(kind, min) {
        const when = Actions.ago(Date.now() - min * 60000, Date.now());
        return I18n.trFor("shelf", Actions.named[kind]) + " · " + (when[1] > 0 ? I18n.trFor("shelf", when[0]).arg(when[1]) : I18n.trFor("shelf", when[0]));
    }

    // Made-up rows in their own models, shown instead of the real ones while mock is on
    function seed() {
        unseed();
        const shelf = [["image", "capture-island.png"], ["pdf", "devis-2026.pdf"], ["iso", "Fedora-Workstation-45.iso"], ["doc", "rapport.docx"], ["archive", "sources.zip"], ["video", "demo.mp4"]].map(f => ({
                    "kind": f[0],
                    "title": f[1],
                    "sub": Actions.fileLine(f[0], f[1], Actions.sizes[f[0]])
                }));
        // The one real file of the mockup: the wallpaper, to show a true picture and drag a true file out
        if (Theme.wallpaperPath)
            Object.assign(shelf[0], {
                "src": Outgoing.uri(Theme.wallpaperPath),
                "url": Outgoing.uri(Theme.wallpaperPath)
            });
        const clip = [{
            "kind": "otp",
            "plain": "482916",
            "sub": I18n.trFor("shelf", "2FA code"),
            "ttl": 60,
            "left": 60
        }, {
            "kind": "secret",
            "plain": "ghp_a1b2c3d4e5f6g7h83f",
            "sub": I18n.trFor("shelf", "GitHub token"),
            "from": "Proton Pass",
            "ttl": 300,
            "left": 252
        }, {
            "kind": "command",
            "title": "git push --force-with-lease origin main",
            "sub": mockLine("command", 2)
        }, {
            "kind": "link",
            "title": "github.com/duxlabs-dev/dux-shell",
            "sub": mockLine("link", 5)
        }, {
            "kind": "color",
            // A copied colour value the demo row shows: the theme's orange, written as hex
            "title": String(Theme.accents?.orange?.container ?? Theme.primary),
            "sub": mockLine("color", 12),
            "tint": String(Theme.accents?.orange?.container ?? Theme.primary)
        }, {
            "kind": "json",
            "title": "{\"id\": 42, \"name\": \"shelf\", \"tags\": [\"dms\"]}",
            "sub": mockLine("json", 25)
        }, {
            "kind": "text",
            "title": "Rendez-vous jeudi 14 h devant la gare",
            "sub": mockLine("text", 60)
        }, {
            // Two texts in other languages, tagged as core/Lang.js would: the chip and the card
            "kind": "text",
            "title": "Please restart the service before you apply the update, otherwise the changes will not take effect.",
            "sub": mockLine("text", 90),
            "lang": "en"
        }, {
            "kind": "text",
            "title": "Bitte starten Sie den Dienst neu, bevor Sie das Update anwenden.",
            "sub": mockLine("text", 120),
            "lang": "de"
        }];
        shelf.forEach(f => mockShelf.append(item(f)));
        clip.forEach(f => mockClips.append(item(f)));
        // Made-up accounts, listed already: the Cloud tile never runs rclone in a preview
        cloud.remotes = ["Proton Drive", "Google Drive", "Dropbox"];
        cloud.links = {
            "Google Drive": true
        };
        cloud.loaded = true;
        working = true; // the made-up secrets count down
        ticking = true;
    }

    function unseed() {
        acted = null; // it may be a row that leaves
        mockShelf.clear();
        mockClips.clear();
        cloud.remotes = [];
        cloud.links = {};
        cloud.loaded = false;
    }

    // Index of the row with that id, -1 once it left
    function indexOf(model, id) {
        for (let i = 0; i < model.count; i++)
            if (model.get(i).id === id)
                return i;
        return -1;
    }

    // A held secret's row on the clipboard tab: negative ids, never a history entry's
    function held(model, row) {
        return model === feed.rows && row.id < 0;
    }
    function heldId(rowId) {
        return "s" + (-1 - rowId);
    }
    function rowIdOf(secretId) {
        return -1 - Number(secretId.slice(1));
    }

    // The held secrets sit above the history (feed.top rows), masked, each with its countdown.
    // A search keeps only those whose text holds its words, as it does for the history
    function mirror() {
        const rows = feed.rows;
        for (let i = feed.top - 1; i >= 0; i--) {
            const sid = heldId(rows.get(i).id);
            if (secrets.indexOf(sid) < 0 || !secrets.matches(sid, feed.query) || undo?.ids.includes(rows.get(i).id)) {
                feed.top--;
                rows.remove(i);
            }
        }
        for (let i = 0; i < secrets.items.count; i++) {
            const s = secrets.items.get(i);
            const id = rowIdOf(s.id);
            if (feed.indexOf(id) >= 0 || !secrets.matches(s.id, feed.query) || undo?.ids.includes(id))
                continue;
            // Newest first: a newer secret has a lower id
            let at = 0;
            while (at < feed.top && rows.get(at).id < id)
                at++;
            const ttl = s.type === "otp" ? secrets.otpSeconds : secrets.otherSeconds;
            rows.insert(at, Object.assign(Feed.row({
                "id": id,
                "preview": s.masked,
                "size": 0,
                "timestamp": s.added
            }), {
                "kind": s.type === "otp" ? "otp" : "secret",
                "title": s.masked,
                "plain": s.masked,
                "sub": s.label,
                "from": s.from,
                // A masked secret has no language: never a chip, never a translation
                "lang": "",
                ttl,
                "left": Math.max(0, (s.deadline - Date.now()) / 1000)
            }));
            feed.top++;
        }
    }

    // A held row shows its plain text only while its eye is held down (revealed), the mask otherwise
    function unveil() {
        for (let i = 0; i < feed.top; i++) {
            const row = feed.rows.get(i);
            const want = row.revealed ? secrets.plainOf(heldId(row.id)) : row.title;
            if (row.plain !== want)
                feed.rows.setProperty(i, "plain", want);
        }
    }

    // The newest history entry's text, for a checksum to compare with; "" when it is a picture
    function clipText() {
        let newest = null;
        for (let i = feed.top; i < feed.rows.count; i++)
            if (!newest || feed.rows.get(i).time > newest.time)
                newest = feed.rows.get(i);
        return newest && newest.kind !== "image" ? newest.plain : "";
    }

    function run(model, index, action, choice, fromTile) {
        const row = model.get(index);
        if (gone(model, index))
            return;
        if (action.key === "copyto")
            return copyTo(model, index, Menu.folders(settings.favourites).find(f => f.name === choice)?.path ?? "");
        if (action.key)
            return use(model, index, action, choice);
        if (action.icon === "visibility")
            return; // held, not clicked: the face reveals while the button is down
        if (action.icon === "lock_open" && held(model, row))
            return secrets.notSensitive(heldId(row.id));
        if (model === feed.rows && action.copied)
            return fromCopied(index, action, choice);
        // A missing tool: the action installs its package instead (pkexec asks), one install at a
        // time. A made-up row only shows it greyed: nothing is installed from a preview.
        const need = lacking(model, row.kind, action, choice);
        if (need)
            return model === store.items && tools.install(need.pkg);
        if (model === store.items && action.icon === "cloud_upload")
            return toCloud(index, choice, fromTile);
        // Never straight to a job: the pane lists the drives first, then a confirmation (flashAsk)
        if (action.icon === "usb")
            return model === store.items ? flashPick(index) : ToastService.showInfo(I18n.trFor("shelf", "Not available yet"));
        if (model === store.items)
            return work(index, action, choice, fromTile);
        if (action.icon === "lock_open") {
            model.set(index, {
                "kind": "text",
                "title": row.plain,
                "sub": I18n.trFor("shelf", "Text · marked not sensitive"),
                "ttl": 0
            });
            return;
        }
        if (action.run === "") {
            ToastService.showInfo(I18n.trFor("shelf", action.done));
            return;
        }
        model.set(index, {
            "op": choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.run),
            "progress": 0,
            "next": I18n.trFor("shelf", action.done),
            "nextOk": action.ok,
            "done": ""
        });
        working = true;
        ticking = true;
        if (!fromTile)
            return;
        show(model, row.id, action.icon, choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.run));
    }

    // A copied picture's Convert or Shrink: its bytes go to a private copy on the shelf (0600 in the
    // cache), the action runs on that copy once it landed, then the copy leaves (temps) and only
    // the result stays. A missing tool installs first, as on the shelf.
    function fromCopied(index, action, choice) {
        const need = lacking(shelfItems, "image", action, choice);
        if (need)
            return tools.install(need.pkg);
        const src = String(feed.rows.get(index).src ?? "");
        const id = store.addData(OcrRules.payload(src), src.slice(5, Math.max(5, src.indexOf(";"))));
        if (id === "")
            return ToastService.showError(I18n.trFor("shelf", "The picture could not be read"));
        waiting = waiting.concat([{
                "ids": [id],
                action,
                choice,
                "fromTile": false,
                "temp": true
            }]);
    }

    // What an action lacks on a shelf row (Catalogue.lacks): { tools, pkg, can }, can false when the
    // package manager cannot install it; null when nothing is missing, before the first probe
    // answers, off the shelf, or for the Cloud tile's own fixes
    function lacking(model, kind, action, choice) {
        if (model !== shelfItems || tools.present === null || cloudFixes.includes(choice))
            return null;
        const need = Catalogue.lacks(kind, action, choice ?? "", tool => tools.has(tool));
        return need && Object.assign(need, {
            "can": tools.can(need.pkg)
        });
    }

    // The tile an action started from shows it running
    function show(model, id, icon, label) {
        settle.stop();
        actedProgress = 0;
        actedDone = "";
        acted = {
            "model": model,
            "id": id,
            "icon": icon,
            "label": label
        };
    }

    // The choice a quick drop on a tile applies to this kind: the one last used, else the setting's
    // first one, else the tile's first; "" for an action without choices
    function chosen(kind, action) {
        const found = Catalogue.find(kind, action);
        return Catalogue.pick(found?.choices ?? [], "", jobs.lastChoice(kind, found?.id), Keys.firstChoice(root.settings, kind, found?.id))?.label ?? action.choices[0] ?? "";
    }

    // A shelf item's action, for real: the face's action (Actions.js), or a menu-only one of the row
    // menu, is the Catalogue's of the same icon and label; the choice named, else the one last used, else the first
    function work(index, action, choice, fromTile) {
        const row = store.items.get(index);
        const found = Catalogue.find(row.kind, action);
        const choices = found?.choices ?? [];
        const picked = Catalogue.pick(choices, choice, jobs.lastChoice(row.kind, found?.id), Keys.firstChoice(root.settings, row.kind, found?.id)) ?? choices[0];
        if (!picked)
            return ToastService.showInfo(I18n.trFor("shelf", "Not available yet"));
        const label = choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.run || action.label);
        // -1: a tool with no progress reader tells none (as Jobs keeps it)
        const progress = picked.parser ? 0 : -1;
        if (fromTile) {
            show(store.items, row.id, action.icon, label);
            actedProgress = progress;
        }
        startJob(row.id, label, progress, picked, row.path, {
            "kind": row.kind,
            "action": found.id,
            label,
            "title": found.label,
            "against": inBatch(row.id) ? batch.against : clipText(),
            "quality": settings.quality,
            "langs": ocr.latin
        });
        if (typeof pluginService?.savePluginState === "function")
            pluginService.savePluginState(pluginId, "lastChoices", jobs.remembered());
    }

    // A job on a shelf row (work, flashJob, a stack's ZIP or merge): the row shows it running, the
    // tick follows it, the card reads its record. A job can end before start() returns (its tool
    // is missing): it is read back and finished here.
    function startJob(id, label, progress, choice, input, opts) {
        store.items.set(store.indexOf(id), {
            "op": label,
            progress,
            "done": ""
        });
        working = true;
        const job = jobs.start(choice, input, opts);
        const j = jobs.items.get(jobs.indexOf(job));
        jobOf = Object.assign({}, jobOf, {
            [id]: {
                job
            }
        });
        details = Details.put(details, [id], jobs.records[job]);
        if (j.done)
            finish(job, j.ok, j.out, j.error);
    }

    // A shelf file to the cloud: choice is a label of clouds.choices, "" for the first account.
    // A fix's label does that fix; with the accounts not listed yet, the send waits for them.
    function toCloud(index, choice, fromTile) {
        if (choice === cloudInstall)
            return tools.install(Catalogue.pkgs.rclone);
        if (choice === I18n.trFor("shelf", "Set up in a terminal"))
            return Quickshell.execDetached(cloud.setup(SessionData.resolveTerminal()));
        const id = store.items.get(index).id;
        if (store.items.get(index).op !== "")
            return; // one thing at a time on a row
        if (choice === "" && !cloud.loaded && !cloud.loading)
            cloud.load();
        if (choice !== "" || !cloud.loading)
            return cloudTo(id, cloud.choices.find(c => choice === "" || c.label === choice), fromTile);
        cloudNext = cloudNext.concat([{
                id,
                fromTile
            }]);
        cloudOf = Object.assign({}, cloudOf, {
            [id]: {
                "id": ""
            }
        });
        cloudGo(id, I18n.trFor("shelf", "Looking for your accounts…"));
        if (fromTile)
            show(store.items, id, "cloud_upload", I18n.trFor("shelf", "Looking for your accounts…"));
    }

    // No choice: the row and a toast say why (cloud.error), and the pane offers its fix
    function cloudTo(id, choice, fromTile) {
        const at = store.indexOf(id);
        if (at < 0)
            return;
        const row = store.items.get(at);
        if (fromTile)
            show(store.items, id, "cloud_upload", choice?.label ?? I18n.trFor("shelf", "Cloud"));
        if (!choice) {
            const why = cloud.error || I18n.trFor("shelf", "Not available yet");
            cloudOf = Object.assign({}, cloudOf, {
                [id]: {
                    "id": ""
                }
            });
            ToastService.showError(why);
            return cloudSaid(id, why, false, false);
        }
        cloudOf = Object.assign({}, cloudOf, {
            [id]: {
                "id": cloud.send(row.path, choice, row.title, undefined, row.kind === "folder")
            }
        });
        cloudGo(id, choice.label);
    }

    // The row shows the send running; the tick follows its progress
    function cloudGo(id, label) {
        store.items.set(store.indexOf(id), {
            "op": label,
            "progress": 0,
            "done": "",
            "why": ""
        });
        working = true;
    }

    // A send ended: its row says how. One that worked, or whose row left, is forgotten; one that
    // failed stays, to be tried again or dismissed from the pane.
    function sent(sendId, ok, error) {
        const id = Object.keys(cloudOf).find(k => cloudOf[k].id === sendId);
        const c = cloud.items.get(cloud.indexOf(sendId));
        if (id === undefined || !c)
            return;
        const said = !ok ? error : (c.already ? (c.share ? I18n.trFor("shelf", "Already on %1, link copied") : I18n.trFor("shelf", "Already on %1")) : (c.share ? I18n.trFor("shelf", "Sent to %1, link copied") : I18n.trFor("shelf", "Sent to %1"))).arg(c.remote);
        // Up, even when its link failed: the row keeps the account
        if (c.sent)
            store.setCloud(id, c.remote);
        const carry = cloudOf[id].carry;
        const up = {
            "remote": c.remote,
            "name": c.name,
            "already": c.already,
            "folder": c.folder,
            "made": c.made
        };
        // rclone's own words, under the row's sentence (ui/Row.qml's tooltip)
        if (store.indexOf(id) >= 0)
            store.items.set(store.indexOf(id), {
                "why": ok ? "" : c.why
            });
        if (ok || store.indexOf(id) < 0)
            cloudForget(id);
        if (carry && ok)
            return arrived(id, carry, up);
        if (carry)
            unmark([id]);
        // A link copied says so in its own toast (Cloud.onLinked); a batch's sends, in the batch's
        const toast = !(ok && c.share) && !inBatch(id) && sharing[id] === undefined;
        cloudSaid(id, said, ok, toast);
        if (ok)
            pass(id, toast ? said : "");
    }

    // The pane's Dismiss of a failed send: a row that was only passing through leaves with it
    function cloudDismiss(id) {
        cloudForget(id);
        pass(id, "");
    }

    // A row of passing leaves the shelf, saying (said) in a toast even with a face open, since the
    // row is gone; a pinned one stays, as a row of the shelf. One that is up and seen by a face
    // first says so on its row for passBeat ms (ui/Row.qml), still of passing meanwhile.
    function pass(id, said) {
        if (!passing.includes(id) || leaving.some(l => l.id === id))
            return;
        const at = store.indexOf(id);
        if (faces.length > 0 && at >= 0 && store.items.get(at).ok && store.items.get(at).done !== "" && !store.items.get(at).pinned) {
            leaving = leaving.concat([{
                    id,
                    said,
                    "at": Date.now()
                }]);
            if (!passOut.running) {
                passOut.interval = passBeat;
                passOut.start();
            }
            return;
        }
        passAway(id, said);
    }

    // The rows whose moment is over leave; the timer comes back for the next one
    function passOff() {
        const now = Date.now();
        const due = leaving.filter(l => l.at + passBeat <= now);
        leaving = leaving.filter(l => !due.includes(l));
        due.forEach(l => passAway(l.id, l.said));
        if (leaving.length === 0)
            return;
        passOut.interval = Math.max(1, leaving[0].at + passBeat - now);
        passOut.start();
    }

    function passAway(id, said) {
        passing = passing.filter(p => p !== id);
        const at = store.indexOf(id);
        if (at < 0 || store.items.get(at).pinned)
            return;
        const name = store.items.get(at).name;
        store.remove(id);
        if (said !== "" && faces.length > 0)
            ToastService.showInfo(I18n.trFor("shelf", "%1: %2").arg(name).arg(said));
    }

    function cloudSaid(id, said, ok, toast) {
        ended(store.items, store.indexOf(id), id, said, ok, toast);
        if (sharing[id] !== undefined)
            shared(id, ok);
        else
            batchEnd(id, ok);
    }

    function cloudCancel(id) {
        return cloud.cancel(cloudOf[id]?.id ?? "");
    }

    function cloudRetry(id) {
        const c = cloud.items.get(cloud.indexOf(cloudOf[id]?.id ?? ""));
        if (c && cloud.retry(c.id))
            cloudGo(id, I18n.trFor("shelf", CloudRules.labels[c.share ? "share" : "send"]).arg(c.remote));
    }

    // The send is let go (a running one is not: cancel it first); the row's word goes with it
    function cloudForget(id) {
        cloud.forget(cloudOf[id]?.id ?? "");
        const rest = Object.assign({}, cloudOf);
        delete rest[id];
        cloudOf = rest;
        const at = store.indexOf(id);
        if (at >= 0 && store.items.get(at).op === "")
            store.items.setProperty(at, "done", "");
    }

    // An action on a row ended (at: its index in model, -1 when it has none or left): the row and
    // the tile it started from say how, and so does a toast when no face is open and toast asks
    // for one, with the item's name, never its content.
    // shortcut: DMS's toast takes no click action, so it cannot open the panel on the item
    function ended(model, at, id, said, ok, toast) {
        const name = at >= 0 ? model.get(at).name ?? "" : "";
        if (at >= 0)
            model.set(at, {
                "op": "",
                "progress": 0,
                "done": said,
                ok
            });
        if (acted && acted.model === model && acted.id === id) {
            actedProgress = 1;
            actedDone = said;
            actedOk = ok;
            settle.restart();
        }
        if (!toast || faces.length > 0)
            return;
        const text = name !== "" ? I18n.trFor("shelf", "%1: %2").arg(name).arg(said) : said;
        ok ? ToastService.showInfo(text) : ToastService.showError(text);
    }

    // A job ended: its result file goes on the shelf, a printed result to the clipboard (a checksum
    // is compared with the copied hash first). The row and the card say the outcome (Details.said),
    // a toast too when no face is open.
    function finish(job, ok, out, error) {
        const id = Object.keys(jobOf).find(k => jobOf[k].job === job);
        const j = jobs.items.get(jobs.indexOf(job));
        if (id === undefined || !j)
            return;
        const rest = Object.assign({}, jobOf);
        delete rest[id];
        jobOf = rest;
        const rec = jobs.records[job];
        const line = Details.said(rec);
        const said = !ok ? error : line.length > 1 ? I18n.trFor("shelf", line[0]).arg(line[1]) : I18n.trFor("shelf", line[0]);
        const good = ok && j.verdict !== "different";
        // "Where results go": next to the original when it is the user's own file (not a
        // private copy of Shelf's, not a folder of pages), never over another file
        const src = String(rec.input ?? "");
        const home = src.startsWith("/") && !src.startsWith(store.cacheRoot + "/") ? src.slice(0, src.lastIndexOf("/")) : "";
        // The result's row finds the same record as its original's
        const batched = inBatch(id);
        // Ready to share: its result is sent with the Cloud default once on the shelf, and a batch
        // waits for that send (sharing)
        const send = ok && Catalogue.menu(rec.kind).find(a => a.id === rec.action)?.choices.find(c => c.id === rec.choiceId)?.send === true;
        const arrive = path => {
            const made = store.addFile(path);
            details = Details.put(details, [made], rec);
            jobs.measure(rec, src, path);
            if (!send)
                return;
            if (made === "")
                return batchEnd(id, false);
            if (batched)
                sharing = Object.assign({}, sharing, {
                    [made]: id
                });
            waiting = waiting.concat([{
                    "ids": [made],
                    "send": true
                }]);
        };
        if (ok && out !== "" && settings.results === "beside" && home !== "" && out !== jobs.cache + "/jobs/" + job)
            files.place(out, home, src, arrive);
        else if (ok && out !== "")
            arrive(out);
        else if (ok) {
            // A batch never writes the clipboard: eight hashes would leave only the last
            if (j.text !== "" && Details.copies(rec) && !batched)
                feed.put(j.text);
            jobs.measure(rec, src, "");
        }
        jobs.forget(job);
        details = Details.put(details, [id], rec);
        // A copied picture's copy says it below, without its private name
        ended(store.items, store.indexOf(id), id, said, good, !batched && !temps.includes(id));
        // A copied picture's private copy leaves: only the result stays
        if (temps.includes(id)) {
            temps = temps.filter(t => t !== id);
            store.remove(id);
            good ? ToastService.showInfo(I18n.trFor("shelf", "Result on the shelf")) : ToastService.showError(said);
        }
        if (!send)
            batchEnd(id, good);
    }

    // An entry of the "Apply to all…" menu: its action over every ticked file, or the install a
    // greyed one needs
    function batchPick(entry) {
        if (entry.id === "install")
            return tools.install(entry.pkg);
        if (entry.id !== "act" || batchable.length === 0)
            return;
        const ids = batchable.map(r => r.id);
        ticks = [];
        batchStart(ids, entry.action, entry.choice, false);
    }

    function inBatch(id) {
        return batch !== null && Batch.running(batch).some(f => f.id === id);
    }

    // A send a cancelled batch still owes, not started yet (a Ready to share result landing after
    // Cancel, or accounts listed after it): it never starts
    function unsent(id) {
        return batch !== null && batch.cancelled && inBatch(sharing[id] ?? id);
    }

    // A Ready to share send ended, or its result never reached the shelf: the file it came from
    // ends in its batch
    function shared(id, ok) {
        const src = sharing[id];
        if (src === undefined)
            return;
        const rest = Object.assign({}, sharing);
        delete rest[id];
        sharing = rest;
        batchEnd(src, ok);
    }

    // One action over several shelf files (a drop of several on a tile, "Apply to all…"): two run
    // at once, each result lands on the shelf, the pane's card counts them. A missing tool
    // installs first, as for one file; one batch at a time.
    function batchStart(ids, action, choice, fromTile) {
        const rows = ids.map(id => store.indexOf(id)).filter(at => at >= 0).map(at => store.items.get(at));
        if (rows.length === 0)
            return;
        // A Cloud fix (install rclone, set it up) is done once, not once per file
        if (cloudFixes.includes(choice))
            return run(store.items, store.indexOf(rows[0].id), action, choice, fromTile);
        if (batch !== null && !Batch.over(batch))
            return ToastService.showInfo(I18n.trFor("shelf", "Wait for the running action to end"));
        const need = rows.map(r => lacking(store.items, r.kind, action, choice)).find(n => n);
        if (need)
            return tools.install(need.pkg);
        const label = choice ? I18n.trFor("shelf", action.label) + " · " + choice : I18n.trFor("shelf", action.label);
        batch = Object.assign(Batch.make(rows.map(r => ({
                    "id": r.id,
                    "name": r.name
                })), 2), {
            action,
            choice,
            label,
            fromTile,
            // Read once, from the history in memory: every file of a checksum batch is compared
            // with the same copied hash, whatever is copied meanwhile
            "against": clipText(),
            "said": "",
            "ok": true,
            "started": Date.now()
        });
        if (fromTile)
            show(store.items, "batch", action.icon, label);
        batchPump();
    }

    // Starts the waiting files while fewer than two run. A file whose action does not start (its
    // row gone or busy) fails alone; the others go on.
    function batchPump() {
        while (batch !== null && Batch.next(batch).length > 0) {
            const id = Batch.next(batch)[0].id;
            batch = Batch.started(batch, id);
            const at = store.indexOf(id);
            const free = at >= 0 && store.items.get(at).op === "";
            if (free)
                run(store.items, at, batch.action, batch.choice, false);
            if (inBatch(id) && (!free || store.items.get(store.indexOf(id))?.op === ""))
                batchEnd(id, false);
        }
    }

    function batchEnd(id, ok) {
        if (!inBatch(id))
            return;
        batch = Batch.ended(batch, id, ok);
        batchPump();
        if (Batch.over(batch) && batch.said === "")
            batchSay();
    }

    // Cancel drops the waiting files and stops the running ones; done files stay on the shelf
    function batchCancel() {
        if (batch === null || Batch.over(batch))
            return;
        const c = Batch.cancel(batch);
        batch = c.batch;
        for (const id of c.stop) {
            const send = Object.keys(sharing).find(k => sharing[k] === id);
            if (jobOf[id])
                jobs.cancel(jobOf[id].job);
            else if (cloudOf[id])
                cloudCancel(id);
            else if (send !== undefined)
                cloudCancel(send);
        }
        if (Batch.over(batch))
            batchSay();
    }

    // The card goes once the batch is over
    function batchClose() {
        if (batch !== null && Batch.over(batch))
            batch = null;
    }

    // The outcome in one line: on the card, on the tile it started from, in a toast when no face
    // is open. Counts only: no file name reaches a toast.
    function batchSay() {
        const total = batch.files.length;
        const failed = Batch.failures(batch).length;
        const done = batch.files.filter(f => f.state === "done").length;
        const ok = failed === 0 && !batch.cancelled;
        const said = batch.cancelled ? I18n.trFor("shelf", "Cancelled, %1 of %2 done").arg(done).arg(total) : failed > 0 ? I18n.trFor("shelf", "%1 of %2 failed").arg(failed).arg(total) : I18n.trFor("shelf", "%1 files done").arg(total);
        batch = Object.assign({}, batch, {
            said,
            ok
        });
        ended(store.items, -1, "batch", said, ok, true);
    }

    // "Flash to USB…" (the pane's button, the row menu, a drop on the tile): the pane shows that
    // row and lists the drives in place of its preview (ui/FlashPicker.qml)
    function flashPick(index) {
        const row = store.items.get(index);
        if (jobOf[row.id])
            return;
        usb.open(row.id, row.path);
        if (tab === "shelf")
            selectAsked(index);
    }

    // A drive's "Flash…": DMS's confirmation, Cancel first, the erase in its danger style
    function flashAsk(id, drive) {
        const shown = FlashRules.size(drive.size);
        // The image as the picker found it: the write checks it is still the same
        const image = usb.found?.image ?? null;
        const large = drive.large ? "\n\n" + I18n.trFor("shelf", "This is a large drive — make sure it is the USB stick.") : "";
        confirm.showWithOptions({
            "title": I18n.trFor("shelf", "Flash to USB"),
            "message": I18n.trFor("shelf", "Erase %1 %2 (%3)? Everything on it will be lost.").arg(drive.name).arg(shown).arg(drive.path) + large,
            "confirmText": I18n.trFor("shelf", "Erase and flash"),
            "cancelText": I18n.trFor("shelf", "Cancel"),
            "danger": true,
            "onConfirm": () => flashStart(id, drive, image)
        });
    }

    // The write, once confirmed: a job of the row, as work() starts one. run/Flash.qml looks at
    // the drive and the image again before it writes anything.
    function flashStart(id, drive, image) {
        flashJob(id, usb.writer, drive, image);
        usb.close();
    }

    // The card's Verify after a write: the same drive and image, read back and compared
    function flashVerify(id) {
        const f = details[id]?.flash;
        if (f)
            flashJob(id, usb.verifier, f.chosen, f.image);
    }

    function flashJob(id, choice, drive, image) {
        const index = store.indexOf(id);
        if (index < 0 || jobOf[id] || !drive || !image)
            return;
        const label = I18n.trFor("shelf", choice.label);
        startJob(id, label, 0, choice, store.items.get(index).path, {
            "kind": "iso",
            "action": choice.id,
            label,
            "title": choice.label,
            drive,
            image
        });
    }

    // "Format…" on the plugged drive (its tile's menu, the palette, the Island's card): its sheet
    // (ui/FormatSheet.qml) opens on the drive, read again. The face and the card make room for
    // it: a sheet over the screen takes the keyboard. Only for a drive on USB.
    function formatAsk() {
        if (places.usb?.tran !== "usb")
            return;
        hideUsb();
        if (face)
            close();
        formatter.open(places.usb);
        formatSheet.open();
    }

    // The sheet's "Format…", wherever the sheet was opened from: DMS's confirmation in its danger
    // style, Cancel first, naming the drive (its volume, its make, size and device) and what
    // goes. Nothing is touched before its yes. The passphrase rides in choice to the script's
    // stdin and is let go of at once, whatever the answer; the sheet's fields keep it on a no.
    function formatConfirm(choice) {
        const d = formatter.found?.drive ?? null;
        if (!d)
            return;
        const drop = () => {
            choice.passphrase = "";
            choice.again = "";
        };
        const large = d.large ? "\n\n" + I18n.trFor("shelf", "This is a large drive — make sure it is the USB stick.") : "";
        confirm.showWithOptions({
            "title": I18n.trFor("shelf", "Format “%1”?").arg(d.label || d.name),
            "message": d.name + " · " + Parse.size(d.size) + " · " + d.path + "\n\n" + (choice.whole ? I18n.trFor("shelf", "Everything on the drive is erased, every partition of it. This cannot be undone.") : I18n.trFor("shelf", "Everything on %1 is erased. This cannot be undone.").arg(d.part)) + large,
            // "Format" alone is the code view's (tidy this JSON): the drive's sits beside
            // "Format…" in the translations, which DMS reads as its context
            "confirmText": I18n.trFor("shelf", "Format", "Format…"),
            "cancelText": I18n.trFor("shelf", "Cancel"),
            "danger": true,
            "onConfirm": () => {
                formatter.start(choice);
                drop();
            },
            "onCancel": drop
        });
    }

    // Formatted: the toast says as what, and the new volume, which the script mounted, opens in
    // the places. It was mounted read-write: a mount of the card's from before no longer counts.
    function formatted(name) {
        formatSheet.close();
        usbRo = "";
        ToastService.showInfo(I18n.trFor("shelf", "Formatted as %1").arg(name));
        places.reread(drive => {
            // The same drive, not one just plugged, whatever udev said while its partitions changed
            places.usbSeen = drive?.disk ?? "";
            if ((drive?.mount ?? "") !== "")
                openUsb();
        });
    }

    // The card's Cancel: dd stops (scripts/flash.py), the card says what that left on the stick
    function flashCancel(id) {
        if (jobOf[id])
            jobs.cancel(jobOf[id].job);
    }

    // The card's Copy: the hash goes the way every copy does, through DMS's clipboard
    // The action card's close: its record goes, as it would with the item
    function forget(id) {
        details = Details.drop(details, [id]);
    }

    function copyHash(id) {
        const hash = details[id]?.hash ?? "";
        if (hash !== "")
            feed.put(hash, () => ToastService.showInfo(I18n.trFor("shelf", "Copied")));
    }

    // The dominant colour of a dropped picture becomes its row's colour, kept with the item.
    // Gives the sampler, which goes once it has a colour or after its expiry.
    function tintFrom(id, url) {
        const eye = sampler.createObject(root, {
            "source": url
        });
        eye.colorsChanged.connect(() => {
            if (eye.colors.length === 0)
                return;
            const at = store.indexOf(id);
            if (at >= 0) {
                store.items.setProperty(at, "hue", eye.colors[0].toString());
                store.save();
            }
            eye.destroy();
        });
        return eye;
    }

    // A row reached the shelf: a picture gets its colour, a drop on a tile its action
    function landed() {
        // What was just dropped is the current row, the top one when several came, held as a
        // clicked row is: the pointer still resting where it let go must not move the pane to the
        // row under it. Only while the face shows the shelf's rows (a text dropped while a place
        // is browsed moves nothing there)
        const here = justDropped.map(id => store.indexOf(id)).filter(at => at >= 0);
        if (here.length > 0) {
            justDropped = justDropped.filter(id => store.indexOf(id) < 0);
            if (face?.items === store.items)
                selectAsked(Math.min(...here));
        }
        for (let i = 0; i < store.items.count; i++) {
            const row = store.items.get(i);
            if (row.kind === "image" && row.hue === "" && !tinting.includes(row.id)) {
                tinting.push(row.id);
                tintFrom(row.id, row.url);
            }
        }
        const ready = waiting.filter(w => w.ids.every(id => store.indexOf(id) >= 0));
        if (ready.length === 0)
            return;
        waiting = waiting.filter(w => !ready.includes(w));
        for (const w of ready) {
            // Ctrl+V's rows: on the Shelf tab the new row is the message, the list goes to it;
            // anywhere else a toast says what landed, never its content
            // Several rows on the Shelf tab are counted too: only the first one is selected
            if (w.said !== undefined) {
                const shown = tab === "shelf" && face !== null;
                if (shown)
                    selectAsked(store.indexOf(w.ids[0]));
                if (w.said !== "" && (!shown || w.ids.length > 1))
                    ToastService.showInfo(w.said);
                continue;
            }
            if (w.mapped) {
                dropDo(store.items, w.ids, w.mapped.family, w.mapped.choice);
                continue;
            }
            temps = temps.concat(w.temp ? w.ids : []);
            passing = passing.concat(w.passing ?? []);
            // Only files the action makes one result of go in a batch (Text, Mount, Flash do not):
            // else the first file runs it, as a drop of one
            const fit = w.send ? [] : w.ids.filter(id => Batch.makes(store.items.get(store.indexOf(id)).kind, w.action));
            if (w.send && unsent(w.ids[0]))
                shared(w.ids[0], false);
            else if (w.send)
                toCloud(store.indexOf(w.ids[0]), "", false);
            else if (fit.length > 1)
                batchStart(fit, w.action, w.choice, w.fromTile);
            else
                run(store.items, store.indexOf(fit[0] ?? w.ids[0]), w.action, w.choice, w.fromTile);
        }
    }

    // A row leaves the shelf by drag. The drag starts from carrier, not from the row:
    // Qt frees a drag with the item that started it, and the Island unloads its rows
    // when it closes mid-drag; the next drop or cancel then crashes the shell.
    // It starts on the next turn of the event loop (lift): the system drag runs a nested
    // loop, which may free the face, so the row's handler must have returned first.
    function grab(model, index, mime, picture) {
        const row = model.get(index);
        const words = outgoing?.model === model && outgoing.id === row.id ? outgoing.text : null;
        // A dropped text's file is private: until its words are read, it does not leave at all
        if (words === null && dropped(model, row))
            return;
        // A copied picture leaves as its bytes; with its thumbnail not read yet, not at all
        const copied = model === feed.rows && row.kind === "image";
        const shot = copied ? Outgoing.picture(row.src) : null;
        if (copied && !shot)
            return;
        const url = mime["text/uri-list"] ?? "";
        grabbed = {
            "model": model,
            "id": row.id
        };
        // The row has only the mask: a held secret leaves as its text, as a paste would
        if (held(model, row))
            carrier.Drag.mimeData = {
                "text/plain": secrets.plainOf(heldId(row.id))
            };
        // A history row's kind comes from its preview: the whole text must be a link too
        else if (words !== null)
            carrier.Drag.mimeData = Outgoing.text(words, row.kind === "link" && Detect.kind(words) === "link");
        else if (shot)
            carrier.Drag.mimeData = shot;
        else
            carrier.Drag.mimeData = url === "" ? mime : Outgoing.mime([Outgoing.uri(url)], url === portalFor ? portalKey : "");
        carrier.Drag.imageSource = picture;
        carrier.Drag.hotSpot = carrier.spot;
        lift.restart();
    }

    // "Drag all": the ticked rows leave together, their files as one list and their texts joined
    // in tick order; a text not read whole yet leaves as its preview. The Bar's hand gives its
    // centre as the spot under the pointer; a ticked row's own picture keeps the row's
    function grabStack(picture, spot) {
        const rows = picked;
        const key = rows.filter(Stack.onDisk).map(r => r.path).join("\n");
        const texts = tab === "clipboard" ? rows.filter(Stack.isText).map(r => stackTexts[r.id] ?? r.plain ?? r.title) : [];
        grabbed = {
            "model": tabItems,
            "id": null,
            "stack": rows.map(r => r.id)
        };
        carrier.Drag.mimeData = Stack.mime(rows, texts, key !== "" && key === portalFor ? portalKey : "");
        carrier.Drag.imageSource = picture;
        carrier.Drag.hotSpot = spot ?? carrier.spot;
        lift.restart();
    }

    // The drag that left the shelf ended; a brief check when another app took it (home: it came
    // back to a tile instead), and the item leaves when the shelf empties after a drop. A stack
    // another app took is done with: its ticks go, and its items too when the shelf empties.
    function release(action) {
        const from = grabbed;
        grabbed = null;
        outgoing = null;
        dragging = false;
        // Qt asks the next picture at this one's size, which a grabToImage picture refuses (a warning)
        carrier.Drag.imageSource = "";
        portalStop.restart();
        if (from?.stack && action !== Qt.IgnoreAction && !from.home) {
            ticks = [];
            if (from.model === store.items)
                from.stack.forEach(id => store.droppedOut(id));
        }
        const at = from ? indexOf(from.model, from.id) : -1;
        if (action === Qt.IgnoreAction || at < 0 || from.home || from.model.get(at).op !== "")
            return;
        if (from.model === store.items)
            store.droppedOut(from.id);
        if (indexOf(from.model, from.id) !== at)
            return;
        from.model.set(at, {
            "done": I18n.trFor("shelf", "Dropped"),
            "ok": true
        });
        flash.restart();
    }

    // The pointer rests on a row, or presses it: it may be dragged next. Its file goes to the
    // document portal now, since the drag's data is fixed when it starts and the portal takes
    // a moment. Never during a drag, whose key must stay; once per row.
    // Copied in short from quickCapture's portal_transfer.py (same author).
    function prepare(model, index) {
        const url = model.get(index)?.url ?? "";
        // A vanished file is never dragged, nor a dropped text's private file: nothing goes to the portal
        const path = model.get(index)?.missing === true || dropped(model, model.get(index) ?? {}) ? "" : Outgoing.pathOf(url);
        hand(url, path === "" ? [] : [path]);
        if (!grabbed)
            readOut(model, model.get(index));
    }

    // A history text's whole text, read the way the pane reads it, or a dropped text's or link's
    // words from its cache file (never the file itself: it is private); a row read already is kept
    function readOut(model, row) {
        if (outgoing?.model === model && outgoing.id === row?.id)
            return;
        outgoing = null;
        const shelf = row && dropped(model, row);
        if (!row || !shelf && (model !== feed.rows || held(model, row) || row.kind === "image"))
            return;
        const want = {
            "model": model,
            "id": row.id,
            "text": null
        };
        outgoing = want;
        const got = text => {
            if (outgoing === want && text)
                outgoing = Object.assign({}, want, {
                    "text": text
                });
        };
        shelf ? store.textOf(row.id, got) : feed.textOf(row.id, got);
    }

    // "Drag all" is pressed: the ticked files go to the portal as one transfer, and the ticked
    // texts are read whole, both before the drag starts
    function prepareStack() {
        const rows = picked;
        const paths = rows.filter(Stack.onDisk).map(r => r.path);
        hand(paths.join("\n"), paths);
        stackTexts = {};
        const texts = tab === "clipboard" ? rows.filter(Stack.isText) : [];
        textsOf(texts, got => {
            const map = {};
            texts.forEach((r, i) => map[r.id] = got[i]);
            stackTexts = map;
        });
    }

    // One portal transfer for these paths, known by key (a row's url, or a stack's paths)
    function hand(key, paths) {
        if (grabbed || (portal?.running && key === portalFor))
            return;
        unprepare();
        portalFor = key;
        if (paths.length === 0)
            return;
        // Built here, not declared: tests that never press a file row never build one
        const job = Qt.createQmlObject("import Quickshell.Io\nProcess { stdout: SplitParser {} }", root, "portal");
        job.stdout.read.connect(line => {
            if (portal === job)
                portalKey = line.trim();
        });
        // The key dies with its sender (60 s): the next prepare() starts a fresh job
        job.exited.connect(() => {
            if (portal === job)
                portalKey = "";
        });
        job.command = ["python3", "-I", portalPy].concat(paths);
        job.running = true;
        portal = job;
    }

    // The portal job goes: a press that ended without a drag, the face gone, or a drag read
    function unprepare() {
        portalStop.stop();
        portal?.destroy();
        portal = null;
        portalKey = "";
        portalFor = "";
    }

    function kindOfDrag(drag) {
        const url = (drag.urls ?? [])[0]?.toString() ?? "";
        if (url.startsWith("file://"))
            return Actions.kindOf(decodeURIComponent(url.slice(url.lastIndexOf("/") + 1)));
        return url !== "" ? "link" : "text";
    }

    function close() {
        fallback.shouldBeVisible ? fallback.close() : PopoutService.closeClipboardHistory();
    }

    // A drag over the Island's sheet or over the shelf's window: the same handling in both.
    // away() makes the host get out of the way of a row leaving for another app.
    function dragEnter(drag) {
        const at = grabbed ? indexOf(grabbed.model, grabbed.id) : -1;
        dragKind = at >= 0 ? grabbed.model.get(at).kind : grabbed ? "" : kindOfDrag(drag);
        if (!grabbed)
            tab = "shelf";
        dragging = true;
    }

    function dragLeave(away) {
        dragging = false;
        if (grabbed)
            away();
    }

    // The files of what is dragged, as [{ path, name }]: the grabbed row's (the ticked rows' for a
    // stack), else the dropped URLs that are files
    function dragFiles(drop) {
        const rows = grabbed ? (grabbed.stack ?? [grabbed.id]).map(id => grabbed.model.get(indexOf(grabbed.model, id))).filter(row => row) : null;
        const paths = rows ? rows.map(row => Outgoing.pathOf(row.url ?? "")) : Array.from(drop?.urls ?? [], url => Outgoing.pathOf(url.toString()));
        return paths.filter(path => path !== "").map(path => ({
                    "path": path,
                    "name": path.slice(path.lastIndexOf("/") + 1)
                }));
    }

    // A drag opened the sheet without the keyboard (dropZone): once it ends, the face takes the
    // keys, so Space, the arrows and Enter act on what was dropped. Asking the Island again for
    // the sheet already open only hands it the keyboard: no new session, nothing is reset.
    function takeKeys() {
        const c = face?.held;
        if (c?.expanded && c.activeActivity === "clipboard")
            c.requestActivity("clipboard", true, true);
        Qt.callLater(() => face?.focusFace());
    }

    function dragDrop(drop) {
        const target = face?.target() ?? null;
        takeKeys();
        // On a place's tile, or on the folder being browsed: its files go there, not on the shelf.
        // (A text has no file to send: it is dropped as anywhere else.)
        const files = target?.place ? dragFiles(drop) : [];
        if (files.length > 0) {
            drop.accept(Qt.CopyAction);
            if (grabbed)
                grabbed.home = true;
            // Before the drag is over: the folder it rests on is still aimed at
            places.receive(target.place, files);
            dragging = false;
            return;
        }
        // Only the drop pane's choice goes on from here: a place takes files alone
        const tile = target?.action ? target : null;
        const mapped = target?.mapped ?? null;
        if (grabbed) {
            dragging = false;
            grabbed.home = true;
            // Back on the shelf: only the drop pane does something, on rows still there
            if (!mapped)
                return;
            drop.accept(Qt.CopyAction);
            dropDo(grabbed.model, mapped.ids, mapped.family, mapped.choice);
            return;
        }
        drop.accept(Qt.CopyAction);
        // A file on the shelf already stays one row (accept()): only something new flies to the list
        const urls = (drop.urls ?? []).map(url => url.toString());
        const old = urls.map(url => store.idOfPath(url)).filter(id => id !== "");
        if (urls.length === 0 || old.length < urls.length)
            face?.land();
        dragging = false;
        const ids = accept(drop);
        justDropped = justDropped.concat(ids.filter(id => !old.includes(id)));
        // Dropped on the pane's Move to, Copy to or a phone: done once they all landed
        if (ids.length > 0 && mapped && !tile)
            waiting = waiting.concat([{
                    ids,
                    mapped
                }]);
        // Several files on an action: one batch of that action, once they all landed
        if (ids.length > 0 && tile)
            waiting = waiting.concat([{
                    ids,
                    "action": tile.action,
                    "choice": tile.choice,
                    "fromTile": true,
                    "passing": tile.action.icon === "cloud_upload" && !cloudFixes.includes(tile.choice) ? ids.filter(id => !old.includes(id)) : []
                }]);
        // Rows that landed already (a file probed at once) start their action now
        landed();
    }

    // A choice of the drop pane (ui/DropPane.qml, core/Palette.js map), dropped on or picked by
    // Alt and its digit, on these rows of model: family "move" or "copyto" takes them to its
    // place, "group" makes one thing of them (core/Stack.js), an action runs on each (one batch
    // for files it makes one result of), a phone gets each; "Other…" opens the palette there.
    function dropDo(model, ids, family, c) {
        const live = ids.filter(id => indexOf(model, id) >= 0);
        if (live.length === 0 || !c)
            return;
        if (c.pick)
            return face?.mapPick(family, live);
        if (c.place)
            return family === "move" ? carryTo(model, live, c.place) : copyInto(model, live, c.place);
        if (c.stack) {
            ticks = live;
            return stack(c.stack);
        }
        if (c.device)
            return live.forEach(id => sendTo(model, indexOf(model, id), c.device));
        if (!c.act)
            return;
        const fit = model === store.items ? live.filter(id => Batch.makes(model.get(indexOf(model, id)).kind, c.act)) : [];
        if (fit.length > 1)
            return batchStart(fit, c.act, c.choice, true);
        run(model, indexOf(model, fit[0] ?? live[0]), c.act, c.choice, true);
    }

    // Click or Enter pastes into the app below, Shift only copies. A clipboard row goes through
    // DMS's own paste: copy, close, then the paste key (Shift+Insert in a terminal). stay: a
    // copy made with the pointer leaves the panel open, to copy something else next; a paste
    // always closes it, since it goes to the app below.
    function paste(model, index, copyOnly, stay, done) {
        const row = model.get(index);
        // Its copy comes back as a new entry: the queue must not take it for a new copy
        if (queue.on && model === feed.rows)
            gave = Queue.mark(Queue.item(row), Date.now());
        if (model !== feed.rows || !clipboard) {
            // No row field in a toast: it may be a secret, and toasts can reach the journal
            ToastService.showInfo(copyOnly ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Pasted"));
            done && done();
            return close();
        }
        // done: called once the copy is confirmed (the terminal card's tick). The panel stays:
        // the row says it, as a shelf row does (shine), not a toast
        const copied = () => {
            stay && shine(model, [row.id]) || ToastService.showInfo(I18n.trFor("shelf", "Copied"));
            done && done();
            stay || close();
        };
        // A held secret goes back as a new text; Secrets takes its history entry away again
        if (held(model, row))
            return feed.put(secrets.pasteOf(heldId(row.id)), copyOnly ? copied : () => {
                done && done();
                deliver();
            });
        if (copyOnly)
            return feed.copy(row.id, copied);
        clipboard.pasteEntry({
            "id": row.id,
            "isImage": row.kind === "image"
        }, close);
    }

    // A translation the user chose goes to the clipboard as a new text, then to the app below
    // (or stays there: the card's copy button). The row it came from is never rewritten, and the
    // toast never shows the text
    function pasteText(text, copyOnly) {
        const said = () => ToastService.showInfo(I18n.trFor("shelf", "Translation copied"));
        if (mock || !clipboard) {
            said();
            return copyOnly ? undefined : close();
        }
        feed.put(text, copyOnly ? said : deliver);
    }

    // What an action put on the clipboard goes to the app below
    function deliver() {
        clipboard ? clipboard.pasteClipboard(close) : close();
    }

    // Delete or the menu's Remove: the row leaves at once, its end waits 5 s for undo (hold())
    function remove(model, index) {
        commit();
        hold(model === shelfItems ? "shelf" : "clipboard", [takeOut(model, index)]);
    }

    // Delete on ticked rows: all of them leave as one removal, one Ctrl+Z brings them all back.
    // Taken from the bottom up so each keeps its place, and put back from the top down (restore())
    function removeAll(model, ids) {
        commit();
        const at = ids.map(id => indexOf(model, id)).filter(i => i >= 0).sort((a, b) => b - a);
        const rows = [];
        for (const i of at)
            rows.unshift(takeOut(model, i));
        if (rows.length > 0)
            hold(model === shelfItems ? "shelf" : "clipboard", rows);
    }

    // Every unpinned row of the open tab, held as one removal. The clipboard lets the held secrets
    // go and, at commit, asks DMS to clear (feed.clear() keeps the pinned entries and a copy made
    // meanwhile); the shelf drops only Shelf's own cache copies, never a file of the user's
    function clearTab() {
        commit();
        if (tab === "clipboard" && !mock) {
            const ids = [];
            for (let i = 0; i < secrets.items.count; i++)
                ids.push(rowIdOf(secrets.items.get(i).id));
            return feed.newest(top => hold("clipboard", ids.map(id => ({
                        "model": feed.rows,
                        "row": {
                            id
                        }
                    })), top));
        }
        const model = tab === "shelf" ? shelfItems : mockClips;
        const rows = [];
        for (let i = model.count - 1; i >= 0; i--)
            if (!model.get(i).pinned)
                rows.unshift(takeOut(model, i));
        if (rows.length > 0)
            hold(tab, rows);
    }

    // Takes one row out for hold(): { model, at, row }. A clipboard row stays in the feed and is
    // hidden (holds()); a running job or send on a shelf row stops now, undo brings the row back idle
    function takeOut(model, index) {
        const row = Object.assign({}, model.get(index));
        if (model === store.items) {
            if (jobOf[row.id])
                jobs.cancel(jobOf[row.id].job);
            // A running send ends cancelled and is forgotten then (sent())
            if (cloudOf[row.id] && !cloudCancel(row.id))
                cloudForget(row.id);
            const taken = store.take(row.id);
            return {
                model,
                "at": taken.at,
                "row": Object.assign(taken.row, {
                    "op": "",
                    "progress": 0
                })
            };
        }
        if (model !== feed.rows)
            model.remove(index);
        return {
            model,
            "at": index,
            row
        };
    }

    // trashed: the paths a move to the Trash took, which undo asks gio to put back
    function hold(tabName, rows, floor, trashed) {
        undo = {
            "tab": tabName,
            rows,
            "ids": rows.filter(r => r.model === feed.rows).map(r => r.row.id),
            "floor": floor ?? -Infinity,
            "trashed": trashed ?? [],
            // A move ("Move to", carryTo()): the place's key, the files moved here { id, from, to }
            // and the copies an account received { remote, name, dir }, which undo takes back
            "carry": "",
            "moved": [],
            "sent": []
        };
        undoTimer.restart();
        mirror();
        feed.refilter();
    }

    // A history entry hidden by the removal held for undo
    function holds(entry) {
        return undo !== null && (undo.ids.includes(entry.id) || entry.pinned !== true && entry.id <= undo.floor);
    }

    // Ctrl+Z, or a click on "Removed": the held rows come back where they were
    // Puts the held rows back where they were; returns the first one's id for the face to select, or null
    // then(paths): the files the Trash gave back, once it has (the Island's card waits for it)
    function restore(then) {
        const u = undo;
        if (u === null)
            return null;
        undo = null;
        undoTimer.stop();
        unmark(u.rows.map(r => r.row.id).concat(u.moved.map(m => m.id)));
        // A moved file goes back to its folder (never over a file there: name-2 then), its row with it
        for (const m of u.moved)
            files.place(m.to, m.from.slice(0, m.from.lastIndexOf("/")), m.to, back => {
                const at = store.indexOf(m.id);
                if (back === m.to)
                    return ToastService.showError(I18n.trFor("shelf", "The file could not be moved back"));
                if (at >= 0)
                    moved(store.items, at, back);
            });
        // A copy an account received is deleted there, that one file, or the folder the send made
        for (const c of u.sent)
            places.run(Catalogue.unsend(c.remote, c.name, c.dir, c.folder), code => {
                if (code !== 0)
                    ToastService.showError(I18n.trFor("shelf", "The copy on %1 could not be deleted").arg(c.remote));
            });
        // The rows come back at once; a file the Trash cannot give back says so, its row then missing
        // The file the Island's card sent there is offered again once back, whoever asked
        // (the card's Undo, Ctrl+Z on the shelf) and even if the card folded meanwhile
        const card = newCard?.trashed ? newCard : null;
        if (u.trashed.length > 0)
            files.untrash(u.trashed, back => {
                if (back.length < u.trashed.length)
                    ToastService.showError(I18n.trFor("shelf", "The file could not be restored from the Trash"));
                store.refresh();
                if (card && !card.shelved && back.includes(card.path))
                    arrivals.back(card.path, card.size);
                then?.(back);
            });
        for (const r of u.rows)
            if (r.model === store.items)
                store.put(r.at, r.row);
            else if (r.model !== feed.rows)
                r.model.insert(Math.min(r.at, r.model.count), r.row);
        mirror();
        feed.refilter();
        return u.rows[0]?.row.id ?? u.moved[0]?.id ?? null;
    }

    // The held removal for good: after 5 s, or when another removal comes. The rows are off screen
    // already; a history entry deleted stays hidden until the backend's next update refetches
    function commit() {
        const u = undo;
        if (u === null)
            return;
        undoTimer.stop();
        for (const r of u.rows)
            if (r.model === store.items)
                store.drop(r.row);
        for (const id of u.ids)
            id < 0 ? secrets.forget(heldId(id)) : feed.remove(id);
        if (u.floor > -Infinity)
            feed.clear(u.floor);
        undo = null;
        unmark(u.moved.map(m => m.id));
    }

    // "Move to" a place (core/Palette.js, the drop pane): place { key, name, icon, cloud, dir,
    // remote, path }. A folder of this computer (dir) takes each file at once (files.place, mv -n,
    // never over a file) and the row follows its file. An account (cloud: remote, and path, a
    // folder there, undefined for Shelf/) gets it by an upload as Send does; once it is up the
    // file goes to the Trash (Shelf's own copy is only let go) and its row leaves. Either way
    // Ctrl+Z brings it all back for 5 s (restore()).
    function carryTo(model, ids, place) {
        if (model !== store.items)
            return;
        const go = ids.filter(id => {
            const at = store.indexOf(id);
            return at >= 0 && store.items.get(at).op === "" && store.items.get(at).missing !== true && fileOf(store.items, at) !== "";
        });
        if (go.length === 0)
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to move"));
        commit();
        mark(go, place, false);
        if (place.cloud) {
            for (const id of go) {
                const row = store.items.get(store.indexOf(id));
                cloudOf = Object.assign({}, cloudOf, {
                    [id]: {
                        "id": cloud.send(row.path, {
                            "remote": place.remote,
                            "share": false
                        }, row.title, place.path, row.kind === "folder"),
                        "carry": place
                    }
                });
                cloudGo(id, I18n.trFor("shelf", "Moving to %1").arg(place.name));
            }
            return;
        }
        let left = go.length;
        const moves = [];
        for (const id of go) {
            const from = fileOf(store.items, store.indexOf(id));
            files.place(from, place.dir, from, to => {
                const at = store.indexOf(id);
                if (to === from) {
                    unmark([id]);
                    if (at >= 0)
                        ended(store.items, at, id, I18n.trFor("shelf", "Could not move to %1").arg(place.name), false, true);
                } else {
                    if (at >= 0)
                        moved(store.items, at, to);
                    moves.push({
                        id,
                        from,
                        to
                    });
                    mark([id], place, true);
                }
                if (--left > 0 || moves.length === 0)
                    return;
                hold("shelf", []);
                undo = Object.assign({}, undo, {
                    "carry": place.key,
                    "moved": moves
                });
            });
        }
    }

    // A move to an account is up: the file leaves for the Trash, its row the shelf, both held
    // for Ctrl+Z with the copy sent (none when the same file was there already: undo keeps it)
    function arrived(id, place, sendRow) {
        const at = store.indexOf(id);
        if (at < 0)
            return unmark([id]);
        const path = fileOf(store.items, at);
        // A folder goes back only when this send made it: one that was there keeps what it held
        const sent = sendRow.already || sendRow.folder && !sendRow.made ? [] : [{
                "remote": sendRow.remote,
                "name": sendRow.name,
                "dir": place.path,
                "folder": sendRow.folder
            }];
        const away = trashed => {
            const back = store.indexOf(id);
            if (back < 0)
                return unmark([id]);
            mark([id], place, true);
            const r = takeOut(store.items, back);
            // The files of one move are one undo
            if (undo !== null && undo.carry === place.key && undo.moved.length === 0) {
                undo = Object.assign({}, undo, {
                    "rows": undo.rows.concat([r]),
                    "trashed": undo.trashed.concat(trashed),
                    "sent": undo.sent.concat(sent)
                });
                undoTimer.restart();
                return mirror();
            }
            commit();
            hold("shelf", [r], undefined, trashed);
            undo = Object.assign({}, undo, {
                "carry": place.key,
                sent
            });
        };
        if (!own(store.items, at))
            return away([]);
        files.discard(path, store.home, store.cacheRoot, false, ok => {
            if (ok)
                return away([path]);
            // Up, but still here: a copy, said so on its row
            unmark([id]);
            ended(store.items, store.indexOf(id), id, I18n.trFor("shelf", "Copied to %1, the file could not go to the Trash").arg(place.name), false, true);
        });
    }

    function mark(ids, place, there) {
        const next = Object.assign({}, carried);
        ids.forEach(id => next[id] = {
                "name": place.name,
                "icon": place.icon,
                "cloud": place.cloud === true,
                there
            });
        carried = next;
    }

    function unmark(ids) {
        if (!ids.some(id => carried[id] !== undefined))
            return;
        const next = Object.assign({}, carried);
        ids.forEach(id => delete next[id]);
        carried = next;
    }

    // "Copy to" a place: a folder of this computer gets a copy (files.save, never over a file),
    // an account an upload as Send does; the rows stay
    function copyInto(model, ids, place) {
        for (const id of ids) {
            const at = indexOf(model, id);
            if (at < 0)
                continue;
            if (!place.cloud) {
                copyTo(model, at, place.dir, place.name);
                continue;
            }
            const row = model.get(at);
            if (model !== store.items || row.op !== "" || fileOf(model, at) === "")
                continue;
            cloudOf = Object.assign({}, cloudOf, {
                [id]: {
                    "id": cloud.send(row.path, {
                        "remote": place.remote,
                        "share": false
                    }, row.title, place.path, row.kind === "folder")
                }
            });
            cloudGo(id, I18n.trFor("shelf", "Copying to %1").arg(place.name));
        }
    }

    // "Copy the link again": the file sent once more with the account's link, which the same file
    // there skips: only the link is asked for, and copied
    function relink(model, index) {
        const row = model.get(index);
        const choice = cloud.choices.find(c => c.remote === row.cloud && c.share);
        if (model !== store.items || !choice)
            return ToastService.showInfo(I18n.trFor("shelf", "%1 makes no links").arg(row.cloud));
        cloudTo(row.id, choice, false);
    }

    // "another folder…": DMS's folder picker, then each file is moved or copied there
    function pickFolder(model, ids, move) {
        saving = "";
        bound = {
            model,
            ids,
            move
        };
        saver.open();
    }

    // A held secret has no pin: it leaves on its deadline
    function togglePin(model, index) {
        const row = model.get(index);
        if (gone(model, index))
            return;
        if (model === store.items)
            store.pin(row.id, !row.pinned);
        else if (model === feed.rows && !held(model, row))
            row.pinned ? feed.unpin(row.id) : feed.pin(row.id);
    }

    // A model's rows as plain copies, for core/Stack.js: in a binding, reading a role a row lacks
    // (a clipboard row's path) straight from model.get() loops the binding
    function rowsOf(model) {
        return Array.from({
            "length": model.count
        }, (_, i) => Object.assign({}, model.get(i)));
    }

    function tick(id) {
        ticks = Stack.toggle(ticks, id);
    }

    // A stack action on the ticked rows. ZIP and merge are one job shown on the first ticked row
    // free of one: its progress there, its result on the shelf as any job's (finish()). Join puts
    // the full texts together on the clipboard. "Drag all" starts from its button (grabStack).
    function stack(id) {
        const rows = picked;
        const action = Stack.all.find(a => a.id === id);
        // The face asks for the name (ui/BatchName.qml), then batchRename() runs
        if (id === "rename")
            return face?.startBatch();
        if (id === "compare")
            return compare(rows);
        // The face lists the shared actions (ui/RowMenu.qml, core/Menu.js batch); batchPick() runs one
        if (id === "all")
            return face?.batchMenu();
        if (id === "join") {
            const real = tabItems === feed.rows;
            textsOf(rows, texts => real ? feed.put(Stack.join(texts), () => ToastService.showInfo(I18n.trFor("shelf", "Text copied"))) : ToastService.showInfo(I18n.trFor("shelf", "Text copied")));
            ticks = [];
            return;
        }
        const j = Stack.job(id, rows);
        if (!j)
            return;
        const anchor = rows.find(r => !jobOf[r.id]);
        if (!anchor)
            return ToastService.showInfo(I18n.trFor("shelf", "Wait for the running action to end"));
        const label = I18n.trFor("shelf", action.label);
        ticks = [];
        // No action: a stack's choice is not remembered for the kind of its first row
        startJob(anchor.id, label, 0, j.choice, j.input, Object.assign({
            "kind": "stack",
            label,
            "title": action.label
        }, j.opts));
    }

    // The full texts of these rows in their order, read one at a time; a made-up row's text is
    // its own
    function textsOf(rows, done) {
        const real = tabItems === feed.rows;
        const wanted = rows.map(r => ({
                    "id": r.id,
                    "text": r.plain || r.title
                }));
        const texts = [];
        const step = () => {
            if (texts.length === wanted.length)
                return done(texts);
            const w = wanted[texts.length];
            if (!real) {
                texts.push(w.text);
                return step();
            }
            feed.textOf(w.id, text => {
                texts.push(text);
                step();
            });
        };
        step();
    }

    // Compares two ticked texts, the first ticked the old one, as GitHub shows a diff. A secret
    // stops it before python3 sees it; both texts go to python3's difflib on stdin, each cut past
    // about 1 MB. The ticks stay. The diff closing (diff = null) stops a run still going.
    function compare(rows) {
        diff = null;
        const run = ++diffRun;
        const ids = rows.map(r => r.id);
        diff = {
            "busy": true,
            ids
        };
        const fail = message => {
            if (run !== diffRun)
                return;
            diff = null;
            ToastService.showInfo(message);
        };
        compareText(rows[0], a => compareText(rows[1], b => {
            if (run !== diffRun)
                return;
            if (a === null || b === null)
                return fail(I18n.trFor("shelf", "Could not compare the texts"));
            if (secrets.detected(a) || secrets.detected(b))
                return fail(I18n.trFor("shelf", "Compare is off for secrets"));
            if (tools.present && !tools.has("python3"))
                return fail(I18n.trFor("shelf", "Compare needs python3"));
            const old = Diff.cap(a), now = Diff.cap(b);
            let out = "";
            diffJob = tools.spawn(Diff.argv(), {
                "input": Diff.input(old, now),
                "chunks": true,
                "stdout": chunk => out += chunk,
                "exit": code => {
                    const found = code === 0 ? Diff.answer(out) : null;
                    if (run !== diffRun)
                        return;
                    diffJob = null;
                    if (!found)
                        return fail(I18n.trFor("shelf", "Could not compare the texts"));
                    diff = Object.assign(Diff.rows(found, old, now), {
                        ids,
                        "cut": Diff.cut(a) || Diff.cut(b),
                        "endings": a !== b
                    });
                }
            });
        }));
    }

    // A ticked text as Compare reads it: a history entry's from DMS, a shelf row's from its file (a
    // dropped text's cache file too), never more than 4 MB of it; a made-up row's own words
    function compareText(row, then) {
        if (mock)
            return then(row.plain || row.title);
        if (tabItems === feed.rows)
            return feed.textOf(row.id, then);
        store.run(["head", "-c", String(4 * Diff.most), "--", row.path], null, (code, out) => then(code === 0 ? String(out) : null));
    }

    // Private mode on for the minutes set (10 at first): DMS's own pause, unless the user paused the history already,
    // which is then left as it was found. Our pause is noted before it is asked for, so a crash
    // right after still finds it on the next load. With made-up rows, only the clock runs.
    function privateStart() {
        const begin = () => {
            privateNow = Date.now();
            privateUntil = Private.until(privateNow, settings.privateMinutes);
        };
        if (mock || !dms)
            return begin();
        const failed = r => ToastService.showError(I18n.trFor("shelf", "Could not pause the clipboard history"), r.error);
        dms.sendRequest("clipboard.getConfig", null, got => {
            if (got.error)
                return failed(got);
            if (got.result?.disabled === true && !pausedByUs)
                return begin();
            notePaused(true);
            dms.sendRequest("clipboard.setConfig", {
                "disabled": true
            }, set => {
                if (!set.error)
                    return begin();
                notePaused(false);
                failed(set);
            });
        });
    }

    // Private mode off, at its deadline, from its button or the command line
    function privateEnd() {
        privateUntil = 0;
        resume();
    }

    // DMS's clipboard history recording again, when Shelf paused it; the note goes once DMS says
    // so, so a request DMS missed (not connected yet) is sent again on the next load or connect
    function resume() {
        if (!pausedByUs || privateOn || !dms)
            return;
        dms.sendRequest("clipboard.setConfig", {
            "disabled": false
        }, r => r.error || notePaused(false));
    }

    function notePaused(on) {
        pausedByUs = on;
        if (typeof pluginService?.savePluginState === "function")
            pluginService.savePluginState(pluginId, "privateOurs", on);
    }

    // The queue starts with the clipboard rows ticked, in tick order, if any; new copies follow
    function startQueue() {
        queue = Queue.start(tab === "clipboard" ? picked : []);
        queueSince = Math.floor(Date.now() / 1000) * 1000;
        gave = null;
        fresh = [];
        if (tab === "clipboard")
            ticks = [];
    }

    function stopQueue() {
        queue = Queue.cancel();
        gave = null;
    }

    // A paste from the queue: its next entry goes to the app below, as a click on its row would.
    // False when nothing waits. A row a search hides is pasted by its id.
    function queueNext() {
        const r = Queue.next(queue);
        if (!r.item)
            return false;
        queue = r.queue;
        const at = indexOf(clipItems, r.item.id);
        if (at >= 0) {
            paste(clipItems, at, false);
            return true;
        }
        if (queue.on)
            gave = Queue.mark(r.item, Date.now());
        if (clipboard && !mock && r.item.id >= 0)
            clipboard.pasteEntry({
                "id": r.item.id,
                "isImage": r.item.kind === "image"
            }, close);
        return true;
    }

    // The rows that just arrived join the queue in the order they were copied. Not a row older
    // than the queue (a search cleared, a page loaded), the copy the queue's own paste made, or a
    // held secret pasted back (Secrets takes that entry away again).
    function enqueue() {
        const now = Date.now();
        const rows = fresh.map(id => feed.indexOf(id)).filter(i => i >= 0).map(i => feed.rows.get(i)).filter(r => Actions.msOf(r.time) >= queueSince);
        fresh = [];
        // A held row came after its copy: last
        rows.sort((a, b) => (a.id < 0) - (b.id < 0) || Actions.msOf(a.time) - Actions.msOf(b.time) || a.id - b.id);
        for (const row of rows) {
            if (Queue.echo(gave, row, now)) {
                gave = null;
                continue;
            }
            if (row.id >= 0 && secrets.heldAs(row.plain))
                continue;
            queue = Queue.add(queue, row);
        }
    }

    // A real action on a clipboard row (Actions.tool). It works on the whole text, fetched
    // first; a transform's result becomes a new clipboard entry (offer()), the entry stays as it
    // was. A made-up row's outward actions only say their name: its text is made up.
    function use(model, index, action, choice) {
        const row = model.get(index);
        const real = model === feed.rows;
        // A text or a link dropped on the shelf: its own words, read back from its cache file
        const words = dropped(model, row);
        const key = action.key;
        const id = row.id;
        const kind = row.kind;
        if (key === "plain")
            return real ? feed.copy(id, deliver, true) : words ? droppedText(id, text => feed.put(text, deliver)) : paste(model, index);
        if (!real && !words && Actions.outward.includes(key))
            return ToastService.showInfo(I18n.trFor("shelf", action.label));
        // A held secret never reaches python3; the code view never offers it this button anyway
        if (key === "yaml" && held(model, row))
            return;
        const give = out => {
            if (out === null)
                return ToastService.showError(I18n.trFor("shelf", "This text cannot be converted"));
            offer(model, row, out);
        };
        const work = text => {
            if (key === "open" && kind === "path")
                return opened(Outgoing.uri(pathFrom(text)));
            if (key === "open")
                return opened(Actions.target(kind, text));
            if (key === "reveal")
                return reveal(pathFrom(text));
            if (key === "qr")
                return qrAsked(id, text);
            if (key === "run")
                return runCommand(text);
            if (key === "yaml")
                return formatYaml(text, give);
            give(Actions.transform(key, choice, text));
        };
        textOf(model, row, work);
    }

    // A transform's result: a new clipboard entry, never pasted, the panel left open. Once the
    // history lists it (spot()) it is the current row with its check, for Enter to paste it; a
    // dropped text's on the Shelf tab says Copied on its own row. A made-up row's: a made-up entry
    function offer(model, row, out) {
        if (model === feed.rows) {
            const since = Date.now();
            // Once DMS has it (a failed copy says so itself); the history may list it already
            return feed.put(out, () => {
                offered = since;
                offerWait.restart();
                spot();
            });
        }
        if (model === mockClips) {
            // Under the pinned rows and the held secrets (their countdown), as the history lists it
            let at = 0;
            while (at < model.count && (model.get(at).pinned === true || model.get(at).ttl > 0))
                at++;
            const kind = Detect.kind(out);
            model.insert(at, item({
                kind,
                "title": out,
                "sub": mockLine(kind, 0)
            }));
            return check(model, model.get(at).id);
        }
        const said = () => shine(model, [row.id]) || ToastService.showInfo(I18n.trFor("shelf", "Copied"));
        dropped(model, row) ? feed.put(out, said) : said();
    }

    // The newest entry since offer() (whole seconds, as the history stamps them), once listed
    function spot() {
        if (offered === 0)
            return;
        const since = Math.floor(offered / 1000) * 1000;
        let best = -1;
        for (let i = 0; i < feed.rows.count; i++) {
            const t = Actions.msOf(feed.rows.get(i).time);
            if (t >= since && (best < 0 || t > Actions.msOf(feed.rows.get(best).time)))
                best = i;
        }
        if (best < 0)
            return;
        offered = 0;
        offerWait.stop();
        check(feed.rows, feed.rows.get(best).id);
    }

    // A new entry's check (flash takes it away), and it becomes the current row where it shows
    function check(model, id) {
        const at = indexOf(model, id);
        if (at < 0)
            return;
        model.set(at, {
            "done": I18n.trFor("shelf", "Copied"),
            "ok": true
        });
        flash.restart();
        if (face?.items === model)
            selectAsked(at);
    }

    // PyYAML's tidy copy of a YAML text (the code view's Format), then(text), or then(null) when
    // the text breaks or PyYAML is missing. The text goes on stdin, never in argv.
    function formatYaml(text, then) {
        let out = "";
        tools.spawn(Code.yamlArgv("format"), {
            "input": text,
            "chunks": true,
            "stdout": chunk => out += chunk,
            "exit": code => {
                const answer = code === 0 ? Code.yamlAnswer(out) : null;
                then(answer?.ok ? answer.text.replace(/\n$/, "") : null);
            }
        });
    }

    // A row's whole text: a held secret's from memory, a history entry's from DMS, a dropped
    // one's from its cache file, a made-up row's own words
    function textOf(model, row, then) {
        if (held(model, row))
            return then(secrets.plainOf(heldId(row.id)));
        if (model === feed.rows)
            return feed.textOf(row.id, then);
        if (dropped(model, row))
            return droppedText(row.id, then);
        then(row.title || row.plain);
    }

    // An entry of the row menu (core/Menu.js) on the row with that id: the menu stays open while
    // rows move. The face does rename and the QR code itself.
    function menuDo(model, id, entry) {
        const at = indexOf(model, id);
        if (at < 0)
            return;
        if (entry.id === "pin")
            togglePin(model, at);
        else if (entry.id === "save")
            saveAs(model, at);
        else if (entry.id === "reveal")
            locate(model, at);
        else if (entry.id === "sensitive")
            markSensitive(model, at);
        else if (entry.id === "send")
            sendTo(model, at, entry.device);
        else if (entry.id === "delete")
            remove(model, at);
        else if (entry.id === "trash" || entry.id === "erase")
            discard(model, at, entry.id === "erase");
        else if (entry.id === "install" && model === store.items)
            tools.install(entry.pkg);
        else if (entry.id === "with")
            openWith(model, at, entry.app);
        else if (entry.id === "copy")
            copyAs(model, at, entry.what);
        // A place's or a column's Copy: the file itself, as a file manager copies it
        else if (entry.id === "copyfile" && fileOf(model, at) !== "")
            files.copyFile(fileOf(model, at), () => ToastService.showInfo(I18n.trFor("shelf", "Copied")));
        else if (entry.id === "copyto")
            copyTo(model, at, entry.folder);
        else if (entry.id === "compare")
            stack("compare");
        else if (entry.id === "act" && entry.action.id && model !== store.items)
            ToastService.showInfo(I18n.trFor("shelf", "Not available yet")); // a Catalogue action on a made-up row
        else if (entry.id === "act")
            run(model, at, entry.action, entry.choice);
    }

    // A shelf row of the user's own file or folder, which the row menu may move to the Trash
    function own(model, index) {
        const path = fileOf(model, index);
        return path !== "" && FileRules.deletable(path, store.home, store.cacheRoot);
    }

    // The row menu's "Move to Trash…", or "Delete permanently…" (Shift held there, Shift+Del): the
    // file itself. DMS's confirmation names it in its title and its folder under it, Cancel first;
    // only the delete for good wears the danger style, the Trash gives the file back. Once it is
    // gone, every row of it leaves the shelf (Remove from the shelf only takes the row away).
    // then: called once the file went (a column reads its folder again)
    function discard(model, index, forever, then) {
        if (gone(model, index))
            return;
        if (!own(model, index))
            return ToastService.showInfo(I18n.trFor("shelf", "Only your own files can be deleted from here"));
        const path = fileOf(model, index);
        const name = path.slice(path.lastIndexOf("/") + 1);
        const dir = model.get(index).kind === "folder";
        // A column's entry leaves the shelf only when a row has it as its file (trash() takes
        // those): a copy the shelf took of it stays, though its source wears the check
        const listed = Array.from({
            "length": store.items.count
        }, (_, i) => store.items.get(i).path).includes(path);
        const what = forever ? (dir ? I18n.trFor("shelf", "The folder and everything in it are erased from the disk, not moved to the Trash. This cannot be undone.") : I18n.trFor("shelf", "The file is erased from the disk, not moved to the Trash. This cannot be undone.")) : model.files === true && !listed ? I18n.trFor("shelf", "You can restore it from the Trash.") : dir ? I18n.trFor("shelf", "The folder leaves the shelf too. You can restore it from the Trash.") : I18n.trFor("shelf", "The file leaves the shelf too. You can restore it from the Trash.");
        confirm.showWithOptions({
            "title": (forever ? I18n.trFor("shelf", "Delete “%1” permanently?") : I18n.trFor("shelf", "Move “%1” to the Trash?")).arg(name),
            "message": I18n.trFor("shelf", "In %1").arg(FileRules.folderOf(path, store.home)) + "\n\n" + what,
            // Short: each button is half of the dialog, the title says the rest
            "confirmText": forever ? I18n.trFor("shelf", "Delete permanently") : I18n.trFor("shelf", "Move to the Trash"),
            "cancelText": I18n.trFor("shelf", "Cancel"),
            "danger": forever,
            "onConfirm": () => forever ? files.discard(path, store.home, store.cacheRoot, true, ok => {
                if (!ok)
                    return ToastService.showError(I18n.trFor("shelf", "The file could not be deleted"));
                for (let i = store.items.count - 1; i >= 0; i--)
                    if (store.items.get(i).path === path)
                        store.remove(store.items.get(i).id);
                ToastService.showInfo(I18n.trFor("shelf", "%1 deleted").arg(name));
            }) : trash([path], () => {
                ToastService.showInfo(I18n.trFor("shelf", "%1 moved to the Trash").arg(name));
                then?.();
            })
        });
    }

    // Shift+Delete on ticked rows: every file of the user's among them to the Trash, after one
    // confirmation that counts them; the others stay. A single one asks as discard() does
    function discardAll(model, ids) {
        const mine = ids.map(id => indexOf(model, id)).filter(i => i >= 0 && !gone(model, i) && own(model, i));
        if (mine.length === 0)
            return ToastService.showInfo(I18n.trFor("shelf", "Only your own files can be deleted from here"));
        if (mine.length === 1)
            return discard(model, mine[0], false);
        const paths = mine.map(i => fileOf(model, i));
        const dirs = mine.some(i => model.get(i).kind === "folder");
        confirm.showWithOptions({
            "title": (dirs ? I18n.trFor("shelf", "Move %1 items to the Trash?") : I18n.trFor("shelf", "Move %1 files to the Trash?")).arg(paths.length),
            "message": I18n.trFor("shelf", "They leave the shelf too. You can restore them from the Trash.") + (mine.length < ids.length ? "\n\n" + I18n.trFor("shelf", "Only your own files go; the other ticked rows stay.") : ""),
            "confirmText": I18n.trFor("shelf", "Move to the Trash"),
            "cancelText": I18n.trFor("shelf", "Cancel"),
            "danger": false,
            "onConfirm": () => trash(paths, n => ToastService.showInfo(I18n.trFor("shelf", "%1 moved to the Trash").arg(n === 1 ? paths[0].slice(paths[0].lastIndexOf("/") + 1) : I18n.trFor("shelf", "%1 files").arg(n))))
        });
    }

    // gio trash on each path, one after the other; every row of a file that went leaves the
    // shelf as one removal Ctrl+Z undoes for 5 s (restore()). said(n) with how many went;
    // none() when not one did
    function trash(paths, said, none) {
        const went = [];
        const next = k => {
            if (k < paths.length)
                return files.discard(paths[k], store.home, store.cacheRoot, false, ok => {
                    if (ok)
                        went.push(paths[k]);
                    next(k + 1);
                });
            if (went.length < paths.length)
                ToastService.showError(I18n.trFor("shelf", "The file could not be moved to the Trash"));
            if (went.length === 0)
                return none?.();
            commit();
            const rows = [];
            for (let i = store.items.count - 1; i >= 0; i--)
                if (went.includes(store.items.get(i).path))
                    rows.unshift(takeOut(store.items, i));
            hold("shelf", rows, undefined, went);
            said(went.length);
        };
        next(0);
    }

    // "Save a copy…": the folder comes from DMS's file browser (saver), the copy never goes over a file
    function saveAs(model, index) {
        const path = model === store.items && Actions.files.includes(model.get(index).kind) ? Outgoing.pathOf(model.get(index).url) : "";
        if (path === "")
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to save"));
        saveCopy(path);
    }

    // The saver on one file. A Move or Copy to "another folder…" whose picker was cancelled must
    // not take this folder instead (saveIn() reads `bound` first). saved(): once the copy is made
    function saveCopy(path, saved) {
        bound = null;
        saving = path;
        savedThen = saved ?? null;
        saver.open();
    }

    function saveIn(dir) {
        const path = Outgoing.pathOf(String(dir));
        const b = bound;
        bound = null;
        if (b && path !== "") {
            const place = {
                "key": "dir:" + path,
                "name": path.slice(path.lastIndexOf("/") + 1),
                "icon": "folder",
                "dir": path
            };
            return b.move ? carryTo(b.model, b.ids, place) : copyInto(b.model, b.ids, place);
        }
        if (saving === "" || path === "")
            return;
        const then = savedThen;
        savedThen = null;
        files.save(saving, path, to => {
            if (to === "")
                ToastService.showError(I18n.trFor("shelf", "The copy could not be saved"));
            else
                ToastService.showInfo(I18n.trFor("shelf", "Copy saved"));
            then?.();
        });
        saving = "";
    }

    // The pane's "Find…" on a row whose file went missing: one file from DMS's picker
    function findFile(id) {
        finding = id;
        finder.open();
    }

    // The picked file takes the missing one's place: same row, same spot; one stat ungreys it
    function foundFile(picked) {
        const path = Outgoing.pathOf(String(picked ?? ""));
        if (finding !== "" && path !== "" && store.moved(finding, path))
            store.refresh();
        finding = "";
    }

    // "Mark sensitive": a history entry is held like a caught secret; a text dropped on the shelf
    // leaves it for the held secrets, as a dropped secret does (store.secret)
    function markSensitive(model, index) {
        const id = model.get(index).id;
        if (model === feed.rows && !held(model, model.get(index)))
            return feed.textOf(id, text => text !== "" && secrets.markSensitive(id, text, ok => ok || ToastService.showError(I18n.trFor("shelf", "Could not delete the entry"))));
        if (dropped(model, model.get(index)))
            return droppedText(id, text => {
                secrets.hold(text);
                store.remove(id);
            });
        ToastService.showInfo(I18n.trFor("shelf", "Not available yet"));
    }

    // The row menu's devices, when kdeconnect-cli is there
    function listDevices() {
        if (!tools.has("kdeconnect-cli"))
            return devices = [];
        const lines = [];
        tools.spawn(["kdeconnect-cli", "-a", "--id-name-only"], {
            "stdout": line => lines.push(line),
            "exit": code => devices = code === 0 ? Menu.devices(lines.join("\n")) : []
        });
    }

    // A file goes as itself, anything else as its text; a secret never (core/Menu.js offers it no
    // device). shortcut: --share-text puts the text in kdeconnect-cli's argv, which every local
    // account can read while it runs (/proc without hidepid); upgrade if it ever reads stdin.
    function sendTo(model, index, device) {
        const row = model.get(index);
        // A place's row, a column's entry: its own file
        if (model === places.first || model === places.second || model.files === true)
            return fileOf(model, index) !== "" ? sendFile(fileOf(model, index), device) : ToastService.showInfo(I18n.trFor("shelf", "This item has no file to send"));
        const path = Actions.files.includes(row.kind) ? Outgoing.pathOf(row.url ?? "") : "";
        if (model !== store.items && model !== feed.rows)
            return ToastService.showInfo(I18n.trFor("shelf", "Not available yet")); // made-up rows
        const go = argv => sendWith(argv, device);
        if (path !== "")
            return sendFile(path, device);
        if (Actions.files.includes(row.kind))
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to send"));
        textOf(model, row, text => text !== "" && go(Menu.shareText(device.id, text)));
    }

    // A file to a device, row or not (a new file's card sends one that is on no shelf)
    function sendFile(path, device) {
        sendWith(Menu.share(device.id, path), device);
    }
    function sendWith(argv, device) {
        tools.spawn(argv, {
            "exit": code => code === 0 ? ToastService.showInfo(I18n.trFor("shelf", "Sent to %1").arg(device.name)) : ToastService.showError(I18n.trFor("shelf", "Could not send to %1").arg(device.name))
        });
    }

    // A shelf row that is a dropped text or link, not a file: Actions.kindOf gives a file's kinds
    function dropped(model, row) {
        return model === store.items && !Actions.files.includes(row.kind);
    }

    function droppedText(id, then) {
        store.textOf(id, text => text === null ? ToastService.showInfo(I18n.trFor("shelf", "This item has no file to open")) : then(text));
    }

    function opened(url) {
        close();
        Qt.openUrlExternally(url);
    }

    // A shelf row whose file went missing (store.refresh) can only be removed: anything else says so
    function gone(model, index) {
        if (model.get(index)?.missing !== true)
            return false;
        ToastService.showInfo(I18n.trFor("shelf", "File not found"));
        return true;
    }

    // Double-click or Enter on a shelf row: its file in its default app, a dropped link in the browser
    function launch(model, index) {
        const row = model.get(index);
        if (gone(model, index))
            return;
        if (dropped(model, row) && row.kind === "link")
            return droppedText(row.id, text => {
                close();
                files.open(Actions.target("link", text));
            });
        const uri = row.url !== "" ? row.url : row.kind === "link" ? row.title : "";
        if (uri === "")
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to open"));
        close();
        files.open(uri);
    }

    // A folder's entry, double-clicked in the pane
    function launchPath(path) {
        close();
        files.open(Outgoing.uri(path));
    }

    // Ctrl+Enter on a shelf row: its file, selected in its folder (never a dropped text's cache file)
    function locate(model, index) {
        if (gone(model, index))
            return;
        const path = fileOf(model, index);
        if (path === "")
            return ToastService.showInfo(I18n.trFor("shelf", "This item has no file to show"));
        reveal(path);
    }

    // Ctrl+C on a shelf row: its file goes on the clipboard as a file, a text or a link as text
    // (never the private cache file that holds it)
    // done: called once the copy is confirmed (the terminal card's tick)
    function copy(model, index, done) {
        const row = model.get(index);
        if (gone(model, index))
            return;
        const path = Outgoing.pathOf(row.url);
        const said = () => {
            shine(model, [row.id]) || ToastService.showInfo(I18n.trFor("shelf", "Copied"));
            done && done();
        };
        if (dropped(model, row))
            return droppedText(row.id, text => feed.put(text, said));
        if (path !== "")
            return files.copyFile(path, said);
        feed.put(row.plain || row.title, said);
    }

    // Ctrl+C on ticked rows: their files together (files.copyFiles); one row, or rows without a
    // file among them, as Ctrl+C on that row
    function copyAll(model, ids) {
        const at = ids.map(id => indexOf(model, id)).filter(i => i >= 0 && !gone(model, i));
        const paths = at.map(i => fileOf(model, i)).filter(p => p !== "");
        if (paths.length < 2)
            return at.length > 0 && copy(model, paths.length === 1 ? at.find(i => fileOf(model, i) !== "") : at[0]);
        files.copyFiles(paths, () => shine(model, ids) || ToastService.showInfo(I18n.trFor("shelf", "%1 files copied").arg(paths.length)));
    }

    // Copied rows a face shows say so themselves (copied): true, and no toast
    function shine(model, ids) {
        if (model !== store.items && model !== feed.rows || faces.length === 0)
            return false;
        copied = {
            model,
            ids,
            "n": (copied?.n ?? 0) + 1
        };
        return true;
    }

    // Ctrl+D on a shelf file of the user's: a copy beside it ("name (copy).ext"), on the shelf
    // right under the original
    function duplicate(model, index) {
        if (gone(model, index))
            return;
        if (!own(model, index))
            return ToastService.showInfo(I18n.trFor("shelf", "Only your own files can be duplicated"));
        const row = model.get(index);
        const id = row.id;
        files.duplicate(fileOf(model, index), row.kind === "folder", to => {
            if (to === "")
                return ToastService.showError(I18n.trFor("shelf", "The file could not be duplicated"));
            store.addFile(to, id);
            ToastService.showInfo(I18n.trFor("shelf", "%1 duplicated").arg(to.slice(to.lastIndexOf("/") + 1)));
        });
    }

    // The file of a shelf row, "" for a text, a link or a made-up row (which has none of its own)
    function fileOf(model, index) {
        const row = model.get(index);
        // A place's row, a column's entry (model.files): its own path, "" for one on the drive only
        if (model === places.first || model === places.second || model.files === true)
            return row?.path ?? "";
        return model === store.items && Actions.files.includes(row.kind) ? Outgoing.pathOf(row.url ?? "") : "";
    }

    // "Open with ›"'s apps for a shelf file, asked on each open of the row menu: DMS's handlers of
    // its MIME type, the default one first (Menu.apps). done(apps), [] when DMS cannot tell; made-up
    // apps for a made-up row, so the preview shows the level.
    function appsFor(model, row, done) {
        const at = indexOf(model, row.id);
        if (at >= 0 && model === mockShelf)
            return done(Menu.apps([{
                    "id": "org.gnome.Loupe.desktop",
                    "name": "Image Viewer",
                    "icon": "org.gnome.Loupe"
                }, {
                    "id": "gimp.desktop",
                    "name": "GIMP",
                    "icon": "gimp"
                }, {
                    "id": "org.gnome.TextEditor.desktop",
                    "name": "Text Editor",
                    "icon": "org.gnome.TextEditor"
                }], "org.gnome.Loupe.desktop"));
        const path = at < 0 ? "" : fileOf(model, at);
        if (path === "" || !dms)
            return done([]);
        dms.sendRequest("mime.getDefault", {
            "path": path
        }, r => {
            const type = r?.error ? "" : r?.result?.mimeType ?? "";
            if (type === "")
                return done([]);
            dms.sendRequest("mime.handlersForMime", {
                "mimeType": type
            }, h => done(h?.error ? [] : Menu.apps(h?.result?.apps, r.result.desktopId)));
        });
    }

    // An app of "Open with ›": the file in it, launched by DMS as its own "Open with" does; the
    // panel closes as Enter's open does
    function openWith(model, index, app) {
        if (gone(model, index))
            return;
        const path = fileOf(model, index);
        if (path === "")
            return ToastService.showInfo(model === store.items ? I18n.trFor("shelf", "This item has no file to open") : I18n.trFor("shelf", "Not available yet"));
        const entry = session?.resolveDesktopId(app.id) ?? null;
        if (!entry)
            return ToastService.showError(I18n.trFor("shelf", "Could not open it with %1").arg(app.name));
        close();
        session.launchDesktopEntry(entry, false, [path]);
    }

    // "Copy as ›" and Ctrl+Alt+C: a shelf file's path or name as text; a text file's first 64 KiB,
    // as the code view reads it (Peek); a picture as its data, so a web page takes the paste. A DMS
    // without clipboard.copyFileContents, or a picture over its size limit, copies the file instead,
    // which still offers its picture.
    function copyAs(model, index, what) {
        if (gone(model, index))
            return;
        const path = fileOf(model, index);
        if (path === "")
            return ToastService.showInfo(model === store.items ? I18n.trFor("shelf", "This item has no file to copy") : I18n.trFor("shelf", "Not available yet"));
        const said = () => ToastService.showInfo(I18n.trFor("shelf", "Copied"));
        if (what === "path")
            return feed.put(path, said);
        if (what === "name")
            return feed.put(path.slice(path.lastIndexOf("/") + 1), said);
        if (what === "image")
            return copyPicture(path, said);
        const unread = () => ToastService.showError(I18n.trFor("shelf", "Could not read the file"));
        files.run(Peek.statArgv(path), (code, out) => {
            const st = code === 0 ? Peek.stamped(out) : null;
            if (!st)
                return unread();
            files.run(Peek.headArgv(path), (read, text) => {
                if (read !== 0)
                    return unread();
                const got = Peek.head(text, st.size);
                feed.put(got.text, () => ToastService.showInfo(got.cut ? I18n.trFor("shelf", "Copied the first 64 KiB") : I18n.trFor("shelf", "Copied")));
            });
        });
    }

    // A picture as its data, so a web page takes the paste; the file itself where DMS cannot.
    // read(): DMS has the data, the file is no longer needed
    function copyPicture(path, said, read) {
        const type = Menu.imageMime(path);
        const whole = () => files.copyFile(path, said);
        if (type === "" || !dms)
            return whole();
        dms.sendRequest("clipboard.copyFileContents", {
            "filePath": path,
            "mimeType": type
        }, r => {
            if (r?.error)
                return whole();
            said();
            read?.();
        });
    }

    // The QR code's menu (core/Menu.js qrEntries), on the code the pane shows ({ rows, text }):
    // its text copied, opened or sent; its picture, drawn into the cache first, copied, saved
    // or put on the shelf
    function qrDo(entry, code) {
        const said = () => ToastService.showInfo(I18n.trFor("shelf", "Copied"));
        if (entry.id === "qrtext")
            return feed.put(code.text, said);
        if (entry.id === "qrlink")
            return opened(Actions.target("link", code.text));
        if (entry.id === "send")
            return sendWith(Menu.shareText(entry.device.id, code.text), entry.device);
        const name = "qr-" + Store.stamp(Date.now()) + ".png";
        // Written straight into a row's file, as a pasted picture is
        if (entry.id === "qrshelf") {
            store.addData(Qr.png(code.rows), "image/png", name);
            return ToastService.showInfo(I18n.trFor("shelf", "QR code put on the shelf"));
        }
        // The picture's folder goes once its use is done: copied as data, or saved. One the
        // clipboard holds as a file, or a cancelled save's, waits for the next load's sweep
        qrFile(code.rows, name, (path, dir) => {
            if (entry.id === "qrimage")
                copyPicture(path, said, () => store.erase(dir));
            else if (entry.id === "qrsave")
                saveCopy(path, () => store.erase(dir));
        });
    }

    // The QR code's picture (core/Qr.js png) as qr-STAMP.png, in a folder of its own in the cache
    // so a saved or sent copy keeps that name; the next load sweeps it (Store.orphans). then(path, dir)
    function qrFile(rows, name, then) {
        const dir = store.cacheRoot + "/" + store.newId();
        const failed = () => ToastService.showError(I18n.trFor("shelf", "The QR code could not be saved"));
        store.run(["install", "-d", "-m", "700", "--", store.cacheRoot, dir], null, made => made !== 0 ? failed() : store.run(["sh", store.cacheScript, dir, name, "base64"], Qr.png(rows), wrote => wrote !== 0 ? failed() : then(dir + "/" + name, dir)));
    }

    // "Copy to ›" and the drag's tile: a copy into a favourite folder, made as "Save a copy…" makes
    // it (never over a file, numbered on a clash); the toast names the folder
    function copyTo(model, index, folder, named) {
        if (gone(model, index))
            return;
        const path = fileOf(model, index);
        if (path === "" || folder === "")
            return ToastService.showInfo(model === store.items ? I18n.trFor("shelf", "This item has no file to save") : I18n.trFor("shelf", "Not available yet"));
        const name = named ?? Menu.folders(settings.favourites).find(f => f.path === folder)?.name ?? folder;
        files.save(path, folder, to => to === "" ? ToastService.showError(I18n.trFor("shelf", "The copy could not be saved")) : ToastService.showInfo(I18n.trFor("shelf", "Copied to %1").arg(name)));
    }

    // F2's new name for a shelf row's file. By id: rows may move while mv runs. A made-up row
    // has no file of its own, even the one that shows the wallpaper.
    function rename(model, id, name) {
        const at = indexOf(model, id);
        const path = at < 0 || model === mockShelf ? "" : Outgoing.pathOf(model.get(at).url);
        files.rename(path, name, result => {
            const now = indexOf(model, id);
            if (result.ok && now >= 0)
                moved(model, now, result.path);
            else if (result.error !== "")
                ToastService.showError(result.error);
        });
    }

    // The ticked shelf rows a batch rename moves, in row order: a real file that is still there,
    // with no action running on it. The other ticked rows are skipped; a made-up row has no file.
    function batchFiles() {
        return tabItems !== store.items ? [] : rowsOf(store.items).filter(r => ticks.includes(r.id) && Stack.onDisk(r) && r.op === "").map(r => ({
                    "id": r.id,
                    "path": r.path,
                    "folder": r.kind === "folder"
                }));
    }

    // Enter in the batch field: the ticked files take the typed name and a number each
    // (core/Rename.js). A row follows its file as soon as it moved, two rows of one file both.
    // What could not move keeps its name and stays ticked. done(result): files.renameAll's,
    // null when nothing was run.
    function batchRename(typed, done) {
        const plan = Rename.plan(typed, batchFiles());
        if (!plan || plan.error !== "" || plan.moves.length === 0)
            return done(null);
        files.renameAll(plan.moves, m => rowsOf(store.items).filter(r => r.path === m.from).forEach(r => store.moved(r.id, m.to)), result => {
            if (result.clash === "" && tabItems === store.items)
                ticks = result.failed.map(m => m.id);
            if (result.failed.length > 0)
                ToastService.showError(I18n.trFor("shelf", "%1 of %2 renamed. The others stay ticked.").arg(plan.moves.length - result.failed.length).arg(plan.moves.length));
            done(result);
        });
    }

    // F2 on a clipboard row: whether it can take a name (store/ClipFeed.qml keeps it). A pinned
    // entry can; one that is not is told how; a secret or a made-up row gets nothing.
    function naming(model, row) {
        if (model !== feed.rows || !Feed.nameable({
            "id": row.id,
            "kind": row.kind,
            "pinned": true
        }))
            return false;
        if (!row.pinned)
            ToastService.showInfo(I18n.trFor("shelf", "Pin it first (Ctrl+S), then name it"));
        return row.pinned === true;
    }

    // A shelf row's file has a new path: the store's row follows it (face fields and saved state).
    // Only store rows have a file; rename() refuses the made-up ones
    function moved(model, index, newPath) {
        return model === store.items && store.moved(model.get(index).id, newPath);
    }

    // A copied path as an absolute one: file:// and ~ undone
    function pathFrom(text) {
        const t = text.trim();
        if (t.startsWith("file://"))
            return Outgoing.pathOf(t);
        return t === "~" || t.startsWith("~/") ? (Quickshell.env("HOME") ?? "") + t.slice(1) : t;
    }

    // The file selected in a file manager that speaks FileManager1 (Nautilus, Dolphin, Thunar...);
    // with none, its folder opens in the default app. files outlives the face close() frees
    function reveal(path) {
        close();
        files.run(["gdbus", "call", "--session", "--dest", "org.freedesktop.FileManager1", "--object-path", "/org/freedesktop/FileManager1", "--method", "org.freedesktop.FileManager1.ShowItems", "['" + Outgoing.uri(path).replace(/'/g, "%27") + "']", ""], code => {
            if (code !== 0)
                files.open(Outgoing.uri(path.slice(0, path.lastIndexOf("/")) || "/"));
        });
    }

    // In the user's terminal, as DMS starts its own commands; a risky one asks there first
    function runCommand(text) {
        const command = Detect.unprompt(text);
        const ask = Detect.risk(command).length > 0 ? I18n.trFor("shelf", "This command may be dangerous. Run it? [y/N]") : "";
        close();
        // In the environment, not argv: the terminal's argv stays readable by every local account
        // (/proc/<pid>/cmdline) while its window is open, its environment only by the user
        Quickshell.execDetached({
            "command": [SessionData.resolveTerminal() || "xterm", "-e", "sh", "-c", runScript, "sh", ask],
            "environment": {
                "SHELF_RUN": command
            }
        });
    }

    // Takes a drop, or the file picker's choice: files, web links (kept as text), then plain text.
    // The store adds each one once it is checked (or copied): gives the ids the rows will have.
    // A secret text goes to the clipboard tab's held secrets instead (store.secret)
    function accept(drop) {
        const urls = (drop.urls ?? []).map(url => url.toString());
        // A file on the shelf already is not added again
        const old = urls.map(url => store.idOfPath(url));
        const ids = urls.map((url, i) => old[i] || store.addFile(url) || store.addText(url));
        if (urls.length === 0 && drop.hasText)
            ids.push(store.addText(drop.text));
        // The rows already there say so; with nothing new, the face shows where the first one is
        const found = old.filter((id, i) => id !== "" && old.indexOf(id) === i);
        if (found.length > 0)
            point(found, old.every(id => id !== ""));
        return ids.filter(id => id !== "");
    }

    // Rows already on the shelf say so a moment (ui/Row.qml); go: the list scrolls to the first
    // and makes it current, which it must not do when something new landed on top
    function point(ids, go) {
        if (go && tab === "shelf")
            selectAsked(store.indexOf(ids[0]));
        here = ids;
        hereFade.restart();
    }
    // Ctrl+V in the face: what the clipboard holds now lands on the shelf, as a drop of it would
    // (accept()). Read from the live selection with wl-paste, not from DMS's history, which keeps
    // no usable file and never sees a private or a password manager's copy. Files are referenced
    // where they are (a video is never read), a picture's bytes go straight to the cache file,
    // a text lands as a dropped text; a secret is never added. Without wl-paste: shelveNewest().
    // With made-up rows shown (mock) the key does nothing: the real shelf is hidden behind them.
    function pasteHere() {
        if (mock || pasting)
            return;
        reading = true;
        const info = words => {
            reading = false;
            ToastService.showInfo(words);
        };
        // A failure wears the error toast, as everywhere in the daemon
        const unread = () => {
            reading = false;
            ToastService.showError(I18n.trFor("shelf", "Could not read the clipboard"));
        };
        // The shelf's rows are in view: a row that lands or pulses is the message, no toast
        const shown = tab === "shelf" && face !== null;
        // ids: the rows on their way; said: the toast where no row shows them ("": said already)
        const land = (types, ids, said) => {
            reading = false;
            if (ids.length === 0)
                return;
            pasted = {
                "serial": selection.serial,
                types,
                ids
            };
            waiting = waiting.concat([{
                    ids,
                    said
                }]);
            landed();
        };
        files.run(Clip.listArgv(), (code, types) => {
            // No wl-paste (127, or -1 without timeout), or one that cannot work here (the
            // watcher gave up): DMS's history
            if (code === -1 || code === 127 || code !== 0 && !selection.available) {
                reading = false;
                return shelveNewest();
            }
            // The compositor never answered
            if (code === 124)
                return unread();
            const pick = Clip.pick(code === 0 ? types : "");
            if (pick.kind === "empty")
                return info(I18n.trFor("shelf", "The clipboard is empty"));
            // A password manager's copy: not even read
            if (pick.kind === "secret")
                return info(I18n.trFor("shelf", "A secret is never put on the shelf"));
            // The same selection again (the watcher counts each new one): its rows say so
            if (pasted && selection.live && pasted.serial === selection.serial && pasted.types === types && pasted.ids.every(id => store.indexOf(id) >= 0)) {
                reading = false;
                point(pasted.ids, true);
                return shown || ToastService.showInfo(I18n.trFor("shelf", "Already on the shelf"));
            }
            if (pick.kind === "image") {
                const name = "image-" + Store.stamp(Date.now()) + "." + Store.extOf(pick.type);
                // The row waits before its save starts: a save that fails at once (store.failed)
                // must find the entry to drop, or the key would stay taken
                const id = store.newId();
                land(types, [id], I18n.trFor("shelf", "Picture put on the shelf"));
                return store.addFrom(name, dest => Clip.saveArgv(pick.type, dest), id);
            }
            files.run(Clip.readArgv(pick.type), (read, out) => {
                const text = String(out ?? "");
                // Before the exit code: a read cut at the cap may end in a failure of its own
                if (Clip.tooLong(text))
                    return info(pick.kind === "files" ? I18n.trFor("shelf", "Too many files copied at once for the shelf") : I18n.trFor("shelf", "This text is too long for the shelf"));
                if (read !== 0)
                    return unread();
                if (pick.kind === "text") {
                    if (text.trim() === "")
                        return info(I18n.trFor("shelf", "The clipboard is empty"));
                    // A held secret, or one the store just took to hold: never a row
                    const id = secrets.heldAs(text) === null ? store.addText(text) : "";
                    if (id === "")
                        return info(I18n.trFor("shelf", "A secret is never put on the shelf"));
                    return land(types, [id], I18n.trFor("shelf", "Text put on the shelf"));
                }
                const urls = Clip.uris(text);
                if (urls.length === 0)
                    return info(I18n.trFor("shelf", "The clipboard is empty"));
                // A sandboxed app's copy names the document portal's stand-ins: the real files land
                const paths = urls.map(url => Outgoing.pathOf(url));
                const stand = paths.filter(path => Clip.portal(path));
                const check = real => {
                    let n = 0;
                    const list = urls.map((url, i) => paths[i] === "" ? url : Clip.portal(paths[i]) ? real[n++] : paths[i]);
                    files.run(Clip.checkArgv(list.filter(at => at.startsWith("/"))), (_, lines) => {
                        const found = Clip.checked(lines, list);
                        // Rows already on the shelf point at themselves (accept): only the new ones wait
                        const known = found.ok.map(url => store.idOfPath(url));
                        const ids = accept({
                            "urls": found.ok
                        });
                        const fresh = ids.filter(id => !known.includes(id));
                        reading = false;
                        const put = fresh.length === 1 ? I18n.trFor("shelf", "File put on the shelf") : I18n.trFor("shelf", "%1 files put on the shelf").arg(fresh.length);
                        // One toast for one key press, whatever the mix. Files that stayed out
                        // are said on the Shelf tab too (no row shows them); alone they keep
                        // their full sentence, beside others a short count each.
                        const gone = found.gone === 0 ? [] : [found.gone === 1 ? I18n.trFor("shelf", "1 gone") : I18n.trFor("shelf", "%1 gone").arg(found.gone)];
                        const denied = found.denied === 0 ? [] : [found.denied === 1 ? I18n.trFor("shelf", "1 unreadable") : I18n.trFor("shelf", "%1 unreadable").arg(found.denied)];
                        const out = gone.concat(denied);
                        if (out.length === 0) {
                            if (fresh.length > 0)
                                land(types, fresh, put);
                            else if (ids.length > 0 && !shown)
                                ToastService.showInfo(I18n.trFor("shelf", "Already on the shelf"));
                            return;
                        }
                        const there = fresh.length > 0 ? [put] : ids.length > 0 ? [I18n.trFor("shelf", "Already on the shelf")] : [];
                        // The rows still land and take the list; "": their toast is this one
                        land(types, fresh, "");
                        if (there.length > 0)
                            ToastService.showInfo(there.concat(out).join(" · "));
                        else if (out.length > 1)
                            ToastService.showError(out.join(" · "));
                        else if (found.gone > 0)
                            ToastService.showError(found.gone === 1 ? I18n.trFor("shelf", "The file is gone") : I18n.trFor("shelf", "%1 files are gone").arg(found.gone));
                        else
                            ToastService.showError(found.denied === 1 ? I18n.trFor("shelf", "No permission to read this file") : I18n.trFor("shelf", "No permission to read %1 files").arg(found.denied));
                    });
                };
                stand.length > 0 ? files.run(Clip.hostArgv(stand), (_, hosts) => check(Clip.hosts(hosts, stand))) : check([]);
            });
        });
    }

    // Ctrl+V where the live clipboard cannot be read (no wl-paste): DMS's newest history entry
    // lands as a drop of it would (accept()),
    // a secret held by the store instead. A held one, a password no pattern knows among them, stays only held.
    // An entry removed and held for undo is skipped: the user deleted it already.
    function shelveNewest() {
        feed.latest(entry => {
            if (entry.isImage)
                return store.addData(entry.data, entry.mimeType);
            const text = Feed.entryText(entry);
            // A copied file comes as its uri-list: the files land, not their URIs as a text
            const urls = entry.mimeType === "text/uri-list" ? text.split("\n").map(l => l.trim()).filter(l => l.startsWith("file://")) : [];
            if (urls.length > 0)
                return accept({ urls });
            if (secrets.heldAs(text) === null)
                store.addText(text);
        }, entry => holds(entry));
    }


    function browse() {
        picker.open();
    }

    // The Island says so each time one of its sheets opens
    function arrive(activityId) {
        if (activityId !== "clipboard")
            return;
        if (!asked)
            tab = "clipboard";
        asked = false;
    }

    function contentOf(node) {
        if (!node)
            return null;
        if (node.clipboardExpandedComponent !== undefined)
            return node;
        const kids = node.children ?? [];
        for (let i = 0; i < kids.length; i++) {
            const found = contentOf(kids[i]);
            if (found)
                return found;
        }
        return null;
    }

    // Every internal the shelf leans on, checked on each Island before it touches one:
    // after a DMS update that renames one, that Island keeps its own clipboard. Without
    // DMS's clipboard services the clipboard tab could neither list nor paste: same.
    function fits(host, content) {
        const c = host?.islandController;
        const services = mock || typeof dms?.sendRequest === "function" && typeof clipboard?.pasteEntry === "function";
        return services && !!host?.surface?.inputMaskItem && ["requestActivity", "requestCollapse", "markVisualsReady", "setVisualsReady"].every(f => typeof c?.[f] === "function") && typeof c.sessionStarted?.connect === "function" && typeof c.expanded === "boolean" && typeof c.activeActivity === "string" && !!c.destinationState?.clipboard && !!content?.controller && typeof PopoutService.routeToIsland === "function" && typeof PopoutService.closeClipboardHistory === "function";
    }

    // A shelf face, ours or the one of the shelf this one replaces (plugin reload)
    function ours(component) {
        // After a plugin reload the url ends in "?revision=N"
        return String(component?.url ?? "").split("?")[0].endsWith("/ShelfDaemon.qml");
    }

    function take() {
        const hosts = Object.values(IslandHostRegistry.hosts ?? {});
        // An Island that left (screen unplugged) takes its entry along
        taken = taken.filter(t => {
            if (hosts.includes(t.host))
                return true;
            try {
                t.drop.destroy();
            } catch (e) {}
            return false;
        });
        if (usbLent && !taken.includes(usbLent.t)) {
            usbLent = null;
            hideUsb();
        }
        let misses = 0;
        for (const host of hosts) {
            if (gaveUp || windowForced || taken.some(t => t.host === host))
                continue;
            const content = contentOf(host?.surface);
            if (!fits(host, content)) {
                misses++;
                continue;
            }
            // On a plugin reload the old shelf may still own the face: its drop zone holds DMS's own
            const handed = Array.from(host.surface.inputMaskItem.children).find(c => c.shelfOriginal !== undefined)?.shelfOriginal;
            const current = content.clipboardExpandedComponent;
            const original = handed ?? (ours(current) ? null : current);
            // A new array, not push(): takesSideButtons is bound to taken and only sees a reassignment
            taken = taken.concat([{
                "host": host,
                "content": content,
                "original": original,
                "controller": host.islandController,
                "drop": dropZone.createObject(host.surface.inputMaskItem, {
                    "controller": host.islandController,
                    "shelfOriginal": original
                })
            }]);
            content.clipboardExpandedComponent = faceComponent;
            host.islandController.sessionStarted.connect(root.arrive);
            // Mod+V asks the Island through DMS's own path, not through ask(): the watchdog
            // learns of that request here
            host.islandController.destinationRevisionChanged?.connect(root.watch);
        }
        incompatible = misses;
        hosted = taken.length;
        // An Island that came while a format or a flash runs shows it too
        if (pillOn)
            formatPill();
    }

    function giveBack() {
        hideUsb();
        giveUsb();
        givePill();
        for (const t of taken) {
            try {
                t.controller.sessionStarted.disconnect(root.arrive);
                t.controller.destinationRevisionChanged?.disconnect(root.watch);
                // A newer shelf that took the face already keeps it
                if (t.original && t.content.clipboardExpandedComponent === faceComponent)
                    t.content.clipboardExpandedComponent = t.original;
                t.drop.destroy();
            } catch (e) {} // the Island left first (screen unplugged)
        }
        taken = [];
        hosted = 0;
    }

    // Asks an Island for its clipboard sheet and keeps the tab the shelf chose.
    // The Island answers at once, or later when the sheet still has to load
    // (pending), or never when that sheet is already open. Gives the request's answer.
    function ask(request) {
        asked = true;
        const ok = request();
        const pending = taken.some(t => t.controller.destinationState.clipboard.pending);
        asked = asked && pending;
        watch();
        return ok;
    }

    // A clipboard sheet is pending and no face has built yet: the watchdog keeps an eye on it
    function watch() {
        if (face || watchdog.running || !taken.some(t => t.controller.destinationState.clipboard.pending))
            return;
        watchdog.misses = 0;
        watchdog.start();
    }

    // DMS picks the Island of the focused screen, as it does for Mod+V
    // A USB drive just plugged (store/PlaceStore.qml), or just mounted by a click: the Island
    // opens a little on its card (ui/UsbCard.qml), or a notification says it where no Island
    // can. Not mounted: Mount (read-only unless trusted), Trust and mount, Ignore; mounted: Open
    // and Eject. A trusted drive's files open at once when the settings say so; nothing else
    // opens by itself.
    function plugged(drive) {
        // Its partitions come and go while it is formatted: the sheet has the screen
        if (formatter.working)
            return;
        if (drive.mount !== "" && Drive.trusted(settings.usbTrusted, drive) && settings.usbOpen === true)
            return openUsb();
        if (settings.usbNotify === false)
            return;
        if (!showUsb(drive))
            notifyUsb(drive);
    }

    // How a drive's state is said: { kind, icon, words }
    function usbState(drive) {
        const state = (kind, icon, words) => ({ kind, icon, words });
        if (drive.mount !== "")
            return usbRo === drive.dev ? state("mounted", "lock", I18n.trFor("shelf", "Mounted read-only")) : state("mounted", "check_circle", I18n.trFor("shelf", "Mounted"));
        // Nothing on it to mount: said as a drive Shelf does not mount, which leaves Format… and Ignore
        if (Drive.bare(drive) !== "")
            return Drive.bare(drive) === "locked" ? state("unsupported", "lock", I18n.trFor("shelf", "Encrypted")) : state("unsupported", "block", I18n.trFor("shelf", "Not formatted"));
        if (!Drive.allowed(drive))
            return state("unsupported", "block", I18n.trFor("shelf", "Not mounted: %1 not supported").arg(drive.fstype));
        if (Drive.trusted(settings.usbTrusted, drive))
            return state("trusted", "verified_user", I18n.trFor("shelf", "Trusted drive"));
        return state("unknown", "shield", I18n.trFor("shelf", "Unknown drive"));
    }

    // What a drive offers, first the one most wanted: [{ id, icon, words }]. No Mount for a file
    // system Shelf does not mount; no trust for one with no UUID to know it by again.
    function usbChoices(drive) {
        const choice = (id, icon, words) => ({ id, icon, words });
        const ignore = choice("ignore", "", I18n.trFor("shelf", "Ignore"));
        if (drive.mount !== "")
            return [choice("open", "folder_open", I18n.trFor("shelf", "Open")), choice("eject", "eject", I18n.trFor("shelf", "Eject"))];
        if (!Drive.allowed(drive))
            return [ignore];
        if (Drive.trusted(settings.usbTrusted, drive))
            return [choice("mount", "usb", I18n.trFor("shelf", "Mount")), ignore];
        return [choice("mount", "lock", I18n.trFor("shelf", "Mount read-only"))].concat((drive.uuid ?? "") !== "" ? [choice("trust", "verified_user", I18n.trFor("shelf", "Trust and mount"))] : [], [ignore]);
    }

    // What the Island's card offers: those, then "Format…" for a drive on USB, whatever it
    // holds (the notification keeps to the first ones)
    // tone: the first is the one most wanted (the group fills it); Ignore stays quiet beside a
    // Mount, Format… always (ui/ActionGroup.qml)
    function usbCardChoices(drive) {
        return usbChoices(drive).concat(drive.tran === "usb" ? [{
                "id": "format",
                "icon": "",
                "words": I18n.trFor("shelf", "Format…")
            }] : []).map((c, i) => Object.assign({
                "tone": c.id === "format" ? "quiet" : c.id === "ignore" ? (i === 0 ? "tonal" : "quiet") : ""
            }, c));
    }

    // A choice of the card or of the notification, on that drive. A mount that worked shows
    // the drive again, mounted: the same card turns to Open and Eject.
    function usbAct(id, drive) {
        // Only the drive the card shows: an old card opens, formats or ejects nothing once another
        // stick took its place
        const same = places.usb?.dev === drive.dev && places.usb.uuid === drive.uuid;
        if ((id === "open" || id === "format" || id === "eject") && !same)
            return;
        if (id === "open")
            openUsb();
        else if (id === "format")
            formatAsk();
        else if (id === "eject") {
            hideUsb();
            places.eject();
        } else if (id === "trust" || id === "mount") {
            if (usbBusy)
                return;
            if (id === "trust")
                trust(drive);
            const ro = !Drive.trusted(settings.usbTrusted, drive);
            usbBusy = true;
            places.mountUsb(ok => {
                usbBusy = false;
                if (!ok)
                    return;
                usbRo = ro ? places.usb.dev : "";
                plugged(places.usb);
            }, drive);
        } else
            hideUsb();
    }

    // The Island of the focused screen, when it hosts the shelf, is closed and has the power
    // menu internals the card leans on; null otherwise (an Island open on something keeps it)
    function usbIsland() {
        const focused = typeof CompositorService?.getFocusedScreen === "function" ? CompositorService.getFocusedScreen()?.name ?? "" : "";
        const free = taken.filter(t => {
            const c = t.controller;
            return !c.expanded && t.content.powerMenuExpandedComponent !== undefined && !!c.destinationState?.powermenu && ["setPowerMenuContentWidth", "setDestinationContentHeight"].every(f => typeof c[f] === "function");
        });
        return free.find(t => t.host.screen?.name === focused) ?? free[0] ?? null;
    }

    // The card on an Island: true when one shows it. The Island's power menu slot holds the
    // card until it closed (giveUsb); a drive shown while the card is there only changes it.
    function showUsb(drive) {
        // A new file's card gives way to the drive's
        if (newCard)
            hideUsb();
        return lend(usbFace, true, () => usbCard = drive);
    }

    // The slot lent to a card's `face`, and the sheet opened on it; `set` names what it shows.
    // keys: the card takes the keyboard, so Escape closes it (a drive's does, a new file's never)
    function lend(face, keys, set) {
        try {
            // The slot is still lent from the last card, and that Island went on to something
            // else, or the last card was of the other sort
            if (usbLent && (usbLent.face !== face || usbLent.t.controller.expanded && usbLent.t.controller.activeActivity !== "powermenu"))
                giveUsb();
            const lent = usbLent ?? {
                "t": usbIsland()
            };
            if (!lent.t)
                return false;
            const c = lent.t.controller;
            if (!usbLent) {
                lent.original = lent.t.content.powerMenuExpandedComponent;
                lent.face = face;
                lent.t.content.powerMenuExpandedComponent = face;
            }
            usbBack.stop();
            usbLent = lent;
            set();
            // With the keyboard, so Escape closes it; the card itself gives no button the focus
            if (!(c.expanded && c.activeActivity === "powermenu") && !c.requestActivity("powermenu", true, keys)) {
                hideUsb();
                giveUsb();
                return false;
            }
            if (!usbShown)
                usbGuard.restart();
            return true;
        } catch (e) {
            // An internal went missing (a DMS update): the notification says it instead
            hideUsb();
            giveUsb();
            return false;
        }
    }

    // The card goes: its sheet closes if it is still the Island's, and the slot is given back
    // once the sheet has folded (the card stays drawn while it does)
    function hideUsb() {
        usbCard = null;
        newCard = null;
        usbBusy = false;
        usbShown = false;
        usbGuard.stop();
        if (!usbLent)
            return;
        try {
            const c = usbLent.t.controller;
            // Asked for and not built yet: the request goes too, or the power menu would open in its place
            if (c.expanded && c.activeActivity === "powermenu" || c.destinationState.powermenu.pending)
                c.requestCollapse();
        } catch (e) {} // the Island left first (screen unplugged)
        usbBack.restart();
    }

    // A format runs (run/Format.qml), or a flash (run/Flash.qml): every closed Island that hosts
    // the shelf folds to a pill with its step and its wave, in the clipboard's compact slot, the
    // shelf's own (a click on it opens the shelf). Something else that takes the Island (the
    // launcher, a notification) has it, and the pill comes back once it folds home. Done or
    // failed: the pill folds home, and DMS's own pill is given back once it has. In dot mode the Island draws its dot instead of
    // any pill: left alone.
    function formatPill() {
        if (!pillOn) {
            pillLent.forEach(l => {
                try {
                    const c = l.t.controller;
                    // A click on the pill still building the shelf: a fold would drop that open
                    if (!c.expanded && c.activeActivity === "clipboard" && !c.destinationState?.clipboard?.pending)
                        c.requestCollapse();
                } catch (e) {} // the Island left first (screen unplugged)
            });
            if (pillLent.length > 0)
                pillBack.restart();
            return;
        }
        pillBack.stop();
        for (const t of taken) {
            try {
                const c = t.controller;
                // Not in fits(): only the pill leans on these, and an Island without them keeps its own face
                if (t.content.clipboardCompactComponent === undefined || typeof c.setDestinationContentLength !== "function" || c.dotMode === true)
                    continue;
                if (!pillLent.some(l => l.t === t)) {
                    pillLent = pillLent.concat([{
                            "t": t,
                            "original": t.content.clipboardCompactComponent
                        }]);
                    t.content.clipboardCompactComponent = pillFace;
                }
                if (!c.expanded && (c.activeActivity === "home" || c.activeActivity === "media"))
                    c.requestActivity("clipboard", false, false);
            } catch (e) {} // an internal went missing (a DMS update): that Island shows what it had
        }
    }

    // The compact clipboard slots get DMS's own pill back, unless something else took one since
    function givePill() {
        pillBack.stop();
        pillLent.forEach(l => {
            try {
                if (l.t.content.clipboardCompactComponent === pillFace)
                    l.t.content.clipboardCompactComponent = l.original;
            } catch (e) {}
        });
        pillLent = [];
    }

    // The Island under a pill: its controller, found up the pill's parents (the Island loads the
    // pill inside the content the slot belongs to)
    function pillController(item) {
        for (let p = item; p; p = p.parent) {
            const l = pillLent.find(l => l.t.content === p);
            if (l)
                return l.t.controller;
        }
        return null;
    }

    // The power menu slot gets DMS's own face back, unless something else took it since
    function giveUsb() {
        usbBack.stop();
        const lent = usbLent;
        usbLent = null;
        try {
            if (lent && lent.t.content.powerMenuExpandedComponent === lent.face)
                lent.t.content.powerMenuExpandedComponent = lent.original;
        } catch (e) {}
    }

    // Where no Island can show the card: a notification (dms notify waits for the button and
    // prints its name). The drive's make and size show under its label, so a label copied from
    // another stick shows; once mounted the body says so too, or DMS drops it as a repeat of
    // the first (same app, title and body within 5 s).
    function notifyUsb(drive) {
        const state = usbState(drive);
        const body = Drive.markup(drive.make + " · " + Parse.size(drive.size)) + (state.kind === "mounted" || state.kind === "unsupported" ? "\n" + Drive.markup(state.words) : "");
        const actions = state.kind === "unsupported" ? [] : usbChoices(drive).reduce((all, c) => all.concat(["-A", c.id + "=" + c.words]), []);
        places.run(["dms", "notify", "-a", "Shelf", "-i", "drive-removable-media"].concat(actions, ["--", Drive.markup(drive.name), body]), (code, out) => {
            if (out.trim() !== "")
                usbAct(out.trim(), drive);
        });
    }

    function usbLeft() {
        const c = usbLent?.t.controller;
        if (usbShown && c && !(c.expanded && c.activeActivity === "powermenu"))
            hideUsb();
    }

    // The drive is kept on the Places page's trusted list: mounted read-write from now on
    function trust(drive) {
        const list = Keys.value("usbTrusted", Drive.trust(settings.usbTrusted, drive));
        settings = Object.assign({}, settings, {
            "usbTrusted": list
        });
        if (typeof pluginService?.savePluginData === "function")
            pluginService.savePluginData(pluginId, "usbTrusted", list);
    }

    // The card goes with it: at once, or, while the Island still builds the shelf's face, when
    // that face takes the sheet (folding now would cancel the request)
    function openUsb() {
        places.open("usb");
        open("shelf", false);
        if (!asked)
            hideUsb();
    }

    // DMS asks for a password (pkexec, udisks...) in a plain window, which the Island and the
    // shelf's sheet (layer surfaces) always cover: the shelf steps aside, as DMS's Control Center
    // does, and comes back on its tab once the prompt is gone
    readonly property bool asking: PopoutService.polkitAuthModal?.visible ?? false
    property string askedTab: ""
    onAskingChanged: {
        if (asking && shownNow()) {
            askedTab = tab;
            close();
        } else if (!asking && askedTab !== "") {
            const t = askedTab;
            askedTab = "";
            open(t, false);
        }
    }

    function onIslandNow() {
        return taken.some(t => t.controller.expanded && t.controller.activeActivity === "clipboard");
    }

    function shownNow() {
        return onIslandNow() || fallback.shouldBeVisible || PopoutService.clipboardHistoryModal?.shouldBeVisible === true;
    }

    function open(wanted, toggle) {
        const onIsland = onIslandNow();
        const shown = shownNow();
        const same = shown && tab === wanted;
        tab = wanted === "clipboard" ? "clipboard" : "shelf";
        if (same && toggle) {
            close();
            return "SHELF_OK";
        }
        // Already on an Island: the tab switch is enough, routing would build a second face on
        // the focused screen's Island
        if (onIsland)
            return "SHELF_OK";
        // Never a toggle: on the other tab it would close the sheet instead of switching. The
        // window when it already shows, so a tab switch stays in it.
        const route = () => ask(() => PopoutService.routeToIsland("clipboard", null, false));
        if (settings.host === "island") {
            // Never the window: no Island to route to gives DMS's own clipboard
            if (!route())
                PopoutService.openClipboardHistory();
        } else if (Host.useWindow(windowForced || fallback.shouldBeVisible, hosted, route))
            fallback.openOn(null);
        return "SHELF_OK";
    }

    ShelfWindow {
        id: fallback

        daemon: root
    }

    DropStrip {
        window: fallback
        active: root.hosted === 0 && root.settings.host !== "island"
    }

    FileBrowserModal {
        id: picker

        browserTitle: I18n.trFor("shelf", "Add to the shelf")
        bucket: "shelf"
        multiple: true
        onAccepted: paths => {
            root.accept({
                "urls": paths
            });
            root.open("shelf", false);
        }
    }

    // "Flash to USB"'s confirmation, over the Island as DMS's own clipboard sheet shows its
    // "Clear all": the Island lets go of the keyboard while it shows, and gets it back after
    ConfirmModal {
        id: confirm

        useOverlayLayer: true
        onShouldBeVisibleChanged: {
            const held = root.face?.held ?? null;
            if (held)
                held.keyboardYielded = shouldBeVisible;
            if (!shouldBeVisible)
                Qt.callLater(() => root.face?.focusFace());
        }
    }

    // "Format…"'s sheet, over the screen
    FormatSheet {
        id: formatSheet

        daemon: root
    }

    // The row menu's "Save a copy…": a folder, then saveIn()
    FileBrowserModal {
        id: saver

        browserTitle: I18n.trFor("shelf", "Save a copy in")
        bucket: "shelf"
        folderMode: true
        onAccepted: paths => {
            root.saveIn(paths[0] ?? "");
            // Back on the tab it was asked from (the QR code's Save as PNG…: either tab)
            root.open(root.tab, false);
        }
    }

    // The pane's "Find…": the file a missing row stands for, now somewhere else (foundFile())
    FileBrowserModal {
        id: finder

        browserTitle: I18n.trFor("shelf", "Find the missing file")
        bucket: "shelf"
        onAccepted: paths => {
            root.foundFile(paths[0] ?? "");
            root.open("shelf", false);
        }
    }

    // Lives as long as the daemon, so the drag of a shelf row outlives the face
    Item {
        id: carrier

        // A row's picture under the pointer at its icon; each grab sets it again, so a row
        // dragged after the Bar's hand does not keep the hand's centre
        readonly property point spot: Qt.point(28, 28)

        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.hotSpot: spot
        Drag.onDragFinished: action => root.release(action)
    }

    Component {
        id: faceComponent

        ShelfFace {
            daemon: root
        }
    }

    Component {
        id: usbFace

        UsbCard {
            daemon: root
            controller: root.usbLent?.t.controller ?? null
        }
    }

    Component {
        id: newFace

        NewCard {
            daemon: root
            controller: root.usbLent?.t.controller ?? null
        }
    }

    Component {
        id: pillFace

        FormatPill {
            daemon: root
            controller: root.pillController(parent)
        }
    }

    Connections {
        target: root

        function onPillOnChanged() {
            root.formatPill();
        }
        // A drag starts: a new file's card is in its way
        function onDraggingChanged() {
            if (root.dragging && root.newCard)
                root.hideUsb();
        }
        function onGrabbedChanged() {
            if (root.grabbed !== null && root.newCard)
                root.hideUsb();
        }
        // The file can no longer come back from the Trash (the wait is over, or another
        // removal took its place): its card has nothing left to say
        // (a turn later: folding it changes the very state that says so)
        function onNewStateChanged() {
            Qt.callLater(() => {
                if (root.newState === "gone")
                    root.hideUsb();
            });
        }
        function onUndoPausedChanged() {
            if (root.undo === null)
                return;
            root.undoPaused ? undoTimer.stop() : undoTimer.restart();
        }
    }

    // A job's row changed (added, its progress, its end): the flash running is read again. Jobs
    // lists a job before it holds it as live, hence the next turn on an added row.
    function flashLook() {
        const j = Object.values(jobs.live).find(j => j.choice === usb.writer || j.choice === usb.verifier);
        const i = j ? jobs.indexOf(j.id) : -1;
        flashing = i < 0 ? null : {
            "label": jobs.items.get(i).label,
            "drive": j.opts.drive?.name ?? "",
            "progress": jobs.items.get(i).progress
        };
    }

    Connections {
        target: jobs.items

        function onRowsInserted() {
            Qt.callLater(root.flashLook);
        }
        function onDataChanged() {
            root.flashLook();
        }
        function onRowsRemoved() {
            root.flashLook();
        }
    }

    // An Island that folds home while a format or a flash runs gets the pill back
    Instantiator {
        model: root.pillLent

        delegate: Connections {
            required property var modelData

            target: modelData.t.controller
            ignoreUnknownSignals: true

            function onExpandedChanged() {
                if (root.pillOn)
                    root.formatPill();
            }
            function onActiveActivityChanged() {
                if (root.pillOn)
                    root.formatPill();
            }
        }
    }

    // What the Island lending its slot does with it: the card's sheet opened, or it closed or
    // went to something else (a click outside, Escape, the launcher) and the card goes. The
    // power menu asked for while the slot is still ours, the card gone: it gets its face at once.
    Connections {
        target: root.usbLent?.t.controller ?? null

        function onSessionStarted(activityId) {
            if (activityId !== "powermenu")
                return;
            if (!root.usbCard && !root.newCard)
                return root.giveUsb();
            root.usbShown = true;
            usbGuard.stop();
        }
        function onExpandedChanged() {
            root.usbLeft();
        }
        function onActiveActivityChanged() {
            root.usbLeft();
        }
    }

    // The drive pulled, or another one in its place: its card goes
    Connections {
        target: places

        function onUsbChanged() {
            const now = places.usb;
            if (root.usbCard && (now?.dev !== root.usbCard.dev || now.uuid !== root.usbCard.uuid))
                root.hideUsb();
            if (!now)
                root.usbRo = "";
        }
    }

    // The card rests a while, then the Island folds; the pointer on the Island keeps it
    Timer {
        id: usbRester

        interval: root.usbRest
        // (a new file's card stays while its name is typed or its menu is open, and for as
        // long as its Undo lasts: it folds with the Trash's wait then)
        running: root.usbShown && !root.usbBusy && !root.newHeld && !root.newCard?.trashed && root.usbLent?.t.controller.pointerInside !== true
        onTriggered: root.hideUsb()
    }

    // A card that never opened (its face failed to build) must not keep the power menu's
    // slot: the notification says the drive instead
    Timer {
        id: usbGuard

        interval: 3000
        onTriggered: {
            const drive = root.usbCard;
            root.hideUsb();
            root.giveUsb();
            if (drive)
                root.notifyUsb(drive);
        }
    }

    // The pill has folded home by then
    Timer {
        id: pillBack

        interval: 700
        onTriggered: root.givePill()
    }

    // The sheet has folded by then
    Timer {
        id: usbBack

        interval: 700
        onTriggered: root.giveUsb()
    }

    Component {
        id: dropZone

        DropArea {
            required property var controller
            // DMS's own clipboard face, for the shelf that replaces this one on a plugin reload
            property var shelfOriginal: null

            function track(drag) {
                if (!root.face)
                    return;
                const at = mapToItem(root.face, drag.x, drag.y);
                root.face.dragAt(at.x, at.y);
            }

            anchors.fill: parent
            onEntered: drag => {
                root.dragEnter(drag);
                root.ask(() => controller.requestActivity("clipboard", true, false));
                track(drag);
            }
            onPositionChanged: drag => track(drag)
            // A row on its way to another app: the Island gets out of the way
            onExited: root.dragLeave(() => PopoutService.closeClipboardHistory())
            onDropped: drop => root.dragDrop(drop)
        }
    }

    Component {
        id: sampler

        ColorQuantizer {
            id: eye

            depth: 2
            rescaleSize: 64
            // A picture Qt cannot read never gives a colour: its sampler goes after a while
            property Timer expiry: Timer {
                interval: 10000
                running: true
                onTriggered: eye.destroy()
            }
        }
    }

    // A face that failed to build leaves the request pending and the clipboard dead:
    // DMS gets its own face back and the sheet is asked for once more. The Island loads
    // the face asynchronously and a cold first build can pass 1.5 s: one more wait first.
    Timer {
        id: watchdog

        property int misses: 0

        interval: 1500
        onTriggered: {
            if (root.face || !root.taken.some(t => t.controller.destinationState.clipboard.pending))
                return;
            if (++misses < 2)
                return restart();
            root.gaveUp = true;
            root.giveBack();
            ToastService.showError(I18n.trFor("shelf", "The shelf could not open: the clipboard is back to normal"));
            PopoutService.openClipboardHistory();
        }
    }

    // The other app has read the drag by then; the portal job can go
    Timer {
        id: portalStop

        interval: 5000
        onTriggered: root.unprepare()
    }

    // Starts the drag grab() set up, once the row's handler has returned; not one that already ended
    Timer {
        id: lift

        interval: 0
        onTriggered: {
            if (root.grabbed)
                carrier.Drag.active = true;
        }
    }

    // How long a removal waits for Ctrl+Z
    Timer {
        id: undoTimer

        interval: root.undoMs
        onTriggered: root.commit()
    }

    // Leaves the finished tile on screen long enough to be read
    Timer {
        id: settle

        interval: 1300
        onTriggered: root.acted = null
    }

    // Takes the "dropped" check, and a new entry's "copied" one (check()), away again
    Timer {
        id: flash

        interval: 1400
        onTriggered: {
            const words = [I18n.trFor("shelf", "Dropped"), I18n.trFor("shelf", "Copied")];
            for (const model of [store.items, mockShelf, mockClips, feed.rows])
                for (let i = 0; i < model.count; i++)
                    if (words.includes(model.get(i).done))
                        model.setProperty(i, "done", "");
        }
    }

    // A transform's entry the history never listed (private mode, a search that hides it): said
    Timer {
        id: offerWait

        interval: 2000
        onTriggered: {
            root.offered = 0;
            ToastService.showInfo(I18n.trFor("shelf", "Copied"));
        }
    }

    // Each page the history answers may hold a transform's entry (spot())
    Connections {
        target: feed
        enabled: root.offered > 0

        function onLoadingChanged() {
            if (!feed.loading)
                Qt.callLater(root.spot);
        }
    }

    // Moves the work forward: a real job's progress onto its row, the made-up actions and the
    // life of the made-up secrets. The made-up work and the countdowns run face open or not,
    // motion on or off: they are state, not animation. A real job's progress is copied only while
    // a face is open; one opening catches up on the next tick. A real job ends through finish(), never here.
    Timer {
        objectName: "tick"
        interval: 50
        repeat: true
        running: root.working && (root.ticking || root.face !== null)
        onTriggered: {
            let left = false;
            let own = false;
            for (const model of [store.items, mockShelf, mockClips]) {
                for (let i = model.count - 1; i >= 0; i--) {
                    const row = model.get(i);
                    if (row.op !== "" || row.ttl > 0)
                        left = true;
                    if (row.ttl > 0)
                        own = true;
                    if (row.op !== "") {
                        const at = model === store.items && root.jobOf[row.id] ? root.jobs.indexOf(root.jobOf[row.id].job) : -1;
                        // A cloud send, or one waiting for the accounts, ends through cloudTo() or sent()
                        const sending = model === store.items && root.cloudOf[row.id] !== undefined;
                        const up = sending ? root.cloud.indexOf(root.cloudOf[row.id].id) : -1;
                        // -1: the tool tells no progress, and the row says so
                        const progress = at >= 0 ? root.jobs.items.get(at).progress : sending ? (up >= 0 ? root.cloud.items.get(up).progress : 0) : row.progress + interval / 3000;
                        if (at < 0 && !sending)
                            own = true;
                        const mine = root.acted && root.acted.model === model && root.acted.id === row.id;
                        if (mine)
                            root.actedProgress = Math.min(1, progress);
                        if (model === store.items && root.inBatch(row.id))
                            root.batch = Batch.moved(root.batch, row.id, progress);
                        // A made-up row's action ends here, quietly: it ran nothing
                        if (at >= 0 || sending || progress < 1)
                            model.setProperty(i, "progress", progress);
                        else
                            root.ended(model, i, row.id, row.next, row.nextOk, false);
                    }
                    if (row.ttl > 0) {
                        if (row.left <= 0)
                            model.remove(i);
                        else
                            model.setProperty(i, "left", row.left - interval / 1000);
                    }
                }
            }
            root.working = left;
            root.ticking = own;
        }
    }

    // The held secrets' countdowns, only while someone can see them
    Timer {
        interval: 100
        repeat: true
        triggeredOnStart: true
        running: root.face !== null && feed.top > 0
        onTriggered: {
            for (let i = 0; i < feed.top; i++) {
                const at = secrets.indexOf(root.heldId(feed.rows.get(i).id));
                if (at >= 0)
                    feed.rows.setProperty(i, "left", Math.max(0, (secrets.items.get(at).deadline - Date.now()) / 1000));
            }
        }
    }

    Connections {
        target: secrets.items

        function onCountChanged() {
            root.mirror();
        }
    }

    Connections {
        target: feed

        function onQueryChanged() {
            root.mirror();
        }
    }

    Connections {
        target: feed.rows

        function onDataChanged() {
            root.unveil();
        }
    }

    Connections {
        target: store.items

        function onCountChanged() {
            root.landed();
        }
        // An item leaving the shelf takes its action record along
        function onRowsAboutToBeRemoved(parent, first, last) {
            const gone = [];
            for (let i = first; i <= last; i++)
                gone.push(store.items.get(i).id);
            root.details = Details.drop(root.details, gone);
        }
    }

    // A ticked row that left (removed, expired, cleared) leaves the stack. A clipboard search
    // takes rows out of the model too: their ticks wait for it to clear.
    Connections {
        target: root.tabItems
        enabled: root.ticks.length > 0

        function onRowsRemoved() {
            if (root.tabItems !== feed.rows || feed.query === "")
                root.ticks = Stack.prune(root.ticks, root.rowsOf(root.tabItems));
        }
    }

    // While the queue is on: a new entry joins it, one that leaves before its paste goes. A held
    // secret leaves when its time is up; any row leaves the model on a search too, so it is let
    // go only when no search is on or its secret is gone.
    Connections {
        target: feed.rows
        enabled: root.queue.on

        function onRowsInserted(parent, first, last) {
            const ids = [];
            for (let i = first; i <= last; i++)
                ids.push(feed.rows.get(i).id);
            root.fresh = root.fresh.concat(ids);
            Qt.callLater(root.enqueue);
        }
        function onRowsAboutToBeRemoved(parent, first, last) {
            for (let i = first; i <= last; i++) {
                const id = feed.rows.get(i).id;
                if (feed.query === "" || id < 0 && secrets.indexOf(root.heldId(id)) < 0)
                    root.queue = Queue.drop(root.queue, id);
            }
        }
    }

    Connections {
        target: IslandHostRegistry

        function onHostsChanged() {
            root.take();
        }
    }

    IpcHandler {
        target: "shelf"

        // "New files" as it stands, as JSON: the offers, the folders watched, the files that
        // wait to be whole, and the file the Island's card shows
        function news(): string {
            return JSON.stringify({
                "offers": arrivals.list,
                "watching": arrivals._dirs,
                "waiting": Object.keys(arrivals._state.pending),
                "card": root.newCard,
                "shown": root.usbShown
            });
        }

        // The new file's card on the Island turns its name into a field, as a click on the
        // name does: for a key the user binds (the card never takes the keys by itself)
        function renameNew(): string {
            if (!root.newCard || !root.usbShown || root.newCard.trashed)
                return "SHELF_NO_CARD";
            root.renameAsked();
            return "SHELF_OK";
        }

        function open(tab: string): string {
            return root.open(tab, false);
        }

        function toggle(tab: string): string {
            return root.open(tab, true);
        }

        // Made-up rows on both tabs for previews and checks, shown instead of the real ones
        function mock(state: string): string {
            if (state !== "on" && state !== "off")
                return "SHELF_USAGE: mock on|off";
            root.mock = state === "on";
            return "SHELF_OK";
        }

        function reset(): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.seed();
            return "SHELF_OK";
        }

        // Starts one made-up action on three shelf rows, to watch progress and both results
        function demo(): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.seed();
            root.open("shelf", false);
            [1, 2, 4].forEach(i => root.run(root.shelfItems, i, Actions.quick[root.shelfItems.get(i).kind][i === 4 ? 2 : 0], ""));
            return "SHELF_OK";
        }

        // Shows or hides the preview of the current row, as the space bar does
        function preview(): string {
            if (!root.face)
                return "SHELF_CLOSED";
            root.face.previewing = !root.face.previewing;
            return "SHELF_OK";
        }

        // Mockup only: shows that row in the pane
        function show(index: string): string {
            root.face?.show(parseInt(index));
            return "SHELF_OK";
        }

        // Mockup only: pretends the first shelf row was dropped on its first tile
        function act(): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            root.open("shelf", false);
            const action = Actions.tiles(root.shelfItems.get(0).kind)[0];
            root.run(root.shelfItems, 0, action, action.choices[0] ?? "", true);
            return "SHELF_OK";
        }

        // Mockup only: pretends a drag of that kind is at x, y of the face; an empty kind ends it
        function fake(kind: string, x: string, y: string): string {
            root.dragKind = kind;
            root.dragging = kind !== "";
            root.face?.dragAt(parseInt(x), parseInt(y));
            return "SHELF_OK";
        }

        // Reloads the whole shell: a plugin reload keeps the old ShelfFace.qml and Actions.js
        function refresh(): string {
            Quickshell.reload(false);
            return "SHELF_OK";
        }

        // Private mode: for the minutes set the clipboard history keeps nothing (on), or no more (off)
        function private(state: string): string {
            if (state === "on")
                root.privateStart();
            else if (state === "off")
                root.privateEnd();
            else
                return "SHELF_USAGE: private on|off";
            return "SHELF_OK";
        }

        function status(): string {
            const drop = root.taken[0]?.drop;
            return JSON.stringify({
                "islands": root.taken.length,
                "incompatible": root.incompatible,
                "gaveUp": root.gaveUp,
                "mock": root.mock,
                "open": root.takesSideButtons,
                "window": fallback.shouldBeVisible,
                "tab": root.tab,
                "faceLive": root.face !== null,
                "faceSize": root.face ? [root.face.width, root.face.height] : null,
                "dropSize": drop ? [drop.width, drop.height] : null,
                "entries": root.feed.total,
                "private": root.privateOn,
                "privateMinutes": root.privateMinutes,
                // run/Rclone.qml: "off", "starting" or "up"
                "rcd": rcServer.state
            });
        }

        // Saves a picture of the shelf's own face, never of the screen, and only of made-up rows.
        // It takes a bare name and writes only into Shelf's cache folder, answering the path:
        // a path from the command line could overwrite any file of the user's. The "grab-" prefix keeps
        // it off a shelved file's copy, named <id>-<name> with an id starting with "i".
        function grab(name: string): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            if (!/^[\w-]+\.png$/.test(name))
                return "SHELF_USAGE: grab NAME.png";
            if (!root.face)
                return "SHELF_CLOSED";
            const path = root.store.cacheRoot + "/grab-" + name;
            root.face.grabToImage(result => result.saveToFile(path));
            return path;
        }

        // The paste queue: start it (kept as it is when on), stop it, paste its next entry into
        // the focused app, or its counts as JSON (never an entry's text)
        function queue(action: string): string {
            if (action === "start") {
                if (!root.queue.on)
                    root.startQueue();
                return "SHELF_OK";
            }
            if (action === "stop") {
                root.stopQueue();
                return "SHELF_OK";
            }
            if (action === "next")
                return root.queueNext() ? "SHELF_OK" : "SHELF_QUEUE_EMPTY";
            if (action === "status")
                return JSON.stringify({
                    "on": root.queue.on,
                    "next": root.queued ? root.queue.at + 1 : 0,
                    "total": root.queue.items.length
                });
            return "SHELF_USAGE: queue start|stop|next|status";
        }

        // The USB drive that is there is read again and shown as one just plugged: its card back
        // after Ignore, without unplugging. Mounts nothing, and waits as a plug does while locked
        function usb(): string {
            places.usbSeen = "";
            places.glance(true);
            return "SHELF_OK";
        }

        // Mockup only: the Island's format pill as a format would show it, nothing run and no drive
        // touched: a step of core/Format.js (unmount, erase, table, format, unlock, mount) and its
        // share 0 to 100, "" for none; the step "off" ends it
        function formatting(step: string, share: string): string {
            if (!root.mock)
                return "SHELF_MOCK_ONLY";
            if (root.formatter.handle)
                return "SHELF_BUSY";
            root.formatter.step = step === "off" ? "" : step;
            root.formatter.progress = share === "" ? -1 : parseFloat(share) / 100;
            root.formatter.working = step !== "off";
            return "SHELF_OK";
        }

        // Shelves a file or folder from a script or a file manager, as a drop of it would (accept():
        // one already there is pointed at, not added twice). An absolute path only; the store's stat
        // (an argv, no shell) says when it does not exist
        function add(path: string): string {
            if (!/^\/[^\0\n]*$/.test(path))
                return "SHELF_USAGE: add /absolute/path";
            root.accept({
                "urls": [path]
            });
            return "SHELF_OK";
        }

        // Pastes into the focused app, as a click on its row would. N: the Nth newest, held secrets
        // first, then the history by time, pinned or not (the tab lists pinned ones on top; the
        // backend's search does not); else the pinned entry with that name, the exact name first,
        // else the only one whose name holds it. One held for undo is gone
        function paste(what: string): string {
            const q = String(what ?? "").trim();
            if (q === "")
                return "SHELF_USAGE: paste N|NAME";
            if (!root.clipboard || root.mock)
                return "SHELF_UNAVAILABLE";
            const go = id => {
                const at = root.indexOf(root.feed.rows, id);
                if (at >= 0)
                    return root.paste(root.feed.rows, at, false);
                root.clipboard.pasteEntry({
                    "id": id
                }, root.close);
            };
            if (!/^[1-9]\d{0,3}$/.test(q)) {
                const names = root.feed.names;
                const ids = Feed.byName(names, q).filter(i => !root.undo?.ids.includes(i));
                const id = ids.find(i => names[i].trim().toLowerCase() === q.toLowerCase()) ?? (ids.length === 1 ? ids[0] : 0);
                if (!id)
                    return "SHELF_NOT_FOUND";
                go(id);
                return "SHELF_OK";
            }
            const n = Number(q);
            // Newest first: a later secret sits further down the list. One deleted and held for undo is gone
            const held = [];
            for (let i = root.secrets.items.count - 1; i >= 0; i--) {
                const sid = root.secrets.items.get(i).id;
                if (!root.undo?.ids.includes(root.rowIdOf(sid)))
                    held.push(sid);
            }
            if (n <= held.length) {
                root.feed.put(root.secrets.pasteOf(held[n - 1]), root.deliver);
                return "SHELF_OK";
            }
            const k = n - held.length;
            // shortcut: entries the tab hides (claimed secrets, removed for undo) past one page shift N; page further if one asks
            root.feed.send("clipboard.search", {
                "query": "",
                "limit": k + root.feed.pageSize,
                "offset": 0
            }, r => {
                const e = (r.result?.entries ?? []).filter(e => !root.feed.hides(e))[k - 1];
                e ? go(e.id) : ToastService.showInfo(I18n.trFor("shelf", "Nothing to paste there"));
            });
            return "SHELF_OK";
        }
    }

    // The choice each action used last and the names of the pinned entries, as the user left them
    function recall() {
        if (typeof pluginService?.loadPluginState !== "function")
            return;
        jobs.restore(pluginService.loadPluginState(pluginId, "lastChoices", {}));
        feed.names = Feed.names(pluginService.loadPluginState(pluginId, "names", {}));
        // Private mode ends with a reload or a crash: a pause Shelf left on is lifted
        pausedByUs = pausedByUs || pluginService.loadPluginState(pluginId, "privateOurs", false) === true;
        resume();
        // Rows read before the names came take them now
        feed.refetch();
    }

    function readSettings() {
        settings = Keys.read(typeof pluginService?.loadPluginData === "function" ? (key, def) => pluginService.loadPluginData(pluginId, key, def) : null);
    }

    onPluginServiceChanged: {
        readSettings();
        recall();
    }
    onWindowForcedChanged: {
        giveBack();
        take();
    }
    Connections {
        target: root.pluginService
        ignoreUnknownSignals: true

        function onPluginDataChanged(id) {
            if (id === root.pluginId)
                root.readSettings();
        }
    }
    // A pause left on that DMS could not lift before it was connected
    Connections {
        target: root.dms
        ignoreUnknownSignals: true

        function onIsConnectedChanged() {
            if (root.dms.isConnected)
                root.resume();
        }
    }
    // Private mode's clock: the header's minutes, and its end at the deadline (after a sleep too)
    Timer {
        interval: 1000
        repeat: true
        running: root.privateOn
        onTriggered: {
            root.privateNow = Date.now();
            if (Private.over(root.privateUntil, root.privateNow))
                root.privateEnd();
        }
    }
    // A stack is one tab's rows: a tab switch (or the made-up rows coming or going) clears it
    onTabItemsChanged: ticks = []
    // A diff is of the ticked rows: ticking another, or a tab switch, closes it
    onTicksChanged: {
        if (diff && String(ticks) !== String(diff.ids))
            diff = null;
    }
    // A diff closed (Esc, its button, the ticks, the face closing): a run still going stops
    onDiffChanged: {
        if (diff !== null)
            return;
        diffRun++;
        diffJob?.kill();
        diffJob = null;
    }
    onMockChanged: {
        if (mock)
            return seed();
        unseed();
        secrets.follow();
    }
    // The face closed with no drag under way and none just handed over: the portal job goes.
    // On open, what expired while the system slept goes and a vanished file is marked missing;
    // on close, a secret shown is masked again
    onFaceChanged: {
        if (face && !mock) {
            secrets.sweep();
            store.refresh();
        }
        if (face)
            return;
        diff = null;
        // The whole text read for a drag goes with the face, as the feed's own copy does
        outgoing = null;
        for (let i = 0; i < feed.top; i++)
            feed.rows.setProperty(i, "revealed", false);
        if (!grabbed && !portalStop.running)
            unprepare();
    }
    Component.onCompleted: {
        if (mock)
            seed();
        else
            secrets.follow();
        readSettings();
        recall();
        take();
    }
    Component.onDestruction: {
        giveBack();
        // No answer can land now: the note stays, and the next load sends this again
        if (pausedByUs)
            dms?.sendRequest("clipboard.setConfig", {
                "disabled": false
            });
    }
}
