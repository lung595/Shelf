import QtQuick
import qs.Common
import "../core/Flash.js" as Rules
import "../core/Parse.js" as Parse

// "Flash to USB": finds the drives an ISO may be written to, for the pane's picker, then runs the
// write and Verify as jobs of their own steps (run/Jobs.qml, choice.flow). What a drive is and
// which commands may touch it is core/Flash.js's, tested there; this file only runs them, through
// tools.spawn, so tests drive it with a fake runner. Right before writing, the drive is looked at
// again, twice: once before unmounting it, once after. Anything that changed stops the write
// before a byte is written. The one write outside ~/.cache/dms-shelf/ Shelf ever does.
QtObject {
    id: root

    required property var tools                  // run/Tools.qml
    required property var jobs                   // run/Jobs.qml
    readonly property string relay: decodeURIComponent(Qt.resolvedUrl("../scripts/flash.py").toString().replace(/^file:\/\//, ""))
    // The shelf row the picker is open for, "" when closed
    property string picking: ""
    property bool scanning: false
    // What the picker's last look found: { image: { path, size, disks }, drives, skipped, error },
    // error being why nothing can be offered; null before it answers
    property var found: null
    // Each look has a number: an answer to an older one is dropped
    property int asked: 0

    readonly property string nothing: I18n.trFor("shelf", "Nothing was written.")

    // The write, as Jobs runs it: opts.drive and opts.image are what the confirmation named
    readonly property var writer: ({
            "id": "flash",
            "label": "Flash to USB",
            "tool": "udisksctl",
            "parser": "dd",
            "flow": job => root.write(job)
        })
    readonly property var verifier: ({
            "id": "verify",
            "label": "Verify",
            "tool": "udisksctl",
            "parser": "dd",
            "flow": job => root.verify(job)
        })

    function open(id, path) {
        picking = id;
        found = null;
        refresh(path);
    }

    function close() {
        picking = "";
        found = null;
        scanning = false;
        asked++;
    }

    function refresh(path) {
        scanning = true;
        const ask = ++asked;
        scan(path, null, r => {
            if (ask !== asked)
                return;
            scanning = false;
            found = r;
        });
    }

    // The drives a flash or a verify uses now, but the given job's own
    function busy(except) {
        return Object.values(jobs.live).filter(j => j !== except && j.rec.flash).map(j => j.rec.flash.path);
    }

    // Where the image really is, its size, the filesystem it is on, then every drive:
    // done({ image, drives, skipped, error }), with nothing offered when anything is unclear
    function scan(path, job, done) {
        const fail = error => done({
                "image": null,
                "drives": [],
                "skipped": [],
                error
            });
        read(["realpath", "-e", "--", path], (code, out) => {
            const real = code === 0 ? Rules.imagePath(out) : "";
            if (real === "")
                return fail(I18n.trFor("shelf", "The image is no longer where it was."));
            read(["stat", "-L", "-c", "%s %F", "--", real], (code, out) => {
                const size = code === 0 ? Rules.imageSize(out) : -1;
                if (size < 0)
                    return fail(I18n.trFor("shelf", "This is not an image file Shelf can write."));
                // real is absolute: never taken for an option
                read(["findmnt", "-n", "-v", "-o", "SOURCE", "-T", real], (code, source) => {
                    read(Rules.lsblk, (code2, text) => {
                        const tree = code2 === 0 ? Rules.parse(text) : null;
                        if (!tree)
                            return fail(I18n.trFor("shelf", "The list of drives could not be read."));
                        const disks = code === 0 ? Rules.holders(tree, source) : null;
                        if (disks === null)
                            return fail(I18n.trFor("shelf", "Shelf could not tell which drive holds this image. Copy it to your home folder first."));
                        const image = {
                            "path": real,
                            size,
                            disks
                        };
                        done(Object.assign({
                            image,
                            "error": ""
                        }, Rules.eligible(tree, image, busy(job))));
                    });
                });
            });
        });
    }

    function read(argv, done) {
        let text = "";
        tools.spawn(argv, {
            "stdout": t => text += t + "\n",
            "exit": code => done(code, text)
        });
    }

    // The job's drive, looked at again: then(drive, drives) when it is still the one chosen, the
    // image still the same and, with free, nothing on it mounted; else the job ends saying why
    function look(job, free, then) {
        const o = job.opts;
        scan(o.image.path, job, r => {
            if (job.cancelled)
                return jobs.end(job, false, job.cancelNote);
            const now = r.drives.find(d => d.path === o.drive.path);
            if (r.error !== "")
                return jobs.end(job, false, r.error + " " + job.untouched);
            if (r.image.path !== o.image.path || r.image.size !== o.image.size)
                return jobs.end(job, false, I18n.trFor("shelf", "The image changed since you chose the drive.") + " " + job.untouched);
            if (!Rules.same(o.drive, now))
                return jobs.end(job, false, I18n.trFor("shelf", "The drive is not the one you chose any more: it was unplugged, swapped or changed.") + " " + job.untouched);
            if (free && now.parts.length > 0)
                return jobs.end(job, false, I18n.trFor("shelf", "The drive is still in use.") + " " + job.untouched);
            then(now, r.drives);
        });
    }

    // Each mounted partition let go of in turn (udisksctl: no password, the user's own mounts)
    function unmount(job, drive, drives, k, then) {
        if (k >= drive.parts.length)
            return then();
        const argv = Rules.unmount(drive.path, drive.parts[k], drives);
        if (!argv)
            return jobs.end(job, false, I18n.trFor("shelf", "Shelf refused to touch this drive.") + " " + nothing);
        job.rec.commands = job.rec.commands.concat([argv]);
        jobs.run(job, argv, code => code === 0 ? unmount(job, drive, drives, k + 1, then) : jobs.end(job, false, I18n.trFor("shelf", "The drive could not be unmounted: close what uses it, then try again.") + " " + nothing));
    }

    // What the card tells of the drive while it works and after
    function facts(job) {
        const d = job.opts.drive;
        job.rec.tool = "dd";
        job.rec.flash = {
            "path": d.path,
            "name": d.name,
            "drive": d.name + " · " + Rules.size(d.size) + " · " + d.path,
            "speed": "",
            "left": -1,
            // Verify needs both again, as they were confirmed
            "chosen": d,
            "image": job.opts.image
        };
    }

    // dd's progress line: the share done (from..to of the bar); with timed, the speed and the time
    // left from dd's first line on (core/Flash.js pace()), for the card
    function step(job, line, from, to, timed) {
        const bytes = Rules.progress(line);
        if (bytes === null)
            return -1;
        jobs.set(job, "progress", from + (to - from) * Math.min(1, bytes / job.opts.image.size));
        if (timed) {
            const now = Date.now();
            job.first = job.first ?? {
                bytes,
                "at": now
            };
            job.rec.flash = Object.assign({}, job.rec.flash, Rules.pace(job.first.bytes, job.first.at, bytes, now, job.opts.image.size));
            jobs.noted(job.id);
        }
        return bytes;
    }

    function write(job) {
        facts(job);
        job.untouched = nothing;
        job.cancelNote = I18n.trFor("shelf", "Cancelled.") + " " + nothing;
        look(job, false, (drive, drives) => unmount(job, drive, drives, 0, () => look(job, true, (now, again) => {
                    const argv = Rules.write(relay, job.opts.image.path, now.path, again);
                    if (!argv)
                        return jobs.end(job, false, I18n.trFor("shelf", "Shelf refused to touch this drive.") + " " + nothing);
                    job.rec.commands = job.rec.commands.concat([argv]);
                    // From here a cancel or a failure may leave the stick half written
                    job.cancelNote = I18n.trFor("shelf", "Cancelled.") + " " + I18n.trFor("shelf", "The stick is unusable until it is flashed again.");
                    let wrote = false;
                    jobs.run(job, argv, code => {
                        if (code === 0)
                            return jobs.end(job, true, "");
                        const [what, left] = Rules.failure(code, job.rec.log, wrote);
                        jobs.end(job, false, I18n.trFor("shelf", what) + " " + I18n.trFor("shelf", left));
                    }, {
                        "stderr": line => {
                            if (step(job, line, 0, 1, true) > 0)
                                wrote = true;
                        }
                    });
                })));
    }

    // Verify: exactly the image's length read back from the drive and hashed (the password first,
    // so the prompt comes at once), then the image itself (scripts/hash.py); "identical" or not
    function verify(job) {
        facts(job);
        job.untouched = "";
        job.cancelNote = I18n.trFor("shelf", "Cancelled.");
        look(job, false, (now, drives) => {
            const argv = Rules.readBack(relay, now.path, job.opts.image.size, drives);
            if (!argv)
                return jobs.end(job, false, I18n.trFor("shelf", "Shelf refused to touch this drive."));
            job.rec.commands = job.rec.commands.concat([argv]);
            let drive = "";
            jobs.run(job, argv, code => {
                if (code !== 0 || drive === "")
                    return jobs.end(job, false, I18n.trFor("shelf", Rules.readFailure(code, job.rec.log)));
                const hash = ["python3", jobs.script, job.opts.image.path];
                job.rec.commands = job.rec.commands.concat([hash]);
                let image = "";
                jobs.run(job, hash, code => {
                    if (code !== 0 || image === "")
                        return jobs.end(job, false, I18n.trFor("shelf", "The image could not be read."));
                    job.verdict = image === drive ? "identical" : "different";
                    job.rec.hash = drive;
                    jobs.end(job, true, "");
                }, {
                    "stdout": line => {
                        const h = Parse.hashLine(line);
                        if (h?.pct !== undefined)
                            jobs.set(job, "progress", 0.5 + h.pct / 200);
                        else if (h?.algo === "sha256")
                            image = h.hex;
                    }
                });
            }, {
                "stdout": line => {
                    const m = line.match(/^sha256 ([0-9a-f]{64})$/);
                    if (m)
                        drive = m[1];
                },
                "stderr": line => step(job, line, 0, 0.5, false)
            });
        });
    }
}
