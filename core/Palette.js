// proto(palette): design exploration, nothing here is wired to a real file yet.
// The commands of the Ctrl+K palette and the tiles the keyboard reaches, for one row or the
// ticked rows; which ones a typed word keeps and in what order. Pure, so tests/palette.test.js
// covers it; ui/Palette.qml draws the palette, ui/Tiles.qml the tiles, the face runs a command.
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

// Where a file can go. Made up here: the real ones are the places of the `placesfs` branch.
const places = [
    { "name": "Proton Drive", "icon": "cloud", "cloud": true },
    { "name": tr("Downloads"), "icon": "download" },
    { "name": tr("Documents"), "icon": "description" },
    { "name": "SanDisk Ultra", "icon": "usb" },
    { "name": "Factures 2026", "icon": "history", "recent": true },
    { "name": "Projets/shelf", "icon": "history", "recent": true }
];

// The tiles that are no family: "Copy to" in the lower row, and the two that turn the page
const copyTo = tr("Copy to");
const more = tr("More");
const back = tr("Back");
// The last choice of "Move to" and "Copy to": the palette on that family, with every place
const other = tr("Other…");

function command(id, group, icon, label, more) {
    return Object.assign({ id, group, icon, label, "text": "", "keys": "" }, more);
}

// The four families a tile opens (ui/Tiles.qml) and the palette lists, as { icon, label, choices }.
// s: { kind, count, places, phone }: the row's kind, how many rows it acts on, the places' names
// (the first three show, the rest are behind "Other…") and the reachable phone's name ("" for none).
function families(s) {
    const out = {
        "move": { "icon": "drive_file_move", "label": tr("Move to"), "choices": s.places.slice(0, s.most ?? 3).concat([other]) },
        "share": { "icon": "ios_share", "label": tr("Share"), "choices": ["Proton"].concat(s.phone ? [s.phone] : [], [tr("E-mail"), tr("QR code")]) }
    };
    if (s.kind === "image")
        out.image = { "icon": "image", "label": tr("Picture"), "choices": [tr("Wallpaper"), tr("Rotate"), tr("Print…"), tr("No GPS")] };
    if (s.count > 1)
        out.group = { "icon": "stacks", "label": tr("Group"), "choices": ["ZIP"].concat(s.pdf ? ["PDF"] : [], [tr("New folder")]) };
    return out;
}

// proto(dragux): the drop map. One ordered list of families for a drag and for the keys, so a drop
// and a key press share one map: what the kind does ("Actions"), then Group (several rows) or
// Picture (one picture), Move to, Copy to, Share. A family is { id, icon, label, short, choices };
// a choice { label, icon }, with act and choice for one of the kind's own actions (its label is
// then the choice, or the action's name), or pick for "Other…" (every place, in the palette).
// A family's first choice is what a quick drop on it does.
// s: as families(), plus own, the kind's own actions as core/Actions.js gives them (the cloud
// aside: it is one of Share's ways), and most, how many places show before "Other…".
const glyphs = { "Proton": "cloud", "E-mail": "mail", "QR code": "qr_code_2", "ZIP": "folder_zip", "PDF": "picture_as_pdf", "New folder": "create_new_folder",
                 "Wallpaper": "wallpaper", "Rotate": "rotate_right", "Print…": "print", "No GPS": "location_off", "Other…": "folder_open" };
function map(s) {
    const f = families(s);
    const own = [];
    for (const a of s.own ?? [])
        (a.choices.length > 0 ? a.choices : [""]).forEach(c => own.push({ "label": c === "" ? a.label : c, "icon": a.icon, "act": a, "choice": c }));
    const fam = (id, short, from) => f[from ?? id] ? [{ id, "icon": id === "copyto" ? "folder_copy" : f[id].icon, "label": id === "copyto" ? copyTo : f[id].label, short,
        "choices": f[from ?? id].choices.map(c => ({ "label": c, "icon": glyphs[c] ?? places.find(p => p.name === c)?.icon ?? (c === s.phone ? "phonelink" : f[from ?? id].icon), "pick": c === other })) }] : [];
    return (own.length > 0 ? [{ "id": "own", "icon": "bolt", "label": tr("Actions"), "short": tr("Actions"), "choices": own }] : [])
        .concat(fam("group", tr("Group")), s.count > 1 ? [] : fam("image", tr("Picture")), fam("move", tr("Move")), fam("copyto", tr("Copy"), "move"), fam("share", tr("Share")));
}

