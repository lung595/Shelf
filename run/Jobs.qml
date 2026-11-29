import QtQuick
import QtCore
import qs.Common
import "../core/Catalogue.js" as Catalogue
import "../core/Jobs.js" as Rules
import "../core/Parse.js" as Parse

// Runs the Catalogue's choices: a fresh 0700 folder per job under ~/.cache/dms-shelf/jobs/,
// the duration probe when the choice asks for it, the tool itself with its progress read by
// the named parser, then { ok, out, error }. Lives in the daemon, not the face, because the
// face is destroyed each time the Island closes and a job must outlive it. Every process
// starts through tools.spawn, so tests drive this file with a fake runner.
QtObject {
    id: root

    required property var tools                  // run/Tools.qml
    property string cache: decodeURIComponent(StandardPaths.writableLocation(StandardPaths.GenericCacheLocation).toString().replace(/^file:\/\//, "")) + "/dms-shelf"
    readonly property string script: decodeURIComponent(Qt.resolvedUrl("../scripts/hash.py").toString().replace(/^file:\/\//, ""))
    // Rows: id, kind, label, progress (0..1, -1 while unknown), done, ok, out (result path, "" for
    // none), error (one sentence), text (a tool's printed result: hash, OCR, mount line), verdict
    // ("identical" | "different" | "" when the clipboard held no hash to compare)
    readonly property ListModel items: ListModel {}
    // "<kind>/<action>" -> the id of the last choice started: what a quick drop applies
    property var last: ({})
    property int made: 0

    signal finished(string id, bool ok, string out, string error)

    // Running jobs by id, with what must not reach a row: the clipboard text a checksum compares with
    property var live: ({})

    // opts: kind and action (for the row and the remembered choice), label, against (the clipboard's
    // text, compared when the job is a checksum), and whatever the choice's argv reads (width, with).
    function start(choice, input, opts) {
        const o = Object.assign({ "script": script }, opts || {});
        const id = Date.now().toString(36) + "-" + made++;
        items.append({ id, "kind": o.kind ?? "", "label": o.label ?? choice.label, "progress": choice.parser ? 0 : -1, "done": false, "ok": false, "out": "", "error": "", "text": "", "verdict": "" });
        if (o.action)
            last = Object.assign({}, last, { [(o.kind ?? "") + "/" + o.action]: choice.id });
        const job = { id, choice, input, "opts": o, "dir": cache + "/jobs/" + id, "state": { "duration": null, "total": 0, "hashes": {} }, "stdout": "", "proc": null, "cancelled": false, "ended": false };
        live[id] = job;
        if (choice.tool && !tools.has(choice.tool)) {
            end(job, false, I18n.trFor("shelf", "%1 is not installed.").arg(choice.tool));
            return id;
        }
        // The unique id makes the last folder new; -m applies to each folder created here
        run(job, ["mkdir", "-p", "-m", "700", cache, cache + "/jobs", job.dir], code => code !== 0 ? end(job, false, I18n.trFor("shelf", "The output folder could not be made.")) : choice.probe ? probe(job) : main(job));
        return id;
    }

    function lastChoice(kind, action) {
        return last[kind + "/" + action] ?? "";
    }

    // What to persist (choice ids only) and how to load it back
    function remembered() {
        return Object.assign({}, last);
    }
    function restore(map) {
        last = Object.assign({}, map || {});
    }

    function cancel(id) {
        const job = live[id];
        if (!job || job.ended)
            return false;
        job.cancelled = true;
        if (job.proc)
            job.proc.kill();
        return true;
    }

    // A finished row leaves the list; its result folder stays with the shelf item it became
    function forget(id) {
        const i = indexOf(id);
        if (i >= 0 && items.get(i).done)
            items.remove(i);
    }

    function indexOf(id) {
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return i;
        return -1;
    }

    // Runs one step of a job. Cancelling ends the job when the step exits, whatever its code
    function run(job, argv, exit, line) {
        const on = line || {};
        job.proc = tools.spawn(argv, {
            "chunks": !!on.chunks,
            "stdout": text => on.stdout && on.stdout(text),
            "stderr": text => on.stderr && on.stderr(text),
            "exit": code => {
                job.proc = null;
                job.cancelled ? end(job, false, I18n.trFor("shelf", "Cancelled.")) : exit(code);
            }
        });
    }

    // A failed probe only costs the percent: the bar stays indeterminate
    function probe(job) {
        let text = "";
        run(job, Catalogue.probe(job.input), () => {
            job.state.duration = Parse.ffprobeDuration(text);
            if (job.state.duration === null)
                set(job, "progress", -1);
            main(job);
        }, { "stdout": t => text += t });
    }

    function main(job) {
        const c = job.choice;
        const stream = Rules.progressOn(c.parser);
        const out = c.out(job.input, job.dir, job.opts);
        const read = (from, text) => {
            if (from === stream && c.parser) {
                const pct = Rules.step(c.parser, text, job.state);
                if (pct !== null)
                    set(job, "progress", pct);
            }
            // shortcut: a printed result is cut at 1 MiB, enough for a page of OCR or a listing
            if (from === "stdout" && out === "" && job.stdout.length < 1048576)
                job.stdout += text + "\n";
        };
        run(job, c.argv(job.input, job.dir, job.opts), code => {
            const next = code === 0 && c.next ? c.next(job.stdout) : null;
            if (next) {
                job.stdout = "";
                run(job, next, code => end(job, code === 0, code === 0 ? "" : failure(code)), { "stdout": t => job.stdout += t + "\n" });
            } else {
                // pdftoppm's out is a name prefix: its pages are the folder
                end(job, code === 0, code === 0 ? "" : failure(code), c.tool === "pdftoppm" ? job.dir : out);
            }
        }, {
            "chunks": c.parser === "7z",
            "stdout": t => read("stdout", t),
            "stderr": t => read("stderr", t)
        });
    }

    function failure(code) {
        return code === 127 || code === -1 ? I18n.trFor("shelf", "The tool could not be started.") : I18n.trFor("shelf", "The action stopped with an error.");
    }

    function set(job, role, value) {
        const i = indexOf(job.id);
        if (i >= 0)
            items.setProperty(i, role, value);
    }

    function end(job, ok, error, out) {
        if (job.ended)
            return;
        job.ended = true;
        delete live[job.id];
        let text = ok ? job.stdout.trim() : "";
        let verdict = "";
        if (ok && job.choice.parser === "hash") {
            const seen = Rules.compare(job.opts.against, job.state.hashes);
            text = job.state.hashes[seen ? seen.algo : job.choice.id] ?? "";
            verdict = seen ? seen.verdict : "";
        }
        const result = ok ? out ?? "" : "";
        const i = indexOf(job.id);
        if (i >= 0)
            items.set(i, { "progress": ok ? 1 : items.get(i).progress, "done": true, ok, "out": result, "error": error, text, verdict });
        // A failed, cancelled or file-less job leaves nothing worth keeping
        if (!ok || result === "")
            remove(job.dir);
        finished(job.id, ok, result, error);
    }

    // The one delete: both paths resolved first, then only what lies strictly inside the cache
    function remove(path) {
        let lines = "";
        tools.spawn(["realpath", "-e", "--", cache, path], {
            "stdout": t => lines += t + "\n",
            "exit": code => {
                const [base, real] = lines.split("\n");
                if (code === 0 && Rules.inCache(real ?? "", base ?? ""))
                    tools.spawn(["rm", "-rf", "--", real], {});
            }
        });
    }
}
