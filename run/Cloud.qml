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
    // error (one sentence). Never the link.
    readonly property ListModel items: ListModel {}
    property int made: 0

    // "Send and share" made a link: the daemon copies it (clipboard.copy) and says so
    signal linked(string id, string url)
    signal finished(string id, bool ok, string error)

    // id -> { src, proc, cancelled }, kept until forget() so a failed send can be retried
    property var tasks: ({})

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
    // dir: a folder of the remote instead of Shelf/ (store/Places.qml: "a/b", "" for the root)
    function send(src, choice, name, dir) {
        const id = "cloud-" + Date.now().toString(36) + "-" + made++;
        items.append({ id, "remote": choice.remote, "name": Cloud.fileName(name || src), "share": choice.share === true, "progress": 0, "done": false, "ok": false, "sent": false, "already": false, "error": "" });
        tasks[id] = { src, dir, "proc": null, "cancelled": false };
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
        set(id, { "done": false, "ok": false, "error": "" });
        const ended = (code, stats) => {
            t.proc = null;
            t.cancelled ? end(id, false, I18n.trFor("shelf", "Cancelled.")) : exit(code, stats);
        };
        const plain = () => tools.spawn(argv, Object.assign({}, on, { "exit": code => ended(code, null) }));
        t.proc = (ask && rcd ? rcd.job(ask, {
            "progress": f => set(id, { "progress": f }),
            "exit": (code, err, stats) => ended(code, stats),
            "down": plain
        }) : null) ?? plain();
    }

    function upload(id) {
        const r = items.get(indexOf(id));
        const sharing = r.share;
        set(id, { "progress": 0 });
        step(id, Cloud.upload(tasks[id].src, r.remote, r.name, tasks[id].dir), {
            "env": Cloud.env,
            // Only stats lines move the bar; rclone's other lines (file names, errors) are dropped
            "stderr": line => {
                const pct = Rules.step("rclone", line, {});
                if (pct !== null)
                    set(id, { "progress": pct });
            }
        }, (code, stats) => {
            const already = Cloud.already(code, stats);
            if (code !== 0 && !already)
                return end(id, false, I18n.trFor("shelf", Cloud.failure("upload", code)));
            set(id, { "sent": true, "progress": 1, already });
            sharing ? share(id) : end(id, true, "");
        }, r.remote !== "" && r.remote === proton ? Cloud.uploadAsk(tasks[id].src, r.remote, r.name, tasks[id].dir) : null);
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

    function end(id, ok, error) {
        set(id, { "done": true, ok, error });
        finished(id, ok, error);
    }
}
