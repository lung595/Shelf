import QtQuick
import QtCore
import qs.Common
import "../core/Actions.js" as Actions
import "../core/Cloud.js" as CloudRules
import "../core/Drag.js" as Outgoing
import "../core/Drive.js" as Drive
import "../core/Files.js" as FileRules
import "../core/Jobs.js" as Jobs
import "../core/Menu.js" as Menu
import "../core/Path.js" as Typed
import "../core/Peek.js" as Peek
import "../core/Places.js" as Places
import "../core/Store.js" as Store

// The places of the Shelf tab: Recents, Downloads, Screenshots, the Proton Drive remote of
// rclone, a mounted USB drive, a phone KDE Connect reaches, and any folder of this computer a
// path typed in the shelf's search names ("folder", from the root: address()). It reads what
// the row of tiles says (glance, each time the row shows), lists the folder being browsed,
// brings a cloud file down before it opens, is kept or leaves by drag, sends a changed copy back after a yes, copies
// a drop into a folder of this computer and puts one in a folder of the drive.
// core/Drive.js holds every command and reads every answer; this file only starts them, through
// the daemon's tools (or `runner`: the tests and the previews play each program by hand).
// A listing is kept in memory until the shell ends, never written: a folder read before shows at
// once and is read again behind. The drive sends no notice of a change (ChangeNotify is false on
// Proton): it is read on open and on F5. A downloaded file lands in the cache, in a folder named
// by a hash of its folder on the drive (Drive.drop), so nothing else of the drive's names is on disk.
Item {
    id: places

    required property var daemon
    // { spawn(argv, on) }: null for the daemon's tools
    property var runner: null
    // The rclone rcd the drive's asks go through (run/Rclone.qml), null for plain rclone only
    property var rcd: null
    // With the made-up rows on, nothing of this computer is read or shown: no tile, unless a
    // preview plays the programs itself
    readonly property bool ready: !daemon.mock || runner !== null

    // Where the local places are. shortcut: Screenshots is the Pictures folder's "Screenshots",
    // where niri and GNOME write; read the compositor's own setting when one differs
    property string downloadsDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.DownloadLocation))
    property string shotsDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.PicturesLocation)) + "/Screenshots"
    property string marks: Store.pathOf(StandardPaths.writableLocation(StandardPaths.GenericDataLocation)) + "/recently-used.xbel"
    readonly property string cache: daemon.store.cacheRoot

    // The place being browsed, "" at rest, and the folders under its root
    property string at: ""
    property var path: []
    // The folders left by going up, as a path: → (Alt+→, the header's arrow) goes back down it
    property var ahead: []
    readonly property bool canForward: ahead.length > path.length && path.every((p, i) => ahead[i] === p)
    // Ctrl+X: a row of this place waiting for the folder Ctrl+V puts it in, { at, from, name }
    property var cut: null
    // A folder just made: the face renames its row once it is listed
    property string fresh: ""
    // The folder's rows, in the shelf rows' own shape (ShelfDaemon.item) and a few roles more
    // (line()). Each folder shown is a model of its own (two, turn about): the list takes a new
    // folder whole, where emptying and filling one model would have every row leave and arrive by itself
    property ListModel rows: first
    readonly property ListModel first: ListModel {}
    readonly property ListModel second: ListModel {}
    // Nothing to show yet: the first listing of this folder is on its way
    property bool loading: false
    // The list shown is being read again
    property bool refreshing: false
    // The folder shown could not be read, and was never read before
    property bool fault: false
    // Dot files show (Ctrl+H)
    property bool hidden: false
    // The rclone remote browsed, "" when rclone has no Proton Drive; its state (core/Places.js,
    // tiles) and its room, { used, total } once rclone about told it
    property string remote: ""
    property string proton: "none"
    property var quota: null
    // rclone about is on its way: the tile says "Connecting…" until it answers
    property bool asking: false
    // A USB drive (Drive.usb) and the first phone KDE Connect reaches ({ id, name }), or null
    property var usb: null
    // That drive has nothing to mount: "blank" or "locked" (Drive.bare), "" when it has. Its
    // tile then only leads to "Format…": nothing of it is opened, dropped on or ejected
    readonly property string usbBare: Drive.bare(usb)
    property var phone: null
    // The drive cannot be asked now: only what was read or downloaded before is there
    readonly property bool offline: at === "proton" && proton !== "ok"
    // "Send back to Proton" was pressed on that row and waits for its yes: { id }, else null
    property var ask: null
    // The places a drop is being sent to: { place: 0 to 1, or -1 when it cannot be told }
    property var sending: ({})
    // The folder just left on the way up: the face makes its row the current one again
    property string child: ""

    // A file is being put in a folder of the drive: { files: [{ path, name }], kind, held }.
    // held: the drag is still held (the folders open under it); false: it was dropped first and
    // waits for its folder in the bar (ui/Stow.qml). null: nothing.
    property var carry: null
    // The folder a held drag rests on, as a path: a drop there goes into it. null for none
    property var aim: null
    // What is typed while a file waits: the recent folders and those already read are searched
    property string query: ""
    // The last name of a path typed in the shelf's search (address()): the rows are the entries
    // that match it, the best first; "" for every entry, as any folder shows them
    property string wanted: ""
    // The last folders something was sent to, newest first. Memory only.
    property var recent: []
    // The files on their way to the drive: [{ id (run/Cloud.qml's send), key, name, size, over }]
    property var ups: []

    // The Cloud tile was dropped on: the face opens the drive
    signal picking
    // Which way the folder just changed, for the face's motion: 1 deeper, -1 up, 0 a place opened
    signal went(int way)
    // A folder's first listing has just come; the list shown changed when it was read again
    signal listed
    signal renewing
    signal renewed
    // A sentence for a toast: what went wrong, what was done while no row could say it
    signal failed(string reason)
    signal said(string words)
    // A USB drive was just plugged (mounted first only when trusted and the settings say so): the daemon shows it
    signal plugged(var drive)
    // The session ended: the daemon opens a terminal on rclone's own questions
    signal mend

    // Every listing read since the shell started: "place:folder/folder" -> [entry], and for the
    // drive's folders the downloaded copies found there, key -> { name: { time } }
    property var seen: ({})
    // When each folder of the drive was last read (ms), by key: one read seconds ago is not read
    // again (Drive.fresh). Kept as `seen` is, in memory only
    property var readAt: ({})
    property var copies: ({})
    // The drive's folders brought down whole this session, by their copy in the cache: a listing
    // read again keeps them on this computer. Not copies: a sync stopped halfway leaves a partial
    // folder there. In memory only; F5 forgets those of the folder shown, which then syncs again
    property var pulled: ({})
    // What the tiles say, from the last glance
    property var newest: null
    property var tally: ({
            "today": 0,
            "running": 0
        })
    property var shot: null
    property real glancedAt: 0
    property real quotaAt: 0
    // A folder's rows shown at most (as the pane's own listings, core/Files.js)
    readonly property int cap: 500
    property int serial: 0
    // The folder whose rows are shown now
    property string shownFor: ""
    // key -> [done]: a listing asked for twice is read once
    property var asked: ({})

    readonly property var names: ({
            "recents": I18n.trFor("shelf", "Recents"),
            "downloads": I18n.trFor("shelf", "Downloads"),
            "screenshots": I18n.trFor("shelf", "Screenshots"),
            "proton": I18n.trFor("shelf", "Proton"),
            "usb": usb?.name ?? "",
            "phone": phone?.name ?? "",
            "folder": I18n.trFor("shelf", "Computer")
        })
    readonly property var tiles: Places.tiles({
        "recent": newest ? {
            "name": newest.name
        } : null,
        "downloads": tally,
        "shots": shot ? {
            "src": Outgoing.uri(shot.path),
            "min": Math.max(0, (glancedAt - shot.time) / 60000)
        } : null,
        "proton": Object.assign({
            "state": places.proton,
            "asking": places.asking
        }, places.quota ?? {
            "used": 0,
            "total": 0
        }),
        "usb": places.usb ? {
            "name": places.usb.name,
            "size": places.usb.size,
            "bare": places.usbBare
        } : null,
        "phone": places.phone,
        "sending": places.sending,
        "order": daemon.settings?.placeOrder,
        "hidden": daemon.settings?.placesHidden,
        "details": daemon.settings?.tileDetails
    })
    readonly property string key: keyOf(at, path)
    // The newest first where a place is a pile, by name where it is a tree
    readonly property string order: path.length === 0 && ["recents", "downloads", "screenshots"].includes(at) ? "new" : "name"

    // The drive stopped or started answering: its rows are greyed, or not any more
    onOfflineChanged: {
        if (at !== "proton" || loading)
            return;
        renewing();
        show();
        renewed();
    }

    function keyOf(place, sub) {
        return place + ":" + sub.join("/");
    }

    // Starts a program; done(code, stdout, stderr) once it ended. null for no program: done(-1)
    function run(argv, done, more) {
        if (!argv)
            return done(-1, "", "");
        const out = [], err = [];
        return (runner ?? daemon.tools).spawn(argv, Object.assign({
            "stdout": line => out.push(line),
            "stderr": line => {
                // The last lines say why it failed; a long transfer's stats are not kept
                if (err.push(line) > 20)
                    err.shift();
                more?.stderr?.(line);
            },
            "exit": code => done(code, out.join("\n"), err.join("\n"))
        }, more?.env ? {
            "env": more.env
        } : {}));
    }

    // A command of the drive: through rcd once it answers (Drive's ask), else, and whenever rcd
    // cannot be reached, the plain argv
    function rclone(ask, argv, done) {
        const via = ask && rcd ? rcd.argv(ask) : null;
        if (!via)
            return run(argv, done);
        return run(via, (code, out, err) => {
            if (code === 0 || !Drive.rcDown(err))
                return done(code, out, err);
            rcd.stop();
            run(argv, done);
        }, {
            "env": rcd.login
        });
    }

    // A transfer of the drive: an rcd job once rcd answers (Drive's ask), its progress polled,
    // else, and whenever rcd stops answering, the plain argv with its stats on stderr. The
    // handle's kill() stops either
    function transfer(ask, argv, done, more) {
        const plain = () => run(argv, done, more);
        const job = ask && rcd ? rcd.job(ask, {
            "progress": f => more?.progress?.(f),
            "exit": (code, err) => done(code, "", err),
            "down": plain
        }) : null;
        return job ?? plain();
    }

    function tagged(dir, list) {
        return list.map(e => Object.assign(e, {
                "path": dir.replace(/\/$/, "") + "/" + e.name
            }));
    }

    // The folder of this computer behind a place and the folders under its root; "" for none
    function dirOf(place, sub) {
        if (place === "folder")
            return "/" + sub.join("/");
        const base = place === "downloads" ? downloadsDir : place === "screenshots" ? shotsDir : place === "usb" ? usb?.mount ?? "" : "";
        return base === "" ? "" : [base].concat(sub).join("/");
    }

    // --- what is read ---------------------------------------------------------------------------

    // The row of tiles shows: what each tile says is read again, at most every 2 s. Nothing
    // polls: a drive plugged while the panel is open shows at the next open, or on F5.
    function glance(force) {
        if (!ready || !force && Date.now() - glancedAt < 2000)
            return;
        glancedAt = Date.now();
        readRecents(() => {});
        run(Drive.lsblk, (code, out) => {
            usb = code === 0 ? Drive.usb(out) : null;
            // Pulled, or wiped since: there is no folder of it to show any more
            if ((!usb || usbBare !== "") && at === "usb")
                close();
            noticed(usb);
        });
        if (runner !== null || daemon.tools.has("kdeconnect-cli"))
            run(Drive.phones(), (code, out) => phone = code === 0 ? Menu.devices(out)[0] ?? null : null);
        if (remote === "")
            return run(Drive.remotes(), (code, out) => {
                remote = code === 0 ? Drive.protonOf(out) : "";
                proton = remote === "" ? "none" : "ok";
                room(true, () => warm(Drive.warmAge));
            });
        room(proton !== "ok", () => warm(Drive.warmAge));
        warm(Drive.warmAge);
    }

    // The drive's root is read ahead, so that its tile opens on its rows at once: when the tiles
    // show, when the pointer rests on the tile, when a drag starts over the panel; unless it was
    // read in the last `age` ms. Its names stay in memory, as every listing.
    function warm(age) {
        const root = keyOf("proton", []);
        if (ready && remote !== "" && proton === "ok" && Date.now() - (readAt[root] ?? 0) >= age)
            readCloud([], list => list && remember(root, list));
    }

    // The drive's quota, asked at most every ten minutes; its answer also tells whether the
    // drive answers at all. One ask at a time (an older answer never overwrites a newer one); a
    // failed one is asked again at the next glance. then() once it answered.
    function room(force, then) {
        if (remote === "" || asking || !force && Date.now() - quotaAt < Drive.quotaAge)
            return;
        asking = true;
        quotaAt = Date.now();
        rclone(Drive.aboutAsk(remote), Drive.about(remote), (code, out, err) => {
            asking = false;
            if (code === 0) {
                quota = Drive.quota(out);
                proton = "ok";
            } else {
                quotaAt = 0;
                proton = Drive.failure(code, err) === "expired" ? "expired" : "offline";
            }
            then?.();
        });
    }

    // Downloads, Screenshots and the files used lately, then Recents made of the three:
    // done(list). The tiles take their words from the same read.
    function readRecents(done) {
        const lists = [[], [], []];
        const uses = {};
        let left = 3;
        const end = () => {
            if (--left > 0)
                return;
            const list = Drive.recents(lists, uses);
            remember(keyOf("recents", []), list);
            remember(keyOf("downloads", []), lists[0]);
            remember(keyOf("screenshots", []), lists[1]);
            newest = list[0] ?? null;
            tally = Drive.downloads(lists[0], new Date().setHours(0, 0, 0, 0));
            shot = Places.sorted(lists[1].filter(e => Actions.kindOf(e.name) === "image"), "new", false)[0] ?? null;
            done(list);
        };
        run(Drive.folder(downloadsDir), (code, out) => {
            lists[0] = tagged(downloadsDir, Drive.entries(out));
            end();
        });
        run(Drive.folder(shotsDir), (code, out) => {
            lists[1] = tagged(shotsDir, Drive.entries(out));
            end();
        });
        run(Drive.read(marks), (code, out) => {
            const used = code === 0 ? Drive.xbel(out) : [];
            used.forEach(m => uses[m.path] = m.time);
            run(Drive.stat(Drive.candidates(used)), (status, found) => {
                lists[2] = Drive.entries(found).map(e => Object.assign(e, {
                        "path": e.name,
                        "name": e.name.slice(e.name.lastIndexOf("/") + 1)
                    }));
                end();
            });
        });
    }

    // One folder of this computer: done(list), or done(null) when it cannot be read
    function readFolder(dir, done) {
        run(dir === "" ? null : Drive.folder(dir), (code, out) => {
            const list = tagged(dir, Drive.entries(out));
            done(code === 0 || list.length > 0 ? list : null);
        });
    }

    // One folder of the drive, and the copies of its files already downloaded: done(list), or
    // done(null) when the drive did not answer (its state then says why). Asked twice, read once.
    function readCloud(where, done) {
        const want = keyOf("proton", where);
        if (asked[want])
            return asked[want].push(done);
        asked[want] = [done];
        const end = list => {
            const waiting = asked[want];
            delete asked[want];
            waiting.forEach(each => each(list));
        };
        run(Drive.folder(Drive.drop(cache, remote, where)), (found, mine) => {
            const here = {};
            Drive.entries(mine).forEach(e => here[e.name] = {
                    "time": e.time
                });
            rclone(remote === "" ? null : Drive.listAsk(remote, where), remote === "" ? null : Drive.listing(remote, where), (code, out, err) => {
                const list = code === 0 ? Drive.listed(out) : null;
                if (list) {
                    readAt[want] = Date.now();
                    copies = Object.assign({}, copies, {
                        [want]: here
                    });
                    proton = "ok";
                    return end(list);
                }
                const why = Drive.failure(code, err);
                if (why !== "missing")
                    proton = why === "expired" ? "expired" : "offline";
                end(null);
            });
        });
    }

    function remember(key, list) {
        seen = Object.assign({}, seen, {
            [key]: list
        });
    }

    // The current folder's rows: one read before shows at once and is read again behind; one
    // never read has nothing to show until its listing comes. A folder of the drive read seconds
    // ago is not read again, unless forced (F5, a change made from here)
    function load(force) {
        // Any read now stands for the one a path typed still waited to make (address)
        reading.stop();
        const want = key;
        const had = seen[want];
        const before = JSON.stringify([had, copies[want]]);
        const recent = force !== true && !!had && at === "proton" && Date.now() - (readAt[want] ?? 0) < Drive.fresh;
        ask = null;
        fault = false;
        loading = !had;
        refreshing = !!had && !recent;
        // (read again in place, the rows shown stay as they are until the answer differs)
        if (shownFor !== want || !had)
            show();
        if (recent)
            return;
        const done = list => {
            if (list)
                remember(want, list);
            if (key !== want)
                return;
            loading = refreshing = false;
            fault = !list && !had;
            if (!list || had && JSON.stringify([list, copies[want]]) === before)
                return;
            if (had)
                renewing();
            show();
            had ? renewed() : listed();
        };
        if (at === "proton")
            readCloud(path.slice(), done);
        else if (at === "recents")
            readRecents(done);
        else
            readFolder(dirOf(at, path), done);
    }

    // One row, every role set: a ListModel takes its roles from its first row.
    //   folder, denied, partial   what it is, as find or the drive said
    //   cloud      "": a file of this computer; "online", "local", "changed" (Drive.copyState)
    //   dim, tone, lock   greyed, the colour of its line, not to be dragged (core/Places.js)
    //   size, age, stamp  its figures, and its modification time (ms)
    //   path, name its file on this computer ("" for one on the drive only)
    //   dest       a folder a waiting file can be put in, as "a/b" (a recent one, a search
    //              result): Enter opens it; recent: it was a destination lately
    //   passing, up  a file on its way to the drive, and its send in run/Cloud.qml
    function line(fields) {
        return Object.assign(daemon.item({
            "id": "place" + ++serial
        }), {
            "pinned": false,
            "time": 0,
            "folder": false,
            "cloud": "",
            "denied": false,
            "partial": false,
            "passing": false,
            "recent": false,
            "dest": "",
            "up": "",
            "dim": false,
            "tone": "",
            "lock": false,
            "size": 0,
            "age": "",
            "stamp": 0,
            "path": "",
            "name": "",
            "why": ""
        }, fields);
    }

    function when(time) {
        if (!(time > 0))
            return "";
        const a = Places.when(Math.max(0, (Date.now() - time) / 60000));
        return a.length > 1 ? I18n.trFor("shelf", a[0]).arg(a[1]) : I18n.trFor("shelf", a[0]);
    }

    // The row of one entry of a listing, in the folder `where` of the place shown
    function row(e) {
        const name = e.name;
        const partial = Places.partial(name);
        const kind = e.folder ? "folder" : Actions.kindOf(name.replace(/\.(part|crdownload)$/i, ""));
        const cloud = at === "proton" && !e.folder ? Drive.copyState(e.time, copies[key]?.[name]) : "";
        // Its file on this computer: its own path, or a downloaded copy's (a drive folder's once
        // pulled); none for what is on the drive only
        const down = at === "proton" ? Drive.landing(cache, remote, path, name) : "";
        const file = at !== "proton" ? e.path : cloud === "local" || cloud === "changed" || e.folder && pulled[down] === true ? down : "";
        const state = {
            "folder": e.folder,
            "denied": e.denied === true,
            "partial": partial,
            "cloud": cloud,
            "offline": offline
        };
        const may = Places.can(state);
        const note = Places.note(state);
        const age = when(e.time);
        return line({
            "kind": kind,
            "title": name,
            "sub": note ? I18n.trFor("shelf", note[0]) : [partial ? I18n.trFor("shelf", "Still downloading") : e.folder ? "" : Actions.fileLine(kind, name, e.size), age].filter(s => s !== "").join(" · "),
            "src": kind === "image" && file !== "" && !partial ? Outgoing.uri(file) : "",
            "url": file !== "" && !state.denied ? Outgoing.uri(file) : "",
            "folder": e.folder,
            "cloud": cloud,
            "denied": state.denied,
            "partial": partial,
            "dim": may.dim,
            "tone": note?.[1] ?? "",
            "lock": !may.drag,
            "size": e.size,
            "age": age,
            "stamp": e.time,
            "path": file,
            "name": name
        });
    }

    // The drive's folders read since the shell started, by their path alone
    function known() {
        const out = {};
        for (const k in seen)
            if (k.startsWith("proton:"))
                out[k.slice(7)] = seen[k];
        return out;
    }

    // The rows of the folder shown, in the other model, which then is the one shown. While a
    // file waits for its folder: at the drive's root the recent destinations come first, and
    // typed words show the folders they find instead of the folder's own rows.
    function show() {
        const next = rows === first ? second : first;
        shownFor = key;
        const placing = carry !== null && at === "proton";
        next.clear();
        // (none while the first listing is on its way: the waiting shapes have the list)
        if (placing && !loading && (query !== "" || path.length === 0))
            Drive.folders(recent, known(), query).filter(f => query !== "" || f.recent).forEach(f => next.append(line({
                    "kind": "folder",
                    "title": f.path[f.path.length - 1],
                    "sub": [names.proton].concat(f.path.slice(0, -1)).join(" › "),
                    "folder": true,
                    "recent": f.recent,
                    "dest": f.path.join("/"),
                    "lock": true
                })));
        if (!(placing && query !== "")) {
            ups.filter(u => u.key === key).forEach(u => next.append(passing(u)));
            (wanted !== "" ? Typed.matches(seen[key] ?? [], wanted) : Places.sorted((seen[key] ?? []).slice(), order, hidden)).slice(0, cap).forEach(e => next.append(row(e)));
        }
        rows = next;
    }

    // --- moving about ---------------------------------------------------------------------------

    function open(id) {
        if (id === "proton" && proton === "expired")
            return reconnect();
        if (id === "usb" && usbBare !== "")
            return;
        if (id === "usb" && usb?.mount === "")
            return mountUsb(ok => ok && open("usb"));
        at = id;
        path = [];
        ahead = [];
        cut = null;
        query = "";
        wanted = "";
        load();
        went(0);
    }

    // Back to the shelf and its tiles; a download still on its way stops
    function close() {
        reading.stop();
        Object.values(pulls).forEach(job => job.kill?.());
        pulls = {};
        wanted = "";
        at = "";
        path = [];
        ahead = [];
        cut = null;
        loading = refreshing = fault = false;
        ask = null;
        letGo();
        rows.clear();
        shownFor = "";
        glance(true);
        // What its rows' previews drew goes with them (Peek.pagesDir)
        daemon.store.erase(Peek.pagesDir(cache, "place"));
    }

    // Enter or a double click: a folder opens here, a file in its app (a cloud file comes down first)
    function enter(index) {
        const r = rows.get(index);
        if (!r || r.denied || r.missing || r.partial || r.op !== "")
            return;
        if (r.dest !== "")
            return goto(r.dest.split("/"));
        if (r.folder) {
            if (!canForward || ahead[path.length] !== r.title)
                ahead = [];
            path = path.concat([r.title]);
            query = "";
            wanted = "";
            load();
            return went(1);
        }
        if (r.cloud === "online")
            return fetch(index, file => launch(file));
        launch(r.path);
    }

    function launch(file) {
        // A made-up file opens nothing
        if (daemon.mock || file === "")
            return;
        daemon.close();
        daemon.files.open(Outgoing.uri(file));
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
        if (!canForward)
            ahead = path.slice();
        child = path[depth];
        path = path.slice(0, depth);
        query = "";
        wanted = "";
        load();
        went(-1);
    }

    // Straight to a folder (a recent destination, a search result, a folder a drag rested on)
    function goto(to) {
        ahead = [];
        path = to.slice();
        query = "";
        wanted = "";
        load();
        went(0);
    }

    // A path typed in the shelf's search (core/Path.js parse: the folder's names from the root,
    // then the last name typed): that folder is browsed as the place "folder", its rows the
    // entries that match the name, the best first (Path.matches). Typing on in the same folder
    // only sorts again what was read; another folder is read once the typing rested there for
    // 150 ms (reading), one level, as any folder of a place: one read before shows at once and
    // is read again behind. No went(): the face keeps the words typed
    function address(parts, name) {
        const same = at === "folder" && keyOf("folder", parts) === key;
        at = "folder";
        wanted = name;
        if (same)
            return show();
        path = parts;
        ahead = [];
        cut = null;
        fault = false;
        loading = !seen[key];
        show();
        reading.restart();
    }

    Timer {
        id: reading

        interval: 150
        onTriggered: places.load()
    }

    // Back down the folder left by going up (Alt+→, the header's arrow)
    function forward() {
        if (!canForward)
            return;
        path = ahead.slice(0, path.length + 1);
        query = "";
        wanted = "";
        load();
        went(1);
    }

    // F5: the folder shown is read again, and the drive asked whether it answers
    function refresh() {
        if (at === "" || at === "proton")
            room(true);
        if (at === "proton")
            forget();
        at === "" ? glance(true) : load(true);
    }

    // F5 on the drive: the folders shown that came down whole are on the drive only again, rows
    // too (a listing that did not change keeps its rows), so the next drag syncs them anew
    function forget() {
        const under = Drive.drop(cache, remote, path) + "/";
        const kept = {};
        for (const k in pulled)
            if (!k.startsWith(under))
                kept[k] = true;
        pulled = kept;
        for (let i = 0; i < rows.count; i++) {
            const r = rows.get(i);
            if (!r.folder || !r.path.startsWith(under))
                continue;
            // Its tick was its copy (mark): back to its name, so it stays ticked
            if (ticks.includes(r.path))
                ticks = ticks.map(t => t === r.path ? r.name : t);
            rows.set(i, {
                "path": "",
                "url": ""
            });
        }
    }

    // What the cloud folder of that row holds, as the pane lists it ({ total, entries }); null
    // when only the drive could tell (not read since the shell started). A folder of this
    // computer is listed by the face itself (run/Files.qml).
    function peek(index) {
        const r = rows.get(index);
        if (!r?.folder || at !== "proton")
            return null;
        const list = seen[r.dest !== "" ? "proton:" + r.dest : keyOf(at, path.concat([r.title]))];
        if (!list)
            return null;
        return {
            "total": list.length,
            "entries": Places.sorted(list.slice(), "name", hidden)
        };
    }

    // rclone makes no public link on Proton Drive: the drive's own site, in the browser
    function web() {
        daemon.opened(Drive.site);
    }

    function toggleHidden() {
        hidden = !hidden;
        if (at !== "")
            show();
    }

    // Typed while a file waits for its folder
    function seek(words) {
        if (query === words)
            return;
        query = words;
        if (at === "proton" && carry)
            show();
    }

    // --- what is changed in a place, as a file manager does ------------------------------------

    // The places whose own files can be changed from here: Recents mixes folders, the phone
    // only shows. A row of the drive needs the drive to answer.
    readonly property bool changing: at !== "" && at !== "phone" && !offline
    // A USB drive no longer mounted has no folder: nothing may be made at the filesystem root
    readonly property bool making: changing && at !== "recents" && (at === "proton" || dirOf(at, []) !== "")

    function changeable(r) {
        return !!r && changing && r.op === "" && !r.missing && !r.denied && !r.partial && r.dest === "" && (at === "proton" || r.path !== "");
    }

    // The folder of the drive, or of this computer, the rows shown are in
    function here(name) {
        return at === "proton" ? path.concat([name]) : [dirOf(at, path), name].join("/");
    }

    function taken(name) {
        return (seen[key] ?? []).some(e => e.name === name);
    }

    // The folder shown is read again once a change is done; a failure is said
    function after(what) {
        return code => {
            if (code !== 0) {
                failed(what);
                fresh = "";
            }
            // A folder renamed or deleted may be on the way forward
            ahead = [];
            load(true);
        };
    }

    // Ticked rows (Ctrl+click, the check, Ctrl+Space, Shift+↑↓, Ctrl+A), by their file: a row's
    // id changes on each read of its folder. Another folder, or none, lets them go.
    property var ticks: []
    onKeyChanged: ticks = []

    function mark(r) {
        return r.path !== "" ? r.path : r.name;
    }

    // The ticked rows' files of this computer, for one drag: one on the drive only, or busy, stays
    function tickedFiles() {
        return chosen(-1).map(i => rows.get(i)).filter(r => r.path !== "" && r.op === "" && !r.partial && !r.missing && !r.denied).map(r => r.path);
    }

    // The ticked rows on the drive only come down, each with its ring, so that one drag carries
    // them all: how many are coming down now, 0 when none (offline, none comes)
    function fetchTicked() {
        const all = chosen(-1);
        all.filter(i => online(rows.get(i)) && rows.get(i).op === "").forEach(i => fetch(i));
        return all.filter(i => rows.get(i).id in pulls).length;
    }

    // The ticked rows' indexes, or the current one's when none of them is shown
    function chosen(current) {
        const out = [];
        for (let i = 0; i < rows.count; i++)
            if (ticks.includes(mark(rows.get(i))))
                out.push(i);
        return out.length > 0 ? out : current >= 0 && current < rows.count ? [current] : [];
    }

    // Del on the ticked rows or the current one, after one DMS confirmation: files of this
    // computer go to the Trash (forever, Shift+Del: deleted for good, danger style), the drive's
    // are deleted there (a folder with all it holds). Rows that may not change stay and are said;
    // the folder is read again once, after the last one.
    function remove(indexes, forever) {
        const cloud = at === "proton";
        const gone = cloud || forever === true;
        const all = [].concat(indexes).map(i => rows.get(i)).filter(r => !!r);
        const jobs = all.filter(r => changeable(r)).map(r => ({
                    "name": r.name,
                    "folder": r.folder,
                    "ask": cloud ? Drive.removeAsk(remote, here(r.name), r.folder) : null,
                    "argv": cloud ? Drive.remove(remote, here(r.name), r.folder) : FileRules.discard(r.path, daemon.store.home, cache, forever === true)
                })).filter(j => !!j.argv);
        if (jobs.length === 0)
            return all.some(r => changeable(r)) && failed(I18n.trFor("shelf", "Only your own files can be deleted from here"));
        const one = jobs.length === 1 ? jobs[0] : null;
        const n = jobs.length;
        const title = cloud ? (one ? I18n.trFor("shelf", "Delete “%1” from %2?").arg(one.name).arg(names.proton) : I18n.trFor("shelf", "Delete %1 items from %2?").arg(n).arg(names.proton)) : forever === true ? (one ? I18n.trFor("shelf", "Delete “%1” for good?").arg(one.name) : I18n.trFor("shelf", "Delete %1 items for good?").arg(n)) : one ? I18n.trFor("shelf", "Move “%1” to the Trash?").arg(one.name) : I18n.trFor("shelf", "Move %1 items to the Trash?").arg(n);
        const message = cloud ? (one ? (one.folder ? I18n.trFor("shelf", "The folder and everything in it are deleted from the drive.") : I18n.trFor("shelf", "The file is deleted from the drive.")) : I18n.trFor("shelf", "They are deleted from the drive, folders with everything in them.")) : forever === true ? (one ? (one.folder ? I18n.trFor("shelf", "The folder and everything in it are erased from the disk, not moved to the Trash. This cannot be undone.") : I18n.trFor("shelf", "The file is erased from the disk, not moved to the Trash. This cannot be undone.")) : I18n.trFor("shelf", "They are erased from the disk, not moved to the Trash. This cannot be undone.")) : one ? I18n.trFor("shelf", "You can restore it from the Trash.") : I18n.trFor("shelf", "You can restore them from the Trash.");
        const left = all.length - n;
        daemon.confirm.showWithOptions({
            "title": title,
            "message": message + (left > 0 ? " " + I18n.trFor("shelf", "%1 other items cannot be deleted from here and stay.").arg(left) : ""),
            "confirmText": gone ? I18n.trFor("shelf", "Delete") : I18n.trFor("shelf", "Move to the Trash"),
            "cancelText": I18n.trFor("shelf", "Cancel"),
            "danger": gone,
            "onConfirm": () => {
                ticks = [];
                drop(jobs, []);
            }
        });
    }

    // One after the other, then one read of the folder; the names that failed are said together
    function drop(jobs, missed) {
        if (jobs.length > 0)
            return rclone(jobs[0].ask, jobs[0].argv, code => drop(jobs.slice(1), code === 0 ? missed : missed.concat([jobs[0].name])));
        if (missed.length > 0)
            failed(I18n.trFor("shelf", "Could not delete %1").arg(missed.join(", ")));
        // A folder deleted may be on the way forward
        ahead = [];
        load(true);
    }

    // F2's name before anything moves: "" when it can be used, else why not. names: the folder's
    // (a folder's columns ask it too, ui/Columns.qml)
    function refused(name, names) {
        if (name.trim() === "" || name.includes("/") || name === "." || name === "..")
            return I18n.trFor("shelf", "This name cannot be used");
        return names.includes(name) ? I18n.trFor("shelf", "“%1” is already here").arg(name) : "";
    }

    // F2's field, once Enter gave the name: the row's file takes it, never over another one
    function rename(id, name) {
        const i = daemon.indexOf(rows, id);
        const r = i >= 0 ? rows.get(i) : null;
        if (!changeable(r) || name === r.name)
            return;
        const why = refused(name, (seen[key] ?? []).map(e => e.name));
        if (why !== "")
            return failed(why);
        set(id, {
            "title": name
        });
        if (at !== "proton")
            return daemon.files.rename(r.path, name, result => {
                if (!result.ok && result.error !== "")
                    failed(result.error);
                load();
            });
        // shortcut: rclone moveto replaces a file of that name made since the folder was read; ask the drive first if that ever bites
        rclone(Drive.moveAsk(remote, here(r.name), here(name), r.folder), Drive.move(remote, here(r.name), here(name)), after(I18n.trFor("shelf", "Could not rename %1").arg(r.name)));
    }

    // Ctrl+Shift+N: a new folder in the folder shown, which F2's field then names
    function makeFolder() {
        if (!making)
            return;
        const base = I18n.trFor("shelf", "New folder");
        let name = base;
        for (let n = 2; taken(name); n++)
            name = base + " " + n;
        fresh = name;
        if (at === "proton")
            return rclone(Drive.mkdirAsk(remote, here(name)), Drive.mkdir(remote, here(name)), after(I18n.trFor("shelf", "Could not make the folder")));
        run(["mkdir", "--", here(name)], after(I18n.trFor("shelf", "Could not make the folder")));
    }

    // Ctrl+X marks a row; Ctrl+V in another folder of the same place moves it there
    function cutRow(index) {
        const r = rows.get(index);
        if (!changeable(r) || at === "recents")
            return;
        cut = {
            "at": at,
            "from": at === "proton" ? path.slice() : r.path,
            "dir": dirOf(at, path),
            "name": r.name,
            "folder": r.folder
        };
        said(I18n.trFor("shelf", "%1 cut: Ctrl+V in another folder moves it there").arg(r.name));
    }

    function pasteCut() {
        const c = cut;
        if (!c || c.at !== at || !making)
            return false;
        if (taken(c.name))
            return failed(I18n.trFor("shelf", "“%1” is already here").arg(c.name)), true;
        cut = null;
        const why = I18n.trFor("shelf", "Could not move %1").arg(c.name);
        if (at === "proton")
            rclone(Drive.moveAsk(remote, c.from.concat([c.name]), here(c.name), c.folder), Drive.move(remote, c.from.concat([c.name]), here(c.name)), after(why));
        else
            run(["mv", "-n", "-T", "--", c.from, here(c.name)], after(why));
        return true;
    }

    // --- a file of the drive on this computer ---------------------------------------------------

    function set(id, values) {
        const i = daemon.indexOf(rows, id);
        if (i >= 0)
            rows.set(i, values);
        return i >= 0;
    }

    // The row's ring follows a transfer: plain rclone's stats lines, or an rcd job's polled stats
    function moved(id) {
        const to = pct => set(id, {
                "progress": pct
            });
        return {
            "stderr": line => {
                const pct = Jobs.step("rclone", line, {});
                if (pct !== null)
                    to(pct);
            },
            "progress": to
        };
    }

    // Not on this computer yet: a file on the drive only, or a folder of the drive not brought
    // down since it was listed. Dragged or opened, it comes down first (fetch)
    function online(r) {
        return !!r && (r.cloud === "online" || at === "proton" && r.folder === true && r.path === "" && r.dest === "");
    }

    // The downloads running, by id (a row's, or a column entry's: "column:" and its copy): their
    // rclone, which Esc and leaving the place stop. A row becomes draggable only once its copy is
    // whole, so a stop leaves nothing half there to drag (the part already down stays in the
    // cache, and the next try goes on from it)
    property var pulls: ({})
    // How far each of them is, 0 to 1, by the same id: a folder's columns ring their entries from
    // it, so a preview opened again rings what is still coming down
    property var coming: ({})

    // coming[id] = n; none once n is undefined
    function moving(id, n) {
        const next = Object.assign({}, coming);
        if (n === undefined)
            delete next[id];
        else
            next[id] = n;
        coming = next;
    }

    function cancel(index) {
        return stop(rows.get(index)?.id);
    }

    function stop(id) {
        const job = pulls[id];
        if (!job)
            return false;
        delete pulls[id];
        // (true while its folder is still being made: the download then never starts)
        job.kill?.();
        return true;
    }

    // An entry of the drive's folder `where` comes down to the cache as the download `id`: a file
    // (its copy is then known, copies), or a folder whole (Drive.pull, then pulled). pct(n) as it
    // moves; done(file) at the end, done("", why) when it did not come, why "stopped" after
    // stop() or Drive.failure's. False when it cannot start
    function bring(where, name, folder, stamp, id, pct, done) {
        const file = Drive.landing(cache, remote, where, name), want = keyOf("proton", where);
        if (file === "" || offline || id in pulls)
            return false;
        pulls[id] = true;
        moving(id, 0);
        const step = n => {
            moving(id, n);
            pct(n);
        };
        run(Drive.room(cache, Drive.drop(cache, remote, where)), made => {
            const go = made === 0 && id in pulls;
            const job = transfer(go ? (folder ? Drive.pullAsk : Drive.downloadAsk)(remote, where.concat([name]), file) : null, go ? (folder ? Drive.pull : Drive.download)(remote, where.concat([name]), file) : null, (code, out, err) => {
                // Stopped by stop(), which took it out of pulls first
                const stopped = !(id in pulls);
                delete pulls[id];
                moving(id);
                if (stopped && code !== 0)
                    return done("", "stopped");
                if (code !== 0) {
                    const why = made === 0 ? Drive.failure(code, err) : "";
                    if (why === "offline" || why === "expired")
                        proton = why;
                    return done("", why);
                }
                if (folder)
                    pulled = Object.assign({}, pulled, {
                        [file]: true
                    });
                else
                    copies = Object.assign({}, copies, {
                        [want]: Object.assign({}, copies[want], {
                            [name]: {
                                "time": stamp
                            }
                        })
                    });
                done(file, "");
            }, {
                "stderr": line => {
                    const n = Jobs.step("rclone", line, {});
                    if (n !== null)
                        step(n);
                },
                "progress": step
            });
            if (id in pulls && job)
                pulls[id] = job;
        });
        return true;
    }

    // A cloud file comes down to the cache: its row wears the ring, then is a file like any
    // other; then(file) once it is there. A folder comes down whole (Drive.pull), then leaves by
    // drag as a folder of this computer
    function fetch(index, then) {
        const r = rows.get(index);
        if (!online(r) || r.op !== "" || offline || Drive.landing(cache, remote, path, r.title) === "")
            return;
        const id = r.id, kind = r.kind, folder = r.folder, was = mark(r);
        rows.set(index, {
            "op": I18n.trFor("shelf", "Downloading"),
            "progress": 0,
            "lock": true,
            "done": ""
        });
        bring(path.slice(), r.title, folder, r.stamp, id, n => set(id, {
                "progress": n
            }), (file, why) => {
            if (why === "stopped")
                return set(id, {
                    "op": "",
                    "progress": 0,
                    "lock": false,
                    "done": I18n.trFor("shelf", "Download stopped"),
                    "ok": false
                });
            if (file === "")
                return set(id, {
                    "op": "",
                    "progress": 0,
                    "lock": false,
                    "missing": why === "missing",
                    "dim": why === "missing",
                    "done": I18n.trFor("shelf", "The download failed"),
                    "ok": false
                });
            set(id, Object.assign({
                "op": "",
                "progress": 0,
                "lock": false,
                "path": file,
                "url": Outgoing.uri(file)
            }, folder ? {} : {
                "cloud": "local",
                "src": kind === "image" ? Outgoing.uri(file) : ""
            }));
            // Its tick was its name: now it has a file, the tick follows it
            if (ticks.includes(was))
                ticks = ticks.map(t => t === was ? file : t);
            then?.(file);
        });
    }

    // Space: a file that is on the drive only comes down for its preview when it is small
    // enough (Drive.previewMax); a larger one keeps its figures, and the pane says why
    function glimpse(index) {
        const r = rows.get(index);
        if (r && !r.folder && r.cloud === "online" && r.size <= Drive.previewMax)
            fetch(index);
    }

    // Whether keep() can take that row now (the row menu greys its Keep otherwise): one of the
    // drive only comes down first, so not while offline
    function keepable(r) {
        return !!r && r.op === "" && !r.partial && !r.missing && !r.denied && (r.path !== "" || online(r) && !offline);
    }

    // "Keep": the file goes on the shelf, the row says so. A file of the drive is copied there:
    // the shelf deletes its own copies when a row leaves, never the one that may be sent back.
    // folders: a folder goes too, as itself (Ctrl+S, Ctrl+Enter on a path typed); one of the
    // drive comes down whole first. then(id, added): once it is there, at once for a file of this
    // computer; added is false for one the shelf had already. The row's check says the rest
    // (daemon.shelfPaths)
    function keep(index, folders, then) {
        const r = rows.get(index);
        if (!keepable(r) || r.folder && !folders)
            return;
        const id = r.id, own = r.cloud !== "" || online(r);
        const row = {
            "kind": r.kind,
            "title": r.title,
            "size": r.size,
            "src": r.src
        };
        const shelve = file => then?.(id, daemon.shelve(file, own, row));
        online(r) ? fetch(index, shelve) : shelve(r.path);
    }

    // Ctrl+C: the file itself on the clipboard, as a file manager's copy puts it
    function copy(index) {
        const r = rows.get(index);
        if (!r || r.folder || r.op !== "" || r.partial || r.missing)
            return;
        const id = r.id;
        const put = file => {
            const mark = () => set(id, {
                    "done": I18n.trFor("shelf", "Copied"),
                    "ok": true
                });
            daemon.mock ? mark() : daemon.files.copyFile(file, mark);
        };
        r.cloud === "online" ? fetch(index, put) : put(r.path);
    }

    // Ctrl+C on the ticked rows: their files together, as the shelf's stack copies (a file on
    // the drive only, a folder or a partial download is left out); one row copies as copy() does
    function copyAll(indexes) {
        if (indexes.length < 2)
            return indexes.length > 0 && copy(indexes[0]);
        const paths = indexes.map(i => rows.get(i)).filter(r => !r.folder && r.op === "" && !r.partial && !r.missing && r.path !== "" && r.cloud !== "online").map(r => r.path);
        const done = () => said(I18n.trFor("shelf", "%1 files copied").arg(paths.length));
        if (paths.length > 0)
            daemon.mock ? done() : daemon.files.copyFiles(paths, done);
    }

    // "Send back to Proton" asks first: the online version is never replaced silently
    function sendBack(index) {
        const r = rows.get(index);
        if (r?.cloud === "changed" && r.op === "" && !offline)
            ask = {
                "id": r.id
            };
    }

    function answer(yes) {
        const r = ask ? rows.get(daemon.indexOf(rows, ask.id)) : null;
        ask = null;
        if (!yes || !r)
            return;
        const id = r.id, want = key, name = r.title, kind = r.kind, size = r.size;
        set(id, {
            "op": I18n.trFor("shelf", "Sending"),
            "progress": 0,
            "tone": "",
            "lock": true,
            "done": ""
        });
        transfer(Drive.sendBackAsk(r.path, remote, path.concat([name])), Drive.sendBack(r.path, remote, path.concat([name])), (code, out, err) => {
            if (code !== 0) {
                const why = Drive.failure(code, err);
                if (why === "offline" || why === "expired")
                    proton = why;
                return set(id, {
                    "op": "",
                    "progress": 0,
                    "tone": "warn",
                    "lock": false,
                    "done": I18n.trFor("shelf", CloudRules.errors.upload),
                    "ok": false
                });
            }
            // The drive's file now carries this copy's time: read again, the row is "local"
            set(id, {
                "op": "",
                "progress": 0,
                "cloud": "local",
                "lock": false,
                "sub": Actions.fileLine(kind, name, size),
                "done": I18n.trFor("shelf", "On Proton"),
                "ok": true
            });
            relist(want);
        }, Object.assign(moved(id), {
            "env": CloudRules.env
        }));
    }

    // --- what is dropped ------------------------------------------------------------------------

    // Something was dropped on a place's tile, or on the folder being browsed: files as
    // [{ path, name }]. On the drive's tile it waits for its folder; on a folder of the drive it
    // is sent there; into a folder of this computer it is copied, never over a file; to the
    // phone it is shared.
    function receive(place, files) {
        if (files.length === 0)
            return;
        if (place === "cloud" || place === "proton" && at !== "proton") {
            take(files, false);
            return picking();
        }
        const into = aim;
        aim = null;
        // On the drive's folder shown, or on the folder row the drag rested on: what a held
        // drag carried is these very files
        if (place === "proton") {
            carry = null;
            query = "";
            return send(files, into ?? path);
        }
        if (place === "phone")
            return share(files);
        const dir = dirOf(place, place === at ? into ?? path : []);
        if (dir === "")
            return;
        busy(place, -1);
        let left = files.length, bad = 0;
        files.forEach(f => daemon.files.save(f.path, dir, to => {
                bad += to === "" ? 1 : 0;
                if (--left > 0)
                    return;
                busy(place);
                if (bad > 0)
                    failed(I18n.trFor("shelf", "Could not copy to %1").arg(names[place]));
                else if (place !== at)
                    said(I18n.trFor("shelf", "Copied to %1").arg(names[place]));
                place === at ? load(true) : glance(true);
            }));
    }

    function share(files) {
        const to = phone;
        busy("phone", -1);
        let left = files.length, bad = 0;
        files.forEach(f => run(Menu.share(to.id, f.path), code => {
                bad += code === 0 ? 0 : 1;
                if (--left > 0)
                    return;
                busy("phone");
                bad > 0 ? failed(I18n.trFor("shelf", "Could not send to %1").arg(to.name)) : said(I18n.trFor("shelf", "Sent to %1").arg(to.name));
            }));
    }

    // A tile wears its ring while a drop is on its way there; no fraction: the ring goes
    function busy(place, fraction) {
        const next = Object.assign({}, sending);
        delete next[place];
        if (fraction !== undefined)
            next[place] = fraction;
        sending = next;
    }

    // Files to put in a folder of the drive. held: the drag is still held over the panel (its
    // files are told at the drop).
    function take(files, held) {
        carry = {
            "files": files,
            "kind": files.length === 1 ? Actions.kindOf(files[0].name) : "file",
            "held": held
        };
        // The recent destinations join the folder shown
        if (at === "proton")
            show();
    }

    // The carried files go to that folder, which is then the one shown: sending needs no
    // listing, so a folder never read shows its rows when they come
    function put(to) {
        if (!carry)
            return;
        const files = carry.files;
        carry = null;
        aim = null;
        query = "";
        send(files, to);
    }

    // Esc: nothing is sent, the file stays where it was
    function letGo() {
        const was = carry !== null;
        carry = null;
        aim = null;
        query = "";
        if (was && at === "proton")
            show();
    }

    // Each file to that folder of the drive through run/Cloud.qml, as a send from the shelf goes
    // (the same file already there counts as sent, another of that name is replaced); the folder
    // is the one shown until the last has its check
    function send(files, to) {
        const where = keyOf("proton", to);
        recent = Drive.recalled(recent, to);
        ups = ups.concat(files.map(f => ({
                    "id": daemon.cloud.send(f.path, {
                        "remote": remote,
                        "share": false
                    }, f.name, to.join("/"), f.folder),
                    "key": where,
                    "name": CloudRules.fileName(f.name),
                    "over": false
                })));
        if (at !== "proton" || where !== key) {
            at = "proton";
            path = to.slice();
            load();
            went(0);
        } else
            show();
        follow();
    }

    // The row of a file on its way to the drive; a folder's once run/Cloud.qml knows it is one
    function passing(u) {
        const kind = daemon.cloud.items.get(daemon.cloud.indexOf(u.id))?.folder === true ? "folder" : Actions.kindOf(u.name);
        return line({
            "kind": kind,
            "title": u.name,
            "op": I18n.trFor("shelf", "Sending"),
            "passing": true,
            "up": u.id,
            "cloud": "local",
            "lock": true,
            "name": u.name
        });
    }

    // The sends' progress on their rows, and on the drive's tile for when the shelf is back
    function follow() {
        const sends = daemon.cloud.items;
        const live = ups.filter(u => !u.over);
        let sum = 0;
        for (const u of live) {
            const s = daemon.cloud.indexOf(u.id);
            const progress = s >= 0 ? sends.get(s).progress : 0;
            const folder = s >= 0 && sends.get(s).folder === true;
            sum += progress;
            for (let i = 0; i < rows.count; i++)
                if (rows.get(i).up === u.id && rows.get(i).op !== "") {
                    rows.setProperty(i, "progress", progress);
                    if (folder)
                        rows.setProperty(i, "kind", "folder");
                }
        }
        busy("proton", live.length > 0 ? sum / live.length : undefined);
    }

    // A send ended: its row has its check, or says why not; the folder is read again a moment
    // later, and the file is then a row like the others
    function landed(id, ok, error) {
        const u = ups.find(x => x.id === id);
        if (!u)
            return;
        const sends = daemon.cloud.items;
        const c = sends.get(daemon.cloud.indexOf(id));
        const already = c?.already === true;
        const words = !ok ? error : (already ? I18n.trFor("shelf", "Already on %1") : I18n.trFor("shelf", "Sent to %1")).arg(names.proton);
        for (let i = 0; i < rows.count; i++)
            if (rows.get(i).up === id)
                rows.set(i, {
                    "op": "",
                    "progress": 0,
                    "done": words,
                    "ok": ok,
                    "why": ok ? "" : c?.why ?? "",
                    "kind": c?.folder === true ? "folder" : rows.get(i).kind
                });
        ups = ups.filter(x => x.id !== id);
        daemon.cloud.forget(id);
        follow();
        // No face to read the row: a toast says it, with the file's name
        if (daemon.faces.length === 0)
            ok ? said(I18n.trFor("shelf", "%1: %2").arg(u.name).arg(words)) : failed(I18n.trFor("shelf", "%1: %2").arg(u.name).arg(words));
        if (ok)
            relist(u.key);
    }

    // That folder of the drive changed: read again once its check was seen
    function relist(want) {
        again.want = want;
        again.restart();
    }

    Timer {
        id: again

        property string want: ""

        interval: 1500
        onTriggered: {
            if (places.key === want && places.at !== "")
                places.load(true);
            else {
                // Not shown any more: the next visit reads it first
                const rest = Object.assign({}, places.seen);
                delete rest[want];
                places.seen = rest;
                delete places.readAt[want];
            }
        }
    }

    Connections {
        target: places.daemon.cloud.items

        function onDataChanged() {
            if (places.ups.length > 0)
                places.follow();
        }
    }

    Connections {
        target: places.daemon.cloud

        function onFinished(id, ok, error) {
            places.landed(id, ok, error);
        }
    }

    // A drag starts over the panel: the drive's root is read now, so that it is there when the
    // drag reaches the Cloud tile (Proton's first listing takes about 4 s)
    Connections {
        target: places.daemon

        function onDraggingChanged() {
            if (places.daemon.dragging)
                places.warm(Drive.warmAge);
            // A held drag that left the panel, or ended elsewhere: nothing waits for a folder
            if (!places.daemon.dragging && places.carry?.held)
                places.letGo();
        }
    }

    // --- a drive plugged ---------------------------------------------------------------------

    // The disk of the drive last read ("" for none), so only a drive newly plugged is announced;
    // undefined before the first read, which announces nothing (it was there before Shelf)
    property var usbSeen: undefined
    property var watcher: null
    // The session is locked: a drive plugged then is left alone (not mounted, not announced)
    // until it is unlocked, so nobody at the keyboard can get a stick read meanwhile
    readonly property bool locked: daemon.session?.locked === true
    property bool heldBack: false

    onLockedChanged: {
        if (!locked && heldBack) {
            heldBack = false;
            replug.restart();
        }
    }

    // Nothing is mounted without a click, except a drive trusted on the Places page when
    // "Mount trusted drives" is on; the daemon's card in the Island offers the click
    function noticed(drive) {
        const disk = drive?.disk ?? "";
        const first = usbSeen === undefined;
        if (disk === usbSeen)
            return;
        if (!first && drive && locked) {
            heldBack = true;
            return;
        }
        usbSeen = disk;
        if (first || !drive)
            return;
        if (drive.mount === "" && daemon.settings.usbMount === true && Drive.trusted(daemon.settings.usbTrusted, drive))
            return mountUsb(ok => ok && plugged(usb));
        plugged(drive);
    }

    // The drive's file system mounted (read-only unless trusted), then lsblk read again for
    // where; done(mounted). With which, only that drive: a click on an old card or notification mounts
    // nothing once another stick took its place.
    function mountUsb(done, which) {
        const drive = usb;
        if (!drive || which && (which.dev !== drive.dev || which.uuid !== drive.uuid))
            return done(false);
        run(Drive.mount(drive, Drive.trusted(daemon.settings.usbTrusted, drive)), code => {
            if (code !== 0) {
                failed(I18n.trFor("shelf", "%1 could not be mounted").arg(drive.name));
                return done(false);
            }
            reread(now => done((now?.mount ?? "") !== ""));
        });
    }

    // The drive as lsblk shows it now (just mounted, just formatted): done(drive)
    function reread(done) {
        run(Drive.lsblk, (code, out) => {
            if (code === 0)
                usb = Drive.usb(out);
            done(usb);
        });
    }

    // udev says when a drive comes or goes, so its tile shows without the panel being opened
    // again. Only with the real programs: a test's runner answers no udevadm.
    function watch() {
        if (runner !== null || watcher !== null || daemon.mock)
            return;
        const began = Date.now();
        watcher = daemon.tools.spawn(Drive.watch, {
            "stdout": line => {
                if (Drive.plugged(line))
                    replug.restart();
            },
            "stderr": () => {},
            "exit": () => {
                watcher = null;
                // Watched a while then stopped: again later; failed at once (no udevadm): never
                if (Date.now() - began > 10000)
                    rewatch.start();
            }
        });
    }

    // A drive's partitions come one after another: read once they settled
    Timer {
        id: replug
        interval: 800
        onTriggered: places.glance(true)
    }
    Timer {
        id: rewatch
        interval: 10000
        onTriggered: places.watch()
    }
    // The drives there before Shelf: known, so none is announced as plugged
    Component.onCompleted: Qt.callLater(() => {
        if (runner !== null || daemon.mock)
            return;
        run(Drive.lsblk, (code, out) => {
            if (usbSeen !== undefined)
                return;
            usb = code === 0 ? Drive.usb(out) : null;
            usbSeen = usb?.disk ?? "";
        });
        watch();
    })
    Component.onDestruction: watcher?.kill()

    // --- a drive, a session ---------------------------------------------------------------------

    // The file system is unmounted, then the drive powered off; a file still open there keeps it
    function eject() {
        const drive = usb;
        if (!drive)
            return;
        const steps = Drive.eject(drive);
        const off = () => {
            // Another drive plugged during the flush stays
            if (usb?.disk === drive.disk) {
                if (at === "usb")
                    close();
                usb = null;
            }
            run(steps[steps.length - 1], () => said(I18n.trFor("shelf", "%1 can be unplugged").arg(drive.name)));
        };
        if (steps.length === 1)
            return off();
        run(steps[0], code => code !== 0 ? failed(I18n.trFor("shelf", "%1 is in use and could not be ejected").arg(drive.name)) : off());
    }

    // Reconnect: the drive is asked again first (rclone logs in again by itself when it can),
    // rcd letting go of the session it held; only a session still refused is mended in a
    // terminal. The next glance asks again after.
    function reconnect() {
        const ask = () => room(true, () => proton === "expired" && mend());
        rcd ? rcd.clear(ask) : ask();
    }
}
