import QtQuick
import QtTest
import qs.Common
import "ui"
import "core/Actions.js" as Actions

// The pane's terminal card (ui/Preview.qml) on the real feed: a click on a copied command edits
// it in place, the prompt kept; Esc puts the text back and writes nothing; Ctrl+Enter keeps the
// edit through clipboard.editEntry, same id, and the card shows it at once; a click beside the
// card keeps an edit too. The Copy button puts the entry back on the clipboard and turns into a
// tick once DMS confirms the copy, never on a refused one; Ctrl+C gives the same tick. While edited, no key leaves the field (F1, a held Shift, an arrow on the last line), a
// click on the card's own padding keeps the edit going, and Copy keeps the edit first, then
// copies once DMS saved it. Ctrl+E edits from the keyboard, Tab reaches Copy, Enter presses it,
// Esc gives the keys back. A command of several indented lines is drawn as the field lays it
// out (same lines, same height), and a click on the header keeps its edit.
// Made-up entries only, real mouse and key events. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string cmd: "sudo dnf install fprintd fprintd-pam"

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var pending: []
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            pending.push({
                "method": method,
                "params": params,
                "callback": callback
            });
        }
        function answer(method) {
            const i = pending.findIndex(p => p.method === method);
            if (i < 0)
                return false;
            const p = pending.splice(i, 1)[0];
            p.callback(p.method === "clipboard.search" ? {
                "result": {
                    "entries": [{
                            "id": 1,
                            "preview": h.cmd,
                            "isImage": false,
                            "mimeType": "text/plain",
                            "size": h.cmd.length,
                            "timestamp": Math.floor(Date.now() / 1000) - 300,
                            "pinned": false
                        }],
                    "total": 1,
                    "hasMore": false
                }
            } : p.method === "clipboard.getEntry" ? {
                "result": {
                    "id": p.params.id,
                    "isImage": false,
                    "data": Actions.toBase64(h.cmd)
                }
            } : {
                "result": "ok"
            });
            return true;
        }
        function sent(method) {
            return log.filter(l => l.startsWith(method));
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        tab: "clipboard"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    TestEvent {
        id: ev
    }
    Tally {
        id: tally
    }

    function find(node, test, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return null;
        seen.add(node);
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = find(kid, test, seen);
            if (hit)
                return hit;
        }
        return null;
    }
    property var hero: null
    property var input: null
    property var copy: null
    property var card: null
    property var shell: null
    property int row: 0
    property real cardTop: 0
    property real copyTop: 0
    property real lines: 0
    property int copies: 0
    readonly property string long: "git push --force-with-lease origin main --set-upstream-to-remote --no-verify-hooks --dry-run-only"

    readonly property var steps: [() => {
            // DMS's clipboard service is there: a copy goes through the feed, the panel stays
            daemon.clipboard = ({});
            dms.answer("clipboard.search");
        }, () => {
            face.show(daemon.feed.indexOf(1));
        }, () => {
            while (dms.answer("clipboard.getEntry")) {}
        }, () => {
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined && o.objectName !== "ghost");
            h.input = find(face, o => o.objectName === "terminalInput");
            h.copy = find(face, o => o.objectName === "terminalCopy");
            h.card = find(face, o => o.objectName === "terminalCard");
            h.shell = find(face, o => o.objectName === "terminalText");
            tally.check("a copied command shows the terminal card, editable, its Copy button there", [face.it.kind, hero.form, hero.editable, input !== null, copy !== null && copy.visible, copy?.iconName], ["command", "terminal", true, true, true, "content_copy"]);
            ev.mouseClick(h.card, h.card.width / 2, h.card.height - 10, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click on the card edits it, the keys in its field", [hero.editing, input.visible, input.activeFocus, input.text], [true, true, true, h.cmd]);
            input.cursorPosition = input.length;
            ev.keyClick(Qt.Key_X, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
        }, () => {
            tally.check("Esc cancels: nothing written, the face has the keys again", [hero.editing, dms.sent("clipboard.editEntry").length, input.activeFocus, face.full], [false, 0, false, h.cmd]);
            ev.mouseClick(h.card, h.card.width / 2, h.card.height - 10, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            input.cursorPosition = input.length;
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Y, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Return, Qt.ControlModifier, 0);
        }, () => {
            tally.check("Ctrl+Enter keeps it through clipboard.editEntry, same id, shown at once", [hero.editing, dms.sent("clipboard.editEntry"), face.full], [false, ["clipboard.editEntry " + JSON.stringify({
                        "id": 1,
                        "text": h.cmd + " y"
                    })], h.cmd + " y"]);
            ev.mouseClick(h.card, h.card.width / 2, h.card.height - 10, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            ev.keyClick(Qt.Key_Home, Qt.ControlModifier, 0);
            ev.keyClick(Qt.Key_Delete, Qt.NoModifier, 0);
            const beside = h.card.parent;
            ev.mouseClick(beside, beside.width / 2, 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click beside the card keeps the edit", [hero.editing, dms.sent("clipboard.editEntry").length, face.full], [false, 2, (h.cmd + " y").slice(1)]);
            while (dms.answer("clipboard.editEntry")) {}
            ev.mouseClick(copy, copy.width / 2, copy.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("Copy puts the entry on the clipboard, no tick before DMS confirms it", [dms.sent("clipboard.copyEntry").length, copy.iconName, hero.editing], [1, "content_copy", false]);
            dms.answer("clipboard.copyEntry");
        }, () => {
            tally.check("confirmed, it turns into a tick", copy.iconName, "check");
            h.row = face.it.id;
            ev.mouseClick(h.card, 4, h.card.height - 4, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            const card = h.card;
            h.cardTop = card.y;
            tally.check("a click on the card's padding edits it too", [hero.editing, input.activeFocus], [true, true]);
            ev.mouseClick(card, 4, 4, Qt.LeftButton, Qt.NoModifier, 0);
            ev.keyPress(Qt.Key_Shift, Qt.NoModifier, 0);
            ev.keyPress(Qt.Key_F1, Qt.ShiftModifier, 0);
            ev.keyRelease(Qt.Key_F1, Qt.ShiftModifier, 0);
            ev.keyPress(Qt.Key_Control, Qt.ShiftModifier, 0);
        }, () => {
            tally.check("no key leaves the field: no key sheet, no Shift or Ctrl hints, a click on the dots keeps the edit", [hero.editing, input.activeFocus, face.keysShown, face.holding.mods.length], [true, true, false, 0]);
            ev.keyRelease(Qt.Key_Control, Qt.ShiftModifier, 0);
            ev.keyRelease(Qt.Key_Shift, Qt.NoModifier, 0);
            input.cursorPosition = input.length;
            ev.keyClick(Qt.Key_Down, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Up, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_End, Qt.ControlModifier, 0);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Minus, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Minus, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Q, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Minus, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Backspace, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Left, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Left, Qt.NoModifier, 0);
        }, () => {
            tally.check("arrows stay in the field, hyphens typed as they are, the card's top stays", [face.it.id, hero.editing, input.text.endsWith(" --q"), input.text[input.cursorPosition], h.card.y], [h.row, true, true, "-", h.cardTop]);
            ev.mouseClick(copy, copy.width / 2, copy.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            const text = (h.cmd + " y").slice(1) + " --q";
            tally.check("Copy keeps the edit first, and waits for it to be saved", [hero.editing, dms.sent("clipboard.editEntry").pop(), dms.sent("clipboard.copyEntry").length, face.search.activeFocus], [false, "clipboard.editEntry " + JSON.stringify({
                        "id": 1,
                        "text": text
                    }), 1, true]);
            dms.answer("clipboard.editEntry");
        }, () => {
            tally.check("then copies", dms.sent("clipboard.copyEntry").length, 2);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            tally.check("Ctrl+E edits it, the caret at the end", [hero.editing, input.activeFocus, input.cursorPosition === input.length], [true, true, true]);
            ev.keyClick(Qt.Key_Tab, Qt.NoModifier, 0);
        }, () => {
            tally.check("Tab reaches Copy, the edit kept", [hero.editing, copy.activeFocus], [false, true]);
            ev.keyClick(Qt.Key_Return, Qt.NoModifier, 0);
        }, () => {
            tally.check("Enter presses it", [dms.sent("clipboard.copyEntry").length, copy.activeFocus], [3, true]);
            ev.keyClick(Qt.Key_Escape, Qt.NoModifier, 0);
        }, () => {
            tally.check("Esc gives the keys back to the face", [copy.activeFocus, face.search.activeFocus], [false, true]);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            input.text = "sudo dnf install fprintd \\\n    fprintd-pam\t--now\n";
            ev.keyClick(Qt.Key_Home, Qt.ControlModifier, 0);
        }, () => {
            const flick = h.shell.parent.parent;
            tally.check("several indented lines: the coloured text has the field's lines and height, all shown", [input.lineCount >= 3, h.shell.implicitHeight, flick.contentY, flick.height >= h.shell.implicitHeight], [true, input.implicitHeight, 0, true]);
            ev.mouseClick(face, face.width / 2, 4, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click on the header keeps the edit, whitespace and lines as typed", [hero.editing, dms.sent("clipboard.editEntry").pop()], [false, "clipboard.editEntry " + JSON.stringify({
                        "id": 1,
                        "text": "sudo dnf install fprintd \\\n    fprintd-pam\t--now\n"
                    })]);
            dms.answer("clipboard.editEntry");
        }, () => {
            tally.check("shown: no empty line for the trailing break, the line after a \\ has no program in bold", [h.shell.text.includes("<br></span>"), h.shell.text.includes("<b>fprintd-pam"), h.shell.text.includes("<b>sudo</b>")], [false, false, true]);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            input.text = h.long;
            ev.keyClick(Qt.Key_Return, Qt.ControlModifier, 0);
            dms.answer("clipboard.editEntry");
        }, () => {
            h.lines = h.shell.implicitHeight;
            ev.mouseClick(h.card, h.card.width / 2, h.card.height - 10, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a long hyphenated command keeps its lines as the edit begins: nothing jumps", [h.shell.text.includes("\u2060"), hero.editing, input.lineCount > 1, h.shell.implicitHeight], [false, true, true, h.lines]);
            input.insert(input.length, "\na\nb\nc\nd");
        }, () => {
            h.cardTop = h.card.y;
            h.copyTop = h.copy.mapToItem(face, 0, 0).y;
            ev.mousePress(copy, copy.width / 2, copy.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("Copy pressed after a longer edit: the keys stay in the field, card and button hold still", [input.activeFocus, hero.editing, h.card.y, h.copy.mapToItem(face, 0, 0).y], [true, true, h.cardTop, h.copyTop]);
            h.copies = dms.sent("clipboard.copyEntry").length;
            ev.mouseRelease(copy, copy.width / 2, copy.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("released, it saves and waits for the save, no tick yet", [hero.editing, dms.sent("clipboard.editEntry").pop().includes("\\nd\""), copy.iconName, dms.sent("clipboard.copyEntry").length], [false, true, "content_copy", h.copies]);
            dms.answer("clipboard.editEntry");
        }, () => {
            tally.check("then copies", dms.sent("clipboard.copyEntry").length, h.copies + 1);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            ev.keyClick(Qt.Key_X, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Return, Qt.ControlModifier, 0);
            ev.keyClick(Qt.Key_E, Qt.ControlModifier, 0);
        }, () => {
            ev.keyClick(Qt.Key_Y, Qt.NoModifier, 0);
            ev.keyClick(Qt.Key_Return, Qt.ControlModifier, 0);
            ev.mouseClick(copy, copy.width / 2, copy.height / 2, Qt.LeftButton, Qt.NoModifier, 0);
            dms.answer("clipboard.editEntry");
        }, () => {
            tally.check("two saves under way: one answer is not enough to copy", dms.sent("clipboard.copyEntry").length, h.copies + 1);
        }, () => {
            // DMS never answers the second save
            h.copies = h.copies + 1;
        }, () => {}, () => {}, () => {}, () => {
            tally.check("no answer in a few seconds: the copy goes anyway", dms.sent("clipboard.copyEntry").length, h.copies + 1);
            // The ones before it answered; their ticks let fade
            while (dms.pending.filter(p => p.method === "clipboard.copyEntry").length > 1)
                dms.answer("clipboard.copyEntry");
        }, () => {}, () => {}, () => {
            tally.check("the last copy unanswered, no tick", copy.iconName, "content_copy");
            // DMS refuses it
            const i = dms.pending.findIndex(p => p.method === "clipboard.copyEntry");
            dms.pending.splice(i, 1)[0].callback({
                "error": "no"
            });
        }, () => {
            tally.check("a refused copy shows no tick", copy.iconName, "content_copy");
            h.copies = dms.sent("clipboard.copyEntry").length;
            ev.keyClick(Qt.Key_C, Qt.ControlModifier, 0);
        }, () => {
            tally.check("Ctrl+C on the clipboard tab copies the entry, no tick before DMS confirms it", [dms.sent("clipboard.copyEntry").length, copy.iconName, copy.activeFocus], [h.copies + 1, "content_copy", false]);
            dms.answer("clipboard.copyEntry");
        }, () => {
            tally.check("confirmed, the card ticks as its own Copy does", copy.iconName, "check");
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
