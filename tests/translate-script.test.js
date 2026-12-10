// scripts/translate.py itself, with the system's python and a made-up argostranslate package in
// its place (so -I is left out here, and nothing is installed or downloaded): wrong usage ends
// with 2, status names the models on the disk, serve answers each paragraph then the whole,
// keeps empty lines, refuses a text too long and a pair with no model, ends when stdin does,
// and never prints the text on stderr. model and install run against a made-up index, a
// made-up dms dl and a made-up venv and pip: their progress lines are the ones
// core/Translate.js reads, each failure has its exit code, and a download or an install that
// fails or is cancelled (SIGTERM) leaves no half file and no half venv.
// Run from the plugin root: gjs tests/translate-script.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const T = load("Translate.js");
const { GLib, Gio } = imports.gi;

const script = GLib.path_get_dirname(GLib.path_get_dirname(GLib.canonicalize_filename(imports.system.programPath, GLib.get_current_dir()))) + "/scripts/translate.py";
const tmp = GLib.dir_make_tmp("shelf-translate-XXXXXX");
const home = tmp + "/home";
const write = (path, text) => {
    GLib.mkdir_with_parents(GLib.path_get_dirname(path), 0o700);
    GLib.file_set_contents(path, text);
};
// The stand-in: it "translates" by naming the pair and shouting the text
write(tmp + "/stub/argostranslate/__init__.py", "");
write(tmp + "/stub/argostranslate/translate.py", "def translate(text, src, dst):\n    if 'boom' in text:\n        raise RuntimeError(text)\n    return '[' + src + '>' + dst + '] ' + text.upper()\n");
// Its index offers en→fr, de→en and one model with a link that is not https; installing a
// model writes its metadata, as Argos does. The download itself is played here too, STUB_NET
// says how: whole (the default), broken half way ("cut") or never ending ("hang")
// dms dl, which writes the model: whole (the default), half then failing ("cut"), or a first
// part then never ending ("hang"); each part in one write, so its size is never seen by halves
write(tmp + "/stub/bin/dms", `#!/usr/bin/env python3
import os, sys, time
args = sys.argv[1:]
assert args[:2] == ["dl", "--timeout"] and args[-2] == "--" and args[-1].startswith("https://stub.invalid/"), args
NET = os.environ.get("STUB_NET", "")
fd = os.open(args[args.index("-o") + 1], os.O_WRONLY | os.O_CREAT | os.O_TRUNC)
os.write(fd, args[-1].encode() + b"x" * (1000 if NET == "hang" else 500000 if NET == "cut" else 1000000))
if NET == "cut":
    sys.exit(1)
if NET == "hang":
    time.sleep(30)
`);
GLib.chmod(tmp + "/stub/bin/dms", 0o755);
write(tmp + "/stub/argostranslate/package.py", `import json, os
NET = os.environ.get("STUB_NET", "")
class Offered:
    def __init__(self, src, dst, link):
        self.from_code, self.to_code, self.links = src, dst, [link]
def update_package_index():
    if NET == "down":
        raise OSError("no network")
def get_available_packages():
    return [Offered("en", "fr", "https://stub.invalid/en_fr"), Offered("de", "en", "https://stub.invalid/de_en"), Offered("es", "en", "http://stub.invalid/es_en"), Offered("en", "es", "https://stub.invalid/en_es")]
def install_from_path(path):
    with open(path, "rb") as f:
        src, dst = f.read(64).split(b"x")[0].decode().rsplit("/", 1)[1].split("_")
    folder = os.path.join(os.environ["ARGOS_PACKAGES_DIR"], src + "_" + dst)
    os.makedirs(folder)
    with open(os.path.join(folder, "metadata.json"), "w") as f:
        json.dump({"from_code": src, "to_code": dst}, f)
`);
// The venv is a folder whose python is a shell script: as pip it names three packages, then
// ends well, fails ("fail") or never ends ("hang") as STUB_PIP says; as anything else it is
// the system's python without -I, so the made-up argostranslate is still the one it finds
write(tmp + "/stub/venv.py", `import os
def create(target, with_pip=False):
    os.makedirs(os.path.join(target, "bin"))
    python = os.path.join(target, "bin", "python")
    with open(python, "w") as f:
        f.write("""#!/bin/sh
shift
if [ "$1" = -m ]; then
    echo "Collecting argostranslate"
    echo "  Downloading argostranslate.whl"
    echo "Collecting torch"
    case "$STUB_PIP" in fail) exit 1 ;; hang) exec sleep 30 ;; esac
    echo "Collecting spacy"
    exit 0
fi
exec python3 -B "$@"
""")
    os.chmod(python, 0o755)
`);
write(home + "/data/packages/translate-en_fr-1_9/metadata.json", JSON.stringify({ "from_code": "en", "to_code": "fr" }));
write(home + "/data/packages/broken/metadata.json", "not json");

