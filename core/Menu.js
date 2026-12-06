// The overflow menu of a row (its three dots, a right click, Menu or Shift+F10): what it offers
// for a kind and a tab, as a tree of submenus; how one level fits the panel; the apps of "Open
// with", the favourite folders of "Copy to" and the drag's tile for them, "Copy image"'s type; the kdeconnect-cli
// lines that send to a device (lot 6, menu11).
// Pure, so tests/menu.test.js covers it; ui/RowMenu.qml draws one level and the daemon does each entry.
.pragma library

.import "Actions.js" as Actions
.import "Batch.js" as Batch
.import "Catalogue.js" as Catalogue
.import "Detect.js" as Detect
.import "Peek.js" as Peek

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

function item(id, icon, label, more) {
    return Object.assign({
        id,
        icon,
        label
    }, more);
}

// A submenu ("Convert ›"): key names it in the trail of open submenus, items are its entries
function sub(key, icon, label, items) {
    return item("sub", icon, label, {
        key,
        items
    });
}

// Every entry, those inside submenus too
function walk(list, each) {
    for (const e of list) {
        each(e);
        if (e.id === "sub")
            walk(e.items, each);
    }
}

// A submenu is greyed when nothing inside it can be done
function settle(list) {
    for (const e of list)
        if (e.id === "sub") {
            settle(e.items);
            e.enabled = e.enabled !== false && e.items.some(c => c.id !== "" && c.enabled !== false);
        }
    return list;
}

function entries(row, on) {
    const file = Actions.files.includes(row.kind);
    const secret = row.kind === "secret" || row.kind === "otp";
    const devices = secret || row.held ? [] : on.devices ?? [];
    const out = [];
    if (!row.held)
        out.push(row.pinned ? item("pin", "keep_off", tr("Unpin")) : item("pin", "push_pin", tr("Pin")));
    if (on.shelf && file && row.kind !== "folder")
        out.push(item("save", "save_as", tr("Save a copy…")));
    if (on.shelf)
        out.push(item("rename", "edit", tr("Rename")));
    // A pinned entry of the real history can be named (F2); a secret never
    if (!on.shelf && on.real && row.pinned && !secret && !row.held)
        out.push(item("rename", "label", tr("Name…")));
    if (on.shelf && file) {
        out.push(item("reveal", "folder_open", tr("Show in folder")));
        out.push(sub("with", "apps", tr("Open with"), (on.apps ?? []).map(a => item("with", a.icon, a.name, {
            "app": a,
            "text": a.name
        }))));
        const copies = [item("copy", "route", tr("Copy path"), {
                "what": "path"
            }), item("copy", "label", tr("Copy name"), {
                "what": "name"
            })];
        if (row.kind !== "folder" && ["md"].concat(Peek.texts).includes(Peek.form(row.name ?? "")))
            copies.push(item("copy", "article", tr("Copy contents"), {
                "what": "contents"
            }));
        if (row.kind === "image")
            copies.push(item("copy", "image", tr("Copy image"), {
                "what": "image"
            }));
        out.push(sub("copy", "content_copy", tr("Copy as"), copies));
        if (row.kind !== "folder" && (on.folders ?? []).length > 0)
            out.push(sub("copyto", "folder_copy", tr("Copy to"), on.folders.map(f => item("copyto", "folder", f.name, {
                "folder": f.path,
                "text": f.name
            }))));
    }
    if (!file && !secret && !row.held)
        out.push(item("sensitive", "lock", tr("Mark sensitive")));
    // A text in another language, in the user's own (on.translate: the feature is on): a copied
    // text that is no secret, a shelf .txt or Markdown file, a PDF when pdftotext can read it
    // (on.pdf). The pane's card does the work, on this machine; while it shows on the row
    // (on.translated) the entry sends it away, as the card's close button does
    const named = String(row.name ?? row.title ?? "");
    if (on.translate && !secret && !row.held && !row.missing
        && (on.shelf ? file && (["txt"].concat(Peek.markdown).includes(Peek.extOf(named)) || row.kind === "pdf" && on.pdf === true) : row.kind === "text" || row.kind === "markdown"))
        out.push(on.translated ? item("untranslate", "close", tr("Close the translation")) : item("translate", "translate", tr("Translate")));
    // Two texts ticked, this row one of them: the stack's Compare (core/Stack.js says when)
    if (on.compare)
        out.push(item("compare", "difference", tr("Compare")));

    const acts = [];
    const add = (a, choices) => acts.push(act(a, choices));
    Actions.tiles(row.kind, on.real, on.clouds).filter(a => devices.length > 0 || a.key !== "qr").forEach(a => add(a, a.choices));
    // Merge needs the other PDFs: the stack's "Merge PDFs" does it
    if (on.shelf && file)
        Catalogue.menu(row.kind).filter(a => a.id !== "merge").forEach(a => add(a, a.choices.length > 1 ? a.choices.map(c => c.label) : [""]));
    const installs = installsFor(acts, on);
    const sends = sendsTo(devices);
    if (devices.length === 0 && !file)
        sends.push(item("qr", "qr_code_2", tr("QR code")));

    for (const group of [acts, installs, sends])
        if (group.length > 0)
            out.push(item("", "", ""), ...group);
    // The shelf's Remove only takes the row away: neither red nor a bin. The clipboard's Delete erases the entry.
    out.push(item("", "", ""), on.shelf ? item("delete", "playlist_remove", tr("Remove from the shelf")) : item("delete", "delete", tr("Delete"), {
        "danger": true
    }));
    // The file itself, in a section of its own after Remove, so the two are never taken for each
    // other: only the user's own file (on.own), never Shelf's copy. Shift held (on.shift) swaps the
    // Trash for a delete for good; each asks first. The menu draws it as a card of two lines
    // (span: its height is the menu's size.card, not a row's).
    if (on.shelf && on.own && !row.missing) {
        const folder = row.kind === "folder";
        out.push(item("", "", ""), on.shift ? item("erase", "delete_forever", folder ? tr("Delete folder permanently…") : tr("Delete file permanently…"), {
            "danger": true,
            "span": "card"
        }) : item("trash", "delete", folder ? tr("Move folder to Trash…") : tr("Move file to Trash…"), {
            "danger": true,
            "span": "card"
        }));
    }
    if (row.missing)
        walk(out, e => e.enabled = e.id === "delete");
    return settle(out.filter((e, i) => e.id !== "" || i > 0));
}

