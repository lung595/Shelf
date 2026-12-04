import QtQuick
import qs.Common
import qs.Services
import "ui"

// Ctrl+V in the face puts what the clipboard holds now on the shelf, read from the live
// selection (a fake runner plays wl-paste), never from DMS's history: copied files land as a
// drop of them would (a video is referenced, never read; a portal path lands as its real file;
// a file gone or unreadable is counted and said), a picture's bytes go straight to the cache
// file, a text lands as a dropped text, a secret never lands. The same selection pasted twice
// only points at its rows. From the Clipboard tab the tab stays and a toast says what landed;
// an opened search, a rename and a held key leave the shelf alone. Made-up names only.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    readonly property string token: "ghp_" + "Kq4".repeat(12)
    // What the fake wl-paste answers: its exit code and types, then the read's code and text
    property int code: 0
    property string types: ""
    property int readCode: 0
    // What the picture's save (wl-paste into the cache file) exits with
    property int saveCode: 0
    property string content: ""
    // The portal's host paths and the files' state, as the two small programs print them
    property string hosts: ""
    property string checks: ""
    // Every argv the files runner and the store's runner got, and what the store wrote
    property var ran: []
    property var stored: []
    property var written: []
    property var finish: null

    QtObject {
        id: dms
        signal clipboardStateUpdate(var data)
        property var log: []
        function sendRequest(method, params, callback) {
            log.push(method);
            callback({
                "result": {}
            });
        }
    }

    ShelfDaemon {
        id: daemon
        mock: false
        dms: dms
        tab: "shelf"
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    function paste(more) {
        const event = Object.assign({
            "key": Qt.Key_V,
            "modifiers": Qt.ControlModifier,
            "accepted": false
        }, more ?? {});
        face.key(event);
        return event.accepted;
    }
    function copied(types, content) {
        h.types = types.join("\n") + "\n";
        h.content = content ?? "";
        h.code = 0;
        h.readCode = 0;
        h.ran = [];
        h.stored = [];
        h.written = [];
        // A new selection: the watcher counts it
        daemon.selection.serial++;
    }
    function paths() {
        const out = [];
        for (let i = 0; i < daemon.store.items.count; i++)
            out.push(daemon.store.items.get(i).path);
        return out;
    }
    function toast() {
        return ToastService.said[ToastService.said.length - 1].trim();
    }
    readonly property var manager: ["x-special/gnome-copied-files", "text/uri-list", "text/plain"]

    readonly property var steps: [() => {
            // The test's pretend disk: a picture drawn from there may be missing (tests/qml/run.sh)
            daemon.store.cacheRoot = "/d/cache";
            daemon.store.runner = (argv, input, done) => {
                h.stored.push(argv);
                if (input !== null)
                    h.written.push(input);
                done(argv[0] === "sh" ? h.saveCode : 0, argv[0] === "stat" ? "30 regular file" : "");
            };
            daemon.files.runner = (argv, done) => {
                h.ran.push(argv);
                if (argv[0] === "timeout")
                    return done(h.code, h.code === 0 ? h.types : "");
                if (argv[0] === "python3")
                    return done(0, h.hosts);
                if (argv[2].startsWith("for p;"))
                    return done(0, h.checks);
                done(h.readCode, h.content);
            };
            tally.check("the watcher runs, so two pastes of one selection can be told", daemon.selection.live, true);

            // --- files: a file manager's copy of a video and a PDF ---
            copied(h.manager, "file:///d/made%20up%20%231.mp4\r\nfile:///d/other.pdf\r\n");
            h.checks = "ok\nok\n";
            const toasts = ToastService.shown;
            tally.check("Ctrl+V on the Shelf tab is taken", paste(), true);
            tally.check("the types, the list, then one check of the files: the video itself is never read", h.ran, [["timeout", "5", "wl-paste", "--list-types"], ["sh", "-c", "exec 3>&1; s=$({ { timeout 10 wl-paste \"$@\"; echo $? >&4; } | head -c 1048577 >&3; } 4>&1); exit \"${s:-1}\"", "sh", "--no-newline", "--type", "text/uri-list"], ["sh", "-c", "for p; do if [ -r \"$p\" ]; then echo ok; elif [ -e \"$p\" ]; then echo denied; else echo gone; fi; done", "sh", "/d/made up #1.mp4", "/d/other.pdf"]]);
            tally.check("each file lands as itself, referenced where it is: nothing written, DMS not asked; several rows are counted in a toast, only the first being selected", [paths(), h.written, dms.log.includes("clipboard.getEntry"), ToastService.shown - toasts, toast(), daemon.pasting], [["/d/other.pdf", "/d/made up #1.mp4"], [], false, 1, "2 files put on the shelf", false]);
            copied(h.manager, "file://localhost/d/alone.txt\r\n");
            h.checks = "ok\n";
            const one = ToastService.shown;
            paste();
            tally.check("one file on the Shelf tab: its row is the message, no toast; file://localhost/ is this computer", [paths()[0], ToastService.shown - one], ["/d/alone.txt", 0]);
            daemon.store.remove(daemon.store.items.get(0).id);
            copied(h.manager, "file:///d/made%20up%20%231.mp4\r\nfile:///d/other.pdf\r\n");
            h.checks = "ok\nok\n";
            paste();
            tally.check("pasted again: nothing added, the rows there say so", [daemon.store.items.count, daemon.here.length], [2, 2]);

            // --- a sandboxed app's copy: the portal's stand-in lands as the real file ---
            copied(h.manager, "copy\nfile:///run/user/1000/doc/EpU8Rt0J/made%20up.mkv");
            h.hosts = "/home/u/Videos/made up.mkv\0";
            h.checks = "ok\n";
            paste();
            tally.check("a portal path is asked for its real file, which lands", [h.ran[2].slice(0, 3).concat(h.ran[2].slice(4)), h.ran[3].slice(4), paths()[0]], [["python3", "-I", "-c", "/run/user/1000/doc/EpU8Rt0J/made up.mkv"], ["/home/u/Videos/made up.mkv"], "/home/u/Videos/made up.mkv"]);

            // --- a file gone, one unreadable, a link ---
            copied(h.manager, "file:///d/here.txt\r\nfile:///d/gone.txt\r\nfile:///d/locked.txt\r\nhttps://example.org/made-up\r\n");
            h.checks = "ok\ngone\ndenied\n";
            let before = ToastService.shown;
            let errors = ToastService.errors.length;
            paste();
            tally.check("the file there and the link land; the others are said in one toast, not added", [daemon.store.items.count, paths()[1], h.written, ToastService.shown - before, toast(), ToastService.errors.length - errors], [5, "/d/here.txt", ["https://example.org/made-up"], 1, "2 files put on the shelf · 1 gone · 1 unreadable", 0]);
            copied(h.manager, "file:///d/here.txt\r\nfile:///d/gone.txt\r\nfile:///d/locked.txt\r\n");
            before = ToastService.shown;
            paste();
            tally.check("copied again: nothing new, still one toast", [daemon.store.items.count, ToastService.shown - before, toast()], [5, 1, "Already on the shelf · 1 gone · 1 unreadable"]);
            copied(h.manager, "file:///d/gone.txt\r\nfile:///d/gone2.txt\r\n");
            h.checks = "gone\ngone\n";
            before = ToastService.shown;
            paste();
            tally.check("several gone, nothing landed: counted in one toast, a failure's", [daemon.store.items.count, ToastService.shown - before, toast(), ToastService.errors.slice(-1), daemon.pasting], [5, 1, "2 files are gone", ["2 files are gone"], false]);
            copied(h.manager, "file:///d/locked.txt\r\n");
            h.checks = "denied\n";
            paste();
            tally.check("no permission, nothing landed: a failure's toast", [daemon.store.items.count, ToastService.errors.slice(-1)], [5, ["No permission to read this file"]]);
            copied(h.manager, "file:///d/gone.txt\r\nfile:///d/locked.txt\r\nfile:///d/locked2.txt\r\n");
            h.checks = "gone\ndenied\ndenied\n";
            before = ToastService.shown;
            paste();
            tally.check("gone and unreadable, nothing landed: one failure's toast", [ToastService.shown - before, ToastService.errors.slice(-1)], [1, ["1 gone · 2 unreadable"]]);
        }, () => {
            // --- a picture: a browser's copy ---
            copied(["text/html", "image/png"]);
            paste();
            const save = h.stored.find(a => a[0] === "sh");
            tally.check("a picture's bytes go from wl-paste straight to a private cache file: none crosses QML", [h.ran, save.slice(0, 3), save[3] === paths()[0], /^\/d\/cache\/i\w+-image-\d{8}-\d{6}\.png$/.test(save[3]), save.slice(4), h.written, daemon.store.items.get(0).kind], [[["timeout", "5", "wl-paste", "--list-types"]], ["sh", "-c", "umask 077; set -C; timeout 30 wl-paste \"$@\" > \"$0\" && [ -s \"$0\" ]"], true, true, ["--type", "image/png"], [], "image"]);
            paste();
            tally.check("the same picture pasted again is not added twice", [daemon.store.items.count, daemon.here], [6, [daemon.store.items.get(0).id]]);
            daemon.selection.serial++;
            paste();
            tally.check("another copy of a picture is a new one", daemon.store.items.count, 7);

            // --- a picture whose save fails: wl-paste timed out, or read nothing ---
            copied(["image/png"]);
            h.saveCode = 1;
            let shown = ToastService.shown;
            paste();
            tally.check("a picture that could not be saved: no row, nothing left waiting, one failure's toast, the key free again", [daemon.store.items.count, daemon.waiting, ToastService.shown - shown, ToastService.errors.slice(-1), daemon.pasting], [7, [], 1, ["Could not add to the shelf"], false]);
            h.saveCode = 0;
            h.stored = [];
            shown = ToastService.shown;
            paste();
            tally.check("the same selection pasted again is tried again, not called already there", [daemon.store.items.count, h.stored.some(a => a[0] === "sh"), ToastService.shown - shown], [8, true, 0]);
            daemon.store.remove(daemon.store.items.get(0).id);

            // --- the password-manager watch off: the selections are still counted ---
            daemon.settings = Object.assign({}, daemon.settings, {
                "detectPasswordManagers": false
            });
            copied(["image/png"]);
            paste();
            paste();
            tally.check("with the watch off a picture pasted twice still lands once", [daemon.selection.live, daemon.selection.secrets, daemon.store.items.count], [true, false, 8]);
            daemon.store.remove(daemon.store.items.get(0).id);
            daemon.settings = Object.assign({}, daemon.settings, {
                "detectPasswordManagers": true
            });

            // --- a slow save: the face says the key was heard ---
            let saved = null;
            const quick = daemon.store.runner;
            daemon.store.runner = (argv, input, done) => argv[0] === "sh" ? (h.stored.push(argv), saved = done) : quick(argv, input, done);
            copied(["image/png"]);
            paste();
            paste();
            tally.check("while the picture is written the key waits: one save, no row yet", [daemon.pasting, face.pasteSlow, daemon.store.items.count, h.stored.filter(a => a[0] === "sh").length], [true, false, 7, 1]);
            h.finish = () => {
                daemon.store.runner = quick;
                saved(0, "");
            };
        }, () => {
            tally.check("past a moment the thin line shows", face.pasteSlow, true);
            h.finish();
            tally.check("the row landed: the line leaves", [daemon.pasting, face.pasteSlow, daemon.store.items.count], [false, false, 8]);
            daemon.store.remove(daemon.store.items.get(0).id);
        }, () => {
            // --- text ---
            copied(["text/plain;charset=utf-8", "text/plain", "text/html"], "made up note");
            paste();
            tally.check("a text lands as a dropped text, read under its UTF-8 type", [h.ran[1].slice(-1), h.written, daemon.store.items.count], [["text/plain;charset=utf-8"], ["made up note"], 8]);

            // --- secrets ---
            copied(["text/plain", "x-kde-passwordManagerHint"], "made up pass phrase");
            paste();
            tally.check("a password manager's copy is not even read", [h.ran, daemon.store.items.count, toast()], [[["timeout", "5", "wl-paste", "--list-types"]], 8, "A secret is never put on the shelf"]);
            copied(["text/plain"], h.token);
            paste();
            tally.check("a token is held, never written nor shelved", [daemon.store.items.count, h.written, daemon.secrets.items.count, toast()], [8, [], 1, "A secret is never put on the shelf"]);
            daemon.secrets.hold("made up pass phrase");
            copied(["text/plain"], "made up pass phrase");
            paste();
            tally.check("a held secret that no pattern knows is not shelved either", [daemon.store.items.count, h.written, daemon.secrets.items.count], [8, [], 2]);

            // --- nothing to take ---
            copied([]);
            h.code = 1;
            paste();
            tally.check("an empty clipboard: a gentle word, nothing else", [daemon.store.items.count, toast(), h.ran.length, daemon.pasting], [8, "The clipboard is empty", 1, false]);
            copied(["application/x-made-up"]);
            paste();
            tally.check("a type the shelf does not take is as nothing", [toast(), h.ran.length], ["The clipboard is empty", 1]);
            copied(["text/plain"], "  \n");
            paste();
            tally.check("blank text is as nothing", [toast(), daemon.store.items.count], ["The clipboard is empty", 8]);
            copied(["text/plain"], "x".repeat(1048577));
            paste();
            tally.check("a text past the cap stays off the shelf", [toast(), h.written, daemon.store.items.count], ["This text is too long for the shelf", [], 8]);
            copied(["text/plain"], "half");
            h.readCode = 124;
            paste();
            tally.check("an app that never answers: said, nothing added, the key is free again", [toast(), daemon.store.items.count, daemon.pasting], ["Could not read the clipboard", 8, false]);
            tally.check("and it is a failure's toast", ToastService.errors.slice(-1), ["Could not read the clipboard"]);
            copied(["text/plain"], "");
            h.readCode = 1;
            paste();
            tally.check("a read that failed with nothing is not an empty clipboard", toast(), "Could not read the clipboard");
            copied(["text/plain"], "x".repeat(1048577));
            h.readCode = 1;
            paste();
            tally.check("a read cut at the cap is too long, whatever its exit code", toast(), "This text is too long for the shelf");
            copied(h.manager, "file:///d/" + "x".repeat(1048577));
            paste();
            tally.check("a list of files past the cap is said as files, not as a text", [toast(), daemon.store.items.count], ["Too many files copied at once for the shelf", 8]);
            copied(["text/plain"], "made up");
            h.code = 124;
            let errs = ToastService.errors.length;
            paste();
            tally.check("a compositor that never lists the types: said as a failure, the key is free again", [ToastService.errors.length - errs, toast(), h.ran.length, daemon.pasting], [1, "Could not read the clipboard", 1, false]);

            // --- made-up rows shown: the real shelf is hidden, nothing lands on it ---
            copied(["text/plain"], "made up");
            daemon.mock = true;
            paste();
            daemon.mock = false;
            tally.check("with made-up rows shown the key reads nothing", [h.ran.length, daemon.store.items.count], [0, 8]);
        }, () => {
            // --- from the Clipboard tab ---
            daemon.tab = "clipboard";
        }, () => {
            copied(h.manager, "file:///d/from%20the%20other%20tab.mkv\r\n");
            h.checks = "ok\n";
            tally.check("on the Clipboard tab the key is taken too", paste(), true);
            tally.check("the file lands, a toast says so without its name, the tab stays", [paths()[0], toast(), daemon.tab], ["/d/from the other tab.mkv", "File put on the shelf", "clipboard"]);
            paste();
            tally.check("there already: said, since no row shows it", [daemon.store.items.count, toast()], [9, "Already on the shelf"]);
            copied(h.manager, "file:///d/two.mkv\r\nfile:///d/three.mkv\r\n");
            h.checks = "ok\nok\n";
            paste();
            tally.check("several files: counted", [daemon.store.items.count, toast()], [11, "2 files put on the shelf"]);
            daemon.tab = "shelf";
        }, () => {
            // --- the key is a field's ---
            copied(["text/plain"], "made up words");
            tally.check("a held key pastes once: its repeats are taken and do nothing", [paste({
                        "isAutoRepeat": true
                    }), h.ran.length], [true, 0]);
            face.wantSearch = true;
            tally.check("the search opened, even empty: the key is the field's", [paste(), h.ran.length], [false, 0]);
            face.search.text = "made";
            tally.check("words in the search: the key is the field's", [paste(), h.ran.length], [false, 0]);
            face.search.text = "";
            face.wantSearch = false;
            face.renaming = daemon.store.items.get(0).id;
            tally.check("a rename's field has the keyboard: nothing lands", [paste(), h.ran.length, daemon.store.items.count], [true, 0, 11]);
            face.renaming = null;
            face.batching = true;
            tally.check("the batch rename's field too", [paste(), h.ran.length], [true, 0]);
            face.batching = false;

            // --- a second press while the first still reads ---
            let answer = null;
            const play = daemon.files.runner;
            daemon.files.runner = (argv, done) => {
                h.ran.push(argv);
                answer = done;
            };
            paste();
            paste();
            tally.check("a second press waits for the first", [h.ran.length, daemon.pasting], [1, true]);
            daemon.files.runner = play;
            answer(0, h.types);
            tally.check("which then lands", [daemon.pasting, daemon.store.items.count, h.written], [false, 12, ["made up words"]]);
        }]

    Timer {
        property int step: 0
        interval: 400
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
