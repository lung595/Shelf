import QtQuick
import QtQuick.Controls
import Quickshell.Io
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import "../core/Code.js" as Code
import "../core/Detect.js" as Detect
import "../core/Edit.js" as Edit
import "../core/Peek.js" as Peek

// The pane's text editor, in the preview's place, as DMS's Notepad edits a note: a shelf text
// file up to 1 MiB (.txt .md .conf .json .sh .py…; past that, or binary, the read-only preview
// stays), a text dropped on the shelf, a copied text of the clipboard history (not copied code,
// which keeps Source's coloured view). Saved by itself 600 ms after the last key, on Ctrl+S,
// when the row changes and when the face closes, only when the text changed: a file through
// FileView's atomic write (a temporary file renamed over it), a copied text through DMS's
// clipboard.editEntry. Ctrl+Z, Ctrl+Y / Ctrl+Shift+Z, Ctrl+F.
//
// Markdown is edited in Obsidian's live preview (core/Edit.js has its rules). One TextArea in
// rich text, made again from the source on every key and on every cursor move that reveals or
// hides marks: every source character stays in it (a hidden mark is 0.1 pt and transparent), so
// Qt's own cursor, selection, wrapping and mouse work unchanged, and a position is the source's.
// A table away from the cursor is Qt's grid, its pipes and newlines Qt's own characters in the
// same places: what a key changed is read back against the text shown (Edit.merge). Under the
// text, what rich text cannot draw, from Edit.decor: the cards (a fenced block, a callout), a
// quote's bars, a rule, a grid's header tint, a bullet's dot, a task's box, the rounded chip of
// a code span and of a #tag, a picture embedded alone on its line (its height Edit's room
// under the line, once loaded); over it, a callout's icon, its title when it has none and its
// fold. A fenced block is coloured by bat.
// Setting the text clears Qt's undo, hence our own history (Edit.history) in every mode.
//
// Where the preview's look is decided, Obsidian's default theme in DMS's tokens: sizes in
// Edit.sizes (from the text's size), the text's colours in look() below, the cards, bars,
// chips and boxes' own in the decorations at the end.
//
// A code file (Edit.kind "code": .py .sh .csv .json .conf…) shows first in Source's coloured
// card, as copied code does; the editor takes its place only when asked (a click on the card,
// Ctrl+E), numbered as the card is, and gives it back on Esc, Ctrl+Enter or a click out of it,
// saved. Markdown and plain text open in the editor at once.
Item {
    id: editor

    required property var face
    // The pane's FilePreview: it already read the file's size, and stays the read-only view
    required property var peek

    readonly property var it: face.it
    readonly property var daemon: face.daemon
    // What to edit: "f|<path>" a file, "c|<id>" a copied text; "" nothing
    readonly property string want: {
        if (!it || daemon.mock)
            return "";
        const kind = it.kind ?? "";
        if (face.remote)
            return (it.id ?? -1) >= 0 && (kind === "text" || kind === "json" || kind === "markdown") ? "c|" + it.id : "";
        if (!face.onShelf)
            return "";
        if (!face.browsing && daemon.dropped(face.items, it))
            return (kind === "text" || kind === "json" || kind === "markdown") && (it.path ?? "") !== "" ? "f|" + it.path : "";
        // A JSON file is the Space preview's (ui/peek/TextPeek.qml), which reads no size for
        // here: the row's own says whether it is small enough. A log is never edited: its writer
        // appends to the old inode a save would replace, so TextPeek shows it, from its end.
        // shortcut: the size when it was shelved; a JSON grown past 1 MiB since is read once, then refused by open(). A fresh stat if that costs
        if (peek.form === "json")
            return (it.size ?? Infinity) <= Edit.most.bytes ? "f|" + peek.path : "";
        const form = peek.ready ? peek.form : "";
        return (form === "md" || form === "code") && peek.done.size <= Edit.most.bytes && Edit.kind(it.name || it.path) !== "" ? "f|" + peek.path : "";
    }
    // The text being edited: { key, path, id, look: "md" | "code" | "text", saved (the text last
    // saved or read) }; null while it loads or when it cannot be edited
    property var doc: null
    // A code file with its card under the editor (FilePreview's Source or TextPeek): the card shows until asked
    readonly property bool carded: doc !== null && doc.key === want && doc.look === "code" && (peek.form === "code" || peek.form === "json")
    // The key asked for with a click on the card or Ctrl+E; "" while the card shows
    property string asked: ""
    readonly property bool shows: doc !== null && doc.key === want && (!carded || asked === want)
    // The card may give its place to the editor now
    readonly property bool can: carded && asked !== want
    // Code's lines, numbered beside it as the card numbers them; counted again only when a line comes or goes
    readonly property bool numbered: doc?.look === "code"
    readonly property int lines: numbered ? (src.match(/\n/g) ?? []).length + 1 : 0
    readonly property string numbers: Array.from({
            "length": lines
        }, (_, i) => String(i + 1).padStart(String(lines).length)).join("\n")
    // The source, which the TextArea shows (as rich text in live preview)
    property string src: ""
    readonly property bool live: doc?.look === "md" && src.length <= Edit.most.live
    property var undos: Edit.history()
    // The selection before the last change, for undo to put back
    property var sel: ({ "from": 0, "to": 0 })
    // Our own writes into the TextArea, which are no edit
    property bool applying: false
    // The rich text shown now, so a cursor move that changes nothing sets nothing
    property string drawn: ""
    // Qt's own text of it (a grid's pipes are Qt's characters), what a key is read back against
    property string seen: ""
    // Edit.decor's cards, bars, rules, dots, boxes and chips for the text shown
    property var decor: []
    readonly property var sizes: Edit.sizes(area.font.pixelSize, Theme.fontSizeSmall)
    // Those within a screen of what shows, picked again each screen scrolled: every one is made
    // again on every key, and a long note has thousands
    readonly property int band: Math.floor(flick.contentY / Math.max(1, flick.height))
    readonly property var near: {
        const from = area.positionAt(0, (band - 1) * flick.height), to = area.positionAt(area.width, (band + 2) * flick.height);
        return decor.filter(d => d.to >= from && d.from <= to);
    }
    // What the last click turned, for the mark drawn anew to move from where it was: { key } a
    // callout's chevron, { at } a task's box. put() makes every decoration again, so a Behavior
    // would never see the old state; null once played, and after any other change
    property var turned: null
    // The callouts turned from their fold by a click: { first line: true }, until the text is opened again
    property var flipped: ({})
    // The pictures' heights in the text once loaded: { url: px }, Edit's room under their lines;
    // -1 for one that is not there or does not load
    property var shapes: ({})
    // Qt counts no margin under the text's last line: a picture there takes its room from the padding
    readonly property real tail: {
        const d = decor.find(d => d.kind === "image" && d.to === src.length);
        return d && shapes[d.url] > 0 ? shapes[d.url] + sizes.air : 0;
    }
    // bat's colours of the fenced blocks: { lang + "\n" + code: spans per line }, [] when bat
    // cannot; those running, and the runs ({ kill() })
    property var paints: ({})
    property var painting: ({})
    property var runs: []
    // Tells bat's answers for this text from those of runs stopped since
    property var ticket: ({})
    // A mouse button is down in the text: a redraw would end its selection, it waits
    property bool held: false
    property bool finding: false
    property var found: []
    property int match: -1
    // What a save writes, until FileView says it is written
    property string writing: ""
    // Saved while the card was away: it reads the file again when it shows
    property bool stale: false

    // Edit.kind's look; JSON and log files, the Text family's now, stay monospace code as before
    function lookOf(name) {
        const form = Peek.form(name, "");
        return form === "json" || form === "log" ? "code" : Edit.kind(name);
    }

    // The live preview's colours (Edit.html's look), its sizes from Edit.sizes. A callout's hue is
    // its accent slot's ink for this surface, as the face's accentOf picks it; a highlight is
    // Obsidian's yellow marker, from the yellow slot
    function look() {
        const hues = {};
        for (const slot of ["blue", "teal", "green", "orange", "red", "purple"]) {
            const accent = Theme.accents?.[slot];
            hues[slot] = String(accent ? Theme.isLightMode ? accent.onContainer : accent.container : face.accent);
        }
        return Object.assign({}, sizes, {
            "size": area.font.pixelSize,
            // A footnote mark's size, and the six heading levels', largest first
            "tiny": Theme.fontSizeXSmall,
            "heads": [Theme.fontSizeXXLarge, Theme.fontSizeXLarge, Theme.fontSizeLarge, Theme.fontSizeLarge, Theme.fontSizeMedium, Theme.fontSizeMedium],
            "mono": mono.font.family,
            "faint": String(Theme.withAlpha(Theme.surfaceVariantText, 0.65)),
            "muted": String(Theme.surfaceVariantText),
            "accent": String(face.accent),
            "mark": String(Theme.withAlpha(Theme.accents?.yellow?.container ?? Theme.warning, Theme.isLightMode ? 0.7 : 0.4)),
            "rule": String(Theme.outlineHeavy),
            "width": text => metrics.advanceWidth(text),
            "hues": hues,
            "paints": paints,
            "flipped": flipped,
            "base": (doc?.path ?? "").slice(0, Math.max(0, (doc?.path ?? "").lastIndexOf("/"))),
            "shapes": shapes
        });
    }

    // A callout's hue as a colour, the muted ink for a quote's
    function hueOf(slot) {
        const accent = Theme.accents?.[slot];
        return accent ? Theme.isLightMode ? accent.onContainer : accent.container : Theme.surfaceVariantText;
    }

    // A callout's card under its text: the slot's own fill, strong enough to read on a light
    // surface, a veil of it on a dark one; the muted ink's veil for a quote's
    function fillOf(slot) {
        const accent = Theme.accents?.[slot];
        return accent ? Theme.withAlpha(accent.container, Theme.isLightMode ? 0.5 : 0.12) : Theme.withAlpha(Theme.surfaceVariantText, 0.1);
    }

    // The card's text edited (a click on it at `at`, a point of its text; Ctrl+E none); false when
    // there is no card to leave. Where the card was: its scroll, the caret where it was clicked
    // or on its first line shown
    function begin(at) {
        if (!can)
            return false;
        const card = cardOf(peek);
        const p = at ?? Qt.point(card?.contentX ?? 0, card?.contentY ?? 0);
        // The card's text starts at its gutter; the editor's a margin in
        area.cursorPosition = area.positionAt(p.x + Theme.spacingM, p.y + area.topPadding);
        // After the caret, which scrolls to show itself
        if (card) {
            flick.contentX = card.contentX;
            flick.contentY = card.contentY;
        }
        asked = want;
        area.forceActiveFocus();
        return true;
    }

    // Back to the card, the text saved, the keys to the face
    function end() {
        if (asked === "")
            return;
        asked = "";
        save();
        fresh();
        face.focusFace();
    }

    // The card shown again reads what was saved: it still holds the text from before the edit
    // shortcut: a save in the same second as the card's last read keeps its key (mtime in seconds), and the old text; nanoseconds in Peek.key if that shows
    function fresh() {
        if (!stale || asked !== "" || !carded)
            return;
        stale = false;
        peek.reread();
    }

    // Source's card (ui/Source.qml) shown in the preview now, null when none is
    function cardOf(node) {
        for (const kid of node.children) {
            if (kid.objectName === "sourceCard" && kid.visible)
                return kid;
            const found = cardOf(kid);
            if (found)
                return found;
        }
        return null;
    }

    // --- load and save --------------------------------------------------------------------
    function load() {
        save();
        doc = null;
        stale = false;
        flipped = {};
        quiet();
        undos = Edit.history();
        file.path = "";
        finish();
        const key = want;
        if (key === "")
            return;
        if (key.startsWith("f|"))
            return file.path = key.slice(2);
        const id = Number(key.slice(2));
        daemon.feed.fullText(id, text => {
            // The feed has turned a row its whole text shows to be a note into one by now
            const note = it?.kind === "markdown";
            // Copied code stays in Source's coloured view (ui/Source.qml), read-only; a copied
            // note (Detect's Markdown, which Source never takes) opens in live preview as a .md file
            if (want === key && Detect.secret(text) === null && (note || Code.detect(text) === null))
                open(key, text, "", id, note ? "md" : "text");
        });
    }

    function open(key, text, path, id, kind) {
        if (!Edit.readable(text) || text.length > Edit.most.bytes)
            return;
        doc = {
            "key": key,
            "path": path,
            "id": id,
            "look": kind,
            "saved": text
        };
        put(text, 0, 0);
        area.cursorPosition = 0;
    }

    // Writes now what changed; nothing when nothing did
    function save() {
        autosave.stop();
        if (!doc || src === doc.saved)
            return;
        const text = src;
        if (doc.path !== "") {
            writing = text;
            // Shelf's own write (an atomic one: a temporary file renamed over it), never a new file to offer
            daemon.arrivals?.mine(doc.path);
            file.setText(text);
        } else {
            daemon.feed.edit(doc.id, text);
            doc.saved = text;
        }
    }

    FileView {
        id: file

        blockWrites: true
        atomicWrites: true
        printErrors: false
        watchChanges: false
        onLoaded: {
            const key = "f|" + path;
            if (editor.want === key)
                editor.open(key, text(), path, -1, editor.lookOf(editor.it.name || path));
        }
        onSaved: {
            if (editor.doc && editor.doc.path === path) {
                editor.doc.saved = editor.writing;
                editor.stale = true;
                editor.fresh();
            }
        }
        onSaveFailed: ToastService.showError(I18n.trFor("shelf", "Could not save the file"))
    }

    Timer {
        id: autosave

        interval: 600
        onTriggered: editor.save()
    }

    // A Timer, not Qt.callLater: a call queued while the face closes would land on a destroyed editor
    Timer {
        id: reload

        interval: 0
        onTriggered: editor.load()
    }
    onWantChanged: {
        asked = "";
        save();
        reload.restart();
    }
    Component.onCompleted: reload.restart()
    Component.onDestruction: {
        quiet();
        save();
    }

    // --- the text -------------------------------------------------------------------------
    // Shows text with the selection from..to (the cursor at `to`)
    function put(text, from, to, motion) {
        const y = flick.contentY;
        applying = true;
        src = text;
        area.textFormat = live ? TextEdit.RichText : TextEdit.PlainText;
        const showing = editor.revealing(from, to);
        drawn = live ? Edit.html(text, showing, look()) : "";
        area.text = live ? drawn : text;
        // A grid shows other characters than the source's; read back always, so redraw() knows a key in flight
        seen = live ? Edit.plain(area.getText(0, area.length)) : area.text;
        turned = motion ?? null;
        decor = live ? Edit.decor(text, showing, look()) : [];
        tint.restart();
        area.cursorPosition = Math.min(from, area.length);
        area.moveCursorSelection(Math.min(to, area.length), TextEdit.SelectCharacters);
        sel = { "from": Math.min(from, to), "to": Math.max(from, to) };
        flick.contentY = y;
        applying = false;
    }

    // The selection that reveals marks: none while the editor has no focus, all is drawn then
    function revealing(from, to) {
        return area.activeFocus ? { "from": Math.min(from, to), "to": Math.max(from, to) } : { "from": -2, "to": -2 };
    }

    function anchor() {
        return area.cursorPosition === area.selectionStart ? area.selectionEnd : area.selectionStart;
    }

    // Qt moves the cursor past a key's character before it says the text changed: edited() comes
    // next. Plain text is told by its length (Qt's, a \r\n is one character), so typing over one
    // selected character goes unseen
    function inFlight() {
        return live ? Edit.plain(area.getText(0, area.length)) !== seen : area.length !== seen.length;
    }

    // The live preview again for where the cursor is now
    function redraw() {
        if (!live || applying || held)
            return;
        // Drawing the source now would wipe the key's character out
        if (inFlight())
            return;
        if (Edit.html(src, revealing(anchor(), area.cursorPosition), look()) !== drawn)
            put(src, anchor(), area.cursorPosition);
    }

    // A change made by the user (typed) or by the editor (a tick, a tab): kept for undo, saved soon
    function change(text, from, to, typing, motion) {
        Edit.record(undos, {
            "text": src,
            "from": sel.from,
            "to": sel.to
        }, Date.now(), typing);
        put(text, from, to, motion);
        autosave.restart();
        if (finding)
            search();
    }

    function edited() {
        if (applying || !doc)
            return;
        const now = live ? Edit.merge(src, seen, Edit.plain(area.getText(0, area.length))) : area.text;
        if (now === src)
            return Qt.callLater(redraw);
        if (live)
            change(now, anchor(), area.cursorPosition, Edit.typed(src, now));
        else {
            Edit.record(undos, {
                "text": src,
                "from": sel.from,
                "to": sel.to
            }, Date.now(), Edit.typed(src, now));
            src = now;
            seen = now;
            sel = {
                "from": area.selectionStart,
                "to": area.selectionEnd
            };
            autosave.restart();
            if (finding)
                search();
        }
    }

    function step(back) {
        const now = {
            "text": src,
            "from": anchor(),
            "to": area.cursorPosition
        };
        const to = back ? Edit.undo(undos, now) : Edit.redo(undos, now);
        if (!to)
            return;
        put(to.text, to.from, to.to);
        autosave.restart();
    }

    // A picture loaded (or its room changed with the width): the text makes room for it under its line
    function shape(url, room) {
        if (room <= 0 || shapes[url] === room)
            return;
        shapes[url] = room;
        roomy.restart();
    }

    // After the delegate that called (a redraw remakes them all), and once for pictures loaded together
    Timer {
        id: roomy

        interval: 0
        onTriggered: editor.redraw()
    }

    // A callout's chevron: folded the other way, in the view only (Obsidian's fold, the text untouched)
    function flip(key) {
        flipped[key] = !flipped[key];
        put(src, anchor(), area.cursorPosition, {
            "key": key
        });
    }

    // --- fenced blocks in colour ------------------------------------------------------------
    // Each block bat has not coloured yet, its code on stdin, once; again when its code or the
    // theme changes. 20 blocks at most a text, each within Code's cap
    function colour() {
        if (!live || !daemon.tools?.has("bat"))
            return;
        // shortcut: drops every colour kept past 50 blocks; an LRU if a long session shows it
        if (Object.keys(paints).length > 50)
            paints = {};
        const mine = ticket;
        for (const block of Edit.fences(src).slice(0, 20)) {
            const key = block.lang + "\n" + block.code;
            if (paints[key] !== undefined || painting[key] || block.code.length > Code.most.chars)
                continue;
            painting[key] = true;
            let out = "";
            const inks = Code.inks(Theme.accents, Theme.isLightMode, Theme.surfaceVariantText);
            runs.push(daemon.tools.spawn(Code.batArgv(block.lang), {
                "input": block.code + "\n",
                "chunks": true,
                "stdout": chunk => out += chunk,
                // An unknown language fails: the block stays in the ink, never asked again
                "exit": code => {
                    if (ticket !== mine)
                        return;
                    delete painting[key];
                    paints[key] = code === 0 ? Code.spans(out, inks) : [];
                    redraw();
                }
            }));
        }
    }

    function quiet() {
        runs.forEach(run => run?.kill());
        runs = [];
        painting = {};
        ticket = {};
    }

    readonly property bool light: Theme.isLightMode
    onLightChanged: {
        quiet();
        paints = {};
        // The text's own inks (links, callout titles, a highlight) are the other theme's now
        redraw();
        colour();
    }

    Timer {
        id: tint

        interval: 300
        onTriggered: editor.colour()
    }

    // --- find -----------------------------------------------------------------------------
    function search() {
        found = Edit.matches(src, field.text);
        match = found.length ? Math.max(0, Math.min(match, found.length - 1)) : -1;
    }

    function go(by) {
        if (found.length === 0)
            return;
        match = (match + by + found.length) % found.length;
        const m = found[match];
        area.cursorPosition = m.from;
        area.moveCursorSelection(m.to, TextEdit.SelectCharacters);
    }

    function find() {
        finding = true;
        field.text = area.selectedText !== "" && !area.selectedText.includes("\n") ? area.selectedText : field.text;
        search();
        field.forceActiveFocus();
    }

    function finish() {
        finding = false;
        found = [];
        match = -1;
    }

    // Where Qt draws a source position. Between a key and its redraw the decorations still
    // hold the old text's positions: one past the new end reads as the end
    function spot(at) {
        return area.positionToRectangle(Math.min(at, area.length));
    }

    // A chip's rectangles, one a visual line it runs over (a long code span wraps)
    function stripes(from, to) {
        let first = spot(from), last = spot(to);
        if (first.y === last.y)
            return [Qt.rect(first.x, first.y, last.x - first.x, first.height)];
        const out = [];
        last = first;
        for (let at = from + 1; at <= to; at++) {
            const r = spot(at);
            if (r.y !== last.y) {
                out.push(Qt.rect(first.x, first.y, last.x - first.x, first.height));
                first = r;
            }
            last = r;
        }
        out.push(Qt.rect(first.x, first.y, last.x - first.x, first.height));
        return out;
    }

    // --- clicks in the live preview ---------------------------------------------------------
    // A task's box ticks it; Ctrl opens a web or mail link. Anything else goes on to the text
    function click(mouse) {
        if (!live)
            return false;
        const p = area.mapFromItem(hits, mouse.x, mouse.y);
        const pos = area.positionAt(p.x, p.y);
        if (mouse.modifiers & Qt.ControlModifier) {
            const sure = Peek.link(Edit.linkAt(src, pos));
            if (sure === "")
                return false;
            save();
            daemon.close();
            daemon.files.open(sure);
            return true;
        }
        const all = Edit.lines(src);
        const n = all.findIndex(l => pos >= l.from && pos <= l.to);
        const l = all[n];
        if (!l || l.kind !== "task" || Edit.touches(revealing(sel.from, sel.to), l.mark[0], l.mark[1]))
            return false;
        // Its box sits in the step before its text
        const r = area.positionToRectangle(l.prefix);
        if (p.x >= r.x || p.x < r.x - sizes.step || p.y < r.y || p.y > r.y + r.height)
            return false;
        change(Edit.toggle(src, n), sel.from, sel.to, false, {
            "at": l.prefix
        });
        return true;
    }

    // The fonts DMS's own text uses, read off its StyledText
    StyledText {
        id: prose

        visible: false
    }
    StyledText {
        id: mono

        visible: false
        isMonospace: true
    }
    // A list's marks as wide as the text's font draws them, for Edit to hang them in the margin
    FontMetrics {
        id: metrics

        font: area.font
    }

    // DMS Notepad's find bar
    Row {
        id: bar

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: editor.finding ? field.height : 0
        visible: editor.finding
        spacing: Theme.spacingXS

        DSearchField {
            id: field

            width: parent.width - count.width - up.width - down.width - shut.width - parent.spacing * 4
            fieldHeight: Theme.buttonHeightS
            placeholderText: I18n.trFor("shelf", "Find")
            keyForwardTargets: [keys]
            onTextChanged: editor.search()
        }

        Item {
            id: keys

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    editor.finish();
                    area.forceActiveFocus();
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    editor.go(event.modifiers & Qt.ShiftModifier ? -1 : 1);
                else
                    return;
                event.accepted = true;
            }
        }

        StyledText {
            id: count

            anchors.verticalCenter: parent.verticalCenter
            text: field.text === "" ? "" : editor.found.length ? (editor.match + 1) + "/" + editor.found.length : I18n.trFor("shelf", "No matches")
            font.pixelSize: Theme.fontSizeSmall
            color: editor.found.length ? Theme.primary : Theme.surfaceVariantText
        }

        DActionButton {
            id: up

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSizeMedium
            iconName: "keyboard_arrow_up"
            iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
            tooltipText: I18n.trFor("shelf", "Previous match")
            enabled: editor.found.length > 0
            onClicked: editor.go(-1)
        }

        DActionButton {
            id: down

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSizeMedium
            iconName: "keyboard_arrow_down"
            iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
            tooltipText: I18n.trFor("shelf", "Next match")
            enabled: editor.found.length > 0
            onClicked: editor.go(1)
        }

        DActionButton {
            id: shut

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSizeMedium
            iconName: "close"
            iconColor: Theme.surfaceText
            tooltipText: I18n.trFor("shelf", "Close")
            onClicked: {
                editor.finish();
                area.forceActiveFocus();
            }
        }
    }

    // While a code file is edited, a press anywhere out of the editor saves it and gives the card
    // back, then goes on to what lies under it, as the clipboard's terminal card does
    MouseArea {
        parent: editor.asked !== "" ? editor.Window.contentItem : editor
        anchors.fill: parent
        z: 1000
        enabled: editor.asked !== "" && editor.shows
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            if (!editor.contains(mapToItem(editor, mouse.x, mouse.y)))
                editor.end();
            mouse.accepted = false;
        }
    }

    // On the theme's surface, as the code card and the Markdown sheet
    Rectangle {
        id: sheet

        anchors.top: bar.bottom
        anchors.topMargin: editor.finding ? Theme.spacingS : 0
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        radius: Theme.cornerRadiusM
        color: Theme.surface
        clip: true
        // An accent edge while a code file is edited, as the clipboard's terminal card has
        border.width: editor.asked !== "" ? Theme.outlineWidth * 2 : 0
        border.color: face.accent

        DFlickable {
            fadeEdges: false
            id: flick

            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            // A Controls TextArea: DMS's one multi-line widget, DTextEdit, is a boxed field that hides its TextEdit (no rich text, padding or cursor calls)
            TextArea.flickable: TextArea {
                id: area

                objectName: "editorArea"
                // Each side set: a style's own (Material's) would override `padding`. Code leaves
                // room for its numbers, at the card's own spacing, so nothing moves card <-> editor
                padding: Theme.spacingM
                leftPadding: editor.numbered ? Theme.spacingM * 2 + gutter.implicitWidth : Theme.spacingM
                rightPadding: Theme.spacingM
                topPadding: Theme.spacingM
                bottomPadding: Theme.spacingM + editor.tail
                font.family: editor.doc?.look === "code" ? mono.font.family : prose.font.family
                font.pixelSize: editor.doc?.look === "code" ? Theme.fontSizeSmall : Theme.fontSizeMedium
                color: Theme.surfaceText
                selectionColor: Theme.primary
                selectedTextColor: Theme.primaryText
                selectByMouse: true
                selectByKeyboard: true
                persistentSelection: true
                // Code is not wrapped, as in the card: a number stays beside its line
                wrapMode: editor.numbered ? TextEdit.NoWrap : TextEdit.Wrap
                // A list level's step (Edit.html takes a list item's hidden tabs back by it); Qt's 80 px elsewhere
                tabStopDistance: editor.live ? editor.sizes.step : 80
                textFormat: TextEdit.PlainText
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                background: null

                onTextChanged: editor.edited()
                onCursorPositionChanged: {
                    if (editor.applying)
                        return;
                    // A key's cursor, ahead of its text: undo goes back to where it was typed
                    if (!editor.inFlight())
                        editor.sel = {
                            "from": area.selectionStart,
                            "to": area.selectionEnd
                        };
                    editor.redraw();
                }
                onSelectionEndChanged: cursorPositionChanged()
                onActiveFocusChanged: editor.redraw()
                onPressed: editor.held = true
                onReleased: {
                    editor.held = false;
                    editor.redraw();
                }

                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier;
                    const shift = event.modifiers & Qt.ShiftModifier;
                    if (ctrl && event.key === Qt.Key_Z)
                        editor.step(!shift);
                    else if (ctrl && event.key === Qt.Key_Y)
                        editor.step(false);
                    else if (ctrl && event.key === Qt.Key_S)
                        editor.save();
                    else if (ctrl && event.key === Qt.Key_F)
                        editor.find();
                    else if (editor.asked !== "" && (event.key === Qt.Key_Escape || ctrl && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)))
                        editor.end();
                    // Esc leaves a note's editor, not the Island: the keys go back to the face, its next Esc goes on as ever
                    else if (event.key === Qt.Key_Escape)
                        face.focusFace();
                    else if (editor.live && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab || !ctrl && !shift && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter))) {
                        // In a table's raw lines, Obsidian's keys: Tab and Shift+Tab from cell to cell, Enter a new row
                        const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                        const to = enter ? Edit.row(editor.src, area.cursorPosition) : Edit.cell(editor.src, area.cursorPosition, event.key === Qt.Key_Backtab);
                        const a = area.selectionStart, b = area.selectionEnd;
                        if (to && to.text === editor.src)
                            area.select(to.from, to.to);
                        else if (to)
                            editor.change(to.text, to.from, to.to, false);
                        else if (event.key === Qt.Key_Tab)
                            // Qt's rich text would indent its list; Markdown wants the character
                            editor.change(editor.src.slice(0, a) + "\t" + editor.src.slice(b), a + 1, a + 1, false);
                        else
                            return;
                    } else
                        return;
                    event.accepted = true;
                }

                // The line numbers, in the card's faint ink; a TextEdit, so its lines keep in step with the text's.
                // Not DTextEdit: that is a whole field (its own box, padding and scroller), and the
                // gutter must copy the raw layout of the TextArea it sits beside
                TextEdit {
                    id: gutter

                    x: Theme.spacingM
                    y: area.topPadding
                    visible: editor.numbered
                    readOnly: true
                    enabled: false
                    font: area.font
                    color: Theme.withAlpha(Theme.surfaceText, 0.45)
                    textFormat: TextEdit.PlainText
                    text: editor.numbers
                }

                // Over the text, taking only a click on a task's box or a Ctrl+click on a link
                MouseArea {
                    id: hits

                    anchors.fill: parent
                    enabled: editor.live
                    onPressed: mouse => mouse.accepted = editor.click(mouse)
                }

                // Under the text: a fenced block's and a callout's card, a quote's bars, a rule, a
                // grid's header tint, the short rule over the footnotes
                Repeater {
                    model: editor.near.filter(d => ["code", "callout", "quote", "rule", "table", "foot"].includes(d.kind))

                    Item {
                        id: deco

                        required property var modelData
                        readonly property string kind: modelData.kind
                        // Where Qt lays the element out, read again on a new text or a new width
                        readonly property rect upper: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.from))
                        readonly property rect lower: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.to))
                        // The end of a block's first line, which its language's label must clear; a grid's right edge
                        readonly property rect peak: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.peak ?? modelData.edge ?? modelData.from))
                        // A callout's margins inside its card
                        readonly property real pad: kind === "callout" ? editor.sizes.pad : 0
                        readonly property color line: Theme.withAlpha(Theme.surfaceText, 0.16)

                        z: -1
                        x: area.leftPadding
                        y: upper.y - pad
                        width: area.width - area.leftPadding - area.rightPadding
                        height: lower.y + lower.height - upper.y + pad * 2

                        // Obsidian's tonal cards: the callout's in its colour, the block's in the ink's
                        Rectangle {
                            anchors.fill: parent
                            visible: deco.kind === "code" || deco.kind === "callout"
                            radius: Theme.cornerRadiusS
                            color: deco.kind === "callout" ? editor.fillOf(deco.modelData.hue) : Theme.withAlpha(Theme.surfaceText, 0.06)
                        }

                        // A block's language in its corner, as Obsidian labels it, while its first line leaves the room
                        StyledText {
                            visible: deco.kind === "code" && (deco.modelData.lang ?? "") !== "" && deco.peak.y < deco.upper.y + deco.upper.height + 1 && deco.peak.x - area.leftPadding + Theme.spacingM < x
                            anchors.right: parent.right
                            // Not a token: it follows the body's font size (Edit.sizes), as Obsidian does
                            anchors.rightMargin: editor.sizes.pad
                            y: deco.upper.height
                            height: deco.peak.height
                            verticalAlignment: Text.AlignVCenter
                            text: deco.modelData.lang ?? ""
                            font.pixelSize: editor.sizes.small
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
                        }

                        // One bar a level of the quote, in the margin Edit gives each level
                        Repeater {
                            model: deco.kind === "quote" ? deco.modelData.depth : 0

                            Rectangle {
                                required property int index

                                x: editor.sizes.indent * index + Math.round(editor.sizes.indent * 0.3)
                                width: Theme.outlineWidth * 2
                                height: deco.height
                                color: Theme.withAlpha(face.accent, 0.7)
                            }
                        }

                        Rectangle {
                            visible: deco.kind === "rule"
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: Theme.outlineWidth
                            color: deco.line
                        }

                        // The header row's tint: from its cells' top margin down to the delimiter row
                        Rectangle {
                            visible: deco.kind === "table"
                            x: Theme.outlineWidth
                            y: -editor.sizes.cellY
                            width: Math.max(0, deco.peak.x - area.leftPadding - x)
                            height: deco.lower.y - deco.upper.y + editor.sizes.cellY
                            color: Theme.withAlpha(Theme.surfaceText, 0.05)
                        }

                        // A printed page's short rule over its notes, in the empty line above them
                        Rectangle {
                            visible: deco.kind === "foot"
                            y: -editor.sizes.gap
                            width: Math.round(parent.width * 0.3)
                            height: Theme.outlineWidth
                            color: deco.line
                        }
                    }
                }

                // Under the text too: a code span's rounded chip and a tag's pill, one a visual line
                Repeater {
                    model: editor.near.filter(d => d.kind === "chip")

                    Repeater {
                        id: chip

                        required property var modelData
                        readonly property bool pill: modelData.style === "pill"

                        model: (editor.drawn, area.width, area.contentHeight, editor.stripes(modelData.from, modelData.to))

                        Rectangle {
                            required property rect modelData
                            required property int index
                            // A tag's room before it is the character's before it (Edit.chars)
                            readonly property real lead: chip.pill && index === 0 ? editor.sizes.pill : 0

                            z: -1
                            x: modelData.x - lead
                            y: modelData.y + Math.round(modelData.height * 0.06)
                            width: modelData.width + lead
                            height: modelData.height - Math.round(modelData.height * 0.06) * 2
                            radius: chip.pill ? height / 2 : Theme.cornerRadiusXS
                            color: chip.pill ? Theme.withAlpha(face.accent, 0.14) : Theme.withAlpha(Theme.surfaceText, 0.08)
                        }
                    }
                }

                // A picture embedded alone on its line, in the room Edit leaves under it: as wide as
                // the text at most, 60 % of the view's height at most, the file's own size when smaller
                Repeater {
                    model: editor.near.filter(d => d.kind === "image")

                    // Rounded as Obsidian's pictures are, at the cards' radius
                    ClippingRectangle {
                        id: pic

                        required property var modelData
                        readonly property rect at: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.to))
                        readonly property real wide: area.width - area.leftPadding - area.rightPadding
                        readonly property int room: shot.status === Image.Ready && shot.implicitWidth > 0 ? Math.round(Math.min(shot.implicitHeight * Math.min(1, wide / shot.implicitWidth), flick.height * 0.6)) : 0
                        // Read when it is made (shapes tells no change): one that failed is not asked
                        // again on every key, where Qt would warn each time
                        readonly property bool gone: (editor.shapes[modelData.url] ?? 0) < 0
                        // Qt's warning for a missing picture would put its path in the log (a copied
                        // note's text, a Proton file's name): FileView reads it first, quietly
                        property bool sure: (editor.shapes[modelData.url] ?? 0) > 0
                        readonly property FileView probe: FileView {
                            path: pic.sure || pic.gone ? "" : decodeURIComponent(String(pic.modelData.url).slice(7))
                            printErrors: false
                            onLoaded: pic.sure = true
                            onLoadFailed: editor.shapes[pic.modelData.url] = -1
                        }

                        objectName: "editorPicture"
                        z: -1
                        x: area.leftPadding
                        y: at.y + at.height + editor.sizes.air
                        width: room > 0 ? Math.round(room * shot.implicitWidth / shot.implicitHeight) : 0
                        height: room
                        visible: room > 0
                        radius: Theme.cornerRadiusS
                        color: "transparent"
                        onRoomChanged: editor.shape(modelData.url, room)
                        // A picture Qt kept from before is ready at once: no change to hear
                        Component.onCompleted: editor.shape(modelData.url, room)

                        Image {
                            id: shot

                            anchors.fill: parent
                            source: pic.sure && !pic.gone ? pic.modelData.url : ""
                            // A camera's photo decoded at most this wide: the text is never wider. A
                            // drawing at its own size: a width would blow a small icon up
                            sourceSize.width: String(pic.modelData.url).toLowerCase().endsWith(".svg") ? 0 : 2048
                            asynchronous: true
                            onStatusChanged: {
                                if (status === Image.Error)
                                    editor.shapes[pic.modelData.url] = -1;
                            }
                        }
                    }
                }

                // And a bullet's dot and a task's box, in the step before the item's text
                Repeater {
                    model: editor.near.filter(d => d.kind === "dot" || d.kind === "box")

                    Item {
                        id: mark

                        required property var modelData
                        readonly property rect at: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.from))
                        readonly property real em: area.font.pixelSize
                        readonly property bool ticking: tick.running

                        z: -1
                        x: at.x
                        y: at.y
                        height: at.height
                        // The box a click just ticked or emptied plays it, once
                        Component.onCompleted: {
                            if (modelData.kind === "box" && editor.turned?.at === modelData.from)
                                tick.start();
                        }

                        // Ticked: the accent fills the box and the check lands with a little
                        // overshoot; emptied: the accent leaves it
                        ParallelAnimation {
                            id: tick

                            onFinished: editor.turned = null

                            Motion.Effect {
                                target: box
                                property: "fill"
                                from: mark.modelData.done ? 0 : 1
                                to: 1 - from
                            }
                            Motion.Spatial {
                                target: check
                                property: "scale"
                                from: 0.6
                                to: 1
                                duration: Theme.expressiveDurations.expressiveFastSpatial
                            }
                        }

                        Rectangle {
                            visible: mark.modelData.kind === "dot"
                            x: -Math.round(mark.em * 0.72) - width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(mark.em * 0.34)
                            height: width
                            radius: width / 2
                            color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
                        }

                        // A hand over the room click() ticks in, the step before the text; the click itself goes to hits
                        MouseArea {
                            visible: mark.modelData.kind === "box"
                            x: -editor.sizes.step
                            width: editor.sizes.step
                            height: parent.height
                            acceptedButtons: Qt.NoButton
                            cursorShape: Qt.PointingHandCursor
                        }

                        // Obsidian's box: an outline, filled with the accent and ticked once done
                        Rectangle {
                            id: box

                            // How much of the accent fills it; the outline is the accent's at once,
                            // so the box never shows without an edge on the way
                            property real fill: mark.modelData.done ? 1 : 0

                            visible: mark.modelData.kind === "box"
                            x: -Math.round(mark.em * 1.42)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.round(mark.em * 1.08)
                            height: width
                            radius: Theme.cornerRadiusXS
                            color: Theme.withAlpha(face.accent, fill)
                            border.width: Math.max(1, Math.round(mark.em * 0.1))
                            border.color: mark.modelData.done ? face.accent : Theme.withAlpha(Theme.surfaceVariantText, 0.7)

                            DIcon {
                                id: check

                                anchors.centerIn: parent
                                visible: mark.modelData.done
                                name: "check"
                                size: Math.round(parent.width * 0.86)
                                weight: 700
                                color: Theme.surface
                            }
                        }
                    }
                }

                // Over the text: a callout's icon, its title when it has none of its own, its chevron
                Repeater {
                    model: editor.near.filter(d => d.kind === "callout")

                    Item {
                        id: head

                        required property var modelData
                        readonly property rect upper: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.from))
                        readonly property rect word: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.head))
                        // The end of its own title, which may wrap: the chevron follows it, as Obsidian's does
                        readonly property rect tail: (editor.drawn, area.width, area.contentHeight, editor.spot(modelData.tail))
                        readonly property color hue: editor.hueOf(modelData.hue)
                        readonly property bool turning: turn.running

                        z: 1
                        x: area.leftPadding
                        y: upper.y
                        width: area.width - area.leftPadding - area.rightPadding
                        height: upper.height
                        Component.onCompleted: {
                            if (editor.turned?.key === modelData.key)
                                turn.start();
                        }

                        DIcon {
                            x: editor.sizes.pad + (editor.sizes.icon - width) / 2 - Theme.spacingXXS
                            anchors.verticalCenter: parent.verticalCenter
                            name: head.modelData.icon
                            size: Math.round(area.font.pixelSize * 1.2)
                            color: head.hue
                        }

                        StyledText {
                            id: name

                            x: head.word.x - area.leftPadding
                            anchors.verticalCenter: parent.verticalCenter
                            visible: head.modelData.title !== ""
                            text: head.modelData.title
                            font.pixelSize: area.font.pixelSize
                            font.weight: Theme.fontWeightBold
                            color: head.hue
                        }

                        // Folded it points on, open it points down; a click turns it in the view only,
                        // and the chevron that click made turns from where the old one pointed
                        Motion.Spatial {
                            id: turn

                            target: chevron
                            property: "rotation"
                            from: head.modelData.fold === "+" ? 0 : 90
                            to: 90 - from
                            duration: Theme.expressiveDurations.expressiveFastSpatial
                            onFinished: editor.turned = null
                        }

                        DIcon {
                            id: chevron

                            x: (name.visible ? name.x + name.width : head.tail.x - area.leftPadding) + Theme.spacingXS
                            y: head.tail.y - head.upper.y + (head.tail.height - height) / 2
                            visible: head.modelData.fold !== ""
                            name: "chevron_right"
                            rotation: head.modelData.fold === "+" ? 90 : 0
                            size: Math.round(area.font.pixelSize * 1.2)
                            color: Theme.withAlpha(head.hue, 0.8)

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -Theme.spacingXS
                                cursorShape: Qt.PointingHandCursor
                                onClicked: editor.flip(head.modelData.key)
                            }
                        }
                    }
                }
            }
        }
    }
}
