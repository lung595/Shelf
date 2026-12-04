import QtQuick
import qs.Common
import qs.Services
import "run"
import "ui"

// Lot 3b's file keys without running a program: a fake runner answers for mv, gio,
// xdg-open, stat, find, 7z, test and cp over a made-up disk. The argv each one gets, a rename
// and a saved copy (lot 6) that never write over a file, gio's fallback, the listing kept per
// path and mtime, the row that follows its renamed file, and the shelf's click model on the
// face (a click pins the pane, F2 opens the field, Esc ends it and leaves the Island open).
// Every name is made up.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // What the fake runner saw, and what it answers
    property var ran: []
    property var disk: ({})
    property var codes: ({})
    property string stamp: "100"
    property string found: ""
    property string listed: ""
    property var sent: []
    property var said: []
    property var wrote: []

    // What the last program read on its stdin (the copy helper's job)
    property var fed: null

    function fake(argv, done, input) {
        ran.push(argv);
        fed = input;
        const p = argv[0];
        if (p === "mv") {
            // -n: never over a file that is there
            const [src, dst] = argv.slice(-2);
            if (disk[src] && !disk[dst]) {
                disk[dst] = true;
                delete disk[src];
            }
            return done(0, "");
        }
        // -c %d:%i: the file's identity, the disk's value for it; -L -c %Y: the mtime
        if (p === "stat" && argv[2] === "%d:%i")
            return disk[argv[4]] ? done(0, "2049:" + disk[argv[4]] + "\n") : done(1, "");
        // -L -c %a: the mode, the disk's value when it is a string
        if (p === "stat" && argv[3] === "%a")
            return typeof disk[argv[5]] === "string" ? done(0, disk[argv[5]] + "\n") : done(1, "");
        if (p === "stat")
            return done(codes.stat ?? 0, stamp + "\n");
        // test -e: is it on the disk; cp -n: never over a file that is there
        if (p === "test")
            return done(disk[argv[2]] ? 0 : 1, "");
        if (p === "cp") {
            const [src, dst] = argv.slice(-2);
            if (!codes.cp && disk[src] && !disk[dst])
                disk[dst] = true;
            return done(codes.cp ?? 0, "");
        }
        if (p === "find")
            return done(codes.find ?? 0, found);
        if (p === "7z")
            return done(codes["7z"] ?? 0, listed);
        done(codes[p] ?? 0, "");
    }
    function result(path, name) {
        let got = null;
        files.rename(path, name, r => got = r);
        return got;
    }
    function key(code, modifiers) {
        const event = {
            "key": code,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }

    Files {
        id: files

        runner: h.fake
        service: QtObject {
            property var answer: ({
                    "result": true
                })
            function sendRequest(method, params, callback) {
                h.sent.push([method, params]);
                callback(answer);
            }
        }
        onFailed: reason => h.said.push(reason)
        onWrote: path => h.wrote.push(path)
    }

    Component {
        id: real

        ShelfDaemon {
            mock: false
        }
    }

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face

        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            // --- rename ---
            disk = {
                "/d/-a.txt": true
            };
            ran = [];
            tally.check("a rename: the file's identity, mv -n -T --, then both paths", [result("/d/-a.txt", "b\tc.txt"), ran], [{
                        "ok": true,
                        "path": "/d/b\tc.txt",
                        "error": ""
                    }, [["stat", "-c", "%d:%i", "--", "/d/-a.txt"], ["mv", "-n", "-T", "--", "/d/-a.txt", "/d/b\tc.txt"], ["stat", "-c", "%d:%i", "--", "/d/b\tc.txt"], ["stat", "-c", "%d:%i", "--", "/d/-a.txt"]]]);
            disk = {
                "/d/x.txt": 1,
                "/d/y.txt": 2
            };
            tally.check("a name already taken: both files stay", [result("/d/x.txt", "y.txt"), Object.keys(disk)], [{
                        "ok": false,
                        "path": "/d/x.txt",
                        "error": "A file with that name already exists"
                    }, ["/d/x.txt", "/d/y.txt"]]);
            tally.check("the file renamed is Shelf's own, never offered back as new; one not moved is not", h.wrote, ["/d/b\tc.txt"]);
            disk = {
                "/d/notes.pdf": 2
            };
            ran = [];
            tally.check("a file gone meanwhile: never taken for the one under the new name", [result("/d/report.pdf", "notes.pdf"), ran.length], [{
                        "ok": false,
                        "path": "/d/report.pdf",
                        "error": "This item has no file to rename"
                    }, 1]);
            disk = {
                "/d/x.txt": 1,
                "/d/y.txt": 1
            };
            tally.check("two names of one file: not a move", result("/d/x.txt", "y.txt").error, "A file with that name already exists");
            ran = [];
            tally.check("the same name or a slash: mv never runs", [result("/d/x.txt", "x.txt").error, result("/d/x.txt", "a/b").error, ran.length], ["", "A name cannot contain a slash", 0]);

            // --- save a copy ---
            disk = {
                "/d/-p.tar.gz": true,
                "/t/-p.tar.gz": true
            };
            ran = [];
            let saved = null;
            files.save("/d/-p.tar.gz", "/t", path => saved = path);
            tally.check("save: the name taken, the next one, cp -n -T --", [saved, ran.slice(1)], ["/t/-p-2.tar.gz", [["test", "-e", "/t/-p-2.tar.gz"], ["cp", "-n", "-T", "--", "/d/-p.tar.gz", "/t/-p-2.tar.gz"]]]);
            tally.check("the original and the copy under the taken name stay", [disk["/d/-p.tar.gz"], disk["/t/-p.tar.gz"]], [true, true]);
            codes = {
                "cp": 1
            };
            files.save("/d/-p.tar.gz", "/u", path => saved = path);
            tally.check("cp fails: no path", saved, "");
            codes = {};

            // --- a result next to its original ---
            disk = {
                "/home/u/secret.mp4": "4750",
                "/c/jobs/j1/secret.webm": true,
                "/home/u/secret.webm": true
            };
            ran = [];
            let placed = null;
            files.place("/c/jobs/j1/secret.webm", "/home/u", "/home/u/secret.mp4", path => placed = path);
            tally.check("a result gets the original's group and others bits, then the next free name", [placed, ran.slice(0, 2)], ["/home/u/secret-2.webm", [["stat", "-L", "-c", "%a", "--", "/home/u/secret.mp4"], ["chmod", "u=rwX,g=rX,o=", "--", "/c/jobs/j1/secret.webm"]]]);
            disk = {
                "/c/jobs/j1/x.webm": true
            };
            ran = [];
            files.place("/c/jobs/j1/x.webm", "/home/u", "/home/u/x.mp4", path => placed = path);
            tally.check("the original's mode unread: the result stays on the shelf", [placed, ran.length], ["/c/jobs/j1/x.webm", 1]);
            disk = {
                "/home/u/x.mp4": "600",
                "/c/jobs/j1/x.webm": true
            };
            codes = {
                "chmod": 1
            };
            files.place("/c/jobs/j1/x.webm", "/home/u", "/home/u/x.mp4", path => placed = path);
            tally.check("chmod fails: it never moves", [placed, ran.some(a => a[0] === "mv")], ["/c/jobs/j1/x.webm", false]);
            disk = {
                "/home/u/shared.zip": "666",
                "/c/jobs/j1/shared": true
            };
            codes = {};
            ran = [];
            files.place("/c/jobs/j1/shared", "/home/u", "/home/u/shared.zip", path => placed = path);
            tally.check("an original everyone may write: the same for its result", [placed, ran[1]], ["/home/u/shared", ["chmod", "u=rwX,g=rXw,o=rXw", "--", "/c/jobs/j1/shared"]]);
            codes = {};

            // --- open ---
            ran = [];
            said = [];
            files.open("file:///d/a%20b.pdf");
            tally.check("gio opens a file", ran, [["gio", "open", "file:///d/a%20b.pdf"]]);
            codes = {
                "gio": -1
            };
            ran = [];
            files.open("https://example.org/x");
            tally.check("no gio: xdg-open", ran.map(a => a[0]), ["gio", "xdg-open"]);
            codes = {
                "gio": 4
            };
            files.open("file:///d/a.pdf");
            codes = {
                "gio": -1,
                "xdg-open": 3
            };
            files.open("file:///d/a.pdf");
            tally.check("no app: one sentence each time", said, ["No app could open this item", "No app could open this item"]);
            codes = {};
            ran = [];
            files.open("-x");
            files.open("/d/a.pdf");
            tally.check("nothing without a scheme reaches a program", ran.length, 0);

            // --- copy ---
            // scripts/clip.py owns the selection: its job on stdin, DMS not asked
            let copied = 0;
            ran = [];
            files.copyFile("/d/a b.png", () => copied++);
            const job = JSON.parse(fed);
            tally.check("a copied file goes to the helper: its job on stdin, said only once it is taken", [ran.map(a => a.slice(0, 2)), ran[0][2].endsWith("/scripts/clip.py"), job.paths, job.image, job.offers.map(o => o.text), sent, copied], [[["python3", "-I"]], true, ["/d/a b.png"], "/d/a b.png", ["copy\nfile:///d/a%20b.png", "file:///d/a%20b.png\r\n", "/d/a b.png"], [], 1]);
            files.copyFiles(["/d/a.mp4", "/d/b.pdf"], () => copied++);
            tally.check("several files: one job, every path, no picture", [JSON.parse(fed).paths, JSON.parse(fed).image, JSON.parse(fed).offers[2].text, copied], [["/d/a.mp4", "/d/b.pdf"], "", "/d/a.mp4\n/d/b.pdf", 2]);
            // The helper says the file is gone (5): one sentence, no other way tried
            codes = {
                "python3": 5
            };
            said = [];
            ran = [];
            files.copyFile("/d/gone.png", () => copied++);
            tally.check("a file gone meanwhile: said, nothing copied", [said, ran.length, sent, copied], [["The file is gone"], 1, [], 2]);
            // No python3 (-1) or no data-control protocol (3): the older ways, DMS for one file, wl-copy for several
            codes = {
                "python3": -1
            };
            files.copyFile("/d/-a.txt", () => copied++);
            tally.check("without the helper one file goes through DMS", [sent, copied], [[["clipboard.copyFile", {
                                "filePath": "/d/-a.txt"
                            }]], 3]);
            codes = {
                "python3": 3
            };
            ran = [];
            files.copyFiles(["/d/a #1.pdf", "/d/b"], () => copied++);
            tally.check("and several through wl-copy, as one uri-list", [ran[1], copied], [["wl-copy", "--type", "text/uri-list", "--", "file:///d/a%20%231.pdf\r\nfile:///d/b\r\n"], 4]);
            files.copyFiles([], () => copied++);
            tally.check("nothing to copy: said, nothing run", [said.slice(-1), copied], [["Could not copy the file"], 4]);
            codes = {};

            // --- listing ---
            ran = [];
            found = "f\t2\tb.txt\0d\t40\tsub\0f\t3\t.hidden\0";
            files.list("/d/f", false);
            tally.check("stat, then find on one level, through a symlinked folder", ran, [["stat", "-L", "-c", "%Y", "--", "/d/f"], ["find", "-H", "/d/f", "-mindepth", "1", "-maxdepth", "1", "-printf", "%Y\\t%s\\t%f\\0"]]);
            tally.check("kept with its mtime, its folders first, its hidden entries counted", files.listings["/d/f"], {
                "stamp": "100",
                "total": 3,
                "hidden": 1,
                "entries": [{
                        "name": "sub",
                        "size": 0,
                        "folder": true
                    }, {
                        "name": "b.txt",
                        "size": 2,
                        "folder": false
                    }, {
                        "name": ".hidden",
                        "size": 3,
                        "folder": false
                    }]
            });
            ran = [];
            files.list("/d/f", false);
            tally.check("the same mtime: not read again", ran.map(a => a[0]), ["stat"]);
            stamp = "101";
            ran = [];
            files.list("/d/f", false);
            tally.check("a new mtime: read again", ran.map(a => a[0]), ["stat", "find"]);
            ran = [];
            listed = "Path = d/x.txt\nSize = 5\nAttributes = A\n";
            files.list("/d/a.zip", true);
            tally.check("an archive: 7z -slt, no password asked", [ran[1], files.listings["/d/a.zip"].total], [["7z", "l", "-slt", "-ba", "-p", "--", "/d/a.zip"], 1]);
            codes = {
                "7z": 2
            };
            listed = "";
            files.list("/d/bad.zip", true);
            tally.check("an archive 7z cannot read", files.listings["/d/bad.zip"].error, "This archive cannot be read");
            codes = {
                "find": 1
            };
            found = "";
            files.list("/d/closed", false);
            tally.check("a folder that may not be read is there all the same", [files.listings["/d/closed"].error, files.listings["/d/closed"].gone], ["This folder cannot be read", false]);
            codes = {
                "find": 1,
                "stat": 1
            };
            files.list("/d/went", false);
            tally.check("one stat finds nothing at went", files.listings["/d/went"].gone, true);
            codes = {};
            ran = [];
            files.list("relative", false);
            tally.check("only a whole path is listed", ran.length, 0);
            for (let i = 0; i < 20; i++)
                files.list("/d/many" + i, false);
            const kept = Object.keys(files.listings);
            tally.check("the last 16 paths only", [kept.length, kept.includes("/d/f"), kept[15]], [16, false, "/d/many19"]);

            // --- the row follows its file ---
            const d = real.createObject(h);
            d.files.runner = h.fake;
            d.shelfItems.append(d.item({
                "kind": "pdf",
                "title": "a.pdf",
                "url": "file:///d/a.pdf"
            }));
            const id = d.shelfItems.get(0).id;
            disk = {
                "/d/a.pdf": true
            };
            d.rename(d.shelfItems, id, "été 2026.png");
            const row = d.shelfItems.get(0);
            tally.check("renamed: url, title, kind, picture", [row.url, row.title, row.kind, row.src], ["file:///d/%C3%A9t%C3%A9%202026.png", "été 2026.png", "image", "file:///d/%C3%A9t%C3%A9%202026.png"]);
            tally.check("the store's item follows too: its saved path and name", [d.shelfItems === d.store.items, row.path, row.name], [true, "/d/été 2026.png", "été 2026.png"]);
            d.destroy();

            // --- the face ---
            const before = ToastService.shown;
            daemon.rename(daemon.shelfItems, daemon.shelfItems.get(0).id, "other.png");
            tally.check("a made-up row has no file to rename", ToastService.shown, before + 1);
            face.select(2);
            face.rest(0);
        }, () => {
            tally.check("a click pins the pane: resting elsewhere leaves it", [face.pinned, face.it?.id], [true, daemon.shelfItems.get(2).id]);
            tally.check("F2 turns the row into a field", [key(Qt.Key_F2), face.renaming], [true, daemon.shelfItems.get(2).id]);
            tally.check("keys the field lets through go nowhere", [key(Qt.Key_Delete), daemon.shelfItems.count], [true, 6]);
            tally.check("Esc ends the rename and is kept", [key(Qt.Key_Escape), face.renaming], [true, null]);
            daemon.tab = "clipboard";
            tally.check("another tab: nothing pinned", face.pinned, false);
            daemon.tab = "shelf";
            daemon.files.listings = {
                "/d/Projets": {
                    "stamp": "1",
                    "total": 1,
                    "entries": [{
                            "name": "a.txt",
                            "size": 1,
                            "folder": false
                        }]
                }
            };
            daemon.shelfItems.insert(0, daemon.item({
                "kind": "folder",
                "title": "Projets",
                "url": "file:///d/Projets"
            }));
            face.select(0);
        }, () => {
            tally.check("a folder row shows its listing", [face.listPath, face.listing?.total], ["/d/Projets", 1]);
            // The pane's listing goes away under the next row without a TypeError
            face.select(1);
        }, () => {
            tally.check("another row: no listing", face.listing, null);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
