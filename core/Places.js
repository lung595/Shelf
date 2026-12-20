.pragma library

.import "Actions.js" as Actions
.import "Parse.js" as Parse
.import "Files.js" as Files

// The places of the Shelf tab: the row of tiles (Recents, Downloads, Screenshots, Proton Drive, a
// USB drive, a phone), how wide each tile is, the breadcrumb of the folder being browsed, the
// order and the wording of its rows, and what a row's state allows.
// Pure, so tests/places.test.js pins every rule; ui/Places.qml, ui/Crumbs.qml and
// ui/PlacePane.qml draw them, and store/PlaceStore.qml reads the files (core/Drive.js).

// Marks a string the face translates later (I18n.trFor), so tests/i18n.test.js finds it
function tr(s) {
    return s;
}

// A cloud drive's room as its own site says it: "12 / 200 GB", decimal units
function quota(used, total) {
    const gb = n => {
        const v = Math.max(0, n) / 1e9;
        return String(v >= 10 || v === 0 ? Math.round(v) : Math.round(v * 10) / 10);
    };
    return [tr("%1 / %2 GB"), gb(used), gb(total)];
}

// The tiles, in the settings' order, from what the places source knows:
//   { recent: { name }, downloads: { today, running, progress }, shots: { src, min },
//     proton: { state, used, total, asking }, usb: { name, size, bare } or null, phone: { name } or null }
// usb.bare: "blank" or "locked" for a drive with nothing to mount (core/Drive.js bare): its tile
// says so, takes no drop, has no Eject, and a click opens its menu, where "Format…" is.
// proton.state: "ok", "offline" (the last list read is still shown), "expired" (the session
// ended or wants its second factor: the tile reconnects instead of opening), "none" (no remote
// named Proton: no tile).
// The drive takes no drop here: while something is dragged the Cloud tile is the drive (one
// entry: dropped on to send, clicked to browse), and the row of chips does not show it twice.
// A tile: id, icon, label (`named`: a device's own name, never translated), detail as
// [template, arg...] or null, tone ("", "live", "off", "error"), fill (the ring around its icon,
// 0 to 1, or -1), busy (a wavy ring), src (a picture in place of the icon), drop (a drag may be
// dropped on it), does ("open", "reconnect", "send" or "menu"), firm (its detail is never cut), rank
// (the higher, the longer it keeps its label in a narrow row).
function tiles(s) {
    const list = [{
        "id": "recents", "icon": "history", "label": tr("Recents"), "rank": 3,
        "detail": s.recent?.name ? ["%1", s.recent.name] : null
    }, {
        "id": "downloads", "icon": "download", "label": tr("Downloads"), "rank": 2, "drop": true,
        "busy": (s.downloads?.running ?? 0) > 0, "fill": (s.downloads?.running ?? 0) > 0 ? s.downloads.progress ?? -1 : -1,
        "tone": (s.downloads?.running ?? 0) > 0 ? "live" : "",
        "detail": (s.downloads?.running ?? 0) > 0 ? [tr("%1 in progress"), s.downloads.running] : (s.downloads?.today ?? 0) > 0 ? [tr("%1 today"), s.downloads.today] : null
    }, {
        "id": "screenshots", "icon": "screenshot_monitor", "label": tr("Screenshots"), "rank": 1,
        "src": s.shots?.src ?? "",
        "detail": s.shots ? when(s.shots.min) : null
    }];
    const p = s.proton?.state ?? "none";
    // Asked again while it shows no room yet (or no answer): it says so until rclone answers
    const asking = s.proton?.asking === true && !(p === "ok" && s.proton.total > 0);
    if (p !== "none")
        list.push({
            "id": "proton", "icon": p === "ok" ? "cloud" : p === "offline" ? "cloud_off" : "lock", "label": tr("Proton"), "rank": 6, "firm": true,
            "does": p === "expired" ? "reconnect" : "open",
            "busy": asking,
            "tone": asking ? "live" : p === "expired" ? "error" : p === "offline" ? "off" : "",
            "fill": p === "ok" && s.proton.total > 0 ? s.proton.used / s.proton.total : -1,
            "detail": asking ? [tr("Connecting…")] : p === "expired" ? [tr("Reconnect")] : p === "offline" ? [tr("Offline")] : s.proton.total > 0 ? quota(s.proton.used, s.proton.total) : null
        });
    if (s.usb)
        list.push(Object.assign({ "id": "usb", "icon": "usb", "label": s.usb.name, "named": true, "rank": 5, "firm": true }, (s.usb.bare ?? "") !== "" ? {
            "does": "menu", "tone": "off", "detail": [s.usb.bare === "locked" ? tr("Encrypted") : tr("Not formatted")]
        } : {
            "drop": true, "eject": true, "detail": ["%1", Parse.size(s.usb.size)]
        }));
    if (s.phone)
        list.push({
            "id": "phone", "icon": "smartphone", "label": s.phone.name, "named": true, "rank": 4, "firm": true, "drop": true, "does": "send",
            "detail": [tr("Drop to send")]
        });
    // The settings' order (s.order, ids; one it does not name goes last) and hidden tiles (s.hidden);
    // s.details false keeps only the lines that tell a state (Offline, Reconnect, in progress)
    const order = s.order ?? [];
    const rank = t => order.includes(t.id) ? order.indexOf(t.id) : order.length + list.indexOf(t);
    const shown = list.filter(t => !(s.hidden ?? []).includes(t.id)).sort((a, b) => rank(a) - rank(b));
    // s.sending: { id: 0 to 1 }, a drop on that tile on its way there; -1 when how far cannot be told
    return shown.map(t => Object.assign({
        "named": false, "detail": null, "tone": "", "fill": -1, "busy": false, "src": "", "drop": false, "does": "open", "firm": false, "eject": false
    }, t, s.details === false && !t.tone ? { "detail": null } : {}, s.sending?.[t.id] === undefined ? {} : {
        "busy": true, "tone": "live", "firm": true, "fill": s.sending[t.id],
        "detail": s.sending[t.id] < 0 ? [tr("Sending…")] : [tr("Sending · %1 %"), Math.round(s.sending[t.id] * 100)]
    }));
}

