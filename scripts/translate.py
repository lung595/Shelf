#!/usr/bin/env python3
# Shelf's offline translator: installs Argos Translate in a Python of Shelf's own, downloads the
# models of a pair of languages, and translates what run/Translate.qml sends, as a kept worker.
# Everything lives under HOME_DIR (venv/ and data/); Argos is told to write nowhere else. The
# text to translate comes on stdin, never as an argument, and is never printed on stderr.
# Lines "P <step> <done> <total>" say how far an install is (core/Translate.js progress).
# Usage: translate.py install HOME_DIR FROM TO   the system's python3: venv, Argos, then the model
#        translate.py model HOME_DIR FROM TO     the venv's python: the models from FROM to TO
#        translate.py status HOME_DIR            one JSON line: {"engine": true, "pairs": [...]}
#        translate.py serve HOME_DIR             one JSON line in, JSON lines out, until stdin ends
# Exit 2: wrong usage. 3: the network failed. 4: no model for that pair. 1: anything else,
# SIGTERM (Cancel) included: an install it stops leaves no venv and no half download.
import glob
import json
import os
import re
import shutil
import signal
import subprocess
import sys

# What one request may hold, whatever the caller checked (core/Translate.js most.chars)
MOST = 5000
# About how many packages pip fetches for Argos Translate: the engine step counts against it
PACKAGES = 60
CODE = re.compile(r"^[a-z]{2}$")


def settle(home, offline):
    """Argos, pip, spaCy and stanza read these: all they write stays under HOME_DIR/data."""
    data = os.path.join(home, "data")
    os.environ.update({
        "ARGOS_PACKAGES_DIR": os.path.join(data, "packages"),
        "XDG_DATA_HOME": data,
        "XDG_CACHE_HOME": os.path.join(data, "cache"),
        "XDG_CONFIG_HOME": os.path.join(data, "config"),
        "ARGOS_DEVICE_TYPE": "cpu",
    })
    if offline:
        os.environ["HF_HUB_OFFLINE"] = "1"
    return data


def pairs(home):
    """The models on the disk, as [from, to], read from their own metadata: no Argos needed."""
    found = []
    for meta in sorted(glob.glob(os.path.join(home, "data", "packages", "*", "metadata.json"))):
        try:
            with open(meta, encoding="utf-8") as f:
                got = json.load(f)
            pair = [got["from_code"], got["to_code"]]
            if all(isinstance(c, str) and CODE.match(c) for c in pair):
                found.append(pair)
        except (OSError, ValueError, KeyError, TypeError):
            pass
    return found


def route(src, dst, have):
    """The models a translation goes through: the direct one, else through English."""
    if [src, dst] in have:
        return [[src, dst]]
    if [src, "en"] in have and ["en", dst] in have:
        return [[src, "en"], ["en", dst]]
    return None


def say(step, done=-1, total=-1):
    print("P", step, done, total, flush=True)


