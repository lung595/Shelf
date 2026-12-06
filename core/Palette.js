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
    "sensitive": tr("Row"), "compare": tr("Actions"), "translate": tr("Row"), "untranslate": tr("Row")
};

// The row menu's families a palette line opens, with that line's icon
const folds = { [tr("Open with")]: "apps", [tr("Copy as")]: "content_copy", [tr("Actions")]: "bolt", [tr("Share")]: "share" };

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

// Every command for s: { shelf, browse, file, many, kind, places, menu, link, qr, usb, format, priv, queue }.
// browse: a place is browsed, where Ctrl+S puts the row on the shelf rather than pins it.
// kind: the current row's ("" for none: the panel's own commands only); file: every row it acts
// on has a file; many: ticked rows (more than one); places: where a file can go,
// [{ key, name, icon, cloud }] (named, never translated: a folder's or an account's own name, or
// already in the user's language); menu: the row menu's tree (core/Menu.js entries), [] for
// ticked rows; link: the account a row's file was sent to ("" for none), whose link can be
// copied again; qr: the entries of the QR code's menu while it shows ([] for none); usb: the
// plugged drive's name ("" for none); bare: nothing is mounted from it
// and nothing can be (blank, locked), so it has no Eject; format: that drive is the one
// browsed or the tile the keys are on, and may be formatted; priv, queue: private mode and the
// paste queue are on.
function commands(s) {
    const out = [];
    const many = s.many === true;
    // What the keys already do, first: the most used, and the palette lists them with their key,
    // so it teaches them
    if (s.kind !== "") {
        out.push(command("copy", tr("Clipboard"), "content_copy", tr("Copy"), { "keys": "Ctrl+C" }));
        if (s.shelf && s.file && !many)
            out.push(command("key", tr("Clipboard"), "route", tr("Copy path"), { "keys": "Ctrl+Alt+C" }));
        if (!many) {
            out.push(command("key", tr("Row"), s.shelf ? "open_in_new" : "content_paste", s.shelf ? tr("Open") : tr("Paste"), { "keys": "↵" }));
            out.push(command("key", tr("Row"), "open_in_full", tr("Expand"), { "keys": tr("Space") }));
            // A video the pane can play (s.video): the same as its round button
            if (s.video)
                out.push(command("key", tr("Row"), "play_arrow", tr("Play or pause"), { "keys": tr("Shift+Space") }));
            if (s.shelf && s.file)
                out.push(command("key", tr("Row"), "folder_open", tr("Show in folder"), { "keys": "Ctrl+↵" }));
            if (s.shelf)
                out.push(command("key", tr("Row"), "edit", tr("Rename"), { "keys": "F2" }));
            out.push(s.browse ? command("key", tr("Row"), "inventory_2", tr("Keep on the shelf"), { "keys": "Ctrl+S" }) : command("key", tr("Row"), "push_pin", tr("Pin or unpin"), { "keys": "Ctrl+S" }));
        }
        out.push(command("key", tr("Row"), "playlist_remove", many ? tr("Remove these items") : tr("Remove"), { "keys": tr("Del"), "danger": true }));
    }
    if (s.shelf && (s.link ?? "") !== "" && !many)
        out.push(command("link", tr("Share"), "link", tr("Copy the link again"), { "text": s.link }));
    // The QR code the pane shows: its own menu's entries (core/Menu.js qrEntries), a device's too
    for (const e of (s.qr ?? []).reduce((all, e) => all.concat(e.id === "sub" ? e.items : [e]), []))
        if (e.id !== "")
            out.push(command("qr", tr("QR code"), e.icon, e.label, { "entry": e, "arg": e.device ? e.device.name : undefined }));
    // A menu entry the keys already say ("Copy path" of Copy as) comes once, with its key
    const menu = fromMenu(s.menu ?? []).filter(m => m.choice !== "" || !out.some(c => c.label === m.label));
    // A family of several (Open with, Copy as, Actions, Share) is one line while nothing is
    // typed, that opens it alone (find); a typed word finds its entries
    for (const m of menu) {
        m.folded = folds[m.group] !== undefined && menu.filter(o => o.group === m.group).length > 1;
        if (m.folded && !out.some(c => c.id === "scope" && c.what === m.group))
            out.push(command("scope", tr("File"), folds[m.group], tr("%1…"), { "arg": m.group, "what": m.group }));
        out.push(m);
    }
    // The places after the kind's own actions: Ctrl+M and Ctrl+Shift+M list them alone. With
    // nothing typed, the list has one line each for them instead, that opens that list (find)
    if (s.shelf && s.file) {
        out.push(command("scope", tr("File"), "drive_file_move", tr("Move to…"), { "what": "move", "keys": "Ctrl+M" }));
        out.push(command("scope", tr("File"), "file_copy", tr("Copy to…"), { "what": "copyto", "keys": tr("Ctrl+Shift+M") }));
        s.places.forEach((p, i) => out.push(command("move", tr("Move to"), p.icon, tr("Move to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? "Ctrl+M" : "" })));
        out.push(command("move", tr("Move to"), "folder_open", tr("Move to %1"), { "arg": tr("another folder…"), "pick": true }));
        s.places.forEach((p, i) => out.push(command("copyto", tr("Copy to"), p.icon, tr("Copy to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? tr("Ctrl+Shift+M") : "" })));
        out.push(command("copyto", tr("Copy to"), "folder_open", tr("Copy to %1"), { "arg": tr("another folder…"), "pick": true }));
    }
    // The panel's own, with no row needed
    if ((s.usb ?? "") !== "" && s.bare !== true)
        out.push(command("do", tr("Panel"), "eject", tr("Eject %1"), { "arg": s.usb, "what": "eject" }));
    // Its sheet and a confirmation come first: nothing is erased from here
    if ((s.usb ?? "") !== "" && s.format === true)
        out.push(command("do", tr("Panel"), "usb", tr("Format %1…"), { "arg": s.usb, "what": "format", "danger": true }));
    if (!s.shelf) {
        out.push(command("do", tr("Panel"), "visibility_off", s.priv ? tr("End private mode") : tr("Private mode"), { "what": "private" }));
        out.push(command("do", tr("Panel"), "queue", s.queue ? tr("Stop the paste queue") : tr("Paste queue"), { "what": "queue" }));
    }
    out.push(command("do", tr("Panel"), "clear_all", s.shelf ? tr("Clear the shelf") : tr("Clear the history"), { "what": "clear", "danger": true }));
    out.push(command("do", tr("Panel"), "settings", tr("Settings"), { "what": "settings" }));
    return out;
}

// The palette's sections, in their order: what acts on the row or the ticked rows, the panel's
// own, then everything that removes, erases or formats, apart at the end
const sections = ["item", "panel", "danger"];

function section(c) {
    return c.danger ? "danger" : c.id === "do" ? "panel" : "item";
}

// The list in its sections' order, each keeping its own (a search's best first); a section with
// nothing left is simply absent. The palette draws and walks the list in this order.
function sectioned(list) {
    // QML's engine has no flatMap
    return [].concat(...sections.map(name => list.filter(c => section(c) === name)));
}

// The clipboard's "Clear N matching" before its full clear, while a search finds n unpinned entries
function withMatching(list, n) {
    if (n <= 0)
        return list;
    const at = list.findIndex(c => c.what === "clear");
    const line = command("do", tr("Panel"), "filter_alt_off", tr("Clear %1 matching"), { "arg": String(n), "what": "clearMatching", "danger": true });
    return list.slice(0, at).concat([line], list.slice(at));
}

// The actions of a kind as drop pane choices, one per action and choice ("Convert › PNG"):
// { label, icon, act, choice }. first(action) is the choice a quick drop applies (the one used
// last): it comes first among the action's own.
function choices(actions, first) {
    const out = [];
    for (const a of actions) {
        const lead = first ? first(a) : "";
        const list = a.choices.length > 0 ? [lead].concat(a.choices.filter(c => c !== lead)).filter(c => c !== "") : [""];
        list.forEach(c => out.push({ "label": c === "" ? a.label : c, "icon": a.icon, "act": a, "choice": c }));
    }
    return out;
}

// The drop pane's families, in its order (ui/DropPane.qml): what a drag can do to a file, and
// what Alt and a digit do to the current row. A family is { id, icon, label, choices }; its first
// choice is what a quick drop on it does. s: { own, image, more, group, share, places, most }:
// own, the kind's own actions (choices()); image, a file's other ones (Catalogue's, the row
// menu's: named Image for a picture, More, when `more`, for any other kind); group,
// what several rows make together ({ label, icon, stack }, core/Stack.js); share, where it goes
// ({ label, icon, act, choice } or { label, icon, device }); places, the folders a file can be
// copied or moved to, the first `most` of them shown. Every place, device and account is in one
// family, Send to, each once: its places first, then where it is shared, then "Other…" (the
// palette). `verbs` says it has places, so its Copy | Move switch shows (ShelfFace.famOf). A
// family with no choice is left out; Group comes in Image's place.
function map(s) {
    const out = [];
    const fam = (id, icon, label, list) => {
        if (list.length > 0)
            out.push({ id, icon, label, "choices": list });
    };
    const places = (s.places ?? []).slice(0, s.most ?? 3).map(p => ({ "label": p.name, "icon": p.icon, "place": p }));
    const other = { "label": tr("Other…"), "icon": "more_horiz", "pick": true };
    fam("own", "bolt", tr("Actions"), s.own ?? []);
    if ((s.group ?? []).length > 0)
        fam("group", "stacks", tr("Group"), s.group);
    else
        fam("image", s.more ? "more_horiz" : "image", s.more ? tr("More") : tr("Image"), s.image ?? []);
    fam("send", "send", tr("Send to"), s.places ? places.concat(s.share ?? [], [other]) : s.share ?? []);
    if (s.places && out.length > 0 && out[out.length - 1].id === "send")
        out[out.length - 1].verbs = true;
    return out;
}

// The commands a typed text keeps, best first; an empty text keeps them all in their order.
// scope: "" for all, else only that command id ("move" after Ctrl+M, "copyto" after Ctrl+Shift+M).
// scope may also be a row menu family ("Open with"). Unscoped with nothing typed, the places and
// the folded families are behind their own line ("Move to…", "Open with…"), so the list is
// short; a typed word finds them. said(command) is everything its row shows, already in the
// user's language: the search reads that.
function find(list, scope, query, said) {
    const typed = String(query).trim() !== "";
    return list.filter(c => scope === "" ? typed || c.id !== "move" && c.id !== "copyto" && !c.folded : c.id === scope || c.id === "menu" && c.group === scope)
               .map((c, i) => ({ c, i, "s": score(said(c), query) }))
               .filter(r => r.s >= 0).sort((a, b) => a.s - b.s || a.i - b.i).map(r => r.c);
}
