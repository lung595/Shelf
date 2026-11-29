.pragma library

// "Never on disk": whether the shelf may delete a secret's entry from DMS's history once it holds the
// secret in memory. Pure so a gjs test pins the rule that keeps the user's old history safe.

// Only an entry that arrived after the daemon loaded (a higher clipboardStateUpdate revision) and is
// not pinned: deleting older entries would wipe the order and dates of the user's history on first run.
// A missing revision or a missing pinned flag answers no.
function shouldDelete(entry, loadRevision, entryRevision, settingOn) {
    return settingOn === true && typeof loadRevision === "number" && typeof entryRevision === "number"
        && entryRevision > loadRevision && !!entry && entry.pinned === false;
}
