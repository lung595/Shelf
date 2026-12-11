import QtQuick
import qs.Common
import "../core/Actions.js" as Actions
import "../core/Arrivals.js" as Rules
import "../core/Drag.js" as Outgoing
import "../core/Files.js" as Files
import "../core/Parse.js" as Parse

// A file just made (store/ArrivalWatch.qml), as the Island shows it: the USB card with a file's
// words (ShelfDaemon.qml showNew lends it the same sheet). Its name, its kind and size, the
// folder it landed in, and one group of buttons as wide as the card: three at most with words
// for what one does with a file just made (core/Arrivals.js cardChoices), then the bin, red
// (the file goes to the Trash at once, and the card says so with Undo for a few seconds, never
// deleted for good), and three dots for the rest (core/Menu.js cardEntries: Rename, the
// kind's own Shelf actions, the Cloud, a phone). The cross lets it go. A screenshot that "Put
// new screenshots on the shelf" added shows here too, said to be on the shelf, with Remove from
// shelf. A click on the name renames the file there; the badge can be dragged into another app.
// It never takes the keys by itself: whatever is being typed goes on, even when it opens under
// the pointer. The pointer moved over it takes them (F2 renames, Delete moves to the Trash,
// Escape folds, the arrows and Enter walk its open menu) until a moment after it leaves, unless
// a name is being typed or the menu is open; a click on the card keeps them until it folds; the name's
// field has them while it is open. `dms ipc call shelf renameNew` opens the field from a key of
// the user's.
// The name comes from the disk: plain text, as the drive's label is.
UsbCard {
    id: card

    readonly property alias menu: menu
    readonly property string file: drive?.path ?? ""
    readonly property bool trashed: (drive?.trashed ?? "") !== ""
    // Its name is being typed, or its menu is open: the daemon does not fold it meanwhile
    readonly property bool held: renaming || applying || menu.renderActive

    // The Island's surface this card sits in, for the menu: its screen, its place there and the
    // tracker that keeps the Island open under a menu (as ui/ShelfFace.qml surface()). None in a
    // preview or a test: the menu is placed in the window then.
    function surface() {
        for (let p = parent; p; p = p.parent)
            if (p.launcherTransientSurfaceTracker !== undefined)
                return {
                    "tracker": p.launcherTransientSurfaceTracker,
                    "screen": p.effectiveScreen,
                    "x": p.targetScreenX,
                    "y": p.targetScreenY
                };
        const here = card.mapToItem(null, 0, 0);
        return {
            "tracker": null,
            "screen": null,
            "x": here.x,
            "y": here.y
        };
    }

    // The three dots: the menu under the buttons, its right edge on theirs, or above the card
    // on an Island at the foot of the screen (core/Arrivals.js menuSpan). The devices are read
    // again on each open and join the menu when known.
    function more() {
        const where = surface();
        // The menu keeps spacingM from the panel it is told: one that ends where the buttons do
        stand.where = Object.assign({}, where, {
            "x": where.x + card.pad - Theme.spacingM
        });
        daemon.listDevices();
        menu.model = daemon.shelfItems;
        menu.row = {
            "id": "card",
            "card": true,
            "kind": Actions.kindOf(drive.name),
            "name": drive.name,
            "buttons": choices.map(c => c.id)
        };
        menu.transientSurfaceTracker = where.tracker;
        const span = Rules.menuSpan(where.y, where.y + card.height - card.pad + Theme.spacingXS, where.screen?.height ?? 0);
        menu.show(where.screen, where.x + card.width, span.y, false, span.from, span.to);
    }

    live: daemon.newCard
    title: drive?.name ?? ""
    // (no size for a screenshot added by itself: nothing looked at it)
    detail: drive ? [drive.name.includes(".") ? drive.name.slice(drive.name.lastIndexOf(".") + 1).toUpperCase() : "", drive.size > 0 ? Parse.size(drive.size) : ""].filter(w => w !== "").join(" · ") : ""
    glyph: Actions.glyph[Actions.kindOf(title)] ?? "draft"
    // Only a picture is read: a video's first frame would need a tool run for a card that lasts seconds
    picture: drive && Actions.kindOf(drive.name) === "image" ? Outgoing.uri(drive.path) : ""
    // The folder, or that it is on the shelf already, and how many more came with it
    says: drive ? ({
            "kind": drive.shelved ? "trusted" : "unknown",
            "icon": drive.shelved ? "check_circle" : "folder_open",
            "words": (drive.shelved ? I18n.trFor("shelf", "On the shelf") : Rules.folderOf(drive.path, daemon.store.home)) + (drive.more > 0 ? " · +" + drive.more : "")
        }) : null
    choices: drive ? daemon.newChoices(drive.name, drive.shelved === true) : []
    act: id => id === "more" ? more() : daemon.newAct(id, drive.path)
    closable: true
    keyed: false
    // Its open menu's keys come through the card: they stay with it when the pointer goes to the menu
    kept: menu.renderActive
    // (what its three English words ask for: the French card and the short names match it)
    least: 530
    // Under its open menu the keys are the menu's (as the shelf's own, ui/ShelfFace.qml key):
    // F2 and Delete would act on a file the menu hides
    keys: event => {
        if (!menu.renderActive)
            return false;
        const k = event.key;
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
        return true;
    }
    // In the Trash it has no name to change and nothing to drag
    editable: live !== null && !trashed
    carry: live !== null && !trashed
    // The typed name, checked as it is typed (core/Files.js); a name already there is the disk's to say
    check: text => {
        const to = Files.renameTarget(drive.path, text);
        return to.ok || to.error === "same" ? "" : daemon.files.said(to.error);
    }
    apply: (text, done) => daemon.newRename(drive.path, text, done)
    // Whole until the file is in the Trash, and while the pointer holds the card
    notice: trashed ? ({
            "icon": "delete",
            "words": I18n.trFor("shelf", "Moved to Trash"),
            "id": "undo",
            "button": I18n.trFor("shelf", "Undo"),
            "ms": daemon.undoMs,
            "paused": drive.trashed !== "done" || daemon.undoPaused
        }) : null
    onLifted: daemon.prepareNew(drive.path)
    onCarried: picture => daemon.grabNew(drive.path, picture)
    onDropped: daemon.unprepare()
    onTrashedChanged: if (trashed)
        menu.hide()
    // Another file took the card: the open menu was the other's (its own rename closed it already)
    onFileChanged: if (!applying)
        menu.hide()
    Component.onDestruction: menu.hide()

    Binding {
        target: card.daemon
        property: "newHeld"
        value: card.held
    }

    Connections {
        target: card.daemon

        function onRenameAsked() {
            card.rename();
        }
    }

    // What the row menu asks of the face it belongs to (ui/RowMenu.qml): the daemon, where the
    // panel is, and what to do with a picked entry
    QtObject {
        id: stand

        readonly property var daemon: card.daemon
        property var where: null
        readonly property real width: card.width - card.pad * 2 + Theme.spacingM * 2

        function surface() {
            return where;
        }
        function picked(model, id, entry) {
            if (entry.id === "rename")
                card.rename();
            else if (card.live)
                card.daemon.newDo(card.drive.path, entry);
        }
    }

    RowMenu {
        id: menu

        face: stand
    }
}