// Whether a drag of that kind carries a file a place can take
function carries(kind) {
    return Actions.files.includes(kind);
}

// A file's age as [template, arg]: "5 min ago", "3 d ago", then months and years ("just now" alone)
function when(min) {
    const days = Math.floor(min / 1440);
    // Years from two on: "1 y" would want a singular in most languages, "14 mo" does not
    if (days >= 730)
        return [tr("%1 y ago"), Math.floor(days / 365)];
    if (days >= 30)
        return [tr("%1 mo ago"), Math.floor(days / 30)];
    const said = Actions.ago(1e12, 1e12 + min * 60000);
    return said[1] > 0 ? [said[0], said[1]] : [said[0]];
}

// How wide each tile is, in a row `room` wide with `gap` between tiles.
//   needs: what each tile takes to show its icon and its label whole
//   small: a tile reduced to its icon
//   ranks: the higher, the longer a tile keeps its label
//   open:  the tile under the pointer or the keys (-1 for none): it always shows its label
//   wants: what more each tile would take to show its line of detail whole (optional)
// At rest the labels that fit are kept, best rank first; what room is left goes first to the
// details that are cut, then to every named tile alike. A reduced tile that is opened takes its room from the others without ever moving the
// part of it the pointer is on: the others only shrink (first to their bare need, then to their
// icon, lowest rank first), so its two edges only move outwards and no hover flickers.
// { widths, shown }: shown[i] is false for a tile reduced to its icon.
function layout(needs, small, ranks, room, gap, open, wants) {
    const n = needs.length;
    if (n === 0)
        return { "widths": [], "shown": [] };
    const free = room - gap * (n - 1);
    const byRank = needs.map((_, i) => i).sort((a, b) => ranks[b] - ranks[a] || a - b);
    const shown = needs.map(() => false);
    let used = small * n;
    for (const i of byRank)
        if (used - small + needs[i] <= free) {
            shown[i] = true;
            used += needs[i] - small;
        }
    const count = shown.filter(s => s).length;
    let spare = Math.max(0, free - used);
    const wish = needs.map((_, i) => shown[i] ? Math.max(0, wants?.[i] ?? 0) : 0);
    const wished = wish.reduce((sum, w) => sum + w, 0);
    const part = wished > 0 ? Math.min(1, spare / wished) : 0;
    spare -= wished * part;
    const share = spare / (count || n);
    const widths = needs.map((need, i) => shown[i] ? need + wish[i] * part + share : small + (count ? 0 : share));
    if (open < 0 || open >= n || shown[open])
        return { "widths": widths, "shown": shown };
    // The opened tile's need, taken from the others
    let short = needs[open] - widths[open];
    const give = (i, floor) => {
        const cut = Math.min(short, Math.max(0, widths[i] - floor));
        widths[i] -= cut;
        short -= cut;
    };
    const others = byRank.filter(i => i !== open).reverse();
    others.forEach(i => give(i, shown[i] ? needs[i] : small));
    // (a tile at its bare need has its detail cut again: its name stays whole)
    for (const i of others) {
        if (short <= 0.5)
            break;
        if (!shown[i])
            continue;
        // Its label goes whole: half a label is worse than none
        const back = widths[i] - small;
        widths[i] = small;
        shown[i] = false;
        short -= back;
    }
    shown[open] = true;
    // short < 0: a label gave back more than was needed; short > 0: the row is too narrow even so
    widths[open] = Math.max(small, needs[open] - Math.max(0, short)) + Math.max(0, -short);
    if (short > 0.5)
        shown[open] = false;
    return { "widths": widths, "shown": shown };
}

