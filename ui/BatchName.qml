import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Rename.js" as Rename

// The batch rename's field, at the foot of the face in place of the stack's bar: F2 with several
// shelf rows ticked, or the bar's "Rename…". One name for all, numbered by core/Rename.js. The
// line under the field shows the first names and the last as they will be, or the name that is
// in the way, before anything moves. Enter renames; Esc, or the keyboard going elsewhere,
// renames nothing. The daemon runs the moves: they end even if the face closes.
Item {
    id: batch

    required property var face
    readonly property var daemon: face.daemon
    readonly property bool shown: face.batching
    // The ticked rows with a file to rename, in row order; the other ticked rows are skipped
    readonly property var files: shown ? daemon.batchFiles() : []
    readonly property int skipped: shown ? daemon.picked.length - files.length : 0
    // null while the field is blank: nothing would be renamed
    readonly property var plan: shown ? Rename.plan(field.text, files) : null
    // A new name the disk already has, asked once the typing rests; "" when none
    property string clash: ""
    readonly property bool bad: plan !== null && (plan.error !== "" || clash !== "")
    // Enter was taken and the files are moving: a second Enter (a held key) must not start again
    property bool running: false

    // Enter: a blank name, or one that changes nothing, only closes the field; a name that is
    // refused or in the way keeps it open on its message
    function accept() {
        if (!plan || plan.error === "" && plan.moves.length === 0)
            return face.endBatch();
        if (plan.error !== "" || running)
            return;
        running = true;
        daemon.batchRename(field.text, result => {
            // The face may be gone by now
            if (!batch)
                return;
            batch.running = false;
            if (!batch.shown)
                return;
            if (result && result.clash !== "")
                batch.clash = result.clash;
            else
                batch.face.endBatch();
        });
    }

    implicitHeight: Theme.buttonHeightS + Theme.spacingXS + said.implicitHeight
    opacity: shown ? 1 : 0
    visible: shown

    onShownChanged: {
        if (!shown)
            return;
        field.text = "";
        clash = "";
        field.forceActiveFocus();
    }

    Behavior on opacity {
        Motion.Effect {}
    }

    // The disk is asked 200 ms after the last key, not on every one
    Timer {
        id: check

        interval: 200
        onTriggered: {
            const typed = field.text;
            if (!batch.plan || batch.plan.error !== "" || batch.plan.moves.length === 0)
                return;
            batch.daemon.files.batchCheck(batch.plan.moves, found => {
                if (batch && field.text === typed)
                    batch.clash = found.clash;
            });
        }
    }

    DTextField {
        id: field

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        fieldHeight: Theme.buttonHeightS
        onTextChanged: {
            batch.clash = "";
            check.restart();
        }
        onInputFocusedChanged: {
            if (!inputFocused && batch.shown)
                batch.face.endBatch();
        }
        // Enter and Esc stay here, or the face would take them (Enter opens, Esc closes the Island)
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape)
                batch.face.endBatch();
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                batch.accept();
            else if (![Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab, Qt.Key_Backtab].includes(k))
                return;
            event.accepted = true;
        }
    }

    StyledText {
        id: said

        anchors.top: field.bottom
        anchors.topMargin: Theme.spacingXS
        anchors.left: parent.left
        anchors.right: parent.right
        wrapMode: Text.NoWrap
        maximumLineCount: 1
        elide: Text.ElideRight
        font.pixelSize: Theme.fontSizeSmall
        color: batch.bad ? Theme.error : Theme.surfaceVariantText
        text: {
            const skip = batch.skipped > 0 ? "  ·  " + I18n.trFor("shelf", "Skipped, no file: %1").arg(batch.skipped) : "";
            if (!batch.plan)
                return I18n.trFor("shelf", "x gives x1, x2…  ·  trip 05 starts at 05  ·  # places the number") + skip;
            if (batch.plan.error !== "")
                return batch.daemon.files.said(batch.plan.error);
            if (batch.clash !== "")
                return I18n.trFor("shelf", "%1 already exists: nothing is renamed").arg(batch.clash);
            return Rename.sample(batch.plan.names) + skip;
        }
    }
}
