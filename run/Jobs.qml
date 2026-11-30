import QtQuick
import QtCore
import qs.Common
import "../core/Catalogue.js" as Catalogue
import "../core/Details.js" as Details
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
    // Job id -> what the pane's action card tells of it (core/Details.js): kept in memory until
    // forget(), never on disk. Never holds the clipboard text a checksum compared with.
    property var records: ({})

    signal finished(string id, bool ok, string out, string error)
    // A record learned more after its job ended (measure())
    signal noted(string id)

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
        const rec = { id, input, "label": o.title ?? "", "action": o.action ?? "", "choiceId": choice.id, "choice": choice.label, "kind": o.kind ?? "", "tool": choice.tool ?? "", "commands": [], "started": Date.now(), "ended": 0, "log": [], "ok": false, "error": "", "hash": "", "algo": "", "verdict": "", "count": -1, "mounted": "", "before": {}, "after": {}, "iso": null };
        records[id] = rec;
        const job = { id, choice, input, rec, "opts": o, "dir": cache + "/jobs/" + id, "state": { "duration": null, "total": 0, "hashes": {} }, "stdout": "", "tail": "", "proc": null, "cancelled": false, "ended": false };
        live[id] = job;
        // A recipe (Ready to share) names its other tools in choice.tools: each one must be there
        const missing = [choice.tool].concat(choice.tools ?? []).find(t => t && !tools.has(t));
        if (missing) {
            end(job, false, I18n.trFor("shelf", "%1 is not installed.").arg(missing));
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

    // A finished row leaves the list, and its record (the daemon keeps its own); its result folder
    // stays with the shelf item it became
    function forget(id) {
        const i = indexOf(id);
        if (i >= 0 && items.get(i).done) {
            items.remove(i);
            delete records[id];
        }
    }

    function indexOf(id) {
        for (let i = 0; i < items.count; i++)
            if (items.get(i).id === id)
                return i;
        return -1;
    }

    // Runs one step of a job. Cancelling ends the job when the step exits, whatever its code, or
    // before the next step starts; a job's own cancelNote says what that left behind.
    // Its last stderr lines go to the record, for the card's Details.
    function run(job, argv, exit, line) {
        const on = line || {};
        if (job.cancelled)
            return end(job, false, job.cancelNote ?? I18n.trFor("shelf", "Cancelled."));
        let over = false;
        const proc = tools.spawn(argv, {
            "chunks": !!on.chunks,
            "stdout": text => on.stdout && on.stdout(text),
            "stderr": text => {
                job.rec.log = Details.tail(job.rec.log, text);
                on.stderr && on.stderr(text);
            },
            "exit": code => {
                over = true;
                job.proc = null;
                job.cancelled ? end(job, false, job.cancelNote ?? I18n.trFor("shelf", "Cancelled.")) : exit(code);
            }
        });
        // A step that ended at once has already started the next: its proc is the one to cancel
        if (!over)
            job.proc = proc;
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
        // A job of several steps of its own (run/Flash.qml) drives them with run(), set() and end()
        if (c.flow)
            return c.flow(job);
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
            // A tool writing a file still sums up on stdout (7z's "Files: 12"): its end is kept
            else if (from === "stdout")
                job.tail = (job.tail + text + "\n").slice(-2048);
        };
        const argv = c.argv(job.input, job.dir, job.opts);
        job.rec.commands = [argv];
        run(job, argv, code => {
            const next = code === 0 && c.next ? c.next(job.stdout) : null;
            if (next)
                then(job, next, 0, job.stdout);
            else if (code === 0 && c.after)
                chain(job, c.after(job.input, out, job.opts), 0, out);
            else
                // pdftoppm's out is a name prefix: its pages are the folder
                end(job, code === 0, code === 0 ? "" : failure(job, code), c.tool === "pdftoppm" ? job.dir : out);
        }, {
            "chunks": c.parser === "7z",
            "stdout": t => read("stdout", t),
            "stderr": t => read("stderr", t)
        });
    }

    // A second step: steps[k], else the next one when it fails; when none works, undo() lets go of
    // what the first step made (a mount's loop device). first is the first step's stdout.
    function then(job, steps, k, first) {
        job.stdout = "";
        job.rec.commands = job.rec.commands.concat([steps[k]]);
        run(job, steps[k], code => {
            if (code === 0)
                return end(job, true, "");
            if (k + 1 < steps.length)
                return then(job, steps, k + 1, first);
            const undo = job.choice.undo ? job.choice.undo(first) : null;
            if (!undo)
                return end(job, false, failure(job, code));
            job.rec.commands = job.rec.commands.concat([undo]);
            run(job, undo, () => end(job, false, failure(job, code)));
        }, { "stdout": t => job.stdout += t + "\n" });
    }

    // The rest of a recipe: each step works on the job's own result, in turn, and the first that
    // fails ends the job; once all worked, the result is out
    function chain(job, steps, k, out) {
        if (k >= steps.length)
            return end(job, true, "", out);
        job.rec.commands = job.rec.commands.concat([steps[k]]);
        run(job, steps[k], code => code === 0 ? chain(job, steps, k + 1, out) : end(job, false, failure(job, code)));
    }

    // One plain sentence from the exit code and what the tool printed on stderr
    function failure(job, code) {
        return I18n.trFor("shelf", Details.plain(code, job.rec.log));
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
        // A flow's own compare (Verify) leaves its verdict on the job
        let verdict = job.verdict ?? "";
        const rec = job.rec;
        // The copied hash's length picks the algorithm; with none, the choice's hash is shown
        if (ok && job.choice.parser === "hash") {
            const seen = Rules.compare(job.opts.against, job.state.hashes);
            rec.algo = seen ? seen.algo : job.choice.id;
            text = rec.hash = job.state.hashes[rec.algo] ?? "";
            verdict = seen ? seen.verdict : "";
        }
        const result = ok ? out ?? "" : "";
        Object.assign(rec, { "ended": Date.now(), ok, error, verdict });
        if (ok && rec.action === "extract")
            rec.count = Details.extracted(job.tail);
        if (ok && rec.action === "list")
            rec.count = Parse.sevenZipList(text).length;
        if (ok && rec.action === "mount")
            rec.mounted = Details.mountPoint(text);
        const i = indexOf(job.id);
        if (i >= 0)
            items.set(i, { "progress": ok ? 1 : items.get(i).progress, "done": true, ok, "out": result, "error": error, text, verdict });
        // A failed, cancelled or file-less job leaves nothing worth keeping
        if (!ok || result === "")
            remove(job.dir);
        finished(job.id, ok, result, error);
    }

    // What the card shows before and after, read once the result has its place (output, "" for
    // none): the sizes, a picture's pixels and a video's or sound's length (ffprobe, headers only),
    // an ISO's label, date and whether it boots (file -b, and the volume descriptor's date: file
    // prints none). Never holds the job's end back; noted() tells when it is in.
    function measure(rec, input, output) {
        const read = (argv, done) => {
            let text = "";
            tools.spawn(argv, {
                "stdout": t => text += t + "\n",
                "exit": code => done(code === 0 ? text : "")
            });
        };
        if (rec.kind === "iso" && rec.action === "checksum")
            return read(["file", "-b", "--", input], kind => {
                if (!kind.startsWith("ISO 9660"))
                    return;
                read(["dd", "if=" + input, "bs=1", "skip=33581", "count=16", "status=none"], stamp => {
                    rec.iso = Details.iso(kind, stamp);
                    noted(rec.id);
                });
            });
        if (output === "")
            return;
        if (rec.kind !== "stack")
            rec.before = Object.assign({}, rec.before, { "name": input.slice(input.lastIndexOf("/") + 1) });
        rec.after = Object.assign({}, rec.after, { "name": output.slice(output.lastIndexOf("/") + 1) });
        // A stack's input is only its first row: its result has no one "before"
        const one = rec.kind !== "stack";
        read(["stat", "-L", "-c", "%s %F", "--"].concat(one ? [input, output] : [output]), text => {
            const sizes = Details.sizes(text);
            if (one)
                rec.before = Object.assign({}, rec.before, { "size": sizes[0] ?? -1 });
            rec.after = Object.assign({}, rec.after, { "size": sizes[one ? 1 : 0] ?? -1 });
            noted(rec.id);
            if (["image", "video", "audio"].includes(rec.kind) && tools.has("ffprobe"))
                read(Catalogue.measure(input), b => read(Catalogue.measure(output), a => {
                    const timed = rec.kind !== "image";
                    rec.before = Object.assign({}, rec.before, Details.probed(b, timed));
                    rec.after = Object.assign({}, rec.after, Details.probed(a, timed));
                    noted(rec.id);
                }));
        });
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
