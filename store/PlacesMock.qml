import QtQuick
import qs.Common
import "../core/Actions.js" as Actions
import "../core/Drag.js" as Outgoing
import "../core/Places.js" as Places

// MOCKUP. The places of the Shelf tab on made-up files: nothing here reads a folder, runs rclone,
// udisks or KDE Connect, or touches the network. It is the one place that holds the made-up data
// and the pretend work (a listing that takes 3.9 s, a download that fills its ring), behind the
// interface the face draws: `tiles`, `at`, `path`, `rows`, `loading`, `refreshing`, `offline`,
// `ask`, and the functions below. The real source will keep that interface and replace this file.
//
// What the real one needs (see core/Places.js for the rules both share):
//   Recents      the 20 newest of ~/Downloads, ~/Pictures/Screenshots and recently-used.xbel
//   Downloads    a folder listing, newest first; a .part or .crdownload is still on its way
//   Proton       rclone lsjson Proton:path (3.9 s cold), rclone about Proton: --json (quota),
//                rclone copyto to and from ~/.cache/dms-shelf/; no change notice: read on open
//                and on F5. File names stay in memory, never on disk (the drive is encrypted).
//   USB, phone   udisks2 for the drive and its eject; kdeconnect-cli for the phone
Item {
    id: places

    // The daemon: a kept file goes on its shelf
    required property var daemon
    // The row of tiles shows: only with the made-up rows on, until the real source exists
    readonly property bool ready: daemon.mock

    // The place being browsed, "" at rest, and the folders under its root
    property string at: ""
    property var path: []
    // The folder's rows, in the shelf rows' own shape (ShelfDaemon.item) and a few roles more:
    // folder, cloud, denied, partial, conflict, dim, tone, lock, size, age.
    // Each folder shown is a model of its own (two, turn about): the list takes a new folder
    // whole, where emptying and filling one model would have every row leave and arrive by itself
    property ListModel rows: first
    readonly property ListModel first: ListModel {}
    readonly property ListModel second: ListModel {}
    // Nothing to show yet: the first listing of a cloud folder is on its way
    property bool loading: false
    // The list shown is being read again
    property bool refreshing: false
    // Dot files show (Ctrl+H)
    property bool hidden: false
    // Proton's state (core/Places.js, tiles), the drive and the phone that are there
    property string proton: "ok"
    property var quota: ({
            "used": 12.4e9,
            "total": 200e9
        })
    property var usb: null
    property var phone: null
    readonly property bool offline: at === "proton" && proton === "offline"
    // "Send back to Proton" was pressed on that row and waits for its yes: { id }, else null
    property var ask: null
    // The places a drop is being sent to from the tiles: { place: 0 to 1 }
    property var sending: ({})
    // The folder just left on the way up: the face makes its row the current one again
    property string child: ""

    // proto(cloudfs): a file dropped on the Cloud tile is put in a folder of the drive, in the
    // whole panel. `look` is the direction shown: "" (the places as they were), "ressort" (this
    // browser, its folders spring-loaded), "colonnes", "palette" or "grille" (ui/CloudFs.qml).
    property string look: ""
    // What is being put away: { names, kind, size, held }. held: the drag is still held (the
    // folders open under it); false: it was dropped first and waits for its folder. null: nothing.
    property var carry: null
    // The folder row a held drag rests on: a drop there goes into it
    property string aim: ""
    // The last folders something was sent to, newest first: the first things offered
    property var recent: [["Documents", "Factures"], ["Photos"], ["Projets", "shelf"]]
    // The cloud accounts (rclone remotes); the first is the one browsed
    property var accounts: ["Proton"]
    // The Cloud tile was dropped on: the face opens the drive
    signal picking
    // Which way the folder just changed, for the face's motion: 1 deeper, -1 up, 0 a place opened
    signal went(int way)
    // A cloud folder's first listing has just come
    signal listed

    // The pretend delays, ms: Proton's first listing as measured (3.9 s), a refresh, a transfer.
    // 0 skips the wait; `frozen` holds every wait and transfer where it is (a still picture).
    property int coldMs: 3900
    property int refreshMs: 1400
    property int moveMs: 2400
    property bool frozen: false
    // The cloud folders listed since the shell started: their rows are shown at once next time
    property var seen: ({})

    readonly property var names: ({
            "recents": I18n.trFor("shelf", "Recents"),
            "downloads": I18n.trFor("shelf", "Downloads"),
            "screenshots": I18n.trFor("shelf", "Screenshots"),
            "proton": I18n.trFor("shelf", "Proton"),
            "usb": usb?.name ?? "",
            "phone": phone?.name ?? ""
        })
    readonly property var tiles: Places.tiles({
        "recent": {
            "name": "facture-0412.pdf"
        },
        "downloads": {
            "today": 3,
            "running": 1,
            "progress": 0.64
        },
        "shots": {
            "src": places.picture(0),
            "min": 5
        },
        "proton": Object.assign({
            "state": places.proton
        }, places.quota),
        "usb": places.usb,
        "phone": places.phone,
        "sending": places.sending
    })
    readonly property string key: at + ":" + path.join("/")
    // The newest first where a place is a pile, by name where it is a tree
    readonly property string order: path.length === 0 && ["recents", "downloads", "screenshots"].includes(at) ? "new" : "name"

    // A made-up picture: a sky over a sea as an SVG, its hue turned a little per picture
    function picture(i) {
        const hue = (h, s, l) => Qt.hsla((h % 360) / 360, s, l, 1).toString();
        return "data:image/svg+xml;charset=utf-8," + encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='320' height='200'><defs><linearGradient id='s' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='" + hue(205 + i * 31, 0.7, 0.6) + "'/><stop offset='1' stop-color='" + hue(28 + i * 13, 0.85, 0.7) + "'/></linearGradient></defs><rect width='320' height='200' fill='url(#s)'/><circle cx='" + (230 - i * 23) + "' cy='116' r='24' fill='#fff6d5'/><rect y='130' width='320' height='70' fill='" + hue(210 + i * 9, 0.5, 0.36) + "'/></svg>");
    }

    // Made-up entries: [name, bytes (-1: a folder), age in minutes, more]
    readonly property var tree: ({
            "recents:": [["facture-0412.pdf", 348160, 2], ["Capture du 2026-12-01 18-02-11.png", 2202009, 5, {
                        "src": picture(0)
                    }], ["billets-train.pdf", 211968, 40], ["notes-réunion.md", 2140, 95], ["budget-2026.xlsx", 48211, 180], ["ancien-contrat.pdf", 0, 300, {
                        "missing": true
                    }], ["fond-écran.jpg", 3145728, 1500, {
                        "src": picture(3)
                    }], ["sources.zip", 12582912, 2900]],
            "downloads:": [["Fedora-Workstation-45.iso.part", 1649267441, 0, {
                        "progress": 0.64
                    }], ["facture-0412.pdf", 348160, 2], ["billets-train.pdf", 211968, 40], ["fond-écran.jpg", 3145728, 1500, {
                        "src": picture(3)
                    }], ["Nouveau dossier", -1, 1600], ["partage-root", -1, 2000, {
                        "denied": true
                    }], ["sources.zip", 12582912, 2900], ["demo.mp4", 50331648, 4400], [".cache-installateur", -1, 9000]],
            "downloads:Nouveau dossier": [],
            "screenshots:": [0, 1, 2, 3, 4, 5].map(i => ["Capture du 2026-12-01 " + (18 - i) + "-0" + (2 + i) + "-11.png", 2202009 - i * 240000, 5 + i * 64, {
                        "src": picture(i)
                    }]),
            "proton:": [["Documents", -1, 2900], ["Photos", -1, 12000], ["Projets", -1, 400], ["Sauvegardes", -1, 40000], ["budget-2026.xlsx", 48211, 4300, {
                        "cloud": "changed"
                    }], ["notes-voyage.md", 2140, 7000, {
                        "cloud": "local"
                    }], ["Passeport.pdf", 1258291, 90000]],
            "proton:Documents": [["Contrats", -1, 30000], ["Factures", -1, 2900], ["Impôts", -1, 60000], ["attestation-domicile.pdf", 152000, 20000], ["CV-2026.pdf", 98304, 9000, {
                        "cloud": "local"
                    }], ["lettre-motivation.docx", 41000, 9100], ["relevé-novembre.pdf", 204800, 2900]],
            "proton:Documents/Factures/2025": [["facture-0101.pdf", 280000, 480000], ["facture-0207.pdf", 310000, 430000], ["récapitulatif-annuel.pdf", 512000, 400000]],
            "proton:Documents/Factures": [["2025", -1, 500000], ["edf-novembre.pdf", 131072, 8000], ["facture-0398.pdf", 301056, 30000], ["facture-0412.pdf", 348160, 2900], ["internet-novembre.pdf", 88064, 11000], ["loyer-décembre.pdf", 76800, 1500]],
            "proton:Photos": [["lisbonne-01.jpg", 4200000, 12000], ["lisbonne-02.jpg", 3900000, 12000], ["lisbonne-03.jpg", 4600000, 12000]],
            "proton:Projets": [["shelf", -1, 400], ["maquette.fig", 9400000, 400], ["notes.md", 5120, 800]],
            "usb:": [["Photos", -1, 9000], ["System Volume Information", -1, 90000, {
                        "denied": true
                    }], ["Fedora-Workstation-45.iso", 2576980378, 3000], ["présentation.pptx", 6291456, 200]]
        })

    // One row, every role set: a ListModel takes its roles from its first row
    function row(e) {
        const more = e[3] ?? {};
        const folder = e[1] < 0;
        const kind = folder ? "folder" : Actions.kindOf(e[0].replace(/\.(part|crdownload)$/i, ""));
        const state = {
            "folder": folder,
            "missing": more.missing === true,
            "denied": more.denied === true,
            "partial": Places.partial(e[0]),
            "cloud": at === "proton" && !folder ? more.cloud ?? "online" : "",
            "conflict": more.conflict === true,
            "offline": offline
        };
        const may = Places.can(state);
        const note = Places.note(state);
        const age = Places.when(e[2]);
        const size = folder ? "" : Actions.fileLine(kind, e[0], e[1]);
        return Object.assign(daemon.item({
            "id": "place" + ++serial,
            "kind": kind,
            "title": e[0],
            "sub": note ? I18n.trFor("shelf", note[0]) : [size, age.length > 1 ? I18n.trFor("shelf", age[0]).arg(age[1]) : I18n.trFor("shelf", age[0])].filter(s => s !== "").join(" · "),
            "src": state.missing ? "" : more.src ?? "",
            "missing": state.missing,
            "op": state.partial ? I18n.trFor("shelf", "Downloading") : more.op ?? "",
            "progress": more.progress ?? 0
        }), {
            "pinned": false,
            "time": 0,
            "folder": folder,
            "cloud": state.cloud,
            "denied": state.denied,
            "partial": state.partial,
            "conflict": state.conflict,
            "passing": more.passing === true,
            "dim": may.dim,
            "tone": note?.[1] ?? "",
            "lock": !may.drag,
            "size": Math.max(0, e[1]),
            "age": age.length > 1 ? I18n.trFor("shelf", age[0]).arg(age[1]) : I18n.trFor("shelf", age[0])
        });
    }
    property int serial: 0

    // The current folder's rows, read "again": a cloud folder never listed takes its time, with
    // nothing to show meanwhile; one already listed shows at once and is read again behind
    function load() {
        const cloud = at === "proton";
        wait.stop();
        ask = null;
        loading = cloud && !offline && !seen[key] && coldMs > 0;
        refreshing = cloud && !offline && !loading && refreshMs > 0;
        fill(!loading);
        if ((loading || refreshing) && !frozen) {
            wait.interval = loading ? coldMs : refreshMs;
            wait.start();
        }
    }

    // The folder's rows in the other model, which then is the one shown; none while `listed`
    // is false (its first listing is on its way)
    function fill(listed) {
        // Offline, only what was listed since the shell started is known
        const known = listed && (!offline || seen[key] === true || path.length === 0);
        const next = rows === first ? second : first;
        next.clear();
        const list = known ? Places.sorted((tree[key] ?? []).map(e => ({
                        "name": e[0],
                        "folder": e[1] < 0,
                        "time": -e[2],
                        "e": e
                    })), order, hidden) : [];
        list.forEach(entry => next.append(row(entry.e)));
        rows = next;
        if (listed && at === "proton" && !offline)
            seen = Object.assign({}, seen, {
                [key]: true
            });
    }

    function open(id) {
        if (id === "proton" && proton === "expired")
            return reconnect();
        at = id;
        path = [];
        load();
        went(0);
    }

    // Back to the shelf and its tiles
    function close() {
        wait.stop();
        at = "";
        path = [];
        loading = refreshing = false;
        ask = null;
        letGo();
        rows.clear();
    }

    // Enter or a double click: a folder opens here, a file in its app (a cloud file downloads first)
    function enter(index) {
        const r = rows.get(index);
        if (!r || r.dim && !r.folder || r.denied || r.missing)
            return;
        if (!r.folder)
            return r.cloud === "online" ? fetch(index) : undefined;
        path = path.concat([r.title]);
        load();
        went(1);
    }

    // Up one folder; from a place's root, back to the shelf. true while a place is still open
    function up() {
        if (path.length === 0) {
            close();
            return false;
        }
        jump(path.length - 1);
        return true;
    }

    // A click on a crumb: that many folders under the root
    function jump(depth) {
        if (depth >= path.length)
            return;
        child = path[depth];
        path = path.slice(0, depth);
        load();
        went(-1);
    }

    // F5: there is no change notice from the drive, so the list is read again on demand
    function refresh() {
        if (at === "")
            return;
        if (proton === "offline" && at === "proton")
            proton = "ok";
        load();
    }

    // What the folder of that row holds, as the pane lists it ({ total, entries }); null when
    // only the drive could tell (a cloud folder not listed since the shell started)
    function peek(index) {
        const r = rows.get(index);
        const inside = r?.folder ? key + (path.length > 0 ? "/" : "") + r.title : "";
        if (inside === "" || at === "proton" && !seen[inside])
            return null;
        const list = Places.sorted((tree[inside] ?? []).map(e => ({
                        "name": e[0],
                        "folder": e[1] < 0,
                        "size": Math.max(0, e[1])
                    })), "name", hidden);
        return {
            "total": list.length,
            "entries": list
        };
    }

    // The real one opens the folder's page on drive.proton.me: rclone makes no public link there
    function web() {
    }

    function toggleHidden() {
        hidden = !hidden;
        if (at !== "")
            load();
    }

    // A cloud file comes down to the cache: its row wears the ring, then is a file like any other
    function fetch(index) {
        const r = rows.get(index);
        if (!r || r.cloud !== "online" || r.op !== "" || offline)
            return;
        rows.setProperty(index, "op", I18n.trFor("shelf", "Downloading"));
        rows.setProperty(index, "progress", 0);
        rows.setProperty(index, "lock", true);
    }

    // "Keep": the file goes on the shelf, the row says so
    function keep(index) {
        const r = rows.get(index);
        if (!r || r.folder || r.lock && r.cloud !== "online")
            return;
        if (r.cloud === "online" && r.op === "")
            fetch(index);
        daemon.shelfItems.insert(0, daemon.item({
            "kind": r.kind,
            "title": r.title,
            "sub": Actions.fileLine(r.kind, r.title, r.size),
            "src": r.src
        }));
        rows.setProperty(index, "done", I18n.trFor("shelf", "Kept on the shelf"));
    }

    function copy(index) {
        if (rows.get(index) && !rows.get(index).lock)
            rows.setProperty(index, "done", I18n.trFor("shelf", "Copied"));
    }

    // "Send back to Proton" asks first: the online version is never replaced silently
    function sendBack(index) {
        ask = {
            "id": rows.get(index).id
        };
    }

    function answer(yes) {
        const index = ask ? daemon.indexOf(rows, ask.id) : -1;
        ask = null;
        if (!yes || index < 0)
            return;
        rows.set(index, {
            "op": I18n.trFor("shelf", "Sending"),
            "progress": 0,
            "tone": "",
            "lock": true,
            "sub": ""
        });
    }

    // Something was dropped on a place's tile, or on the folder being browsed. Here, a name
    // already taken is never replaced: its row waits for "Keep both".
    function receive(place, files) {
        // proto(cloudfs): dropped on the Cloud tile at once: it waits for its folder
        if (place === "cloud") {
            take(files, daemon.dragKind, false);
            picking();
            return;
        }
        // A held drag let go on a folder's row goes into that folder
        if (place === at && aim !== "") {
            const into = aim;
            aim = "";
            return put(path.concat([into]));
        }
        if (place === at && carry) {
            recent = [path.slice()].concat(recent.filter(r => r.join("/") !== path.join("/"))).slice(0, 4);
            carry = null;
        }
        if (place !== at) {
            sending = Object.assign({}, sending, {
                [place]: 0
            });
            return;
        }
        const taken = Array.from({
            "length": rows.count
        }, (_, i) => rows.get(i).title);
        files.forEach(name => rows.insert(0, row([name, 348160, 0, taken.includes(name) ? {
                    "conflict": true,
                    "cloud": "local"
                } : {
                    "op": I18n.trFor("shelf", "Sending"),
                    "cloud": "local",
                    "passing": look !== ""
                }])));
    }

    // proto(cloudfs) ------------------------------------------------------------------------
    function take(names, kind, held) {
        carry = {
            "names": names,
            "kind": kind || Actions.kindOf(names[0] ?? ""),
            "size": 348160,
            "held": held
        };
    }

    // The carried files go to that folder, which is then the one shown: no listing is needed to
    // send (rclone copyto), so a folder never read shows its rows when they come
    function put(to) {
        if (!carry)
            return;
        const names = carry.names;
        // The palette is a way in: the folder chosen shows as the browser shows every folder
        if (look === "palette")
            look = "ressort";
        if (to.join("/") !== path.join("/")) {
            path = to;
            seen = Object.assign({}, seen, {
                [key]: true
            });
            load();
            went(0);
        }
        receive(at, names);
        carry = null;
    }

    // Esc: nothing is sent, the file stays where it was
    function letGo() {
        carry = null;
        aim = "";
    }

    // Straight to a folder (a crumb, a column, a search result)
    function goto(to) {
        path = to.slice();
        load();
        went(0);
    }

    // What a folder of the drive holds, as [{ name, folder, size, min, kind, cloud }]; null when
    // it was not listed since the shell started (only the drive could tell)
    function listOf(at) {
        const k = "proton:" + at.join("/");
        if (!seen[k])
            return null;
        return Places.sorted((tree[k] ?? []).map(e => ({
                        "name": e[0],
                        "folder": e[1] < 0,
                        "size": Math.max(0, e[1]),
                        "min": e[2],
                        "kind": e[1] < 0 ? "folder" : Actions.kindOf(e[0]),
                        "cloud": e[1] < 0 ? "" : e[3]?.cloud ?? "online"
                    })), "name", hidden);
    }

    // Every folder of the drive, flat, as the background index holds them (the real one:
    // rclone lsf -R --dirs-only, once, kept in memory): { path, name, where, count }
    function folders() {
        const out = [];
        const walk = at => (tree["proton:" + at.join("/")] ?? []).filter(e => e[1] < 0).forEach(e => {
                const next = at.concat([e[0]]);
                out.push({
                    "path": next,
                    "name": e[0],
                    "where": at.join(" › "),
                    "count": (tree["proton:" + next.join("/")] ?? []).length
                });
                walk(next);
            });
        walk([]);
        return out;
    }

    function age(min) {
        const a = Places.when(min);
        return a.length > 1 ? I18n.trFor("shelf", a[0]).arg(a[1]) : I18n.trFor("shelf", a[0]);
    }

    function keepBoth(index) {
        const taken = Array.from({
            "length": rows.count
        }, (_, i) => rows.get(i).title);
        rows.set(index, {
            "title": Places.keepBoth(rows.get(index).title, taken),
            "conflict": false,
            "tone": "",
            "sub": "",
            "op": I18n.trFor("shelf", "Sending"),
            "progress": 0,
            "cloud": "local"
        });
    }

    // The incoming file is let go; the one already there stays as it is
    function dismiss(index) {
        rows.remove(index);
    }

    function eject() {
        if (at === "usb")
            close();
        usb = null;
    }

    // The real one opens a terminal on `rclone config reconnect Proton:`
    function reconnect() {
        proton = "ok";
    }

    // Every pretend transfer moves on; a finished one leaves a plain row
    function step() {
        const by = 50 / Math.max(50, moveMs);
        for (let i = 0; i < rows.count; i++) {
            const r = rows.get(i);
            if (r.op === "" || r.partial)
                continue;
            if (r.progress + by < 1) {
                rows.setProperty(i, "progress", r.progress + by);
                continue;
            }
            const kind = r.kind;
            rows.set(i, {
                "op": "",
                "progress": 0,
                "cloud": at === "proton" ? "local" : "",
                "lock": false,
                "sub": Actions.fileLine(kind, r.title, r.size),
                "done": r.passing ? I18n.trFor("shelf", "On Proton") : "",
                "ok": true
            });
        }
        const next = {};
        for (const place in sending)
            if (sending[place] + by < 1)
                next[place] = sending[place] + by;
        if (Object.keys(sending).length > 0)
            sending = next;
    }

    Timer {
        id: wait

        onTriggered: {
            const first = places.loading;
            places.loading = places.refreshing = false;
            if (!first)
                return;
            places.fill(true);
            places.listed();
        }
    }

    // Runs only while something is being moved
    Timer {
        id: mover

        interval: 50
        repeat: true
        running: !places.frozen && places.busyRows > 0
        onTriggered: places.step()
    }

    // How many pretend transfers run: the rows' own, and the tiles'
    property int busyRows: 0

    function count() {
        let n = Object.keys(sending).length;
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).op !== "" && !rows.get(i).partial)
                n++;
        busyRows = n;
    }

    Connections {
        target: places.rows

        function onDataChanged() {
            places.count();
        }
        function onCountChanged() {
            places.count();
        }
    }
    onSendingChanged: count()
    onRowsChanged: count()
}
