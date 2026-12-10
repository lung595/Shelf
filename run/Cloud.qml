import QtQuick
import qs.Common
import "../core/Cloud.js" as Cloud
import "../core/Jobs.js" as Rules

// Sends shelf files to the cloud through rclone. Lists the remotes, and which of them can make a
// public link, only when asked (the first open of the Cloud tile): the network is used on the
// user's gesture, never at load. Uploads with progress, cancels, retries; for "send and share" it
// fetches the link and hands it over through linked(), the daemon copies it: this file copies
// nothing. Lives in the daemon like run/Jobs.qml, and starts every process through tools.spawn,
// so tests drive it with a fake runner.
QtObject {
    id: root

    required property var tools                  // run/Tools.qml
    // The rclone rcd of the places (run/Rclone.qml) and the Proton remote it holds: a send there
    // runs as its job; any other remote, and Proton while rcd is not up, by plain rclone
    property var rcd: null
    property string proton: ""
    // The remotes, and remote -> true for each one that can make a public link
    property var remotes: []
    property var links: ({})
    property bool loading: false
    // True once remotes were found: load() then does nothing until setup() or load(true)
    property bool loaded: false
    // Why no remote can be offered (one sentence), "" when some can
    property string error: ""
    // "Send and share" before "send" for each remote: the Share by default setting
    property bool shareFirst: false
    // The Cloud tile's choices: { id, remote, share, label }, the label translated
    readonly property var choices: Cloud.choices(remotes, links, shareFirst).map(c => Object.assign(c, { "label": I18n.trFor("shelf", c.label).arg(c.remote) }))
    // Rows: id, remote, name (the file's name under Shelf/), share, progress (0..1), done, ok,
    // sent (the file is up, only its link may be missing), already (it was up before this send),
    // error (one sentence), why (rclone's own words for it, tokens cut out), folder (the source
    // is a folder, sent whole), made (that folder was not on the remote before: Ctrl+Z may purge
    // it). Never the link.
    readonly property ListModel items: ListModel {}
    property int made: 0

    // "Send and share" made a link: the daemon copies it (clipboard.copy) and says so
    signal linked(string id, string url)
    signal finished(string id, bool ok, string error)

    // id -> { src, dir, folder, made, proc, cancelled }, kept until forget() so a failed send can
    // be retried. folder and made are undefined until asked (test -d, then the remote); ready:
    // the folder is on the remote, made by mkdir when it was not
    property var tasks: ({})
    // "remote|dir|name" of the folders sends under way say they made: a second send to the same
    // path while one is under way made nothing, so its Ctrl+Z never purges what the first copied
    property var claimed: ({})

    // rclone listremotes reads the config only; rclone backend features may reach each remote
    function load(again) {
        if (loading || (loaded && !again))
            return false;
        loading = true;
        let out = "";
        tools.spawn(Cloud.listing(), {
            "stdout": line => out += line + "\n",
            "exit": code => {
                const names = code === 0 ? Cloud.remotes(out) : [];
                if (names.length === 0)
                    return ready([], {}, I18n.trFor("shelf", Cloud.failure("remote", code)));
                const found = {};
                let left = names.length;
                names.forEach(r => {
                    let json = "";
                    tools.spawn(Cloud.features(r), {
                        "stdout": line => json += line + "\n",
                        // A remote whose features cannot be read is still offered, for "send" only
                        "exit": c => {
                            if (c === 0 && Cloud.canLink(json))
                                found[r] = true;
                            if (--left === 0)
                                ready(names, found, "");
                        }
                    });
                });
            }
        });
        return true;
    }

    function ready(names, found, why) {
        remotes = names;
        links = found;
        error = why;
        loaded = names.length > 0;
        loading = false;
    }

    // "Set up in a terminal": the argv the daemon starts (never this runner); the next load() lists again
    function setup(terminal) {
        loaded = false;
        return Cloud.setup(terminal);
    }

    // choice: one of choices; name: the file's name under Shelf/, the source's own name when empty;
    // dir: a folder of the remote instead of Shelf/ (store/Places.qml: "a/b", "" for the root);
    // folder: whether src is a folder, asked of the disk first when the caller cannot tell
    function send(src, choice, name, dir, folder) {
        const id = "cloud-" + Date.now().toString(36) + "-" + made++;
        items.append({ id, "remote": choice.remote, "name": Cloud.fileName(name || src), "share": choice.share === true, "progress": 0, "done": false, "ok": false, "sent": false, "already": false, "error": "", "why": "", "folder": folder === true, "made": false });
        tasks[id] = { src, dir, folder, "made": undefined, "proc": null, "cancelled": false };
        upload(id);
        return id;
    }

    function cancel(id) {
        const t = tasks[id];
        if (!t || !t.proc)
            return false;
        t.cancelled = true;
        t.proc.kill();
        return true;
    }

    // A failed or cancelled send starts again; one already up only asks for its link again
    function retry(id) {
        const i = indexOf(id);
        if (i < 0 || !items.get(i).done || items.get(i).ok)
            return false;
        items.get(i).sent ? share(id) : upload(id);
        return true;
    }

    function forget(id) {
        const i = indexOf(id);
        if (i >= 0 && items.get(i).done) {
            items.remove(i);
            delete tasks[id];
        }
    }

    function indexOf(id) {
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return i;
        return -1;
    }

    // Runs one rclone step of a send; cancelling ends the send when the step exits, whatever its
    // code. With an ask, the step is an rcd job (exit then gets its stats too), plain rclone
    // when rcd is not up or stops answering
    function step(id, argv, on, exit, ask) {
        const t = tasks[id];
        t.cancelled = false;
        set(id, { "done": false, "ok": false, "error": "", "why": "" });
        const ended = (code, stats, why) => {
            t.proc = null;
            t.cancelled ? end(id, false, I18n.trFor("shelf", "Cancelled.")) : exit(code, stats, why ?? "");
        };
        // rclone's last ERROR line is kept for the row's tooltip
        let why = "";
        const plain = () => tools.spawn(argv, Object.assign({}, on, {
            "stderr": line => {
                why = Cloud.reason(line) || why;
                on.stderr?.(line);
            },
            "exit": code => ended(code, null, why)
        }));
        t.proc = (ask && rcd ? rcd.job(ask, {
            "progress": f => set(id, { "progress": f }),
            "exit": (code, err, stats) => ended(code, stats, Cloud.reason(err, true)),
            "down": plain
        }) : null) ?? plain();
    }

    // One quick rclone call before a send (through rcd's argv when given, else plain), or a
    // test of the disk: done(code, stdout, why), unless cancelled meanwhile
    function before(id, argv, ask, done) {
        const t = tasks[id];
        const viaRcd = ask && rcd?.argv ? rcd.argv(ask) : null;
        let out = "", why = "";
        t.cancelled = false;
        set(id, { "done": false, "ok": false, "error": "", "why": "", "progress": 0 });
        t.proc = tools.spawn(viaRcd ?? argv, {
            "env": viaRcd ? rcd.login : Cloud.env,
            "stdout": line => out += line + "\n",
            "stderr": line => why += line + "\n",
            "exit": code => {
                t.proc = null;
                t.cancelled ? end(id, false, I18n.trFor("shelf", "Cancelled.")) : done(code, out, Cloud.reason(why, true));
            }
        });
    }

    // A send of unknown kind asks the disk first. A folder then asks the remote whether it is
    // there already (only one Shelf made may go on Ctrl+Z; one that cannot be told stays) and
    // makes it when not, since rclone makes no folder for an empty one
    function upload(id) {
        const t = tasks[id];
        const r = items.get(indexOf(id));
        const rc = r.remote !== "" && r.remote === proton;
        const next = values => {
            Object.assign(t, values);
            set(id, { "folder": t.folder === true, "made": t.made === true });
            upload(id);
        };
        if (t.folder === undefined)
            return before(id, ["test", "-d", t.src], null, code => next({ "folder": code === 0 }));
        if (t.folder && t.made === undefined)
            return before(id, Cloud.stat(r.remote, r.name, t.dir), rc ? Cloud.statAsk(r.remote, r.name, t.dir) : null, (code, out) => {
                const there = Cloud.found(code, out);
                const key = [r.remote, t.dir ?? "", r.name].join("|");
                const made = there === false && !claimed[key];
                if (made)
                    claimed[key] = id;
                next({ made, "ready": there === true });
            });
        if (t.folder && !t.ready)
            return before(id, Cloud.mkdir(r.remote, r.name, t.dir), rc ? Cloud.mkdirAsk(r.remote, r.name, t.dir) : null, (code, out, why) => code === 0 ? next({ "ready": true }) : end(id, false, I18n.trFor("shelf", Cloud.failure("upload", code)), why));
        const sharing = r.share;
        set(id, { "progress": 0 });
        step(id, Cloud.upload(t.src, r.remote, r.name, t.dir, t.folder), {
            "env": Cloud.env,
            // Only stats lines move the bar; rclone's other lines (file names, errors) are dropped
            "stderr": line => {
                const pct = Rules.step("rclone", line, {});
                if (pct !== null)
                    set(id, { "progress": pct });
            }
        }, (code, stats, why) => {
            // A folder has no "same file there": rclone's exit 9 and a job with no transfer are a file's
            const already = !t.folder && Cloud.already(code, stats);
            if (code !== 0 && !already)
                return end(id, false, I18n.trFor("shelf", Cloud.failure("upload", code)), why);
            set(id, { "sent": true, "progress": 1, already });
            sharing ? share(id) : end(id, true, "");
        }, rc ? Cloud.uploadAsk(t.src, r.remote, r.name, t.dir, t.folder) : null);
    }

    function share(id) {
        const r = items.get(indexOf(id));
        let out = "";
        step(id, Cloud.link(r.remote, r.name), { "stdout": line => out += line + "\n" }, code => {
            const url = code === 0 ? Cloud.linkOf(out) : "";
            if (url === "")
                return end(id, false, I18n.trFor("shelf", Cloud.failure("link", code)));
            linked(id, url);
            end(id, true, "");
        });
    }

    function set(id, values) {
        const i = indexOf(id);
        if (i >= 0)
            items.set(i, values);
    }

    // A folder this send made stays on the drive when the send fails or is cancelled (Ctrl+Z only
    // follows a send that worked): the tooltip says so; a retry copies into it
    function end(id, ok, error, why) {
        const t = tasks[id], r = items.get(indexOf(id));
        for (const key in claimed)
            if (claimed[key] === id)
                delete claimed[key];
        const left = !ok && t?.made === true && t.ready === true && r ? I18n.trFor("shelf", "The folder Shelf made stays on %1").arg(r.remote) : "";
        set(id, { "done": true, ok, error, "why": [why ?? "", left].filter(s => s !== "").join("\n") });
        finished(id, ok, error);
    }
}