// The tile at x in a row of those widths; -1 in a gap or outside. A tile that left the row (no
// width) leaves no gap behind, as the row draws them.
function hit(x, widths, gap) {
    let left = 0;
    for (let i = 0; i < widths.length; i++) {
        if (!(widths[i] > 0))
            continue;
        if (x >= left && x < left + widths[i])
            return i;
        left += widths[i] + gap;
    }
    return -1;
}

// Where tile i starts in a row of those widths
function leftOf(i, widths, gap) {
    return widths.slice(0, i).reduce((sum, w) => sum + w + gap, 0);
}

// The breadcrumb of a folder: the place, then each folder down to the current one, as
// { label, depth } (depth 0 is the place's root). When fits(labels) says they do not all fit,
// folders in the middle fold into one "…" that leads to the last folder it hides; the place
// and the current folder always stay.
function crumbs(root, path, fits) {
    const all = [root].concat(path).map((label, depth) => ({ "label": label, "depth": depth }));
    for (let hide = 0; hide <= Math.max(0, all.length - 2); hide++) {
        const list = hide === 0 ? all : [all[0], { "label": "…", "depth": hide }].concat(all.slice(hide + 1));
        if (hide === Math.max(0, all.length - 2) || fits(list.map(c => c.label)))
            return list;
    }
    return all;
}

// The rows of a folder, as { name, folder, time }. "name": folders first, then by name as a
// person sorts them ("file2" before "file10"), case aside. "new": the newest first, whatever it
// is. Names that start with a dot are left out unless `hidden`.
function sorted(entries, by, hidden) {
    const list = entries.filter(e => hidden || !e.name.startsWith("."));
    const names = Files.byNames();
    const byName = (a, b) => names(a.name, b.name);
    return list.sort(by === "new" ? (a, b) => (b.time ?? 0) - (a.time ?? 0) || byName(a, b) : (a, b) => (b.folder === true) - (a.folder === true) || byName(a, b));
}

// A browser's download still on its way: Firefox's .part, Chromium's .crdownload
function partial(name) {
    return /\.(part|crdownload)$/i.test(name);
}

// What may be done with a row now, from its state:
//   folder, missing (it went since the list was read), denied (no permission), partial (a
//   download still on its way), cloud ("": a local file; "online": on the drive only; "local":
//   downloaded already; "changed": downloaded, then modified here), busy (being downloaded or
//   sent), offline (the drive cannot be reached).
// { open, drag, keep, dim, fetch }: fetch means opening or dragging it downloads it first.
function can(row) {
    const dead = row.missing === true || row.denied === true;
    const away = row.cloud === "online";
    const stuck = dead || row.partial === true || row.busy === true || away && row.offline === true;
    return {
        "open": !stuck,
        // A folder leaves as itself; one of the drive comes down first, so not while offline
        "drag": !stuck && !(row.folder === true && row.offline === true),
        "keep": !stuck && row.folder !== true,
        "fetch": !stuck && away && row.folder !== true,
        "dim": dead || row.offline === true && row.cloud !== "local" && row.cloud !== "changed"
    };
}

// The one thing to know about a row, under its name: [words, tone], or null when its size and
// age say enough. tone: "error", "warn", "live" or "".
function note(row) {
    if (row.missing === true)
        return [tr("Not found"), "error"];
    if (row.denied === true)
        return [tr("No permission"), ""];
    if (row.cloud === "changed")
        return [tr("Changed here"), "warn"];
    return null;
}
