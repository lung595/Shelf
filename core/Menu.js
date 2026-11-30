// The overflow menu of a row (its three dots, a right click, Menu or Shift+F10): what it offers
// for a kind and a tab, and the kdeconnect-cli lines that send to a device (lot 6).
// Pure, so tests/menu.test.js covers it; ui/RowMenu.qml draws it and the daemon does each entry.
.pragma library

.import "Actions.js" as Actions
.import "Catalogue.js" as Catalogue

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

// row: a plain copy (kind, pinned, held, missing). on: { shelf, real (a real clipboard row), clouds, devices,
// lacks(action, choice) (Catalogue.lacks for this row: { pkg } or null), installing (the package
// being installed, "" when idle) }. An entry is { id, icon, label }, plus what it acts with: action
// and choice, device, or pkg; id "" is a line. An action whose tool is missing is greyed
// (enabled false), and one "Install %1" per missing package follows the actions. A row whose file
// went missing keeps only its delete entry enabled.
// The pane's QR code stands in for the devices when none is reachable; a secret gets it only here.
// A secret never goes to a device: --share-text puts it in kdeconnect-cli's arguments, which every
// local account can read while it runs. Its QR code stands in.
// An action with choices gets one line per choice (Case · ABC, Convert · PNG).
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
    if (on.shelf && file)
        out.push(item("reveal", "folder_open", tr("Show in folder")));
    if (!file && !secret && !row.held)
        out.push(item("sensitive", "lock", tr("Mark sensitive")));

    const acts = [];
    Actions.tiles(row.kind, on.real, on.clouds).filter(a => devices.length > 0 || a.key !== "qr").forEach(a => (a.choices.length > 1 ? a.choices : [a.choices[0] ?? ""]).forEach(c => acts.push(item("act", a.icon, a.label, {
        "action": a,
        "choice": c
    }))));
    // Merge needs the other PDFs: the stack's "Merge PDFs" does it
    if (on.shelf && file)
        Catalogue.menu(row.kind).filter(a => a.id !== "merge").forEach(a => a.choices.forEach(c => acts.push(item("act", a.icon, a.label, {
            "action": a,
            "choice": a.choices.length > 1 ? c.label : ""
        }))));
    const pkgs = [];
    for (const e of acts) {
        const need = on.lacks ? on.lacks(e.action, e.choice) : null;
        if (need) {
            e.enabled = false;
            if (!pkgs.includes(need.pkg))
                pkgs.push(need.pkg);
        }
    }
    const installs = pkgs.map(pkg => on.installing === pkg ? item("install", "downloading", tr("Installing %1…"), {
        pkg,
        "enabled": false
    }) : item("install", "download", tr("Install %1"), {
        pkg,
        "enabled": !on.installing
    }));
    const sends = devices.map(d => item("send", "phonelink", tr("Send to %1"), {
        "device": d
    }));
    if (devices.length === 0 && !file)
        sends.push(item("qr", "qr_code_2", tr("QR code")));

    for (const group of [acts, installs, sends])
        if (group.length > 0)
            out.push(item("", "", ""), ...group);
    out.push(item("", "", ""), item("delete", "delete", on.shelf ? tr("Remove from the shelf") : tr("Delete"), {
        "danger": true
    }));
    if (row.missing)
        out.forEach(e => e.enabled = e.id === "delete");
    return out.filter((e, i) => e.id !== "" || i > 0);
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
