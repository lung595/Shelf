import QtQuick
import qs.Common
import "../core/Catalogue.js" as Catalogue
import "../core/Music.js" as Music

// Which of the Catalogue's tools are installed, and the install button behind a greyed tile.
// One probe at load and one after each install, so nothing polls. Also starts every
// process the shelf runs (spawn), through an injectable runner: a test gives runner a fake
// that plays the program, the shell uses Quickshell's Process.
QtObject {
    id: root

    // { spawn(argv, on) -> { kill() } }; on: { stdout(text), stderr(text), exit(code), chunks, input }.
    // input is text for the program's stdin, so data never rides in argv. keep: stdin stays open
    // and the handle gains write(text), for a worker that answers line after line. null = Process
    property var runner: null
    // tool -> true for each one found; replaced whole by each probe, so bindings on has() follow it.
    // null until the first probe answers: nothing is greyed before Shelf knows
    property var present: null
    property bool probing: false
    // Package being installed, ALL for every missing one at once, "" when idle; why the last
    // install failed, "" when it did not
    readonly property string all: "*"
    property string installing: ""
    property string installError: ""
    readonly property var tools: Object.keys(Catalogue.pkgs)
    // The system's language and English (core/Catalogue.js langs): tesseract counts as there
    // only with each of them, and Install brings them with it
    property string langs: ""
    // The languages typed in the "Text languages" setting, as tesseract's codes ("jpn+vie"):
    // the Tools page offers those that are not there
    property string typed: ""
    // The scripts Live Text met in pictures since Shelf started (core/Ocr.js scripts), in that
    // order: the Tools page lists their language packs
    property var scripts: []
    // The package manager the probe found (Catalogue.managers), "" for none Install knows
    readonly property string manager: present === null ? "" : Catalogue.manager(name => present[name] === true)
    // Packages with a command the probe did not find, each once, in the catalogue's order; only
    // those the manager can install, as Install all takes them
    readonly property var missing: present === null ? [] : tools.filter(tool => !has(tool)).map(tool => Catalogue.pkgs[tool]).filter((pkg, i, all) => all.indexOf(pkg) === i && can(pkg))

    signal installed(string pkg, bool ok)

    // tesseract without one of the languages set is missing too, so Install brings its pack. A
    // probe that listed no language at all (an old tesseract, a test) greys nothing for that.
    function has(tool) {
        if (present?.[tool] !== true)
            return false;
        return tool !== "tesseract" || !Object.keys(present).some(name => name.startsWith("lang:")) || Catalogue.langs(langs).split("+").every(code => present["lang:" + code] === true);
    }

    // Whether Install can bring a package (by its Catalogue name): a manager was found and names it
    function can(pkg) {
        return Catalogue.nameFor(manager, pkg) !== null;
    }

    // A package as the manager names it, for the words; the Catalogue's name without a manager
    function nameOf(pkg) {
        return Catalogue.nameFor(manager, pkg) ?? pkg;
    }

    // mpv-mpris's bridge as the probe found it (core/Music.js scripts), "" for none: mpv loads
    // it by its path, since Shelf's mpv reads none of the user's scripts by itself
    readonly property string mprisScript: Object.keys(present ?? {}).find(name => name.startsWith("mpris:"))?.slice(6) ?? ""

    // One sh for every tool and package manager: the script is fixed, the names travel as its
    // arguments. Then tesseract's languages, one "lang:fra" line each, "zbar:nodbus" when
    // zbarimg knows that option (core/Ocr.js codeArgv), "geo:handler" when an app opens
    // geo: addresses (a map), and mpv-mpris, which is a file and no command: the first place
    // it is found at, as "mpris:<path>". The mkfs tools live in sbin, which Debian keeps out
    // of a user's PATH
    function probe() {
        probing = true;
        const found = {};
        spawn(["sh", "-c", "PATH=$PATH:/usr/sbin:/sbin; for t; do command -v \"$t\" >/dev/null 2>&1 && echo \"$t\"; done; tesseract --list-langs 2>/dev/null | sed 's/^/lang:/'; zbarimg --help 2>/dev/null | grep -q -- --nodbus && echo zbar:nodbus; [ -n \"$(xdg-mime query default x-scheme-handler/geo 2>/dev/null)\" ] && echo geo:handler; for f in " + Music.scripts.join(" ") + "; do [ -f \"$f\" ] && echo mpv-mpris && echo \"mpris:$f\" && break; done; true", "sh"].concat(tools, Catalogue.managers), {
            "stdout": line => found[line.trim()] = true,
            "exit": () => {
                present = found;
                probing = false;
            }
        });
    }

    // As dankSoftwareDepot's Backend.qml installRequirement: pkexec asks for the password, 126/127
    // means it was refused; the probe, not the exit code, says what is there afterwards.
    // Only a package the Catalogue names and the manager can install, so a caller cannot install
    // anything else.
    function install(pkg) {
        if (installing !== "" || !can(pkg))
            return false;
        return put(pkg, [pkg]);
    }

    // tesseract's language packs, by their codes ("jpn", "osd"), in one run, so one password
    // prompt: Live Text's offer and the Tools page. While they come, installing is the first
    // one's package (Catalogue.langpack)
    function installLangs(codes) {
        const names = (codes ?? []).map(Catalogue.langpack);
        if (installing !== "" || names.length === 0 || !names.every(can))
            return false;
        return put(names[0], names);
    }

    function saw(script) {
        if (script !== "" && !scripts.includes(script))
            scripts = scripts.concat([script]);
    }

    // Every missing package in one run, so one password prompt. The manager installs all of them or
    // none: one package it cannot find fails the lot, and the buttons one by one remain.
    function installAll() {
        if (installing !== "" || missing.length === 0)
            return false;
        return put(all, missing);
    }

    function put(what, names) {
        // With what a tool needs beside it (tesseract's languages), in the same password prompt
        const argv = Catalogue.installArgv(manager, names, langs);
        if (argv === null)
            return false;
        installing = what;
        installError = "";
        spawn(argv, {
            "exit": code => {
                installing = "";
                if (code !== 0)
                    installError = code === 126 || code === 127 ? I18n.trFor("shelf", "The authorisation was refused.") : I18n.trFor("shelf", "The installation failed.");
                installed(what, code === 0);
                probe();
            }
        });
        return true;
    }

    function spawn(argv, on) {
        return (runner ?? builtin).spawn(argv, on);
    }

    readonly property var builtin: ({
            "spawn": (argv, on) => {
                // Both streams are always read, so a tool's messages (file names) never reach the journal
                const p = Qt.createQmlObject("import Quickshell.Io\nProcess { stdout: SplitParser { splitMarker: " + (on.chunks ? "\"\"" : "\"\\n\"") + " }\nstderr: SplitParser {} }", root, "shelf-run");
                let ended = false;
                const end = code => {
                    if (ended)
                        return;
                    ended = true;
                    on.exit && on.exit(code);
                    p.destroy();
                };
                p.stdout.read.connect(text => on.stdout && on.stdout(text));
                p.stderr.read.connect(text => on.stderr && on.stderr(text));
                p.exited.connect(code => end(code));
                // Written once the program runs, then stdin closes so the program sees the end
                if (on.input !== undefined) {
                    p.stdinEnabled = true;
                    p.started.connect(() => {
                        p.write(on.input);
                        p.stdinEnabled = false;
                    });
                }
                // A kept worker: what is written before it runs waits for it
                let waiting = on.keep ? [] : null;
                if (on.keep) {
                    p.stdinEnabled = true;
                    p.started.connect(() => {
                        waiting.forEach(text => p.write(text));
                        waiting = null;
                    });
                }
                // A program that fails to start never sends exited; one that ran sends it before this lands
                p.runningChanged.connect(() => {
                    if (!p.running)
                        Qt.callLater(() => end(-1));
                });
                // Added to the inherited environment
                if (on.env)
                    p.environment = on.env;
                p.command = argv;
                p.running = true;
                return {
                    "kill": () => {
                        if (!ended)
                            p.signal(15);
                    },
                    "write": text => {
                        if (ended || !on.keep)
                            return;
                        waiting ? waiting.push(text) : p.write(text);
                    }
                };
            }
        })

    Component.onCompleted: probe()
}
