// The commands of the Ctrl+K palette for one row or the ticked rows, and the panel's own ones
// that need no row; which ones a typed word keeps and in what order. Pure, so
// tests/palette.test.js covers it; ui/KeyPalette.qml draws the palette, the face runs a command
// (ShelfFace.command), the daemon does the work.
.pragma library

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// Lower case, accents off: "pro" finds "Proton", "telech" finds "Téléchargements"
function fold(s) {
    return String(s).toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
}

// How well a text answers the typed words: 0 for no word typed; lower is better; -1 when a word
// is nowhere in it. A word that starts the text counts 0, one that starts a word 1, else 3.
function score(text, query) {
    const t = fold(text);
    let total = 0;
    for (const word of fold(query).split(/\s+/).filter(w => w !== "")) {
        const at = t.indexOf(word);
        if (at < 0)
            return -1;
        total += at === 0 ? 0 : /[^a-z0-9]/.test(t[at - 1]) ? 1 : 3;
    }
    return total;
}

function command(id, group, icon, label, more) {
    return Object.assign({ id, group, icon, label, "text": "", "keys": "" }, more);
}

// The group a row menu entry (core/Menu.js) joins in the palette, by its id
const groups = {
    "with": tr("Open with"), "copy": tr("Copy as"), "act": tr("Actions"), "install": tr("Actions"),
    "send": tr("Share"), "qr": tr("Share"), "save": tr("File"), "trash": tr("File"), "erase": tr("File"),
    "sensitive": tr("Row"), "compare": tr("Actions")
};

// The row menu's entries as commands, those of its submenus too ("Convert › JPG"): what the
// palette shares with the menu runs through the same daemon.menuDo. Left out: what the palette
// says with its own key (pin, rename, reveal, remove), the favourite folders (they are places
// here), and an entry the menu greys (a missing tool: its Install entry comes instead).
function fromMenu(tree) {
    const out = [];
    const walk = (list, parent) => {
        for (const e of list) {
            if (e.id === "sub") {
                walk(e.items, e);
                continue;
            }
            if (!groups[e.id] || e.enabled === false)
                continue;
            const sub = parent !== null && e.id === "act";
            out.push(command("menu", groups[e.id], e.icon, sub ? parent.label : e.label, {
                "entry": e,
                // A submenu's line names its choice after the action ("Convert › JPG")
                "choice": sub ? e.text ?? "" : "",
                // A device to send to is a name, never translated; so is an app of Open with (plain)
                "arg": e.id === "send" && e.device ? e.device.name : undefined,
                "plain": e.id === "with",
                "danger": e.danger === true
            }));
        }
    };
    walk(tree, null);
    return out;
}

// Every command for s: { shelf, file, many, kind, places, menu, link, usb, priv, queue }.
// kind: the current row's ("" for none: the panel's own commands only); file: every row it acts
// on has a file; many: ticked rows (more than one); places: where a file can go,
// [{ key, name, icon, cloud }] (named, never translated: a folder's or an account's own name, or
// already in the user's language); menu: the row menu's tree (core/Menu.js entries), [] for
// ticked rows; link: the account a row's file was sent to ("" for none), whose link can be
// copied again; usb: the plugged drive's name ("" for none); priv, queue: private mode and the
// paste queue are on.
function commands(s) {
    const out = [];
    const many = s.many === true;
    if (s.shelf && s.file) {
        s.places.forEach((p, i) => out.push(command("move", tr("Move to"), p.icon, tr("Move to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? "Ctrl+M" : "" })));
        out.push(command("move", tr("Move to"), "folder_open", tr("Move to %1"), { "arg": tr("another folder…"), "pick": true }));
        s.places.forEach((p, i) => out.push(command("copyto", tr("Copy to"), p.icon, tr("Copy to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? tr("Ctrl+Shift+M") : "" })));
        out.push(command("copyto", tr("Copy to"), "folder_open", tr("Copy to %1"), { "arg": tr("another folder…"), "pick": true }));
    }
    if (s.shelf && (s.link ?? "") !== "" && !many)
        out.push(command("link", tr("Share"), "link", tr("Copy the link again"), { "text": s.link }));
    out.push(...fromMenu(s.menu ?? []));
    // What the keys already do: the palette lists them with their key, so it teaches them
    if (s.kind !== "") {
        out.push(command("copy", tr("Clipboard"), "content_copy", tr("Copy"), { "keys": "Ctrl+C" }));
        if (s.shelf && s.file && !many)
            out.push(command("key", tr("Clipboard"), "route", tr("Copy path"), { "keys": "Ctrl+Alt+C" }));
        if (!many) {
            out.push(command("key", tr("Row"), s.shelf ? "open_in_new" : "content_paste", s.shelf ? tr("Open") : tr("Paste"), { "keys": "↵" }));
            out.push(command("key", tr("Row"), "open_in_full", tr("Expand"), { "keys": tr("Space") }));
            if (s.shelf && s.file)
                out.push(command("key", tr("Row"), "folder_open", tr("Show in folder"), { "keys": "Ctrl+↵" }));
            if (s.shelf)
                out.push(command("key", tr("Row"), "edit", tr("Rename"), { "keys": "F2" }));
            out.push(command("key", tr("Row"), "push_pin", tr("Pin or unpin"), { "keys": "Ctrl+S" }));
        }
        out.push(command("key", tr("Row"), "playlist_remove", many ? tr("Remove these items") : tr("Remove"), { "keys": tr("Del"), "danger": true }));
    }
    // The panel's own, with no row needed
    if ((s.usb ?? "") !== "")
        out.push(command("do", tr("Panel"), "eject", tr("Eject %1"), { "arg": s.usb, "what": "eject" }));
    if (!s.shelf) {
        out.push(command("do", tr("Panel"), "visibility_off", s.priv ? tr("End private mode") : tr("Private mode"), { "what": "private" }));
        out.push(command("do", tr("Panel"), "queue", s.queue ? tr("Stop the paste queue") : tr("Paste queue"), { "what": "queue" }));
    }
    out.push(command("do", tr("Panel"), "clear_all", s.shelf ? tr("Clear the shelf") : tr("Clear the history"), { "what": "clear", "danger": true }));
    out.push(command("do", tr("Panel"), "settings", tr("Settings"), { "what": "settings" }));
    return out;
}

// The commands a typed text keeps, best first; an empty text keeps them all in their order.
// scope: "" for all, else only that command id ("move" after Ctrl+M, "copyto" after Ctrl+Shift+M).
// said(command) is everything its row shows, already in the user's language: the search reads that.
function find(list, scope, query, said) {
    return list.filter(c => scope === "" || c.id === scope)
               .map((c, i) => ({ c, i, "s": score(said(c), query) }))
               .filter(r => r.s >= 0).sort((a, b) => a.s - b.s || a.i - b.i).map(r => r.c);
}