// Every command for s: { shelf, file, kind, count, pdf, phone }. `count` is the number of ticked
// rows (0: the current row alone); pdf, whether the ticked rows can become one PDF.
function commands(s) {
    const out = [];
    const many = s.count > 1;
    if (s.shelf && s.file) {
        places.forEach((p, i) => out.push(command("move", tr("Move"), p.icon, tr("Move to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? "Ctrl+M" : "" })));
        out.push(command("move", tr("Move"), "folder_open", tr("Move to %1"), { "arg": tr("another folder…"), "pick": true }));
        places.forEach((p, i) => out.push(command("copyto", tr("Copy to"), p.icon, tr("Copy to %1"), { "arg": p.name, "place": p, "keys": i === 0 ? tr("Ctrl+Shift+M") : "" })));
    }
    if (many && s.shelf && s.file) {
        out.push(command("group", tr("Group"), "folder_zip", tr("Group into one ZIP"), { "run": tr("Compressing"), "done": tr("Compressed to ZIP") }));
        if (s.pdf)
            out.push(command("group", tr("Group"), "picture_as_pdf", tr("Merge into one PDF"), { "run": tr("Merging"), "done": tr("Merged into one PDF") }));
        out.push(command("group", tr("Group"), "create_new_folder", tr("New folder with these items"), { "run": tr("Moving"), "done": tr("Put in a new folder") }));
    }
    if (s.shelf && s.file) {
        out.push(command("share", tr("Share"), "cloud", tr("Share with Proton Drive"), { "text": tr("opens drive.proton.me"), "run": tr("Uploading"), "done": tr("On Proton, drive.proton.me opened") }));
        if (s.phone)
            out.push(command("share", tr("Share"), "phonelink", tr("Send to %1"), { "arg": s.phone, "run": tr("Sending"), "done": tr("Sent to the phone") }));
        out.push(command("share", tr("Share"), "mail", tr("Attach to an e-mail"), { "done": tr("E-mail opened") }));
        out.push(command("share", tr("Share"), "qr_code_2", tr("QR code"), { "text": tr("to fetch it on the same Wi-Fi"), "done": tr("QR code shown") }));
    }
    if (s.shelf && s.kind === "image" && !many) {
        out.push(command("image", tr("Picture"), "wallpaper", tr("Set as wallpaper"), { "done": tr("Wallpaper set") }));
        out.push(command("image", tr("Picture"), "rotate_right", tr("Rotate right"), { "run": tr("Rotating"), "done": tr("Rotated") }));
        out.push(command("image", tr("Picture"), "rotate_left", tr("Rotate left"), { "run": tr("Rotating"), "done": tr("Rotated") }));
        out.push(command("image", tr("Picture"), "print", tr("Print…"), { "done": tr("Sent to the printer") }));
        out.push(command("image", tr("Picture"), "location_off", tr("Strip the location (GPS)"), { "run": tr("Cleaning"), "done": tr("Location stripped") }));
    }
    // What the keys already do: the palette lists them with their key, so it teaches them
    if (s.shelf) {
        out.push(command("copy", tr("Clipboard"), "content_copy", tr("Copy"), { "keys": "Ctrl+C" }));
        if (s.file)
            out.push(command("cut", tr("Clipboard"), "content_cut", tr("Cut"), { "keys": "Ctrl+X" }));
        if (s.file && !many)
            out.push(command("key", tr("Clipboard"), "route", tr("Copy path"), { "keys": "Ctrl+Alt+C" }));
    }
    if (!many) {
        out.push(command("key", tr("Row"), s.shelf ? "open_in_new" : "content_paste", s.shelf ? tr("Open") : tr("Paste"), { "keys": "↵" }));
        if (s.shelf && s.file)
            out.push(command("key", tr("Row"), "folder_open", tr("Show in folder"), { "keys": "Ctrl+↵" }));
        if (s.shelf)
            out.push(command("key", tr("Row"), "edit", tr("Rename"), { "keys": "F2" }));
        out.push(command("key", tr("Row"), "push_pin", tr("Pin or unpin"), { "keys": "Ctrl+S" }));
    }
    out.push(command("key", tr("Row"), "playlist_remove", many ? tr("Remove these items") : tr("Remove"), { "keys": tr("Del"), "danger": true }));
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