// A row of a place, or an entry of a folder's columns: a file manager's menu, in the shelf menu's
// own words, icons and order for what the two share (Show in folder before Open with, Rename, the
// Trash asking first). Open; Show in folder and Open with for what is on this computer; Copy (the
// file itself) and Copy path; Keep on the shelf; Rename where the place may change it; the
// devices; the Trash last, or a delete on the drive. A file on the drive only (online) comes down
// first, so what needs its path waits.
// row: { kind, folder, online, keep (false: greyed), rename, trash, drive }, on: { apps, devices }
function placeEntries(row, on) {
    const here = !row.online;
    const out = [item("open", "open_in_new", tr("Open")), item("reveal", "folder_open", tr("Show in folder"))];
    if (!row.folder)
        out.push(sub("with", "apps", tr("Open with"), (on.apps ?? []).map(a => item("with", a.icon, a.name, {
            "app": a,
            "text": a.name
        }))));
    out.push(item("", "", ""), item("copyfile", "content_copy", tr("Copy")), item("copy", "route", tr("Copy path"), {
        "what": "path"
    }), item("keep", "inventory_2", tr("Keep on the shelf"), {
        "enabled": row.keep !== false
    }));
    if (row.rename)
        out.push(item("rename", "edit", tr("Rename")));
    const sends = here && !row.folder ? sendsTo(on.devices ?? []) : [];
    if (sends.length > 0)
        out.push(item("", "", ""), ...sends);
    if (row.trash)
        out.push(item("", "", ""), item("trash", "delete", row.drive ? tr("Delete from the drive…") : row.folder ? tr("Move folder to Trash…") : tr("Move file to Trash…"), {
            "danger": true
        }));
    // What needs the file's path waits for it to come down
    if (!here)
        walk(out, e => e.enabled = e.enabled !== false && !["with", "reveal", "copy"].includes(e.id) && e.key !== "with" && !(e.id === "copyfile" && row.folder));
    return settle(out);
}

// "Send to Pixel 8", or with several devices a "Send to" submenu of them
function sendsTo(devices) {
    return devices.length > 1 ? [sub("send", "phonelink", tr("Send to"), devices.map(d => item("send", "phonelink", tr("Send to %1"), {
        "device": d,
        "text": d.name
    })))] : devices.map(d => item("send", "phonelink", tr("Send to %1"), {
        "device": d
    }));
}

