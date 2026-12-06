import QtQuick
import qs.Common
import "../core/Files.js" as Rules
import "../core/Clip.js" as Clip
import "../core/Rename.js" as Batch

// What the Shelf tab's keys do to a file: open it with its default app, copy it as a file,
// rename it in its folder (F2, never over another file; several at once, numbered by
// core/Rename.js), and read the entries of a folder or
// an archive for the pane. Lives in the daemon: the face is rebuilt on every open, and a
// rename or a listing outlives it. Every program goes through run(): a Quickshell Process by
// default, a fake in the tests.
QtObject {
    id: files

    // DMSService, or a test's fake: sendRequest(method, params, callback)
    property var service: null
    // runner(argv, done(code, stdout), input); a missing program gives -1; input, when given,
    // is what the program reads on its stdin
    property var runner: null
    // scripts/clip.py, the owner of a copied file's selection
    readonly property string clipPy: decodeURIComponent(Qt.resolvedUrl("../scripts/clip.py").toString().replace(/^file:\/\//, ""))
    // path -> { stamp, total, entries } or { stamp, error }: replaced, never changed in place,
    // so the face's bindings see each new one. The last 16 paths only.
    property var listings: ({})
    // Paths whose listing is on its way: a second ask waits for the first
    property var asked: ({})

    // A sentence for a toast; never a file's content, at most its name
    signal failed(string reason)
    // A file Shelf is about to write in a folder of the user's (a copy, a result beside its
    // original): the watch of new files must not offer it back
    signal wrote(string path)

    function said(code) {
        return ({
                "empty": I18n.trFor("shelf", "The name cannot be empty"),
                "slash": I18n.trFor("shelf", "A name cannot contain a slash"),
                "nul": I18n.trFor("shelf", "A name cannot contain that character"),
                "reserved": I18n.trFor("shelf", "That name is reserved"),
                "long": I18n.trFor("shelf", "That name is too long"),
                "nofile": I18n.trFor("shelf", "This item has no file to rename"),
                "taken": I18n.trFor("shelf", "A file with that name already exists"),
                "failed": I18n.trFor("shelf", "The file could not be renamed"),
                "folder": I18n.trFor("shelf", "This folder cannot be read"),
                "archive": I18n.trFor("shelf", "This archive cannot be read")
            })[code] ?? "";
    }

    // A file:// URI (or a dropped link) in its default app: gio, or xdg-open where gio is missing.
    // Only a URI with a scheme: nothing that could read as an option reaches either program.
    function open(uri) {
        if (!/^[a-z][a-z0-9+.-]*:/i.test(uri))
            return;
        run(["gio", "open", uri], code => {
            if (code === -1)
                run(["xdg-open", uri], next => next !== 0 && failed(I18n.trFor("shelf", "No app could open this item")));
            else if (code !== 0)
                failed(I18n.trFor("shelf", "No app could open this item"));
        });
    }

    // The row menu's "Move to Trash…" or, Shift held, "Delete permanently…", after DMS's
    // confirmation: the command core/Files.js gives, only for a path it allows. done(ok)
    function discard(path, home, cache, forever, done) {
        const argv = Rules.discard(path, home, cache, forever);
        if (!argv)
            return done(false);
        run(argv, code => done(code === 0));
    }

    // Files on the clipboard, as a file manager's copy puts them and more: scripts/clip.py owns
    // the selection and serves each reader its own type (core/Clip.js, job()): the real file
    // URIs, the plain path for a terminal, one picture's bytes for an app that pastes pictures.
    // then() only once the selection is really taken. Without python3, or on a compositor
    // without the data-control protocol, the copy is the older one below.
    function copy(paths, then) {
        const job = Clip.job(paths);
        if (!job)
            return failed(I18n.trFor("shelf", "Could not copy the file"));
        run(Clip.copyArgv(clipPy), code => {
            if (code === 0)
                then();
            else if (code === 5)
                failed(I18n.trFor("shelf", "The file is gone"));
            else if (job.paths.length > 1)
                run(Rules.copyFiles(job.paths), other => other === 0 ? then() : failed(I18n.trFor("shelf", "Could not copy the files")));
            else if (service)
                service.sendRequest("clipboard.copyFile", {
                    "filePath": job.paths[0]
                }, r => r?.error ? failed(I18n.trFor("shelf", "Could not copy the file")) : then());
        }, JSON.stringify(job));
    }

    function copyFile(path, then) {
        copy([path], then);
    }

    // Several files at once (Ctrl+C on the ticked rows)
    function copyFiles(paths, then) {
        copy(paths, then);
    }

    // Ctrl+Z after a move to the Trash: each path back from the Trash. The home Trash's own
    // .trashinfo files first (gvfs's listing can go stale), then where gio lists it.
    // done(paths): the ones that came back
    function untrash(paths, home, done) {
        run(Rules.trashInfos(home), (_, infos) => {
            let listing = null;
            const back = [];
            const next = k => {
                if (k >= paths.length)
                    return done(back);
                const path = paths[k];
                const name = Rules.infoName(infos, path);
                if (name !== "")
                    return run(Rules.there(path), taken => {
                        if (taken === 0)
                            return next(k + 1);
                        const [move, forget] = Rules.unhome(home, name, path);
                        run(move, ok => {
                            if (ok !== 0)
                                return next(k + 1);
                            back.push(path);
                            run(forget, () => next(k + 1));
                        });
                    });
                const viaGio = () => {
                    const argv = Rules.untrash(Rules.trashed(listing, path));
                    if (!argv)
                        return next(k + 1);
                    run(argv, ok => {
                        if (ok === 0)
                            back.push(path);
                        next(k + 1);
                    });
                };
                if (listing !== null)
                    return viaGio();
                run(Rules.trashList, (code, out) => {
                    listing = code === 0 ? out : "";
                    viaGio();
                });
            };
            next(0);
        });
    }

    // Ctrl+D: a copy beside the original, "name (copy).ext", then "(copy 2)" and on, never over a
    // file. done(path): the copy, "" when it could not be made.
    // shortcut: a file made between test and cp is skipped by cp -n, which exits 0, as save() says
    function duplicate(src, folder, done, k) {
        const n = k || 1;
        const dir = src.slice(0, src.lastIndexOf("/"));
        const to = dir + "/" + Rules.copyName(src.slice(src.lastIndexOf("/") + 1), n, folder);
        run(Rules.there(to), there => {
            if (there === 0)
                return n < 50 ? duplicate(src, folder, done, n + 1) : done("");
            wrote(to);
            run(Rules.duplicate(src, to, folder), code => done(code === 0 ? to : ""));
        });
    }

    // F2: a new name in the same folder. mv -n never writes over a file, and says nothing when
    // it skips: only the file's identity (device and inode, the link itself for a symlink) at
    // both paths tells whether it moved. done({ ok, path, error }): error is a sentence for a
    // toast, "" when there was nothing to do.
    function rename(path, name, done) {
        const to = Rules.renameTarget(path, name);
        if (!to.ok)
            return done({
                "ok": false,
                "path": path,
                "error": to.error === "same" ? "" : said(to.error)
            });
        const identity = (at, then) => run(["stat", "-c", "%d:%i", "--", at], (code, out) => then(code === 0 ? String(out).trim() : ""));
        identity(path, before => {
            // Gone meanwhile: another file under the new name must not pass for this one
            if (before === "")
                return done({
                    "ok": false,
                    "path": path,
                    "error": said("nofile")
                });
            run(["mv", "-n", "-T", "--", path, to.path], () => identity(to.path, there => identity(path, left => {
                const moved = there === before && left === "";
                // Shelf's own move (F2 in a place): never offered back as a new file
                if (moved)
                    wrote(to.path);
                done({
                    "ok": moved,
                    "path": moved ? to.path : path,
                    "error": moved ? "" : there !== "" ? said("taken") : said("failed")
                });
            })));
        });
    }

    // A batch rename's moves (core/Rename.js) against the disk: one find says which new names
    // exist. done({ steps, clash }): the moves in the order that finds each name free, or the
    // name in the way.
    function batchCheck(moves, done) {
        if (moves.length === 0)
            return done(Batch.order([], []));
        run(Batch.probe(moves.map(m => m.to)), (code, out) => done(Batch.order(moves, Batch.found(out))));
    }

    // The moves one by one through rename(), which never writes over a file; none runs when a
    // name is in the way. each(move) as soon as its file moved. done({ clash, failed }): the
    // name in the way, or the moves that did not happen while the others did.
    function renameAll(moves, each, done) {
        batchCheck(moves, plan => {
            const failed = [];
            const next = k => {
                if (k >= plan.steps.length)
                    return done({
                        "clash": plan.clash,
                        "failed": failed
                    });
                const m = plan.steps[k];
                rename(m.from, m.to.slice(m.to.lastIndexOf("/") + 1), r => {
                    if (r.ok)
                        each(m);
                    else
                        failed.push(m);
                    next(k + 1);
                });
            };
            next(0);
        });
    }

    // A job's result next to its original ("Where results go"): its own name in dir, else
    // "name-2.ext" and on. mv -n never writes over a file; the paths tell whether it moved.
    // done(path): where it is now; src again when it could not move (it stays on the shelf)
    // Before it leaves the 0700 job folder, group and others get on it what they have on like,
    // the original (X: a folder result stays open to whoever may read it), the user read and
    // write: a private original never gets a copy others can read beside it. Its mode unread, it stays.
    function place(src, dir, like, done, k) {
        const may = (mode, shift) => ((mode >> shift) & 4 ? "rX" : "") + ((mode >> shift) & 2 ? "w" : "");
        if (!k)
            return run(["stat", "-L", "-c", "%a", "--", like], (code, out) => code !== 0 ? done(src) : run(["chmod", "u=rwX,g=" + may(parseInt(out, 8), 3) + ",o=" + may(parseInt(out, 8), 0), "--", src], set => set === 0 ? place(src, dir, like, done, 1) : done(src)));
        const to = dir + "/" + Rules.placeName(src.slice(src.lastIndexOf("/") + 1), k);
        wrote(to);
        run(["mv", "-n", "-T", "--", src, to], () => run(["test", "-e", src], left => {
            if (left !== 0)
                return done(to);
            run(["test", "-e", to], there => there === 0 && k < 50 ? place(src, dir, like, done, k + 1) : done(src));
        }));
    }

    // The row menu's "Save a copy…": src copied into dir under its own name, else "name-2.ext" and
    // on, never over a file. done(path): the copy, "" when it could not be made.
    // shortcut: a file made in dir between test and cp is skipped by cp -n, which still exits 0
    // here (coreutils 9.11), so it reads as saved; fine for a folder the user just picked.
    function save(src, dir, done, k) {
        const n = k || 1;
        const to = dir + "/" + Rules.placeName(src.slice(src.lastIndexOf("/") + 1), n);
        run(Rules.there(to), there => {
            if (there === 0)
                return n < 50 ? save(src, dir, done, n + 1) : done("");
            wrote(to);
            run(["cp", "-n", "-T", "--", src, to], code => done(code === 0 ? to : ""));
        });
    }

    // One level of a folder, or every entry of an archive, into listings[path]. Read again only
    // when the path's mtime changed.
    // shortcut: a folder's mtime moves when an entry comes or goes, not when one grows; its sizes
    // can be stale until then. Upgrade by keying on the newest entry's mtime if it shows.
    // anew: read whatever the mtime says (an entry renamed from here in the second it was read)
    function list(path, archive, anew) {
        if (!path.startsWith("/") || asked[path])
            return;
        asked[path] = true;
        run(["stat", "-L", "-c", "%Y", "--", path], (code, out) => {
            const stamp = code === 0 ? out.trim() : "";
            if (anew !== true && stamp !== "" && listings[path]?.stamp === stamp) {
                delete asked[path];
                return;
            }
            // -p with no password: an archive with hidden names fails instead of asking on stdin;
            // find -H: a shelved symlink to a folder lists the folder, not the link
            const argv = archive ? ["7z", "l", "-slt", "-ba", "-p", "--", path] : ["find", "-H", path, "-mindepth", "1", "-maxdepth", "1", "-printf", "%Y\\t%s\\t%f\\0"];
            run(argv, (status, stdout) => {
                delete asked[path];
                const entries = archive ? Rules.archiveEntries(stdout) : Rules.folderEntries(stdout);
                keep(path, Object.assign({
                    "stamp": stamp
                }, status === 0 || entries.length > 0 ? Rules.listing(entries, Rules.count(stdout, archive), !archive) : {
                    "error": said(archive ? "archive" : "folder"),
                    // stat found nothing there: the folder went, it is not merely closed to us
                    "gone": code !== 0
                }));
            });
        });
    }

    function keep(path, value) {
        const next = Object.assign({}, listings);
        delete next[path];
        next[path] = value;
        const paths = Object.keys(next);
        if (paths.length > 16)
            delete next[paths[0]];
        listings = next;
    }

    // Copied from store/ShelfStore.qml's run(): input is written to the program's stdin, when given
    function run(argv, done, input) {
        if (runner)
            return runner(argv, done, input);
        const p = Qt.createQmlObject("import Quickshell.Io\nProcess { stdout: StdioCollector {} }", files);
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
            if (input !== undefined) {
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
        p.stdinEnabled = input !== undefined;
        p.command = argv;
        p.running = true;
    }
}