def install(home, src, dst):
    import venv
    os.makedirs(home, mode=0o700, exist_ok=True)
    os.chmod(home, 0o700)
    target = os.path.join(home, "venv")
    # A venv left by halves by an install that failed is made again
    shutil.rmtree(target, ignore_errors=True)
    say("venv")
    venv.create(target, with_pip=True)
    python = os.path.join(target, "bin", "python")
    say("engine", 0, PACKAGES)
    # The CPU build of torch: PyPI's own carries CUDA, several GB nobody here uses
    pip = subprocess.Popen([python, "-I", "-m", "pip", "install", "--disable-pip-version-check", "--no-cache-dir",
                            "--progress-bar", "off", "--extra-index-url", "https://download.pytorch.org/whl/cpu",
                            "argostranslate"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    seen = 0
    try:
        for line in pip.stdout:
            if line.startswith("Collecting "):
                seen += 1
                # Never full before pip ends: the count is a guess
                say("engine", min(seen, PACKAGES - 1), PACKAGES)
        failed = pip.wait() != 0
    except BaseException:
        # Cancelled (SIGTERM): pip goes too, and the venv it left by halves
        pip.kill()
        shutil.rmtree(target, ignore_errors=True)
        raise
    if failed:
        shutil.rmtree(target, ignore_errors=True)
        sys.exit(3)
    if src == dst:
        return
    sys.stdout.flush()
    os.execv(python, [python, "-I", os.path.abspath(__file__), "model", home, src, dst])


def model(home, src, dst):
    settle(home, False)
    say("model")
    import argostranslate.package as package
    try:
        package.update_package_index()
        offered = package.get_available_packages()
    except Exception:
        sys.exit(3)
    links = {(p.from_code, p.to_code): p.links[0] for p in offered if p.links}
    have = pairs(home)
    way = route(src, dst, [list(k) for k in links])
    if way is None:
        sys.exit(4)
    todo = [p for p in way if p not in have]
    os.makedirs(os.path.join(home, "data"), exist_ok=True)
    for pair in todo:
        link = links[tuple(pair)]
        # The index names where each model is; only an https link is followed
        if not link.startswith("https://"):
            sys.exit(4)
        part = os.path.join(home, "data", "download.argosmodel")
        fetch = None
        try:
            # DMS's own downloader fetches it (a model is large: an hour at most); its size is
            # not known ahead, so the bytes come in counted on the disk, then the whole at the end
            fetch = subprocess.Popen(["dms", "dl", "--timeout", "3600", "--user-agent", "argospm", "-o", part, "--", link],
                                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            last = 0
            while True:
                try:
                    fetch.wait(timeout=0.25)
                    break
                except subprocess.TimeoutExpired:
                    pass
                done = os.path.getsize(part) if os.path.exists(part) else 0
                if done != last:
                    say("model", done)
                    last = done
            if fetch.returncode != 0:
                sys.exit(3)
            done = os.path.getsize(part)
            say("model", done, done)
            package.install_from_path(part)
        except OSError:
            sys.exit(3)
        finally:
            if fetch is not None and fetch.poll() is None:
                fetch.kill()
                fetch.wait()
            if os.path.exists(part):
                os.remove(part)
    # One word now: what Argos fetches at its first translation (a sentence splitter) comes
    # while the network is there, and the worker never needs it again
    say("finish")
    import argostranslate.translate as translate
    try:
        translate.translate("Hello.", src, dst)
    except Exception:
        sys.exit(3)


def status(home):
    import importlib.util
    print(json.dumps({"engine": importlib.util.find_spec("argostranslate") is not None, "pairs": pairs(home)}), flush=True)


def serve(home):
    settle(home, True)
    # What a library prints goes to stderr: stdout carries the answers only
    out = sys.stdout
    sys.stdout = sys.stderr
    sys.stdin.reconfigure(encoding="utf-8", errors="replace")
    out.reconfigure(encoding="utf-8")
    import argostranslate.translate as translate

    def tell(answer):
        out.write(json.dumps(answer, ensure_ascii=False).replace("\u2028", "\\u2028").replace("\u2029", "\\u2029") + "\n")
        out.flush()

    tell({"ready": True, "pairs": pairs(home)})
    while line := sys.stdin.readline():
        try:
            ask = json.loads(line)
            ident, src, dst, text = ask["id"], ask["from"], ask["to"], ask["text"]
            if not (isinstance(ident, int) and isinstance(text, str) and CODE.match(src) and CODE.match(dst)):
                raise ValueError
        except (ValueError, KeyError, TypeError):
            continue
        if len(text) > MOST:
            tell({"id": ident, "ok": False, "error": "huge"})
            continue
        if route(src, dst, pairs(home)) is None:
            tell({"id": ident, "ok": False, "error": "model"})
            continue
        try:
            parts = []
            # Line by line, so the first ones show while the last are translated; an empty line
            # stays where it is. The caller made each paragraph one line (core/Translate.js
            # unwrap): a line break left inside one is meant, a list's item or a short line
            for para in text.split("\n"):
                parts.append(translate.translate(para, src, dst) if para.strip() else "")
                tell({"id": ident, "part": parts[-1]})
            tell({"id": ident, "ok": True, "text": "\n".join(parts)})
        except Exception as e:
            # The kind of error only: its message may quote the text
            print("translate.py:", type(e).__name__, file=sys.stderr)
            tell({"id": ident, "ok": False, "error": "failed"})


def main():
    # Cancel (SIGTERM) ends as any other exit: what was half done is cleaned on the way out
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    args = sys.argv[1:]
    usage = "usage: translate.py install|model HOME_DIR FROM TO | status|serve HOME_DIR"
    if len(args) < 2 or not os.path.isabs(args[1]):
        print(usage, file=sys.stderr)
        sys.exit(2)
    command, home = args[0], args[1]
    if command in ("install", "model") and len(args) == 4 and CODE.match(args[2]) and CODE.match(args[3]):
        (install if command == "install" else model)(home, args[2], args[3])
    elif command == "status" and len(args) == 2:
        status(home)
    elif command == "serve" and len(args) == 2:
        serve(home)
    else:
        print(usage, file=sys.stderr)
        sys.exit(2)


main()