// The three dots of a new file's card on the Island (ui/NewCard.qml): Rename, the plain verbs
// its buttons do not already say (row.buttons, their ids), the kind's own Shelf actions as a
// shelf row has them (the Cloud among them; Install where a tool is missing), and the devices.
// No Trash: the card's bin is beside the dots. row: { kind, buttons }, on: { clouds, devices,
// lacks, installing }
function cardEntries(row, on) {
    const plain = [item("open", "open_in_new", tr("Open")), item("copy", "content_copy", tr("Copy")), item("reveal", "folder_open", tr("Show in folder"))].filter(e => !(row.buttons ?? []).includes(e.id));
    const acts = [];
    // (a kind's Open or Folder tile would say a plain verb twice)
    Actions.tiles(row.kind, false, on.clouds).filter(a => a.icon !== "open_in_new" && a.icon !== "folder_open").forEach(a => acts.push(act(a, a.choices)));
    Catalogue.menu(row.kind).filter(a => a.id !== "merge").forEach(a => acts.push(act(a, a.choices.length > 1 ? a.choices.map(c => c.label) : [""])));
    const out = [item("rename", "edit", tr("Rename"))].concat(plain);
    for (const group of [acts, installsFor(acts, on), sendsTo(on.devices ?? [])])
        if (group.length > 0)
            out.push(item("", "", ""), ...group);
    return settle(out);
}

// The menu of the QR code the pane shows (a right click on it, Menu or Shift+F10): its picture
// copied, saved or put on the shelf, its text copied, opened when it is a link, or sent to a
// device (its text, as a text row's Send to does)
function qrEntries(text, devices) {
    const out = [item("qrimage", "image", tr("Copy image")), item("qrsave", "save_as", tr("Save as PNG…")), item("qrtext", "content_copy", tr("Copy text"))];
    if (Detect.kind(String(text ?? "")) === "link")
        out.push(item("qrlink", "open_in_new", tr("Open link")));
    out.push(item("qrshelf", "inventory_2", tr("Put on the shelf")));
    const sends = sendsTo(devices ?? []);
    return settle(sends.length > 0 ? out.concat([item("", "", "")], sends) : out);
}

// One action: one line, or a submenu of its choices; each choice's line acts with it
function act(a, choices) {
    return choices.length > 1 ? sub("act:" + a.icon + ":" + a.label, a.icon, a.label, choices.map(c => item("act", a.icon, a.label, {
        "action": a,
        "choice": c,
        "text": c
    }))) : item("act", a.icon, a.label, {
        "action": a,
        "choice": choices[0] ?? ""
    });
}

// Greys the actions whose tool is missing (on.lacks) and gives one install entry per package; a
// package the package manager cannot install (need.can false) gets a greyed hint instead
function installsFor(acts, on) {
    const pkgs = [];
    const cannot = [];
    walk(acts, e => {
        const need = e.id === "act" && on.lacks ? on.lacks(e.action, e.choice) : null;
        if (need) {
            e.enabled = false;
            if (!pkgs.includes(need.pkg))
                pkgs.push(need.pkg);
            if (need.can === false && !cannot.includes(need.pkg))
                cannot.push(need.pkg);
        }
    });
    return pkgs.map(pkg => cannot.includes(pkg) ? item("install", "download", tr("Install %1 with your package manager"), {
        pkg,
        "enabled": false
    }) : on.installing === pkg ? item("install", "downloading", tr("Installing %1…"), {
        pkg,
        "enabled": false
    }) : item("install", "download", tr("Install %1"), {
        pkg,
        "enabled": !on.installing
    }));
}

// "Apply to all…" of the ticked rows: the actions their kinds share (Batch.offer), each run on
// every file; greyed with Install as a row's. on: { clouds, lacks, installing }
function batch(kinds, on) {
    const acts = Batch.offer(kinds, on.clouds).map(a => act(a, a.choices));
    const installs = installsFor(acts, on);
    return settle(installs.length > 0 ? acts.concat([item("", "", "")], installs) : acts);
}

// The height a level takes in DContextMenu: its rows, its lines, the gaps between them and its
// padding; an entry with a span is that high (the file's card). size: { row, line, gap, pad, card },
// the menu's own (ui/RowMenu.qml reads them)
function height(list, size) {
    return size.pad * 2 + list.reduce((h, e) => h + (e.id === "" ? size.line : size[e.span] ?? size.row), 0) + Math.max(0, list.length - 1) * size.gap;
}

// No line first, last or twice in a row
function trim(list) {
    return list.filter((e, i) => e.id !== "" || (i > 0 && i < list.length - 1 && list[i + 1].id !== ""));
}

