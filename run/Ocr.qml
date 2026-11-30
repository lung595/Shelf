import QtQuick
import "../core/Catalogue.js" as Catalogue
import "../core/Ocr.js" as Rules
import "../core/Peek.js" as Peek
import "../core/PdfText.js" as PdfText

// Reads the text of the selected picture with tesseract, for ui/LiveText.qml to lay over it.
// The face aims it at the current row (aim); 300 ms later, if the row is still the one, one
// tesseract runs on the shelf file itself, or on a private copy of a copied picture (written
// under ~/.cache/dms-shelf/ and deleted as soon as tesseract ends). Aiming elsewhere, closing
// the face or 20 s without an answer kills what runs. The words of the last pictures stay in
// memory only, and go with their row; the selection (two word indices) lives here too, so the
// face's keys reach it, with the link, address or number it may be and the words a search finds. Lives in the daemon: the face is rebuilt at each open, and a picture
// read once is not read again. Every process starts through tools.spawn, which tests fake.
QtObject {
    id: ocr

    required property var tools     // run/Tools.qml
    required property var store     // store/ShelfStore.qml: the cache folder, its script, its one delete
    // The real rows of both tabs: kept words go when their row does, and a copied picture's
    // bytes are taken from its row only when it is read
    required property var shelf
    required property var clips
    readonly property string pkg: Catalogue.pkgs.tesseract
    // The "Live Text" and "Text languages" settings: off, no picture is read; words read in
    // other languages are not kept
    property bool on: true
    property string langs: ""
    onOnChanged: on || aim(null)
    onLangsChanged: kept = Peek.lru(Rules.most.kept)
    // What the face shows now (Rules.wants), null for nothing to read
    property var target: null
    // The target's words once read: { key, scan } (Rules.parse); null until then
    property var done: null
    // tesseract runs; it failed or took too long on the target
    property bool reading: false
    property bool failed: false
    // The selection's two ends, as indices in done.scan.words; -1 for none
    property int anchor: -1
    property int head: -1
    readonly property bool picked: done !== null && anchor >= 0 && head >= 0
    // A drag may cut the selection's first and last word: the characters it leaves out of the
    // first one's start and of the last one's end; 0 for whole words
    property int lead: 0
    property int trail: 0
    // The selection's own text, "" for none: the line under the picture shows it
    readonly property string chosen: {
        const pick = picked ? Rules.range(done.scan, anchor, head) : null;
        return pick ? Rules.text(done.scan, pick[0], pick[1], lead, trail) : "";
    }
    // The links, addresses and phone numbers among the words (Rules.entities), and the one the
    // selection is exactly: the line under the picture offers its action, null for none
    readonly property var entities: done ? Rules.entities(done.scan) : []
    readonly property var entity: {
        const pick = done ? Rules.range(done.scan, anchor, head) : null;
        return pick && lead === 0 && trail === 0 ? Rules.entityOf(entities, pick[0], pick[1]) : null;
    }
    // What is typed in the face's search (ui/LiveTextLine.qml sets it), and the words it finds
    property string query: ""
    readonly property var hits: done ? Rules.matches(done.scan, query) : []
    property var kept: Peek.lru(Rules.most.kept)
    property var run: null
    property var ticket: null
    property int made: 0

    // The text to put on the clipboard; the daemon sends it and says only "Text copied"
    signal copied(string text)
    // A link or a mailto: address to open; the daemon hands it to its app
    signal opened(string url)

    function aim(next) {
        if (!on)
            next = null;
        if ((next?.key ?? "") === (target?.key ?? ""))
            return;
        stop();
        target = next ?? null;
        done = null;
        failed = false;
        lead = trail = 0;
        anchor = head = -1;
        if (!target)
            return;
        const had = Peek.get(kept, target.key);
        if (had !== undefined)
            done = { "key": target.key, "scan": had };
        else
            wait.restart();
    }

    // Whatever runs or waits for the target ends now; an ended run deletes its own private file
    function stop() {
        wait.stop();
        guard.stop();
        ticket = null;
        reading = false;
        run?.kill();
        run = null;
    }

    // One program at a time; done(code) also after a kill
    function step(argv, on, done) {
        let me = null, ended = false;
        me = tools.spawn(argv, Object.assign(on, {
            "exit": code => {
                ended = true;
                if (run === me)
                    run = null;
                done(code);
            }
        }));
        if (!ended)
            run = me;
    }

    function read() {
        const want = target;
        if (!want || !tools.has(want.page ? "pdftotext" : "tesseract"))
            return;
        const mine = ticket = {};
        reading = true;
        guard.restart();
        // A PDF page (ui/FilePreview.qml): the words the PDF holds, from pdftotext; no tesseract
        if (want.page)
            return scan(mine, want.key, want.path, "", want.page);
        if (want.path !== "")
            return scan(mine, want.key, want.path, "");
        // A copied picture: its bytes are a QML string, so cache.sh writes them to a file of the
        // cache (0600), which tesseract then reads
        let data = "";
        for (let i = 0; i < clips.count && data === ""; i++)
            if (clips.get(i).id === want.id)
                data = Rules.payload(clips.get(i).src);
        if (data === "")
            return fail(mine);
        const name = Rules.tempName(Date.now(), made++, want.ext);
        const file = store.cacheRoot + "/" + name;
        step(["install", "-d", "-m", "700", "--", store.cacheRoot], {}, code => {
            if (ticket !== mine || code !== 0)
                return fail(mine);
            step(["sh", store.cacheScript, store.cacheRoot, name, "base64"], {
                "input": data
            }, wrote => {
                if (ticket === mine && wrote === 0)
                    return scan(mine, want.key, file, file);
                store.erase(file);
                fail(mine);
            });
        });
    }

    // temp: the private file to delete once tesseract ended, however it ended
    function scan(mine, key, path, temp, page) {
        let out = "", over = false;
        step(page ? PdfText.argv(path, page) : Rules.argv(path, langs), {
            "chunks": true,
            "stdout": chunk => {
                out += chunk;
                if (!over && out.length > Rules.most.answer) {
                    over = true;
                    run?.kill();
                }
            }
        }, code => {
            if (temp !== "")
                store.erase(temp);
            if (ticket !== mine)
                return;
            if (code !== 0 || over)
                return fail(mine);
            guard.stop();
            ticket = null;
            reading = false;
            const read = page ? PdfText.parse(out) : Rules.parse(out);
            Peek.put(kept, key, read);
            done = { "key": key, "scan": read };
        });
    }

    function fail(mine) {
        if (ticket !== mine)
            return;
        stop();
        failed = true;
    }

    // The selection's text, else all of it, to the clipboard
    function copy() {
        if (!done)
            return false;
        const pick = Rules.range(done.scan, anchor, head);
        // A link, an address or a number goes without the punctuation around it
        const text = entity ? entity.value : pick ? chosen : Rules.all(done.scan);
        if (text === "")
            return false;
        copied(text);
        return true;
    }

    // The selected link opens, the selected address gets a new mail; a number is only copied
    function act() {
        if (entity?.kind === "link")
            opened(entity.value);
        else if (entity?.kind === "email")
            opened("mailto:" + entity.value);
        else if (entity)
            copy();
    }

    // Whole words from one to another: a click, Shift and a click, a double click's give-back
    function take(from, to) {
        lead = trail = 0;
        anchor = from;
        head = to;
    }

    function selectAll() {
        lead = trail = 0;
        anchor = 0;
        head = (done?.scan.words.length ?? 0) - 1;
    }

    function clear() {
        lead = trail = 0;
        anchor = head = -1;
    }

    // The face's keys while a picture shows its text: Ctrl+C copies the selection, Esc lets it
    // go, Ctrl+A (idle: nothing typed in the search) selects every word. True when the key was taken.
    function key(event, idle) {
        if (!done || done.scan.words.length === 0)
            return false;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (ctrl && event.key === Qt.Key_C && picked)
            copy();
        else if (event.key === Qt.Key_Escape && picked)
            clear();
        else if (ctrl && event.key === Qt.Key_A && idle)
            selectAll();
        else
            return false;
        event.accepted = true;
        return true;
    }

    // A row left its tab: its words go, and what was being read for it stops
    function prune() {
        const there = k => {
            const [tab, id] = Rules.owner(k);
            const rows = tab === "shelf" ? shelf : clips;
            for (let i = 0; i < rows.count; i++)
                if (String(rows.get(i).id) === id)
                    return true;
            return false;
        };
        kept.keys.filter(k => !there(k)).forEach(k => Rules.forget(kept, k));
        if (target && !there(target.key))
            aim(null);
    }

    // Quick moves through the list read nothing: only the row the selection rests on
    readonly property Timer wait: Timer {
        interval: 300
        onTriggered: ocr.read()
    }

    // A picture tesseract cannot finish (huge, or a hung run) is let go
    readonly property Timer guard: Timer {
        interval: Rules.most.ms
        onTriggered: ocr.fail(ocr.ticket)
    }

    readonly property Connections shelfRows: Connections {
        target: ocr.shelf
        function onCountChanged() {
            ocr.prune();
        }
    }

    readonly property Connections clipRows: Connections {
        target: ocr.clips
        function onCountChanged() {
            ocr.prune();
        }
    }

    Component.onDestruction: stop()
}
