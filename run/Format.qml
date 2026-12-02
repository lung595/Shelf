import QtQuick
import qs.Common
import "../core/Format.js" as Rules
import "../core/Store.js" as Store

// "Format…" on the places' USB drive: looks at the drive again (lsblk) for the sheet
// (ui/FormatSheet.qml), then, once the daemon's confirmation said yes, hands the job to
// scripts/format.py on its stdin and follows what it says: the step, the share done, where the
// new volume is mounted. What may be formatted, and UDisks' options, are core/Format.js's, tested
// there; the script looks once more, through UDisks, before it touches the drive. Everything is
// started through tools.spawn, so a test plays lsblk and the script. The passphrase of an
// encrypted volume lives in the sheet's fields and in the job's text, both dropped at once; it
// reaches no command line, no log and no property.
QtObject {
    id: root

    required property var tools                  // run/Tools.qml
    required property var places                 // store/PlaceStore.qml
    // The drives a flash or a verify uses now (run/Flash.qml busy): never formatted meanwhile
    property var busy: () => []
    readonly property string script: Store.pathOf(Qt.resolvedUrl("../scripts/format.py"))

    // The places' drive the sheet opened on, { dev, disk }: kept, so a drive whose volume went
    // with a format that stopped halfway can still be formatted whole
    property var aim: null
    // The last look: { drive, why } (core/Format.js target), null before it answers
    property var found: null
    property bool scanning: false
    // Each look has a number: an answer to an older one is dropped
    property int asked: 0
    // A format runs: its step (a key of Rules.steps), its share done (-1 when UDisks tells none)
    property bool working: false
    property string step: ""
    property real progress: -1
    // Why the last one failed, in the user's words; "" when it did not
    property string error: ""
    property var handle: null
    // The formats, each greyed while its mkfs is missing; all there before the first probe answers
    readonly property var formats: Rules.available(tool => tools.present === null || tools.has(tool))

    // Formatted: the drive it was, the format's name, where the volume is mounted ("" when it is not)
    signal done(var drive, string name, string mount)

    // The sheet opens on the places' drive; a format still running keeps it
    function open(usb) {
        if (working)
            return;
        aim = usb;
        error = "";
        look();
    }

    // That drive, read again: the sheet shows what it finds
    function look() {
        found = null;
        scanning = true;
        const ask = ++asked;
        read(Rules.lsblk, (code, text) => {
            if (ask !== asked)
                return;
            scanning = false;
            found = Rules.target(code === 0 ? text : "", aim, busy());
        });
    }

    function read(argv, then) {
        let text = "";
        tools.spawn(argv, {
            "stdout": t => text += t + "\n",
            "exit": code => then(code, text)
        });
    }

    // The format the user confirmed: choice as core/Format.js job() takes it. The drive is the
    // one the sheet showed; the script checks it is still that one.
    function start(choice) {
        const drive = found?.drive ?? null;
        const job = working ? null : Rules.job(drive, choice, formats);
        if (!job)
            return false;
        const name = Rules.format(job.type).name;
        const log = [];
        let mount = "";
        let last = "";
        working = true;
        error = "";
        step = "";
        progress = -1;
        handle = tools.spawn(Rules.argv(script), {
            "input": JSON.stringify(job),
            "stdout": line => {
                const said = Rules.reading(line);
                if (said?.step) {
                    last = said.step;
                    step = said.step;
                    progress = -1;
                } else if (said?.progress !== undefined)
                    progress = said.progress;
                else if (said?.mounted)
                    mount = said.mounted;
            },
            // UDisks' last words, for failure(): kept here only, never shown or written
            "stderr": line => {
                if (log.push(line) > 20)
                    log.shift();
            },
            "exit": code => {
                const stopped = handle === null;
                working = false;
                handle = null;
                step = "";
                progress = -1;
                if (code === 0)
                    return done(drive, name, mount);
                const [what, left] = Rules.failure(code, log, last);
                error = (stopped ? I18n.trFor("shelf", "Cancelled.") : I18n.trFor("shelf", what)) + " " + I18n.trFor("shelf", left);
                // What is left of the drive shows in the sheet again
                look();
            }
        });
        return true;
    }

    // Cancel: the script asks UDisks to stop its job. A zero-fill stops; a file system being
    // made runs to its end.
    function cancel() {
        const h = handle;
        handle = null;
        h?.kill();
    }
}