function start(args, env) {
    const launcher = new Gio.SubprocessLauncher({ "flags": Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE });
    launcher.setenv("PYTHONPATH", tmp + "/stub", true);
    launcher.setenv("PATH", tmp + "/stub/bin:" + GLib.getenv("PATH"), true);
    for (const name in env ?? {})
        launcher.setenv(name, env[name], true);
    return launcher.spawnv(["python3", "-B", script].concat(args));
}
function run(args, input, env) {
    const p = start(args, env);
    const [, out, err] = p.communicate_utf8(input ?? "", null);
    return { out, err, "code": p.get_exit_status() };
}
const lines = out => out.trim().split("\n").map(l => JSON.parse(l));

eq("wrong usage: exit 2, nothing on stdout", [run([]), run(["serve"]), run(["serve", "relative"]), run(["nothing", home]), run(["model", home, "en"]), run(["install", home, "en", "../x"]), run(["model", home, "EN", "fr"])].map(r => [r.code, r.out]), Array(7).fill([2, ""]));
eq("status: the engine and the models on the disk, a broken one left out", lines(run(["status", home]).out), [{ "engine": true, "pairs": [["en", "fr"]] }]);

const ask = (id, from, to, text) => JSON.stringify({ id, from, to, text }) + "\n";
const secretish = "The quick brown fox";
const r = run(["serve", home], ask(1, "en", "fr", secretish + "\n\nSecond paragraph") + "not json\n" + ask(2, "de", "fr", "Guten Tag zusammen") + ask(3, "en", "fr", "x".repeat(5001)) + ask(4, "en", "fr", "boom goes this one") + ask(5, "en", "fr", "still here"));
eq("serve: ready, each paragraph, then the whole; empty lines kept; junk skipped; no model, too long and a failure said; it goes on", lines(r.out), [
    { "ready": true, "pairs": [["en", "fr"]] },
    { "id": 1, "part": "[en>fr] THE QUICK BROWN FOX" }, { "id": 1, "part": "" }, { "id": 1, "part": "[en>fr] SECOND PARAGRAPH" },
    { "id": 1, "ok": true, "text": "[en>fr] THE QUICK BROWN FOX\n\n[en>fr] SECOND PARAGRAPH" },
    { "id": 2, "ok": false, "error": "model" },
    { "id": 3, "ok": false, "error": "huge" },
    { "id": 4, "ok": false, "error": "failed" },
    { "id": 5, "part": "[en>fr] STILL HERE" }, { "id": 5, "ok": true, "text": "[en>fr] STILL HERE" }]);
eq("it ends with stdin, and stderr never holds a text", [r.code, r.err.includes("fox"), r.err.toLowerCase().includes("boom goes"), r.err.trim()], [0, false, false, "translate.py: RuntimeError"]);
eq("a line break inside a text travels in one line", lines(run(["serve", home], ask(9, "en", "fr", "a\u2028b")).out)[1], { "id": 9, "part": "[en>fr] A\u2028B" });

// --- model and install, nothing real fetched ---------------------------------------------------