// What one level shows in `room` pixels: a submenu's (from) starts with its back row. Past the
// room, its last entries go into a "More ›" submenu, so the panel never hides the end of a level:
// the shelf's Remove stays last and in view.
function fit(list, room, size, from) {
    const head = from ? [item("back", "arrow_back", from.label, from.text !== undefined ? {
            "text": from.text
        } : {})] : [];
    // Remove and the file's Trash (or delete) stay at the end, with the line before each
    const at = list.findIndex(e => e.id === "delete");
    const tail = at > 0 ? list.slice(at - 1) : [];
    const body = list.slice(0, list.length - tail.length);
    if (height(head.concat(body, tail), size) <= room)
        return head.concat(body, tail);
    const moved = [];
    const more = () => settle([sub("more", "more_horiz", tr("More"), trim(moved))])[0];
    while (body.length > 0 && height(head.concat(trim(body), [more()], tail), size) > room)
        moved.unshift(body.pop());
    return head.concat(trim(body), [more()], tail);
}

// The level a trail of submenu keys leads to, fitted to the room: { items, trail }, the trail cut
// where its submenu is gone (a device left) or greyed
function level(list, trail, room, size) {
    let items = fit(list, room, size, null);
    const kept = [];
    for (const key of trail) {
        const next = items.find(e => e.id === "sub" && e.key === key && e.enabled !== false);
        if (!next)
            break;
        kept.push(key);
        items = fit(next.items, room, size, next);
    }
    return {
        items,
        "trail": kept
    };
}

// "Open with"'s apps from DMS's mime.handlersForMime ([{ id, name, icon }]): each once (with or
// without ".desktop"), none without an id or a name, the default one (mime.getDefault's
// desktopId) first, the others by name
function apps(list, def) {
    const bare = id => String(id ?? "").replace(/\.desktop$/, "");
    const out = [];
    for (const a of Array.isArray(list) ? list : []) {
        const id = String(a?.id ?? "");
        const name = String(a?.name ?? "").trim();
        if (bare(id) !== "" && name !== "" && !out.some(o => bare(o.id) === bare(id)))
            out.push({
                id,
                name,
                "icon": String(a.icon ?? "")
            });
    }
    const first = out.filter(a => bare(a.id) === bare(def) && bare(def) !== "");
    return first.concat(out.filter(a => !first.includes(a)).sort((a, b) => a.name.localeCompare(b.name)));
}

// The favourite folders of "Copy to" (the setting's absolute paths): { path, name } each, named by
// the folder, with its parent's name too when two share a name
function folders(paths) {
    const list = (Array.isArray(paths) ? paths : []).filter(p => typeof p === "string" && p.startsWith("/")).map(p => p.length > 1 ? p.replace(/\/+$/, "") || "/" : p);
    const base = p => p.slice(p.lastIndexOf("/") + 1) || "/";
    return list.map(p => {
        const name = base(p);
        const parent = p.slice(0, p.lastIndexOf("/"));
        return {
            "path": p,
            "name": list.some(q => q !== p && base(q) === name) && parent !== "" ? base(parent) + "/" + name : name
        };
    });
}

// "Copy image"'s MIME type, from the file's extension; "" when it is not a picture a page takes
function imageMime(name) {
    const n = String(name ?? "").toLowerCase();
    const dot = n.lastIndexOf(".");
    const ext = dot < 0 || dot < n.lastIndexOf("/") ? "" : n.slice(dot + 1);
    return {
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "gif": "image/gif",
        "webp": "image/webp",
        "avif": "image/avif",
        "bmp": "image/bmp",
        "svg": "image/svg+xml"
    }[ext] ?? "";
}

// The drag's "Copy to" tile, the favourite folders' names its choices; null with none. Only for a
// shelf file that is not a folder: ui/Tiles.qml asks
function copyTile(names) {
    return names.length === 0 ? null : {
        "icon": "folder_copy",
        "label": tr("Copy to"),
        "key": "copyto",
        "run": "",
        "done": "",
        "ok": true,
        "choices": names
    };
}

// "kdeconnect-cli -a --id-name-only" prints "id name" for each reachable device
function devices(stdout) {
    return stdout.split("\n").map(l => l.trim()).filter(l => l !== "").map(l => {
        const at = l.indexOf(" ");
        return at < 0 ? {
            "id": l,
            "name": l
        } : {
            "id": l.slice(0, at),
            "name": l.slice(at + 1)
        };
    });
}

// The "=" form keeps a path or a text starting with "-" from reading as an option
function share(id, path) {
    return ["kdeconnect-cli", "--device=" + id, "--share=" + path];
}

function shareText(id, text) {
    return ["kdeconnect-cli", "--device=" + id, "--share-text=" + text];
}
