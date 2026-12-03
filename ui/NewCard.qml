import QtQuick
import qs.Common
import "../core/Actions.js" as Actions
import "../core/Arrivals.js" as Rules
import "../core/Drag.js" as Outgoing
import "../core/Parse.js" as Parse

// A file just made (store/ArrivalWatch.qml), as the Island shows it: the USB card with a file's
// words (ShelfDaemon.qml showNew lends it the same sheet). Its name, its kind and size, the
// folder it landed in, and three buttons at most for what one does with a file just made
// (core/Arrivals.js cardChoices), the cross to let it go. A screenshot that "Put new screenshots
// on the shelf" added shows here too, said to be on the shelf, with Remove from shelf. It never takes the keys: whatever is
// being typed goes on. The name comes from the disk: plain text, as the drive's label is.
UsbCard {
    id: card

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
    act: id => daemon.newAct(id, drive.path)
    closable: true
    keyed: false
}
