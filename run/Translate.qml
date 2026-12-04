import QtQuick
import QtCore
import qs.Common
import "../core/Lang.js" as Lang
import "../core/Peek.js" as Peek
import "../core/Store.js" as Store
import "../core/Translate.js" as Rules

// The offline translator (Argos Translate in Shelf's own Python, scripts/translate.py). API:
//   available        bool: the feature is on and the engine is installed
//   ask(key, text)   asks for `text` in the user's language; the answer lands in results[key]
//                    (ask(key, text, true) when the user asked by hand: an unsure language
//                    in Latin letters is then translated from its best guess)
//   results          { key: { state, from, to, text } }, replaced whole on every change
//                    state: "detecting" | "translating" | "done" | "failed" | "missing" | "same"
//                    from, to: language codes ("" until known); text: the translation, growing
//                    while "translating", whole when "done", "" otherwise
//                    "missing" adds need: "engine" | "model", pairs: [["de","en"],…], mb: 216
//                    "failed" adds why: "timeout" | "engine" | "huge"
//                    "translating" and "done" add cut: true when only the text's start was taken
//                    "translating" adds left: the paragraphs still to come (0 once all are there)
//   revision         int, bumped on every change of results
// Also: forget(key), ready(from), install(from), fetch(from, to), abort(), remove(), working
// ({ step, share, done, total, of } | null), fetched, installError, pairs, my, never,
// mine(lang), readFile(path, pdf, done).
//
// Nothing is translated in advance: a caller asks when its text is shown. "same" means there is
// nothing to offer: the text is in one of the user's languages, is a secret, code, a link or a
// path, or its language is not sure (and the user did not ask by hand). A secret is refused before anything is kept. The text goes
// to a kept worker on its stdin (one JSON line), never in an argv; the worker runs in a network
// of its own (`unshare -rn`) when the kernel allows, so nothing can leave the machine; it is let
// go after two idle minutes, and killed when an answer takes too long. Translations stay in
// memory only (the last fifty, by a hash of their text): none is written to the disk.
// Every process starts through tools.spawn, which tests fake.
QtObject {
    id: translator

    required property var tools     // run/Tools.qml
    // The "Offer translations", "My language" and "Never translate" settings
    property bool on: true
    property string my: "en"
    property var never: []
    // Whether a text is a secret Shelf holds or would hold: the daemon's Secrets says
    property var isSecret: text => false
    property string script: Store.pathOf(Qt.resolvedUrl("../scripts/translate.py"))
    property string home: Rules.home(Store.pathOf(StandardPaths.writableLocation(StandardPaths.GenericDataLocation)))

    // The engine is on the disk, with these models ([from, to] each); false and [] until the
    // first probe answered (probed)
    property bool engine: false
    property var pairs: []
    property bool probed: false
    // `unshare -rn` works here: the worker gets no network
    property bool jail: false
    readonly property bool available: on && engine
    // Without python3 nothing can be installed: the offer brings it first
    readonly property bool needsPython: tools.present !== null && !tools.has("python3")

    property var results: ({})
    property int revision: 0
    // An install or a download runs: where it is (Rules.progress, and `of`, its steps: 3 for a
    // whole install, 1 for a model alone), null when none does; the language its model is
    // for; why the last one failed, in words, "" when it did not or was cancelled
    property var working: null
    property string fetched: ""
    property string installError: ""
    // The program of that run, for Cancel, and whether Cancel ended it
    property var job: null
    property bool aborted: false

    // The keys in the order they were asked, the texts of those that wait for the engine, a
    // model or the first probe (never a secret's), and the translations kept
    property var order: []
    property var waits: ({})
    // The keys the user asked by hand (the menu's Translate), until they are forgotten
    property var hands: ({})
    property var kept: Peek.lru(Rules.most.kept)
    // The worker, the request it works on ({ id, key, from, to, text, parts }) and those behind
    property var worker: null
    property var flying: null
    property var queue: []
    property int serial: 0

    // An install or a download ended
    signal finished(bool ok)

    onOnChanged: on || stop()
    onMyChanged: again()

    function mine(lang) {
        return Lang.mine(lang, my, never);
    }

    // Whether a text in `from` can be translated right now: the engine and every model of the
    // way are on the disk. The card shows unasked only then
    function ready(from) {
        return on && engine && (Rules.needs(from, my, pairs)?.pairs.length ?? 1) === 0;
    }

    function set(key, fields) {
        const next = Object.assign({}, results);
        next[key] = Object.assign({ "state": "", "from": "", "to": "", "text": "" }, fields);
        order = order.filter(k => k !== key).concat([key]);
        while (order.length > Rules.most.results) {
            const old = order[0];
            order = order.slice(1);
            delete next[old];
            delete waits[old];
            delete hands[old];
            queue = queue.filter(j => j.key !== old);
        }
        results = next;
        revision++;
    }

    function ask(key, text, hand) {
        text = String(text ?? "");
        cancel(key);
        delete waits[key];
        if (hand)
            hands[key] = true;
        set(key, { "state": "detecting" });
        // A secret first: nothing of it is kept, detected or sent
        if (!on || isSecret(text) || ["secret", "code", "link", "path", "huge"].includes(Lang.skip(text, "text")))
            return set(key, { "state": "same" });
        const got = Lang.identify(text);
        // A row is tagged only when its language is sure; a translation asked by hand also
        // takes the best guess, as "nothing to translate" on an English line helps nobody
        const from = got.lang !== "" && got.sure >= Lang.most.sure ? got.lang : hands[key] ? got.guess ?? "" : "", to = my;
        if (from === "" || mine(from))
            return set(key, { "state": "same", "from": got.lang });
        // The first probe has not said yet what is installed: asked again when it does
        if (!probed) {
            waits[key] = text;
            return set(key, { "state": "detecting", from, to });
        }
        const need = Rules.needs(from, to, pairs);
        if (need === null)
            return set(key, { "state": "same", from });
        if (!engine || need.pairs.length > 0) {
            waits[key] = text;
            // Without the engine nothing is on the disk: every model of the way is to come
            const all = engine ? need : Rules.needs(from, to, []);
            return set(key, { "state": "missing", from, to, "need": engine ? "model" : "engine", "pairs": all.pairs, "mb": all.mb });
        }
        const piece = Rules.cut(text);
        const had = Peek.get(kept, Rules.key(from, to, piece.text));
        if (had !== undefined)
            return set(key, { "state": "done", from, to, "text": had, "cut": piece.cut });
        set(key, { "state": "translating", from, to, "cut": piece.cut, "left": Rules.left(piece.text, 0) });
        queue.push({ "id": ++serial, key, from, to, "text": piece.text, "cut": piece.cut, "parts": [] });
        pump();
    }

    // The request of a key leaves the queue; one the worker already has is answered to nobody
    function cancel(key) {
        queue = queue.filter(j => j.key !== key);
        if (flying?.key === key)
            flying.dropped = true;
    }

    function forget(key) {
        cancel(key);
        delete waits[key];
        delete hands[key];
        if (!(key in results))
            return;
        const next = Object.assign({}, results);
        delete next[key];
        order = order.filter(k => k !== key);
        results = next;
        revision++;
    }

    // Every key that waited for the engine, a model or the probe is asked again
    function again() {
        const texts = waits;
        waits = {};
        for (const key in texts)
            ask(key, texts[key], hands[key]);
    }

    // --- the worker -------------------------------------------------------------------------------

    function pump() {
        if (flying || queue.length === 0)
            return;
        if (!worker)
            start();
        flying = queue.shift();
        idle.stop();
        guard.restart();
        worker.write(Rules.request(flying.id, flying.from, flying.to, flying.text));
    }

    function start() {
        let me = null;
        me = tools.spawn(Rules.serveArgv(home, script, jail), {
            "keep": true,
            "stdout": line => worker === me && heard(line),
            "exit": () => worker === me && lost("engine")
        });
        worker = me;
    }

    function heard(line) {
        // A line this long is not an answer to at most 5 000 characters
        if (line.length > Rules.most.answer)
            return lost("engine");
        const a = Rules.answer(line);
        if (!a || a.ready || !flying || a.id !== flying.id)
            return;
        const job = flying;
        if (a.part !== undefined) {
            // Each paragraph shows as it comes, and gives the next one its own time
            job.parts.push(a.part);
            guard.restart();
            if (!job.dropped)
                set(job.key, { "state": "translating", "from": job.from, "to": job.to, "text": job.parts.join("\n"), "cut": job.cut, "left": Rules.left(job.text, job.parts.length) });
            return;
        }
        guard.stop();
        flying = null;
        if (a.ok)
            Peek.put(kept, Rules.key(job.from, job.to, job.text), a.text);
        if (!job.dropped)
            set(job.key, a.ok ? { "state": "done", "from": job.from, "to": job.to, "text": a.text, "cut": job.cut } : { "state": "failed", "from": job.from, "to": job.to, "why": a.error === "huge" ? "huge" : "engine" });
        // A model the worker does not find is gone from the disk: the probe says what is left
        if (!a.ok && a.error === "model")
            probe();
        queue.length > 0 ? pump() : idle.restart();
    }

    // The worker ended, hung or wrote nonsense: it is let go, its request fails, the next
    // request starts a new one
    function lost(why) {
        const gone = worker;
        const job = flying;
        worker = null;
        flying = null;
        guard.stop();
        idle.stop();
        gone?.kill();
        if (job && !job.dropped)
            set(job.key, { "state": "failed", "from": job.from, "to": job.to, "why": why });
        pump();
    }

    // The worker is let go (idle, the feature turned off, the engine removed). What it had not
    // answered waits for the next probe, which asks it again; with the feature off it is dropped
    function stop() {
        const gone = worker;
        const left = (flying ? [flying] : []).concat(queue).filter(job => !job.dropped);
        worker = null;
        flying = null;
        queue = [];
        guard.stop();
        idle.stop();
        gone?.kill();
        for (const job of left) {
            if (on)
                waits[job.key] = job.text;
            else
                set(job.key, { "state": "same", "from": job.from });
        }
    }

    // --- what is installed, and installing ----------------------------------------------------

    // One status run at load and after each install or removal; nothing polls. A python that is
    // not there (exit -1) is no engine
    function probe() {
        let out = "";
        tools.spawn(Rules.statusArgv(home, script), {
            "stdout": line => out += line,
            "exit": code => {
                const got = code === 0 ? Rules.status(out) : null;
                engine = got !== null;
                pairs = got ? got.pairs : [];
                probed = true;
                again();
            }
        });
    }

    // The engine, then the models from `from` (English when none is named) into my language: one
    // click, one run. False when something already runs
    function install(from) {
        const argv = Rules.installArgv(script, home, from || "en", my);
        return argv !== null && fetching(argv, "venv", from || "en");
    }

    function fetch(from, to) {
        const argv = Rules.modelArgv(home, script, from, to);
        return argv !== null && fetching(argv, "model", from);
    }

    function fetching(argv, step, from) {
        if (working !== null)
            return false;
        const of = step === "venv" ? 3 : 1;
        working = Object.assign(Rules.progress("P " + step + " -1 -1"), { of });
        fetched = from;
        installError = "";
        aborted = false;
        job = tools.spawn(argv, {
            "stdout": line => {
                const p = Rules.progress(line);
                if (p)
                    working = Object.assign(p, { of });
            },
            "exit": code => {
                working = null;
                job = null;
                if (code !== 0 && !aborted)
                    installError = code === 3 ? I18n.trFor("shelf", "The download failed. Check the connection.") : code === 4 ? I18n.trFor("shelf", "There is no model for this language.") : I18n.trFor("shelf", "The installation failed.");
                finished(code === 0);
                // The worker read what was installed when it started and never looks again
                // (Argos keeps it): a new model needs a new worker. What it had not answered
                // waits, and the probe asks it again
                if (code === 0)
                    stop();
                probe();
            }
        });
        return true;
    }

    // Cancel: the install or the download is stopped (scripts/translate.py cleans after itself);
    // its end is no failure
    function abort() {
        if (working === null)
            return;
        aborted = true;
        job?.kill();
    }

    // The engine and every model leave the disk; only Shelf's own folder (Rules.removeArgv)
    function remove() {
        const argv = Rules.removeArgv(home);
        if (argv === null || working !== null)
            return false;
        stop();
        kept = Peek.lru(Rules.most.kept);
        tools.spawn(argv, {
            "exit": () => probe()
        });
        return true;
    }

    // The start of a text file, or of a PDF's first pages, for the row menu's Translate:
    // done(text), "" when it could not be read
    function readFile(path, pdf, done) {
        let out = "";
        tools.spawn(pdf ? Rules.pdfArgv(path) : Peek.headArgv(path), {
            "chunks": true,
            "stdout": chunk => {
                if (out.length < Rules.most.file)
                    out += chunk;
            },
            "exit": code => done(code === 0 ? out.slice(0, Rules.most.file) : "")
        });
    }

    // An answer that does not come: a hung worker is killed
    readonly property Timer guard: Timer {
        interval: Rules.most.ms
        onTriggered: translator.lost("timeout")
    }

    // The worker holds half a gigabyte: it leaves when nothing was asked for a while
    readonly property Timer idle: Timer {
        interval: Rules.most.idle
        onTriggered: translator.stop()
    }

    Component.onCompleted: {
        tools.spawn(Rules.jailArgv(), {
            "exit": code => jail = code === 0
        });
        probe();
    }
    Component.onDestruction: stop()
}
