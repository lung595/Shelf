import QtQuick
import QtQuick.Controls
import Quickshell.Io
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
// hides marks: every source character stays in it (a hidden mark is 1 px and transparent), so
// Qt's own cursor, selection, wrapping and mouse work unchanged, and a position is the source's.
// Setting the text clears Qt's undo, hence our own history (Edit.history) in every mode.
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

    function look() {
        return {
            "size": area.font.pixelSize,
            "mono": mono.font.family,
            "faint": String(Theme.surfaceVariantText),
            "accent": String(face.accent),
            "code": String(Theme.withAlpha(Theme.surfaceText, 0.08)),
            "mark": String(Theme.withAlpha(Theme.warning, 0.3))
        };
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
        undos = Edit.history();
        file.path = "";
        finish();
        const key = want;
        if (key === "")
            return;
        if (key.startsWith("f|"))
            return file.path = key.slice(2);
        const id = Number(key.slice(2));
        const note = it.kind === "markdown";
        daemon.feed.fullText(id, text => {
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
    Component.onDestruction: save()

    // --- the text -------------------------------------------------------------------------
    // Shows text with the selection from..to (the cursor at `to`)
    function put(text, from, to) {
        const y = flick.contentY;
        applying = true;
        src = text;
        area.textFormat = live ? TextEdit.RichText : TextEdit.PlainText;
        drawn = live ? Edit.html(text, editor.revealing(from, to), look()) : "";
        area.text = live ? drawn : text;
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

    // The live preview again for where the cursor is now
    function redraw() {
        if (!live || applying || held)
            return;
        if (Edit.html(src, revealing(anchor(), area.cursorPosition), look()) !== drawn)
            put(src, anchor(), area.cursorPosition);
    }

    // A change made by the user (typed) or by the editor (a tick, a tab): kept for undo, saved soon
    function change(text, from, to, typing) {
        Edit.record(undos, {
            "text": src,
            "from": sel.from,
            "to": sel.to
        }, Date.now(), typing);
        put(text, from, to);
        autosave.restart();
        if (finding)
            search();
    }

    function edited() {
        if (applying || !doc)
            return;
        const now = live ? Edit.plain(area.getText(0, area.length)) : area.text;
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
        const r = area.positionToRectangle(l.from);
        if (p.x >= r.x || p.y < r.y || p.y > r.y + r.height)
            return false;
        change(Edit.toggle(src, n), sel.from, sel.to, false);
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
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSize - 4
            iconName: "keyboard_arrow_up"
            iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
            tooltipText: I18n.trFor("shelf", "Previous match")
            enabled: editor.found.length > 0
            onClicked: editor.go(-1)
        }

        DActionButton {
            id: down

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSize - 4
            iconName: "keyboard_arrow_down"
            iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
            tooltipText: I18n.trFor("shelf", "Next match")
            enabled: editor.found.length > 0
            onClicked: editor.go(1)
        }

        DActionButton {
            id: shut

            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS - Theme.spacingXS
            iconSize: Theme.iconSize - 4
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

            TextArea.flickable: TextArea {
                id: area

                objectName: "editorArea"
                // Each side set: a style's own (Material's) would override `padding`. Code leaves
                // room for its numbers, at the card's own spacing, so nothing moves card <-> editor
                padding: Theme.spacingM
                leftPadding: editor.numbered ? Theme.spacingM * 2 + gutter.implicitWidth : Theme.spacingM
                rightPadding: Theme.spacingM
                topPadding: Theme.spacingM
                bottomPadding: Theme.spacingM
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
                textFormat: TextEdit.PlainText
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                background: null

                onTextChanged: editor.edited()
                onCursorPositionChanged: {
                    if (editor.applying)
                        return;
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
                    else if (event.key === Qt.Key_Tab && editor.live) {
                        // Qt's rich text would indent its list; Markdown wants the character
                        const a = area.selectionStart, b = area.selectionEnd;
                        editor.change(editor.src.slice(0, a) + "\t" + editor.src.slice(b), a + 1, a + 1, false);
                    } else
                        return;
                    event.accepted = true;
                }

                // The line numbers, in the card's faint ink; a TextEdit, so its lines keep in step with the text's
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
            }
        }
    }
}
