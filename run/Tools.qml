import QtQuick
import qs.Common
import "../core/Catalogue.js" as Catalogue

// Which of the Catalogue's tools are installed, and the install button behind a greyed tile.
// One probe at load and one after each install, so nothing polls. Also starts every
// process the shelf runs (spawn), through an injectable runner: a test gives runner a fake
// that plays the program, the shell uses Quickshell's Process.
QtObject {
    id: root

    // { spawn(argv, on) -> { kill() } }; on: { stdout(text), stderr(text), exit(code), chunks, input }.
    // input is text for the program's stdin, so data never rides in argv. null = Process
    property var runner: null
    // tool -> true for each one found; replaced whole by each probe, so bindings on has() follow it.
    // null until the first probe answers: nothing is greyed before Shelf knows
    property var present: null
    property bool probing: false
    // Package being installed, "" when idle; why the last install failed, "" when it did not
    property string installing: ""
    property string installError: ""
    readonly property var tools: Object.keys(Catalogue.pkgs)

    signal installed(string pkg, bool ok)

    function has(tool) {
        return present?.[tool] === true;
    }

    // One sh for every tool: the script is fixed, the names travel as its arguments
    function probe() {
        probing = true;
        const found = {};
        spawn(["sh", "-c", "for t; do command -v \"$t\" >/dev/null 2>&1 && echo \"$t\"; done", "sh"].concat(tools), {
            "stdout": line => found[line.trim()] = true,
            "exit": () => {
                present = found;
                probing = false;
            }
        });
    }

    // As dankSoftwareDepot's Backend.qml installRequirement: pkexec asks for the password, 126/127
    // means it was refused; the probe, not the exit code, says what is there afterwards.
    // Only a package the Catalogue names, so a caller cannot install anything else.
    function install(pkg) {
        if (installing !== "" || !Object.values(Catalogue.pkgs).includes(pkg))
            return false;
        installing = pkg;
        installError = "";
        // With what the tool needs beside it (tesseract's languages), in the same password prompt
        spawn(["pkexec", "dnf", "install", "-y", pkg].concat(Catalogue.extras[pkg] ?? []), {
            "exit": code => {
                installing = "";
                if (code !== 0)
                    installError = code === 126 || code === 127 ? I18n.trFor("shelf", "The authorisation was refused.") : I18n.trFor("shelf", "The installation failed.");
                installed(pkg, code === 0);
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
                // A program that fails to start never sends exited; one that ran sends it before this lands
                p.runningChanged.connect(() => {
                    if (!p.running)
                        Qt.callLater(() => end(-1));
                });
                p.command = argv;
                p.running = true;
                return {
                    "kill": () => {
                        if (!ended)
                            p.signal(15);
                    }
                };
            }
        })

    Component.onCompleted: probe()
}
