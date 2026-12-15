import QtQuick
import QtCore
import "../core/Store.js" as Store
import "../core/Actions.js" as Actions
import "../core/Detect.js" as Detect
import "../core/Drag.js" as Outgoing
import "../core/Peek.js" as Peek

// Items dropped on the shelf. A file or folder is referenced where it is; only what has no stable
// file (text or picture data, a source under /tmp or /run, a browser temp file) is copied into
// ~/.cache/dms-shelf/ (folder 0700, files 0600). Lives in the daemon, since the face is rebuilt on
// every open. The state file gets metadata only, and a secret text never becomes an item. One
// single-shot Timer aims at the nearest deadline, so nothing ticks while no item can expire.
// Every file operation goes through run(): a Quickshell Process by default, a fake in the tests.
QtObject {
    id: store

    property var pluginService: null    // PluginService, injected; nothing is loaded or saved without it
    property string pluginId: "shelf"
    // runner(argv, input, done(code, stdout)): input is written to the program's stdin, or null
    property var runner: null
    property string home: Store.pathOf(StandardPaths.writableLocation(StandardPaths.HomeLocation))
    property string cacheRoot: Store.pathOf(StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)) + "/dms-shelf"
    // The system empties it at logout and reboot: a marker there tells a new session from a reload
    property string runtimeDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.RuntimeLocation))
    property string cacheScript: Store.pathOf(Qt.resolvedUrl("../scripts/cache.sh"))

    // Settings
    property real lifetime: 24          // hours
    property bool emptyAfterDrop: false
    property bool keepAcrossReboots: false
    // Whether a dropped text goes to the held secrets instead (the daemon applies the Secrets settings)
    property var isSecret: text => Detect.secret(text) !== null

    // Rows: id, kind, name, path (the original, or the cached copy), size, added, pinned, hue, cloud
    // (the account a copy of it went up to, "" for none), origin (the file a copy was taken from,
    // "" for none), missing,
    // plus the face's row shape (look()), so the face shows these rows as they are
    readonly property ListModel items: ListModel {}
    readonly property bool armed: reaper.running
    readonly property bool loaded: _loaded

    // A text that Detect.secret matches: for the daemon to hand to Secrets. Nothing of it is kept here
    signal secret(string text)
    // A drop could not be added (vanished, unreadable, cache not writable); the daemon words it.
    // id is the one add*() gave out, so whatever waits for that row stops waiting
    signal failed(string id)

    property bool _loaded: false
    property bool _loading: false
    property int _seq: 0
    // Cache files being written: the orphan sweep must not take them
    property var _pending: []
    // Paths addFile is still checking (stat) or copying: path -> the id their row will have
    property var _probing: ({})

    property Timer reaper: Timer {
        onTriggered: store.expire()
    }

    onPluginServiceChanged: load()
    Component.onCompleted: load()
    onLifetimeChanged: aim()

    // A dropped file or folder (file:// URL or path). Returns the id the row will have, or "".
    // A path already on the shelf (as a row's file or the source of its copy), or still being
    // checked or copied, gives the id of that row: never a second one.
    // after: the id of the row it goes right under (Ctrl+D's copy), else it goes on top
    // own: the shelf takes a copy of its own whatever the file (a download of the places, which
    // the shelf must not delete with its row)
    function addFile(url, after, own) {
        const src = Store.pathOf(url);
        if (!src)
            return "";
        const known = idOfPath(src) || _probing[src];
        if (known)
            return known;
        const id = newId();
        _probing = Object.assign({}, _probing, { [src]: id });
        probe(src, (size, dir) => {
            const name = src.slice(src.lastIndexOf("/") + 1) || src;
            const kind = dir ? "folder" : Actions.kindOf(name);
            // shortcut: a folder is always referenced, even under /tmp; copy it once a real case asks
            const copy = size >= 0 && !dir && (own || Store.needsCopy(src, home, cacheRoot));
            // A copy keeps its source checked until it lands (copyIn), so a keep meanwhile adds nothing
            if (!copy)
                settled(src);
            if (size < 0)
                failed(id);
            else if (!copy)
                append(id, kind, name, src, size, after);
            else
                copyIn(id, name, kind, dest => ["install", "-m", "600", "-T", "--", src, dest], null, src);
        });
        return id;
    }

    // Text dropped from an app or pasted. A secret is refused: no file, no row, no state entry
    function addText(text) {
        const t = String(text ?? "");
        if (t.trim() === "")
            return "";
        if (isSecret(t)) {
            secret(t);
            return "";
        }
        const id = newId();
        const kind = Detect.kind(t);
        // A note keeps its extension, so the editor and any app it is dragged to read it as Markdown.
        // cache.sh, not FileView: the file must be 0600 and never replace one, which FileView cannot promise
        copyIn(id, "text-" + Store.stamp(Date.now()) + (kind === "markdown" ? ".md" : ".txt"), kind, (dest, file) => ["sh", cacheScript, cacheRoot, file], t);
        return id;
    }

    // A dropped text's or link's own words, read back from its cache file: done(text), or done(null)
    // for a file row or a file gone. Never kept: the state file holds no content.
    function textOf(id, done) {
        const i = indexOf(id);
        if (i < 0 || Actions.files.includes(items.get(i).kind))
            return done(null);
        // One read through the runner the tests fake, not a FileView: nothing is kept or watched
        run(["cat", "--", items.get(i).path], null, (code, out) => done(code === 0 ? String(out) : null));
    }

    // Picture (or other) data as base64, as clipboard.getEntry gives it; named: its file's name
    // instead of one made from the type
    function addData(base64, mime, named) {
        if (!base64)
            return "";
        const id = newId();
        const name = named ?? (String(mime).startsWith("image/") ? "image-" : "data-") + Store.stamp(Date.now()) + "." + Store.extOf(mime);
        copyIn(id, name, Actions.kindOf(name), (dest, file) => ["sh", cacheScript, cacheRoot, file, "base64"], base64);
        return id;
    }

    // A file a program writes itself (argvFor(dest)), such as a pasted picture streamed from
    // wl-paste: its bytes never cross QML. id: one from newId(), for a caller that must know
    // the row before a save that may fail at once. Returns the id the row will have
    function addFrom(name, argvFor, id) {
        id = id ?? newId();
        copyIn(id, name, Actions.kindOf(name), argvFor, null);
        return id;
    }

    function remove(id) {
        const held = take(id);
        if (held)
            drop(held.row);
    }

    // Removal in two steps, so the daemon can hold one for undo: take() lifts the row out and keeps
    // its files, { at, row } or null; put() sets it back at its place; drop() erases its files.
    // A row taken and never put back nor dropped (a crash meanwhile) leaves an orphan the next load sweeps
    function take(id) {
        const i = indexOf(id);
        if (i < 0)
            return null;
        const row = Object.assign({}, items.get(i));
        items.remove(i);
        save();
        aim();
        return { "at": i, row };
    }

    function put(at, row) {
        if (indexOf(row.id) >= 0)
            return;
        items.insert(Math.min(at, items.count), row);
        save();
        aim();
    }

    function drop(row) {
        // An original is never deleted; erase() would refuse it anyway. Nor a download of the
        // drive (cache/drive/): it may hold edits not sent back (core/Store.js orphans)
        if (row.path.startsWith(cacheRoot + "/") && !row.path.startsWith(cacheRoot + "/drive/"))
            erase(row.path);
        // The PDF pages its preview drew (ui/FilePreview.qml)
        erase(Peek.pagesDir(cacheRoot, row.id));
    }

    // A copy went up to remote (the last one wins).
    // shortcut: never cleared when the file changes on disk or is renamed; a later send updates it
    function setCloud(id, remote) {
        const i = indexOf(id);
        if (i < 0 || items.get(i).cloud === remote)
            return;
        items.setProperty(i, "cloud", remote);
        save();
    }

    function pin(id, on) {
        const i = indexOf(id);
        if (i < 0)
            return;
        items.setProperty(i, "pinned", on === true);
        // shortcut: unpinning restarts the lifetime from now, so an old item does not vanish at once
        if (on !== true)
            items.setProperty(i, "added", Date.now());
        save();
        aim();
    }

    // The daemon calls it after a drag out landed in another app
    function droppedOut(id) {
        const i = indexOf(id);
        if (emptyAfterDrop && i >= 0 && !items.get(i).pinned)
            remove(id);
    }

    // The user renamed the item's file (F2): the row follows its new path. Moves nothing itself
    function moved(id, newPath) {
        const i = indexOf(id);
        const path = String(newPath ?? "").startsWith("/") ? Store.pathOf(newPath) : "";
        if (i < 0 || path === "")
            return false;
        const it = items.get(i);
        const name = path.slice(path.lastIndexOf("/") + 1) || path;
        const kind = it.kind === "folder" ? "folder" : Actions.kindOf(name);
        // A picture's own colour stays while it stays a picture; a new kind takes its kind's accent (accentOf)
        const hue = kind === it.kind ? it.hue : "";
        items.set(i, Object.assign({ path, name, kind, hue }, look(kind, name, path, it.size)));
        save();
        return true;
    }

    // On open, one stat for all the items: a vanished source greys its row. No polling
    function refresh() {
        const ids = [], paths = [];
        for (let i = 0; i < items.count; i++) {
            ids.push(items.get(i).id);
            paths.push(items.get(i).path);
        }
        if (ids.length === 0)
            return;
        // One line per path, in order: its size, or "-" when it is gone; no line leaves a row as it was
        run(["sh", "-c", 'for p; do stat -L -c %s -- "$p" 2>/dev/null || echo -; done', "sh"].concat(paths), null, (code, out) => {
            out.split("\n").slice(0, ids.length).forEach((line, n) => {
                const at = indexOf(ids[n]);
                if (at < 0 || line === "")
                    return;
                const size = line === "-" ? -1 : parseInt(line) || 0;
                items.setProperty(at, "missing", size < 0);
                if (size >= 0 && size !== items.get(at).size) {
                    const it = items.get(at);
                    items.set(at, Object.assign({ size }, look(it.kind, it.name, it.path, size)));
                }
            });
        });
    }

    function expire() {
        const now = Date.now();
        const ms = lifetime * 3600000;
        for (let i = items.count - 1; i >= 0; i--)
            if (Store.deadline(items.get(i), ms) <= now)
                remove(items.get(i).id);
        aim();
    }

    function aim() {
        const ms = lifetime * 3600000;
        let next = Infinity;
        for (let i = 0; i < items.count; i++)
            next = Math.min(next, Store.deadline(items.get(i), ms));
        reaper.stop();
        if (next < Infinity) {
            // A Timer's interval is a 32-bit int: a far deadline is aimed at again when it fires
            reaper.interval = Math.min(2147483647, Math.max(1, next - Date.now()));
            reaper.start();
        }
    }

    // Saved items come back, minus the unpinned ones after a session end (unless kept across
    // reboots) and the expired ones; then the cache drops every file no item uses
    function load() {
        if (_loaded || _loading || !pluginService)
            return;
        _loading = true;
        const saved = pluginService.loadPluginState(pluginId, "items", []);
        run(["mkdir", "-m", "700", "--", runtimeDir + "/dms-shelf"], null, code => {
            for (const it of Store.keep(saved, Date.now(), lifetime * 3600000, code === 0, keepAcrossReboots))
                if (indexOf(it.id) < 0)
                    items.append(row(it.id, String(it.kind ?? "file"), String(it.name ?? ""), it.path, Number(it.size) || 0, it.added, it.pinned === true, String(it.hue ?? ""), String(it.cloud ?? ""), String(it.origin ?? "")));
            _loading = false;
            _loaded = true;
            save();
            aim();
            refresh();
            sweep();
        });
    }

    function sweep() {
        // shortcut: runs at load only, before any job can start; a sweep at another time would
        // need the running jobs' folders in used
        run(["find", cacheRoot, "-mindepth", "1", "-maxdepth", "2", "-printf", "%P\n"], null, (code, out) => {
            if (code !== 0)
                return;
            const used = _pending.slice();
            for (let i = 0; i < items.count; i++)
                used.push(items.get(i).path);
            for (const name of Store.orphans(String(out).split("\n"), used, cacheRoot))
                erase(cacheRoot + "/" + name);
            // A place's previews left by a quit with a place open (Peek.pagesDir)
            erase(Peek.pagesDir(cacheRoot, "place"));
        });
    }

    // Metadata only: never the text or the picture
    function save() {
        if (!_loaded || !pluginService)
            return;
        const list = [];
        for (let i = 0; i < items.count; i++) {
            const it = items.get(i);
            list.push({ id: it.id, kind: it.kind, name: it.name, path: it.path, size: it.size, added: it.added, pinned: it.pinned, hue: it.hue, cloud: it.cloud, origin: it.origin });
        }
        pluginService.savePluginState(pluginId, "items", list);
    }

    // Every delete goes through Store.remove, which refuses whatever does not resolve inside the cache
    function erase(path, done) {
        Store.remove(path, cacheRoot, run, ok => done && done(ok));
    }

    // origin: the file copied, which addFile keeps in _probing until the copy ends
    function copyIn(id, name, kind, argvFor, input, origin) {
        const file = Store.fileName(id, name);
        const dest = cacheRoot + "/" + file;
        _pending = _pending.concat([dest]);
        const end = size => {
            _pending = _pending.filter(p => p !== dest);
            if (origin)
                settled(origin);
            if (size >= 0)
                return append(id, kind, name, dest, size, "", origin);
            erase(dest);
            failed(id);
        };
        run(["install", "-d", "-m", "700", "--", cacheRoot], null, made => {
            if (made !== 0)
                return end(-1);
            run(argvFor(dest, file), input, wrote => wrote !== 0 ? end(-1) : probe(dest, end));
        });
    }

    // Newest first, as the face lists them; the state keeps that order
    function append(id, kind, name, path, size, after, origin) {
        items.insert(after ? indexOf(after) + 1 : 0, row(id, kind, name, path, size, Date.now(), false, "", "", origin));
        save();
        aim();
    }

    // A whole row: the item's fields, then every role the face reads, so no role changes type later
    function row(id, kind, name, path, size, added, pinned, hue, cloud, origin) {
        return Object.assign({ id, kind, name, path, size, added, pinned, hue, "cloud": cloud ?? "", "origin": origin ?? "", "missing": false, "plain": "", "tint": "", "ttl": 0, "left": 0, "op": "", "progress": 0, "next": "", "nextOk": true, "done": "", "ok": true, "why": "", "revealed": false }, look(kind, name, path, size));
    }

    // What the face shows of an item: its name, its format and size, its file:// URL (as core/Drag.js builds the
    // drag's), and the file itself as the picture of an image
    function look(kind, name, path, size) {
        const url = Outgoing.uri(path);
        return { "title": name, "sub": Actions.fileLine(kind, name, size), url, "src": kind === "image" ? url : "" };
    }

    // done(size, isFolder); size -1 when the path does not exist
    function probe(path, done) {
        run(["stat", "-L", "-c", "%s %F", "--", path], null, (code, out) => code !== 0 ? done(-1, false) : done(parseInt(out) || 0, / directory\s*$/.test(out)));
    }

    // addFile is done with that path: its row is there, or never will be
    function settled(src) {
        const rest = Object.assign({}, _probing);
        delete rest[src];
        _probing = rest;
    }

    function newId() {
        return "i" + Date.now().toString(36) + (_seq++).toString(36);
    }

    // The row of a file already on the shelf, or "": a file is never on it twice. A copy Shelf
    // took (of a file under /tmp, of the drive's) matches its source too, which the state keeps.
    // shortcut: a new file put later at a copied source's path reads as on the shelf; compare sizes if one asks
    function idOfPath(url) {
        const src = Store.pathOf(url);
        for (let i = 0; src && i < items.count; i++)
            if (items.get(i).path === src || items.get(i).origin === src)
                return items.get(i).id;
        return "";
    }

    function indexOf(id) {
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return i;
        return -1;
    }

    // A Process per call, built here so the offscreen tests (no Quickshell.Io) never load it. Quickshell
    // emits neither started nor exited for a missing program: running going false first means -1.
    function run(argv, input, done) {
        if (runner)
            return runner(argv, input, done);
        const p = Qt.createQmlObject("import Quickshell.Io\nProcess { stdout: StdioCollector {} }", store);
        let code = null, out = null, started = false, ended = false;
        const end = () => {
            if (ended || code === null || out === null)
                return;
            ended = true;
            p.destroy();
            done(code, out);
        };
        p.started.connect(() => {
            started = true;
            if (input !== null) {
                p.write(input);
                p.stdinEnabled = false;
            }
        });
        p.exited.connect(c => {
            code = c;
            end();
        });
        p.stdout.streamFinished.connect(() => {
            out = p.stdout.text;
            end();
        });
        p.runningChanged.connect(() => {
            if (!p.running && !started) {
                code = -1;
                out = "";
                end();
            }
        });
        p.stdinEnabled = input !== null;
        p.command = argv;
        p.running = true;
    }
}