const has = path => GLib.file_test(path, GLib.FileTest.EXISTS);
const part = at => at + "/data/download.argosmodel";
const pairsOf = at => lines(run(["status", at]).out)[0].pairs;
const steps = out => out.trim().split("\n").map(l => T.progress(l));
// Cancel: SIGTERM once the script said `line`; [exit code, what it had said]
function cancel(args, env, line) {
    const p = start(args, env);
    const out = new Gio.DataInputStream({ "base_stream": p.get_stdout_pipe() });
    const said = [];
    while (said[said.length - 1] !== line) {
        const [got] = out.read_line_utf8(null);
        if (got === null)
            break;
        said.push(got);
    }
    p.send_signal(15);
    p.wait(null);
    return [p.get_exit_status(), said];
}

let r2 = run(["model", home, "de", "fr"]);
eq("model: through English, only the model that is missing comes, each line one core/Translate.js reads", [r2.code, steps(r2.out).every(s => s !== null), steps(r2.out).map(s => s.step).filter((s, i, all) => s !== all[i - 1]), steps(r2.out).filter(s => s.step === "model" && s.total > 0).map(s => s.share).pop(), r2.out.includes("en_fr")],
   [0, true, ["model", "finish"], 1, false]);
eq("status then names the new model, and no half download is left", [pairsOf(home), has(part(home))], [[["de", "en"], ["en", "fr"]], false]);
eq("no model for that pair, or a link that is not https: exit 4; no index: exit 3", [run(["model", home, "ja", "fr"]).code, run(["model", home, "es", "fr"]).code, run(["model", home, "en", "es"], "", { "STUB_NET": "down" }).code], [4, 4, 3]);
r2 = run(["model", home, "en", "es"], "", { "STUB_NET": "cut" });
eq("a download cut half way: exit 3, the half file gone, no new model", [r2.code, has(part(home)), pairsOf(home).length, steps(r2.out).every(s => s !== null)], [3, false, 2, true]);
const [code, said] = cancel(["model", home, "en", "es"], { "STUB_NET": "hang" }, "P model 1026 -1");
eq("a download cancelled: exit 1, the half file gone, no new model", [code, said, has(part(home)), pairsOf(home).length], [1, ["P model -1 -1", "P model 1026 -1"], false, 2]);

const fresh = tmp + "/fresh";
r2 = run(["install", fresh, "en", "fr"]);
eq("install: the venv, the engine counted package by package and never full before pip ends, then the model", [r2.code, steps(r2.out).every(s => s !== null), steps(r2.out).map(s => s.step).filter((s, i, all) => s !== all[i - 1]), steps(r2.out).filter(s => s.step === "engine").map(s => s.done), has(fresh + "/venv/bin/python"), has(part(fresh))],
   [0, true, ["venv", "engine", "model", "finish"], [0, 1, 2, 3], true, false]);
eq("the folder is the user's alone, and status names the model", [Gio.File.new_for_path(fresh).query_info("unix::mode", 0, null).get_attribute_uint32("unix::mode") & 0o777, pairsOf(fresh)], [0o700, [["en", "fr"]]]);
const failed = tmp + "/failed";
r2 = run(["install", failed, "en", "fr"], "", { "STUB_PIP": "fail" });
eq("pip failed: exit 3, no venv left by halves, no model asked for", [r2.code, has(failed + "/venv"), steps(r2.out).some(s => s.step === "model")], [3, false, false]);
const stopped = tmp + "/stopped";
const [code2, said2] = cancel(["install", stopped, "en", "fr"], { "STUB_PIP": "hang" }, "P engine 2 60");
eq("an install cancelled while pip runs: exit 1, no venv left", [code2, said2[0], has(stopped + "/venv")], [1, "P venv -1 -1", false]);
r2 = run(["install", stopped, "en", "fr"]);
eq("the next install starts again from nothing and ends well", [r2.code, pairsOf(stopped)], [0, [["en", "fr"]]]);
eq("an install toward the same language fetches no model", [run(["install", tmp + "/same", "fr", "fr"]).code, pairsOf(tmp + "/same")], [0, []]);

GLib.spawn_command_line_sync("rm -rf -- " + tmp);
done();
