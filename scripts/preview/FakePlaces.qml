import QtQuick
import "../../core/Drive.js" as Drive

// Plays, on made-up files, every program the places start (core/Drive.js, core/Cloud.js,
// run/Files.qml): find, cat, lsblk, kdeconnect-cli, udisksctl, install and rclone. The previews
// and tests/qml/places.test.qml hand it to the daemon (wire), so the real source runs whole and
// nothing of this computer, no drive and no network is read: this file is the only place that
// holds a made-up file name.
// A listing answers at once (`instant`) or on the next turn, as a process does; the drive's
// first answer for a folder takes coldMs, a later one warmMs; a transfer takes moveMs, in
// steps, or holds at `held` while `frozen` (a still picture).
QtObject {
    id: fake

    // The made-up home. /d is the tests' pretend disk (its pictures are known not to open);
    // a preview makes real pictures in a folder of its own (pictures.sh) and names it here
    property string root: "/d"
    readonly property string downloads: root + "/Downloads"
    readonly property string shots: root + "/Pictures/Screenshots"
    readonly property string marks: root + "/recently-used.xbel"
    readonly property string mount: "/run/media/demo/SANDISK"
    readonly property string remote: "Proton"
    // The cache the daemon's store names: where a download of the drive lands
    property string cache: ""

    property bool stick: false
    property bool phone: false
    // rclone has a Proton Drive remote; without one the places have no drive, and the Cloud tile
    // is the plain one, with rclone's accounts as its choices
    property bool linked: true
    // "ok", "offline" or "expired"
    property string net: "ok"
    property bool instant: true
    property int coldMs: 0
    property int warmMs: 0
    property int moveMs: 2400
    property bool frozen: false
    property real held: 0.4
    // Every command asked for, as its arguments
    property var calls: []
    // Folders that went since they were listed: stat finds nothing there
    property var vanished: []

    // Made-up entries: [name, bytes (-1: a folder), age in minutes, more]. more.denied: it may
    // not be read; more.copy: a downloaded copy that old (minutes), newer than the file when it
    // was changed here
    property var drive: ({
            "": [["Documents", -1, 2900], ["Photos", -1, 12000], ["Projets", -1, 400], ["Sauvegardes", -1, 40000], ["budget-2026.xlsx", 48211, 4300, {
                        "copy": 30
                    }], ["notes-voyage.md", 2140, 7000, {
                        "copy": 7000
                    }], ["Passeport.pdf", 1258291, 90000], ["film-vacances.mp4", 734003200, 20000]],
            "Documents": [["Contrats", -1, 30000], ["Factures", -1, 2900], ["Impôts", -1, 60000], ["attestation-domicile.pdf", 152000, 20000], ["CV-2026.pdf", 98304, 9000, {
                        "copy": 9000
                    }], ["lettre-motivation.docx", 41000, 9100], ["relevé-novembre.pdf", 204800, 2900]],
            "Documents/Contrats": [["bail-2024.pdf", 420000, 300000]],
            "Documents/Impôts": [],
            "Documents/Factures": [["2025", -1, 500000], ["edf-novembre.pdf", 131072, 8000], ["facture-0398.pdf", 301056, 30000], ["facture-0412.pdf", 348160, 2900], ["internet-novembre.pdf", 88064, 11000], ["loyer-décembre.pdf", 76800, 1500]],
            "Documents/Factures/2025": [["facture-0101.pdf", 280000, 480000], ["facture-0207.pdf", 310000, 430000], ["récapitulatif-annuel.pdf", 512000, 400000]],
            "Photos": [["lisbonne-01.jpg", 4200000, 12000], ["lisbonne-02.jpg", 3900000, 12000], ["lisbonne-03.jpg", 4600000, 12000]],
            "Projets": [["shelf", -1, 400], ["maquette.fig", 9400000, 400], ["notes.md", 5120, 800]],
            "Projets/shelf": [["README.md", 6200, 400]],
            "Sauvegardes": [["2026-11.tar.zst", 2147483648, 40000]]
        })
    property var local: ({})
    // Cache folder -> { name: age in minutes }: the drive's files downloaded already
    property var copies: ({})
    // The drive's folders asked for once already
    property var warm: ({})

    function seed() {
        const shot = i => ["Capture du 2026-12-01 " + (18 - i) + "-0" + (2 + i) + "-11.png", 2202009 - i * 240000, 5 + i * 64];
        local = {
            [downloads]: [["Fedora-Workstation-45.iso.part", 1649267441, 0], ["facture-0412.pdf", 348160, 2], ["billets-train.pdf", 211968, 40], ["fond-écran.jpg", 3145728, 1500], ["Nouveau dossier", -1, 1600], ["partage-root", -1, 2000, {
                        "denied": true
                    }], ["sources.zip", 12582912, 2900], ["demo.mp4", 50331648, 4400], [".cache-installateur", -1, 9000]],
            [downloads + "/Nouveau dossier"]: [],
            [shots]: [0, 1, 2, 3, 4, 5].map(shot),
            [root + "/Documents"]: [["notes-réunion.md", 2140, 95], ["budget-2026.xlsx", 48211, 180]],
            [mount]: [["Photos", -1, 9000], ["System Volume Information", -1, 90000, {
                        "denied": true
                    }], ["Fedora-Workstation-45.iso", 2576980378, 3000], ["présentation.pptx", 6291456, 200]],
            [mount + "/Photos"]: [["plage.jpg", 3900000, 9000]]
        };
        const had = {};
        for (const path in drive)
            for (const e of drive[path])
                if (e[3]?.copy !== undefined)
                    had[Drive.drop(cache, remote, path === "" ? [] : path.split("/"))] = Object.assign({}, had[Drive.drop(cache, remote, path === "" ? [] : path.split("/"))], {
                        [e[0]]: e[3].copy
                    });
        copies = had;
    }

    // The daemon's own runners and folders, handed this file: nothing real is started or read
    function wire(daemon) {
        cache = daemon.store.cacheRoot;
        seed();
        daemon.tools.runner = fake;
        daemon.files.runner = (argv, done) => files(argv, done);
        daemon.places.downloadsDir = downloads;
        daemon.places.shotsDir = shots;
        daemon.places.marks = marks;
        daemon.places.runner = fake;
    }

    // --- the clock: answers that wait, transfers that move -------------------------------------
    property var waits: []
    property var moves: []
    property Timer tick: Timer {
        interval: 50
        repeat: true
        onTriggered: fake.step()
    }

    function step() {
        const due = waits.filter(w => (w.left -= 50) <= 0);
        waits = waits.filter(w => w.left > 0);
        due.forEach(w => w.fn());
        if (waits.length === 0 && (frozen || moves.length === 0))
            tick.stop();
        if (frozen)
            return;
        const over = moves.filter(m => (m.at += 50 / Math.max(50, moveMs)) >= 1);
        moves = moves.filter(m => m.at < 1);
        moves.forEach(m => m.say(m.at));
        over.forEach(m => m.end());
    }

    function later(ms, fn) {
        if (ms > 0) {
            waits = waits.concat([{
                    "left": ms,
                    "fn": fn
                }]);
            tick.start();
        } else
            instant ? fn() : Qt.callLater(fn);
    }

    // --- what find prints ------------------------------------------------------------------------
    function stamp(min) {
        return ((Date.now() - min * 60000) / 1000).toFixed(3);
    }

    function record(e, name) {
        return (e[3]?.denied ? "-" : "r") + "\t" + (e[1] < 0 ? "d" : "f") + "\t" + Math.max(0, e[1]) + "\t" + stamp(e[2]) + "\t" + name + "\0";
    }

    function whereIs(path) {
        const cut = path.lastIndexOf("/");
        return (local[path.slice(0, cut)] ?? []).find(e => e[0] === path.slice(cut + 1)) ?? null;
    }

    // The files "used lately": two of Documents, one of Downloads, one that went since
    readonly property string xbel: "<?xml version=\"1.0\"?>\n<xbel version=\"1.0\">\n" + [[root + "/Documents/notes-réunion.md", 95], [root + "/Documents/budget-2026.xlsx", 180], [downloads + "/sources.zip", 2900], [root + "/Documents/ancien-contrat.pdf", 300]].map(m => "  <bookmark href=\"file://" + m[0].split("/").map(encodeURIComponent).join("/") + "\" modified=\"" + new Date(Date.now() - m[1] * 60000).toISOString() + "\" visited=\"" + new Date(Date.now() - m[1] * 60000).toISOString() + "\">\n  </bookmark>").join("\n") + "\n</xbel>\n"

    // --- the programs ----------------------------------------------------------------------------
    function spawn(argv, on) {
        calls.push(argv);
        const a = argv[0] === "timeout" ? argv.slice(2) : argv;
        const handle = {
            "kill": () => {}
        };
        const answer = (code, text, why, ms) => later(ms ?? 0, () => {
                if (text)
                    text.replace(/\n$/, "").split("\n").forEach(line => on.stdout?.(line));
                if (why)
                    on.stderr?.(why);
                on.exit?.(code);
            });
        if (a[0] === "find" && a[1] === "-H") {
            const list = local[a[2]] ?? (copies[a[2]] ? Object.keys(copies[a[2]]).map(name => [name, 1, copies[a[2]][name]]) : null);
            list ? answer(0, list.map(e => record(e, e[0])).join("")) : answer(1, "", "find: No such file or directory");
        } else if (a[0] === "find")
            answer(0, a.slice(1, a.indexOf("-maxdepth")).map(path => whereIs(path) ? record(whereIs(path), path) : "").join(""));
        else if (a[0] === "cat")
            answer(0, xbel);
        else if (a[0] === "lsblk")
            answer(0, JSON.stringify({
                "blockdevices": stick ? [{
                        "name": "sda",
                        "path": "/dev/sda",
                        "size": 30752636928,
                        "model": "Ultra",
                        "vendor": "SanDisk",
                        "tran": "usb",
                        "rm": true,
                        "hotplug": true,
                        "type": "disk",
                        "mountpoints": [null],
                        "children": [{
                                "name": "sda1",
                                "path": "/dev/sda1",
                                "size": 30751588352,
                                "label": "SanDisk",
                                "type": "part",
                                "mountpoints": [mount]
                            }]
                    }] : []
            }));
        else if (a[0] === "kdeconnect-cli" && a[1] === "-a")
            answer(0, phone ? "a1b2c3d4_e5f6 Pixel 8\n" : "");
        else if (a[0] === "kdeconnect-cli")
            answer(0, "", "", moveMs);
        else if (a[0] === "udisksctl") {
            stick = stick && a[1] !== "unmount";
            answer(0, "");
        } else if (a[0] === "install")
            answer(0, "");
        // run/Tools.qml's probe: every tool it asks about is "installed"
        else if (a[0] === "sh")
            answer(0, a.slice(4).join("\n"));
        else if (a[0] === "rclone")
            return rclone(a, on, answer) ?? handle;
        // A place's own folder changed: a new folder, a move, the Trash, a delete for good
        else if (a[0] === "mkdir" || a[0] === "mv" || a[0] === "gio" || a[0] === "rm")
            answer(0, "");
        else
            answer(127, "");
        return handle;
    }

    function rclone(a, on, answer) {
        const down = "dial tcp: lookup mail.proton.me: no such host";
        const over = "couldn't initialize a new proton drive instance: 401 Unauthorized";
        const inside = spec => spec.slice(remote.length + 1);
        if (a[1] === "listremotes")
            return answer(0, a[2] !== "--long" ? remote + ":\n" : linked ? remote + ": protondrive\n" : "");
        if (a[1] === "backend")
            return answer(0, JSON.stringify({
                "Features": {
                    "PublicLink": false,
                    "About": true,
                    "ChangeNotify": false
                }
            }));
        if (net !== "ok")
            return answer(1, "", net === "expired" ? over : down, a[1] === "lsjson" ? Math.min(coldMs, 800) : 0);
        if (a[1] === "about")
            return answer(0, JSON.stringify({
                "total": 200e9,
                "used": 12.4e9,
                "free": 187.6e9
            }));
        if (a[1] === "lsjson") {
            const path = inside(a[2]);
            const list = drive[path];
            const ms = warm[path] ? warmMs : coldMs;
            warm[path] = true;
            return list ? answer(0, JSON.stringify(list.map(e => ({
                            "Path": e[0],
                            "Name": e[0],
                            "Size": e[1],
                            "ModTime": new Date(Date.now() - e[2] * 60000).toISOString(),
                            "IsDir": e[1] < 0
                        }))), "", ms) : answer(3, "", "ERROR : error listing: directory not found", ms);
        }
        // The drive changed from the places: a delete, a purge, a rename or move, a new folder
        if (["deletefile", "purge", "moveto", "mkdir"].includes(a[1])) {
            const split = p => {
                const c = p.lastIndexOf("/");
                return [c < 0 ? "" : p.slice(0, c), p.slice(c + 1)];
            };
            const [dir, name] = split(inside(a[2]));
            const next = Object.assign({}, drive);
            const was = (next[dir] ?? []).find(e => e[0] === name);
            if (a[1] === "mkdir") {
                next[dir] = (next[dir] ?? []).concat([[name, -1, 0]]);
                next[inside(a[2])] = [];
            } else if (!was)
                return answer(3, "", "ERROR : object not found");
            else {
                next[dir] = next[dir].filter(e => e !== was);
                if (a[1] === "moveto") {
                    const [to, as] = split(inside(a[3]));
                    next[to] = (next[to] ?? []).concat([[as].concat(was.slice(1))]);
                }
            }
            drive = next;
            return answer(0, "");
        }
        // copyto: a file; sync: a folder of the drive brought down whole
        if (a[1] !== "copyto" && a[1] !== "sync")
            return answer(1, "");
        // A transfer: its stats on stderr as rclone --use-json-log writes them, then its end
        const coming = a[2].startsWith(remote + ":");
        const path = inside(coming ? a[2] : a[3]);
        const cut = path.lastIndexOf("/");
        const dir = cut < 0 ? "" : path.slice(0, cut), name = path.slice(cut + 1);
        const there = (drive[dir] ?? []).find(e => e[0] === name);
        // The same file is there already: nothing is sent (rclone's exit 9)
        if (!coming && a.includes("--error-on-no-transfer") && there && there[1] === 348160)
            return Qt.callLater(() => on.exit?.(9));
        const move = {
            "at": 0,
            "say": at => on.stderr?.(JSON.stringify({
                    "level": "notice",
                    "msg": "Transferred",
                    "stats": {
                        "bytes": Math.round(at * 1000),
                        "totalBytes": 1000,
                        "speed": 1,
                        "eta": 1
                    }
                })),
            "end": () => {
                if (coming) {
                    const folder = a[3].slice(0, a[3].lastIndexOf("/"));
                    copies = Object.assign({}, copies, {
                        [folder]: Object.assign({}, copies[folder], {
                            [name]: there?.[2] ?? 0
                        })
                    });
                } else {
                    // Sent: the drive's file is this one now, as old as the copy that was sent
                    const age = copies[a[2].slice(0, a[2].lastIndexOf("/"))]?.[name] ?? 0;
                    drive = Object.assign({}, drive, {
                        [dir]: (drive[dir] ?? []).filter(e => e[0] !== name).concat([[name, there?.[1] ?? 348160, age]])
                    });
                }
                on.exit?.(0);
            }
        };
        if (frozen)
            later(0, () => move.say(held));
        moves = moves.concat([move]);
        tick.start();
        return {
            "kill": () => {
                moves = moves.filter(m => m !== move);
                later(0, () => on.exit?.(143));
            }
        };
    }

    // run/Files.qml's runner: a folder's entries for the pane, a copy into a folder (never over a file)
    function files(argv, done) {
        calls.push(argv);
        if (argv[0] === "stat")
            return later(0, () => done(vanished.includes(argv[argv.length - 1]) ? 1 : 0, "1\n"));
        if (argv[0] === "find")
            return later(0, () => done(local[argv[2]] ? 0 : 1, (local[argv[2]] ?? []).map(e => (e[1] < 0 ? "d" : "f") + "\t" + Math.max(0, e[1]) + "\t" + e[0] + "\0").join("")));
        if (argv[0] === "test")
            return later(0, () => done(whereIs(argv[2]) ? 0 : 1, ""));
        if (argv[0] === "cp") {
            const to = argv[argv.length - 1];
            const cut = to.lastIndexOf("/");
            local = Object.assign({}, local, {
                [to.slice(0, cut)]: (local[to.slice(0, cut)] ?? []).concat([[to.slice(cut + 1), 348160, 0]])
            });
            return later(0, () => done(0, ""));
        }
        later(0, () => done(0, ""));
    }
}
