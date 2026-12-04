import QtQuick
import QtCore
import Quickshell.Io
import "../core/Arrivals.js" as Rules
import "../core/Store.js" as Store
import "../core/Watch.js" as Retry

// "New files": watches the folders where what the user makes lands (core/Arrivals.js, roots)
// with one gio monitor while enabled, and keeps the few files made there since as offers
// (`list`, newest first), which the face shows above the shelf (ui/Arrivals.qml). Nothing is
// polled: the watcher speaks, a single-shot timer looks at the files that wait (their type and
// size only, one find), another one lets old offers go. Memory only: a restart starts empty.
// Lives in the daemon. A dying watcher restarts like store/Watch.qml, then gives up.
QtObject {
    id: news

    property bool enabled: false
    // Every setting, typed (settings/Keys.js): the switch and which folders
    property var settings: ({})
    property string downloadsDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.DownloadLocation))
    property string picturesDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.PicturesLocation))
    property string videosDir: Store.pathOf(StandardPaths.writableLocation(StandardPaths.MoviesLocation))
    // [{ dir, deep }]: none while the switch is off
    readonly property var roots: enabled ? Rules.roots(settings, {
        "downloads": downloadsDir,
        "pictures": picturesDir,
        "videos": videosDir
    }) : []
    // run(argv, input, done(code, stdout)): the shelf store's
    property var run: null
    // Whether a path is on the shelf already: never offered
    property var known: path => false
    // The offers: [{ path, name, at, size }]
    property var list: []
    // Files just offered for the first time, the newest last: the Island's card says them
    signal landed(var paths)

    property var _state: Rules.fresh()
    // The folders watched now: the roots that exist and the deep ones' folders
    property var _dirs: []
    // Paths Shelf itself wrote (a result beside its original, a saved copy): never offered back
    property var _mine: ({})
    // Paths said once already (landed): a file written again is offered again, never said again
    property var _told: ({})
    property int _run: 0
    // The roots as last synced, and when the watcher was last stopped on purpose (ms): an exit
    // right after is that stop's, no death
    property string _key: ""
    property double _stopped: 0
    property int _fails: 0
    property double _startedAt: 0
    property bool _dead: false

    function mine(path) {
        // shortcut: forgotten whole past 200; a copy saved long ago is settled by then
        if (Object.keys(_mine).length > 200)
            _mine = {};
        _mine[path] = true;
    }
    function drop(path) {
        list = Rules.drop(list, path);
    }
    // The Island's card gave an offered file a new name: its offer follows, and is not said
    // again. known: the file is on the shelf, which has it under its new name; no offer then
    function renamed(from, to, size, known) {
        _told[to] = true;
        list = known ? Rules.drop(list, from) : Rules.renamed(list, from, to, Date.now(), size);
    }
    // The card is about to give its file that name (on), or could not (off): the watcher may
    // see it first, and must not say it as a new file
    function expect(path, on) {
        if (on)
            _told[path] = true;
        else
            delete _told[path];
    }
    // A file the card took back from the Trash: offered again, never said again
    function back(path, size) {
        _told[path] = true;
        list = Rules.add(list, [path], Date.now(), {
            [path]: size
        });
    }

    function _stop() {
        if (_watcher.running)
            _stopped = Date.now();
        _watcher.running = false;
    }
    function _sync() {
        _retry.stop();
        _settle.stop();
        _stop();
        _dirs = [];
        // Other folders: what is known of those still watched stays (a download under way), the
        // offers of a folder no longer watched go
        _state = Rules.keep(_state, roots);
        list = list.filter(e => Rules.within(e.path, roots));
        const mine = ++_run;
        if (roots.length === 0 || _dead || _fails > Retry.maxFails || !run) {
            list = [];
            return;
        }
        // shortcut: a root that does not exist yet is watched from the next start, or the next change of the settings
        run(Rules.listArgv(roots), null, (code, out) => {
            if (mine !== _run)
                return;
            _watch(Rules.dirsOf(out, roots));
            // Files kept waiting: looked at again
            if (Object.keys(_state.pending).length > 0)
                _settle.restart();
        });
    }
    function _watch(dirs) {
        _stop();
        _dirs = dirs;
        _watcher.running = dirs.length > 0;
    }
    function _look() {
        const paths = Rules.paths(_state, Date.now());
        const mine = _run;
        if (paths.length === 0)
            return;
        run(Rules.checkArgv(paths), null, (code, out) => {
            if (mine !== _run)
                return;
            const now = Date.now();
            // Only the paths find looked at: one that began to wait meanwhile waits for the next look
            const r = Rules.settle(_state, out, roots, now, paths);
            // A folder made under Pictures or Videos (a recorder's first run, the first screenshot)
            // joins the watch; the files written in it before that wait as any other
            if (r.dirs.length > 0) {
                _watch(_dirs.concat(r.dirs).slice(0, Rules.dirsMax));
                run(Rules.bornArgv(r.dirs), null, (code, out) => {
                    if (mine === _run && Rules.adopt(_state, out, r.dirs))
                        _settle.restart();
                });
            }
            const ready = r.ready.filter(p => !_mine[p] && !known(p));
            if (ready.length > 0 || r.flood.length > 0)
                list = Rules.add(Rules.unflood(list, r.flood, now), ready, now, r.sizes);
            const said = ready.filter(p => !_told[p]);
            // shortcut: forgotten whole past 200, as _mine is
            if (Object.keys(_told).length > 200)
                _told = {};
            said.forEach(p => _told[p] = true);
            if (said.length > 0)
                landed(said);
            if (r.more)
                _settle.restart();
        });
    }

    onEnabledChanged: _fails = 0
    // Any setting saved gives a new list: only other folders start the watch again
    onRootsChanged: {
        const key = JSON.stringify(roots);
        if (key !== _key) {
            _key = key;
            _sync();
        }
    }
    onListChanged: {
        const ms = Rules.wakeIn(list, Date.now());
        _expire.interval = ms;
        ms > 0 ? _expire.restart() : _expire.stop();
    }
    Component.onCompleted: {
        _key = JSON.stringify(roots);
        _sync();
    }
    Component.onDestruction: {
        _dead = true;
        _sync();
    }

    property Process _watcher: Process {
        command: Rules.watchArgv(news._dirs)
        stdout: SplitParser {
            onRead: line => {
                // A file offered, then deleted or renamed (a screenshot thrown away at once): no offer of nothing
                const left = Rules.left(line, news._dirs);
                if (left !== "" && news.list.some(e => e.path === left))
                    news.drop(left);
                if (Rules.step(news._state, line, news._dirs))
                    news._settle.restart();
            }
        }
        onStarted: news._startedAt = Date.now()
        onExited: {
            const again = Date.now() - news._stopped < 2000;
            news._stopped = 0;
            if (!news.enabled || news._dead || news._dirs.length === 0)
                return;
            // Stopped to watch other folders: it starts again with them, where Quickshell has not already
            if (again) {
                if (!news._watcher.running)
                    news._watcher.running = true;
                return;
            }
            news._fails = Retry.failsAfter(news._fails, Date.now() - news._startedAt);
            if (news._fails > Retry.maxFails)
                return;
            news._retry.interval = Retry.backoff(news._fails);
            news._retry.start();
        }
    }

    property Timer _retry: Timer {
        onTriggered: news._sync()
    }

    // Quiet for a moment: the files that wait are looked at, and again until their size holds
    property Timer _settle: Timer {
        interval: Rules.quietMs
        onTriggered: news._look()
    }

    // Single shot, aimed at the oldest offer's end
    property Timer _expire: Timer {
        onTriggered: news.list = Rules.alive(news.list, Date.now())
    }
}
