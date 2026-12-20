import QtQuick
import Quickshell
import qs.Services
import "core/Actions.js" as Actions
import "core/Cloud.js" as CloudRules

// Lot 5 wired in the daemon, with a fake DMSService, file system and rclone: nothing listed at
// load; the first send lists the accounts, then goes to the first choice (the shared one with
// Share by default); its progress is on the row, its link reaches the clipboard through DMS and
// never a toast; cancel, retry, a name already taken, dismiss; no account: the row and a toast
// say why, the fixes are offered and routed (the terminal and pkexec are only written down);
// a row removed mid-send cancels it. Every rclone output is written by hand, the URL made up.
// Run with tests/qml/run.sh.
Item {
    id: h

    readonly property string url: "https://drive.example/file/d/made-up/view"
    property string photo: ""

    function sent(method) {
        return dms.log.filter(s => s.startsWith(method + " "));
    }
    property var before
    property int flown: 0
    property int selected: -1
    property string trip: ""
    property string gsi: ""
    property int mark: 0
    // A folder of the drive picked in the places, as ui/Places.qml hands it to Move to
    readonly property var cpnv: ({
            "cloud": true,
            "remote": "proton",
            "path": "CPNV",
            "key": "proton:CPNV",
            "name": "CPNV",
            "icon": "cloud"
        })
    // The last rclone call of that subcommand (the places' listing may come in between)
    function call(sub) {
        return fake.calls.filter(c => c.argv[0] === "rclone" && c.argv[1] === sub && (sub !== "lsjson" || c.argv[2] === "--stat")).pop();
    }
    // The rclone calls since h.mark
    function since() {
        return fake.calls.slice(h.mark).filter(c => c.argv[0] === "rclone").map(c => c.argv);
    }
    // A move of the GSI folder row to CPNV: the stat answers there (exit 0, an item) or not (3)
    function moveGsi(there) {
        daemon.store.items.setProperty(daemon.store.indexOf(h.gsi), "kind", "folder");
        daemon.carryTo(daemon.store.items, [h.gsi], h.cpnv);
        fake.play(h.call("lsjson"), there ? ['{"Path":"GSI","Name":"GSI","IsDir":true}'] : [], there ? 0 : 3);
        if (!there)
            fake.play(h.call("mkdir"), [], 0);
    }
    function row() {
        return daemon.store.items.get(daemon.store.indexOf(h.photo));
    }
    function cloudAction() {
        return Actions.actions("image", false, daemon.clouds).find(a => a.icon === "cloud_upload");
    }
    function send(choice, fromTile) {
        daemon.run(daemon.store.items, daemon.store.indexOf(h.photo), cloudAction(), choice, fromTile);
    }
    function rclone() {
        return fake.calls.filter(c => c.argv[0] === "rclone");
    }
    function stats(bytes, total) {
        return JSON.stringify({
            "level": "notice",
            "msg": "Transferred",
            "stats": {
                "bytes": bytes,
                "totalBytes": total,
                "speed": 1024,
                "eta": 1
            },
            "time": "2026-11-29T20:00:00Z"
        });
    }

    // Answers on the next turn, as the socket does
    QtObject {
        id: dms

        signal clipboardStateUpdate(var data)
        property var log: []

        function sendRequest(method, params, callback) {
            log.push(method + " " + JSON.stringify(params));
            Qt.callLater(() => callback(method === "clipboard.getState" ? {
                    "result": {
                        "revision": 1
                    }
                } : method === "clipboard.search" ? {
                    "result": {
                        "entries": [],
                        "total": 0,
                        "hasMore": false
                    }
                } : {
                    "result": "ok"
                }));
        }
    }
    // Made-up file system: every path is a 2 KiB file, every write works
    readonly property var disk: (argv, input, done) => done(argv[0] === "realpath" ? 1 : 0, argv[0] === "stat" ? "2048 regular file\n" : "")
    // Records every process asked for; a step plays one call's output and its exit
    QtObject {
        id: fake

        property var calls: []

        function spawn(argv, on) {
            const call = {
                argv,
                on,
                "killed": false
            };
            calls.push(call);
            return {
                "kill": () => call.killed = true
            };
        }
        function last() {
            return calls[calls.length - 1];
        }
        function play(call, lines, code, stream) {
            const read = call.on[stream || "stdout"];
            for (let i = 0; read && i < lines.length; i++)
                read(lines[i]);
            if (code !== undefined)
                call.on.exit(code);
        }
    }

    ShelfDaemon {
        id: daemon

        mock: false
        dms: dms
    }
    // As the face listens (ui/ShelfFace.qml): the daemon's newest face hears the ask
    Connections {
        target: daemon
        function onSelectAsked(at) {
            daemon.face?.select(at);
        }
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            tally.check("nothing is listed at load", [daemon.cloud.loading, daemon.cloud.loaded, daemon.cloud.error, daemon.clouds], [false, false, "", {
                    "choices": [],
                    "note": ""
                }]);
            daemon.store.runner = Qt.binding(() => h.disk);
            daemon.tools.runner = fake;
            daemon.settings = Object.assign({}, daemon.settings, {
                "cloudShare": true
            });
            h.photo = daemon.accept({
                "urls": ["file:///data/photo.webp"]
            })[0];
        }, () => {
            tally.check("a file on the shelf runs no rclone", h.rclone().length, 0);
            h.send("", true);
            tally.check("the first send lists the accounts and waits for them", [fake.last().argv, h.row().op, daemon.clouds.note, daemon.cloudNext.length], [["rclone", "listremotes"], "Looking for your accounts…", "Looking for your accounts…", 1]);
            fake.play(fake.last(), ["gdrive:"], 0);
            fake.play(fake.last(), ['{ "Features": { "PublicLink": true } }'], 0);
            const up = fake.last().argv;
            tally.check("then sends to the first choice, shared by default, the same file skipped by its checksum", [up.slice(0, 4), up.includes("--checksum"), daemon.clouds.choices], [["rclone", "copyto", "/data/photo.webp", "gdrive:Shelf/photo.webp"], true, ["Send to gdrive and share", "Send to gdrive"]]);
            // A face open: the tick copies a send's progress only onto rows one shows
            daemon.face = ({});
            fake.play(fake.last(), [h.stats(512, 1024)], undefined, "stderr");
        }, () => {
            tally.check("its progress is on the row and on the tile", [h.row().op, h.row().progress, daemon.actedProgress, daemon.acted.label], ["Send to gdrive and share", 0.5, 0.5, "Send to gdrive and share"]);
            const live = IslandActivityService.entries.find(e => e.source === "shelf" && e.id === "transfer");
            tally.check("…and on the Island, its file not named", [live?.title, live?.persistent, JSON.stringify(live).indexOf("photo")], ["Sending", true, -1]);
            daemon.face = null;
            fake.play(fake.last(), [], 0);
            tally.check("then its link is asked for", fake.last().argv, ["rclone", "link", "gdrive:Shelf/photo.webp"]);
            fake.play(fake.last(), [h.url], 0);
            tally.check("it worked: the row says so, the send is forgotten", [h.row().op, h.row().done, h.row().ok, daemon.actedDone, daemon.cloud.items.count, daemon.cloudOf], ["", "Sent to gdrive, link copied", true, "Sent to gdrive, link copied", 0, {}]);
        }, () => {
            tally.check("the link goes to the clipboard through DMS", h.sent("clipboard.copy"), ['clipboard.copy {"text":"' + h.url + '"}']);
            tally.check("a toast says so, without the link", [ToastService.said.includes("Link copied  "), ToastService.said.some(s => s.includes(h.url))], [true, false]);
            // A send to the account named, cancelled, tried again, refused, dismissed
            h.send("Send to gdrive", false);
            tally.check("a named choice sends at once", [fake.last().argv[1], h.row().op], ["copyto", "Send to gdrive"]);
            daemon.cloudCancel(h.photo);
            tally.check("cancel stops rclone", fake.last().killed, true);
            fake.play(fake.last(), [], 143);
            tally.check("cancelled, it stays to be tried again", [h.row().done, h.row().ok, daemon.cloudOf[h.photo].id !== ""], ["Cancelled.", false, true]);
            daemon.cloudRetry(h.photo);
            tally.check("retry sends again", [fake.last().argv[1], h.row().op], ["copyto", "Send to gdrive"]);
            fake.play(fake.last(), [], 9);
            tally.check("the same file up already: the send counts as done, the row keeps the account", [h.row().done, h.row().ok, h.row().cloud, daemon.cloudOf], ["Already on gdrive", true, "gdrive", {}]);
            h.send("Send to gdrive", false);
            fake.play(fake.last(), [], 1);
            tally.check("a failed send stays, to be tried again", [h.row().done, h.row().ok, daemon.cloudOf[h.photo].id !== ""], [CloudRules.errors.upload, false, true]);
            daemon.cloudForget(h.photo);
            tally.check("dismiss lets it go", [daemon.cloudOf, daemon.cloud.items.count, h.row().done], [{}, 0, ""]);
            // Set up: a terminal runs rclone config (written down, never started); the accounts are listed again
            const before = h.rclone().length;
            h.send("Set up in a terminal", false);
            tally.check("set up opens rclone config in a terminal, not through the runner", [Quickshell.detached, h.rclone().length, daemon.cloud.loaded], [[["xterm", "-e", "rclone", "config"]], before, false]);
            const toasts = ToastService.shown;
            h.send("", false);
            fake.play(fake.last(), [], 127);
            // The probe found dnf, so Install rclone is offered
            daemon.tools.present = {
                "dnf": true
            };
            tally.check("no rclone: the row and a toast say why", [h.row().op, h.row().done, h.row().ok, ToastService.shown - toasts], ["", CloudRules.errors.rclone, false, 1]);
            tally.check("the tile shows why and the fixes", [daemon.clouds.note, daemon.clouds.choices, daemon.cloudFixes, daemon.cloudOf[h.photo]], [CloudRules.errors.rclone, ["Install rclone", "Set up in a terminal"], ["Install rclone", "Set up in a terminal"], {
                    "id": ""
                }]);
            h.send("Install rclone", false);
            tally.check("install asks pkexec for rclone only (written down)", fake.last().argv, ["pkexec", "dnf", "install", "-y", "rclone"]);
            const refused = ToastService.shown;
            fake.play(fake.last(), [], 126);
            tally.check("a refused install says so", [ToastService.shown - refused, ToastService.said[ToastService.said.length - 1]], [1, "The authorisation was refused. "]);
            // Before the probe answers again, nothing is greyed: the send below goes out
            daemon.tools.present = null;
            // Listed again, an account without links; the row leaves mid-send
            h.send("", false);
            fake.play(fake.last(), ["proton:"], 0);
            fake.play(fake.last(), [], 1);
            tally.check("an account that cannot link offers send only", [daemon.clouds.choices, fake.last().argv.slice(0, 4), daemon.cloud.items.count], [["Send to proton"], ["rclone", "copyto", "/data/photo.webp", "proton:Shelf/photo.webp"], 1]);
            const upload = fake.last();
            daemon.remove(daemon.store.items, daemon.store.indexOf(h.photo));
            fake.play(upload, [], 143);
            tally.check("a row removed mid-send cancels and forgets it", [upload.killed, daemon.cloud.items.count, daemon.cloudOf, daemon.store.items.count], [true, 0, {}, 0]);
            h.photo = daemon.accept({
                "urls": ["file:///data/photo.webp"]
            })[0];
        }, () => {
            // No face open (none in this test): a toast names the item and how its send ended
            let toasts = ToastService.shown;
            h.send("Send to proton", false);
            fake.play(fake.last(), [], 1);
            tally.check("no face: a failed send says so in a toast", [ToastService.shown - toasts, ToastService.said.slice(-1)[0].startsWith("photo.webp: ")], [1, true]);
            daemon.cloudForget(h.photo);
            toasts = ToastService.shown;
            h.send("Send to proton", false);
            fake.play(fake.last(), [], 0);
            tally.check("no face: a send that worked says where it went", [ToastService.shown - toasts, ToastService.said.slice(-1)[0].trim()], [1, "photo.webp: Sent to proton"]);
            // A file from another app dropped straight on the Cloud tile passes through the shelf
            daemon.face = {
                "target": () => ({
                        "action": h.cloudAction(),
                        "choice": "Send to proton"
                    }),
                "land": () => h.flown++,
                "select": at => h.selected = at
            };
            h.before = daemon.store.items.count;
            daemon.dragDrop({
                "urls": ["file:///data/trip.mp4"],
                "accept": () => {}
            });
        }, () => {
            h.trip = daemon.store.items.get(0).id;
            const up = fake.last();
            tally.check("a drop on the Cloud tile: its row is there while it is sent", [daemon.store.items.count - h.before, daemon.passing, up.argv.slice(2, 4)], [1, [h.trip], ["/data/trip.mp4", "proton:Shelf/trip.mp4"]]);
            fake.play(up, [], 1);
            tally.check("failed, it stays for Retry", [daemon.store.indexOf(h.trip) >= 0, daemon.passing], [true, [h.trip]]);
            daemon.cloudRetry(h.trip);
            fake.play(fake.last(), [], 0);
            tally.check("once up, it leaves the shelf; the row dropped on the shelf before stays", [daemon.store.indexOf(h.trip), daemon.passing, daemon.store.indexOf(h.photo) >= 0], [-1, [], true]);
            daemon.dragDrop({
                "urls": ["file:///data/song.ogg"],
                "accept": () => {}
            });
        }, () => {
            const song = daemon.store.items.get(0).id;
            fake.play(fake.last(), [], 1);
            daemon.cloudDismiss(song);
            tally.check("dismissed after a failure, it leaves too", [daemon.store.indexOf(song), daemon.passing, daemon.cloudOf[song]], [-1, [], undefined]);
            daemon.dragDrop({
                "urls": ["file:///data/keep.pdf"],
                "accept": () => {}
            });
        }, () => {
            const keep = daemon.store.items.get(0).id;
            daemon.store.pin(keep, true);
            fake.play(fake.last(), [], 0);
            tally.check("pinned while sent, it stays", [daemon.store.indexOf(keep) >= 0, daemon.passing, daemon.store.items.get(daemon.store.indexOf(keep)).cloud], [true, [], "proton"]);
            // The same file dropped again: no second row, nothing flies; the list shows the one there
            const count = daemon.store.items.count;
            const flown = h.flown;
            daemon.tab = "shelf";
            daemon.dragDrop({
                "urls": ["file:///data/photo.webp"],
                "accept": () => {}
            });
            tally.check("a file on the shelf already: sent, never twice on it, its row shown", [daemon.store.items.count - count, h.flown - flown, daemon.passing, h.selected, daemon.here, fake.last().argv.slice(2, 3)], [0, 0, [], daemon.store.indexOf(h.photo), [h.photo], ["/data/photo.webp"]]);
            fake.play(fake.last(), [], 0);
            tally.check("once up it stays: it was on the shelf before", daemon.store.indexOf(h.photo) >= 0, true);
            // Two files already there, on the shelf itself: both rows say so, the list goes to the first
            daemon.face = {
                "target": () => null,
                "land": () => h.flown++,
                "select": at => h.selected = at
            };
            h.selected = -1;
            daemon.dragDrop({
                "urls": ["file:///data/keep.pdf", "file:///data/photo.webp", "file:///data/keep.pdf"],
                "accept": () => {}
            });
            tally.check("several files already there: each row says so once, the first is shown, nothing lands", [daemon.store.items.count - count, h.flown - flown, daemon.here, h.selected], [0, 0, [keep, h.photo], daemon.store.indexOf(keep)]);
            // One of them with a new file: the new one lands on top, so the list stays where it is
            h.selected = -1;
            h.before = h.flown;
            daemon.dragDrop({
                "urls": ["file:///data/photo.webp", "file:///data/fresh.txt"],
                "accept": () => {}
            });
        }, () => {
            tally.check("with something new: it lands, the row already there still says so, the list does not move", [daemon.store.items.get(0).name, h.flown - h.before, daemon.here, h.selected], ["fresh.txt", 1, [h.photo], -1]);
            // A face watching: a row passing through says it is up for a moment before it leaves
            daemon.face = {
                "target": () => ({
                        "action": h.cloudAction(),
                        "choice": "Send to proton"
                    }),
                "land": () => {},
                "select": () => {},
                "showTile": () => {}
            };
            daemon.faces = [daemon.face];
            daemon.passBeat = 1;
            daemon.dragDrop({
                "urls": ["file:///data/clip.mkv"],
                "accept": () => {}
            });
        }, () => {
            h.trip = daemon.store.items.get(0).id;
            h.before = ToastService.shown;
            fake.play(fake.last(), [], 0);
            const row = daemon.store.items.get(daemon.store.indexOf(h.trip));
            tally.check("seen by a face, a row that is up stays a moment to say so, still passing", [row?.done, row?.ok, daemon.passing, daemon.leaving.map(l => l.id), ToastService.shown - h.before], ["Sent to proton", true, [h.trip], [h.trip], 0]);
        }, () => {
            tally.check("then it leaves, and a toast says where it went", [daemon.store.indexOf(h.trip), daemon.passing, daemon.leaving, ToastService.said.slice(-1)[0].trim()], [-1, [], [], "clip.mkv: Sent to proton"]);
            daemon.faces = [];
            daemon.face = null;
            // The Trash takes the folder and gives it back
            daemon.files.runner = (argv, done) => done(0, "");
            h.gsi = daemon.accept({
                "urls": ["file:///data/GSI"]
            })[0];
        }, () => {
            // A folder moved to a drive's folder it was not in: Shelf makes it, Ctrl+Z purges it
            h.moveGsi(false);
            const copy = h.call("copy");
            tally.check("a folder moved to the drive: asked, made, then sent whole", [h.call("lsjson").argv, h.call("mkdir").argv, copy.argv.slice(0, 5)], [["rclone", "lsjson", "--stat", "proton:CPNV/GSI"], ["rclone", "mkdir", "proton:CPNV/GSI"], ["rclone", "copy", "/data/GSI", "proton:CPNV/GSI", "--create-empty-src-dirs"]]);
            fake.play(copy, [], 0);
            tally.check("once up, its row leaves the shelf", daemon.store.indexOf(h.gsi), -1);
            h.mark = fake.calls.length;
            daemon.restore();
            tally.check("Ctrl+Z purges the folder this send made, and only it", [h.since(), daemon.store.indexOf(h.gsi) >= 0], [[["rclone", "purge", "proton:CPNV/GSI"]], true]);
        }, () => {
            // The same folder there already: Ctrl+Z leaves it, and what it held, on the drive
            h.mark = fake.calls.length;
            h.moveGsi(true);
            tally.check("there already: no mkdir, the copy goes into it", h.since().map(a => a[1]), ["lsjson", "copy"]);
            fake.play(h.call("copy"), [], 0);
            h.mark = fake.calls.length;
            daemon.restore();
            tally.check("Ctrl+Z on a folder that was there deletes nothing on the drive", [h.since(), daemon.store.indexOf(h.gsi) >= 0], [[], true]);
        }, () => {
            // A failed send: rclone's fatal words (CRITICAL) and the folder left reach the row's tooltip
            h.moveGsi(false);
            const copy = h.call("copy");
            fake.play(copy, ['{"level":"critical","msg":"Failed to copy: token=abc denied"}'], undefined, "stderr");
            fake.play(copy, [], 1);
            const row = daemon.store.items.get(daemon.store.indexOf(h.gsi));
            tally.check("a failed folder send keeps rclone's words and says the folder stays", [row?.done, row?.ok, row?.why], [CloudRules.errors.upload, false, "Failed to copy: token=… denied\nThe folder Shelf made stays on proton"]);
            daemon.cloudForget(h.gsi);
            // The places' own send of a folder: its row is a folder's, and keeps the why
            daemon.places.send([{
                    "path": "/data/GSI",
                    "name": "GSI",
                    "folder": true
                }], ["CPNV"]);
            fake.play(h.call("lsjson"), ['{"Path":"GSI","IsDir":true}'], 0);
            const up = h.call("copy");
            fake.play(up, ['{"level":"error","msg":"directory not found"}'], undefined, "stderr");
            fake.play(up, [], 1);
            const shown = [];
            for (let i = 0; i < daemon.places.rows.count; i++)
                shown.push(daemon.places.rows.get(i));
            const it = shown.find(r => r.title === "GSI");
            tally.check("a folder sent from the places: its row is a folder, the failure keeps rclone's words", [it?.kind, it?.ok, it?.why], ["folder", false, "directory not found"]);
        }]

    Timer {
        property int step: 0

        interval: 150
        running: true
        repeat: true
        onTriggered: {
            if (step >= h.steps.length) {
                stop();
                return tally.finish();
            }
            try {
                h.steps[step++]();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
        }
    }
}
