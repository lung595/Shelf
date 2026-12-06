import QtQuick
import "../core/Catalogue.js" as Catalogue
import "../core/Detect.js" as Detect
import "../core/Ocr.js" as Rules
import "../core/Peek.js" as Peek
import "../core/PdfText.js" as PdfText

// Reads the text of the selected picture with tesseract, and its QR codes with zbarimg, for
// ui/LiveText.qml to lay over it. The face aims it at the current row (aim); 300 ms later, if
// the row is still the one, zbarimg (it answers in tens of milliseconds) then tesseract run on
// the shelf file itself, or on a private copy of a copied picture (written under
// ~/.cache/dms-shelf/ and deleted as soon as the last of them ends). A picture whose text is
// small (a screenshot) is read once more on a larger copy (larger), one in columns (Japanese,
// Chinese, Korean written vertically) once more as one block of columns. Before the words, OSD names
// the picture's script where its pack is there, which says which languages tesseract reads it
// in (core/Ocr.js pick); a script or a language whose pack is missing is noted on the words
// (scan.need) for the Text button to offer. Aiming elsewhere, closing
// the face or 20 s without an answer kills what runs. The words of the last pictures stay in
// memory only, and go with their row; the selection (two word indices) lives here too, so the
// face's keys reach it, with whether all the text is revealed (shown), the link, address,
// date or number the selection may be, what each opens, and the words a search finds. Lives
// in the daemon: the face is rebuilt at each open, and a picture read once is not read again.
// Every process starts through tools.spawn, which tests fake.
QtObject {
    id: ocr

    required property var tools     // run/Tools.qml
    required property var store     // store/ShelfStore.qml: the cache folder, its script, its one delete
    // The real rows of both tabs: kept words go when their row does, and a copied picture's
    // bytes are taken from its row only when it is read
    required property var shelf
    required property var clips
    readonly property string pkg: Catalogue.pkgs.tesseract
    // The "Live Text" and "Text languages" settings: off, no picture is read; the user's
    // languages (core/Catalogue.js own: the system's, then those typed), each picture's own added to them.
    // Words read in other languages are not kept
    property bool on: true
    property string langs: ""
    // The "Web search" setting: the engine a selection is searched with (Rules.engines)
    property string engine: ""
    // zbarimg is there, tesseract is there: when either comes (the Text button installed it)
    // or the languages change, what was read without it is read again (reread)
    readonly property bool scans: tools.has("zbarimg")
    readonly property bool reads: tools.has("tesseract")
    // tesseract's language packs, by their codes ("eng", "jpn", "osd"): a pack that comes (the
    // Text button installed it) has what was read without it read again
    readonly property var packs: Object.keys(tools.present ?? {}).filter(name => name.startsWith("lang:") && Catalogue.code.test(name.slice(5))).map(name => name.slice(5))
    readonly property string packed: packs.join("+")
    // The languages a picture of no known script is read in; also the Text action's
    readonly property string latin: Rules.pick("", langs, packs).langs
    onOnChanged: on || aim(null)
    onLangsChanged: reread()
    onScansChanged: reread()
    onReadsChanged: reread()
    onPackedChanged: reread()
    // What the face shows now (Rules.wants), null for nothing to read
    property var target: null
    // The target's words once read: { key, scan } (Rules.parse, cleaned and shaped, with its
    // codes); null until then
    property var done: null
    // Text mode: the Text button is on, every block and every code shows on the picture
    property bool shown: false
    // Live Text has the keys: all the text is revealed, or some of it is selected
    readonly property bool active: done !== null && (shown || picked)
    // The picture's QR codes (Rules.codes), [] for none
    readonly property var codes: done?.scan.codes ?? []
    // tesseract runs; it failed or took too long on the target
    property bool reading: false
    property bool failed: false
    // The first read is done and the picture is being read once more, larger (larger)
    property bool again: false
    // The selection's two ends, as indices in done.scan.words; -1 for none
    property int anchor: -1
    property int head: -1
    readonly property bool picked: done !== null && anchor >= 0 && head >= 0
    // A drag may cut the selection's first and last word: the characters it leaves out of the
    // first one's start and of the last one's end; 0 for whole words
    property int lead: 0
    property int trail: 0
    // The end the keys move is the selection's start, not its end: it was stretched backwards
    property bool back: false
    // The selection's own text, "" for none: its bubble counts and translates it
    readonly property string chosen: {
        const pick = picked ? Rules.range(done.scan, anchor, head) : null;
        return pick ? Rules.text(done.scan, pick[0], pick[1], lead, trail) : "";
    }
    // The selection is every word of the picture
    readonly property bool whole: {
        const pick = picked ? Rules.range(done.scan, anchor, head) : null;
        return pick !== null && pick[0] === 0 && pick[1] === done.scan.words.length - 1 && lead === 0 && trail === 0;
    }
    // The selection reads as a secret (a key, a card number): it is never sent to a search
    // engine or a translator
    readonly property bool guarded: chosen !== "" && Detect.secret(chosen) !== null
    // The links, addresses, dates and phone numbers among the words (Rules.entities), and the
    // one the selection is exactly: its bubble offers its action, null for none
    readonly property var entities: done ? Rules.entities(done.scan, new Date()) : []
    readonly property var entity: {
        const pick = done ? Rules.range(done.scan, anchor, head) : null;
        return pick && lead === 0 && trail === 0 ? Rules.entityOf(entities, pick[0], pick[1]) : null;
    }
    // What is typed in the face's search (ui/LiveTextAim.qml sets it), and the words it finds
    property string query: ""
    readonly property var hits: done ? Rules.matches(done.scan, query) : []
    property var kept: Peek.lru(Rules.most.kept)
    property var run: null
    property var ticket: null
    property int made: 0

    // The text to put on the clipboard; the daemon sends it and says only "Text copied"
    signal copied(string text)
    // A link, a mailto: address or a place on a map to open; the daemon hands it to its app
    signal opened(string url)
    // The address of a web search for the selection
    signal searched(string url)
    // A calendar file's text (Rules.ics) for a date: the daemon writes it and opens it
    signal filed(string text)

    function aim(next) {
        if (!on)
            next = null;
        if ((next?.key ?? "") === (target?.key ?? ""))
            return;
        stop();
        target = next ?? null;
        done = null;
        failed = false;
        shown = back = false;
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

    // Nothing kept stands any more: the picture on screen is read again now, not when its row
    // is next come back to. Text mode stays as it was; the selection goes with the old words.
    function reread() {
        const was = target, lit = shown;
        kept = Peek.lru(Rules.most.kept);
        target = null;
        aim(was);
        shown = lit && target !== null;
    }

    // Whatever runs or waits for the target ends now; an ended run deletes its own private file
    function stop() {
        wait.stop();
        guard.stop();
        ticket = null;
        reading = again = false;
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
        if (!want || !tools.has(want.page ? "pdftotext" : "tesseract") && (want.page || !scans))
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

    // zbarimg first, on a picture when it is there: its answer never fails the read (no code
    // found is its exit 4). Then the words: pdftotext's for a PDF page; for a picture, OSD's
    // script where its pack is there, then tesseract's words in the languages it asks for.
    // temp: the private file to delete once the last program ended, however it ended
    function scan(mine, key, path, temp, page) {
        const words = tools.has(page ? "pdftotext" : "tesseract");
        const land = (read, xml) => {
            if (temp !== "")
                store.erase(temp);
            if (ticket !== mine)
                return;
            if (read === null)
                return fail(mine);
            guard.stop();
            ticket = null;
            reading = false;
            // null: zbarimg did not run. A read in columns has its codes turned with its words
            read.codes = xml === null ? null : Rules.codes(xml, read.width, read.height, read.turned === true);
            Peek.put(kept, key, read);
            done = { "key": key, "scan": read };
        };
        // The words in one set of languages: then(raw, kept), tesseract's first answer and
        // what was kept of it (Rules.clean); (null, null) when it failed
        const read = (codes, then) => listen(Rules.argv(path, codes), Rules.most.answer, out => {
            if (out === null || ticket !== mine)
                return then(null, null);
            const first = Rules.parse(out), k = Rules.enlarge(first);
            // Text in columns is read once more as one block of them, then turned (Rules.turn),
            // so its columns are lines; small columns in a copy drawn larger (larger, psm 5).
            // When that read keeps nothing, the first one turned
            const turn = up => {
                if (ticket === mine)
                    again = false;
                const kept = up === null ? null : Rules.clean(Rules.turn(up));
                then(first, kept !== null && kept.words.length > 0 ? kept : Rules.clean(Rules.turn(first)));
            };
            if (Rules.upright(first, codes))
                return k > 1 ? larger(mine, path, k, codes, turn, 5) : listen(Rules.argv(path, codes, 5), Rules.most.answer, up => turn(up === null ? null : Rules.parse(up)));
            // Small text (a screenshot's labels) is read once more, larger, and the two
            // reads make one (Rules.both). No second read (null): the first one stands
            const keep = second => {
                if (ticket === mine)
                    again = false;
                then(first, second === null ? Rules.clean(first) : Rules.both(Rules.clean(first), Rules.clean(second)));
            };
            k > 1 ? larger(mine, path, k, codes, keep) : keep(null);
        });
        // The words in the languages of the script OSD named ("" for none): a picture no
        // script was told for whose read went wrong (Rules.doubtful) is read once more in the
        // other scripts' packs there, and the two reads make one; so is one OSD found too few
        // letters in (a few Japanese labels) that kept less than half of its words, a cheap
        // read. What the read lacked (a pack of its script, Vietnamese's, OSD's own) is noted
        // on it, need, for the Text button; a script's packs only where the read saw words,
        // as OSD names a script for a photo with no text too
        const lang = (xml, script) => {
            const choice = Rules.pick(script, langs, packs);
            read(choice.langs, (raw, kept) => {
                if (kept === null)
                    return land(null, xml);
                // The Tools page lists the packs of every script met so far
                const end = (scan, need) => {
                    scan.need = need;
                    tools.saw(need?.script ?? "");
                    land(Rules.shape(scan), xml);
                };
                if (script !== "Latin" && Rules.scripts[script] !== undefined)
                    tools.saw(script);
                const more = script === "" ? Rules.others(langs, packs) : "";
                if (more === "" || !(Rules.doubtful(raw, kept) || packs.includes("osd") && kept.words.length * 2 < raw.words.length))
                    return end(kept, choice.need.length > 0 && raw.words.length > 0 ? { script, "packs": choice.need } : Rules.lacking(raw, kept, packs));
                read(more, (raw2, kept2) => {
                    const both = kept2 === null ? kept : Rules.both(kept, kept2);
                    end(both, Rules.lacking(raw, both, packs));
                });
            });
        };
        const text = xml => {
            if (!words)
                return land(Rules.shape(Rules.parse("")), xml);
            if (page)
                return listen(PdfText.argv(path, page), Rules.most.answer, out => land(out === null ? null : PdfText.parse(out), xml));
            if (!packs.includes("osd"))
                return lang(xml, "");
            // OSD fails on too few letters (null): no script then
            listen(Rules.osdArgv(path), Rules.most.answer, out => ticket === mine ? lang(xml, Rules.script(out ?? "")) : land(null, null));
        };
        if (page || !scans)
            return text(null);
        listen(Rules.codeArgv(path, tools.present?.["zbar:nodbus"] === true), Rules.most.codeAnswer, out => ticket === mine ? text(out ?? "") : land(null, null));
    }

    // The second read of a picture whose text is small: tesseract on a copy ffmpeg draws k
    // times larger in the cache folder (deleted as soon as it is read), its words brought
    // back to the picture's own pixels; without ffmpeg, tesseract's sparse mode on the picture
    // itself. codes: the first read's languages. keep(scan), null when the second read gave nothing.
    // psm: tesseract's mode for both reads, 5 for columns (which then reads the picture itself
    // once, at its size, without ffmpeg); none for a page
    function larger(mine, path, k, codes, keep, psm) {
        again = true;
        if (!tools.has("ffmpeg"))
            return listen(Rules.argv(path, codes, psm ?? 11), Rules.most.answer, out => keep(out === null ? null : Rules.parse(out)));
        const big = store.cacheRoot + "/" + Rules.tempName(Date.now(), made++, "png");
        step(["install", "-d", "-m", "700", "--", store.cacheRoot], {}, code => {
            if (ticket !== mine || code !== 0)
                return keep(null);
            step(Rules.enlargeArgv(path, big, k), {}, drew => {
                if (ticket !== mine || drew !== 0) {
                    store.erase(big);
                    return keep(null);
                }
                listen(Rules.argv(big, codes, psm), Rules.most.answer, out => {
                    store.erase(big);
                    keep(out === null ? null : Rules.shrunk(Rules.parse(out), k));
                });
            });
        });
    }

    // One program's whole answer: done(out), null when it failed or said more than most characters
    function listen(argv, most, done) {
        let out = "", over = false;
        step(argv, {
            "chunks": true,
            "stdout": chunk => {
                out += chunk;
                if (!over && out.length > most) {
                    over = true;
                    run?.kill();
                }
            }
        }, code => done(code !== 0 || over ? null : out));
    }

    function fail(mine) {
        if (ticket !== mine)
            return;
        // Too long on the second read: only that read is killed, and as it ends the first
        // one stands (larger's keep)
        if (again) {
            guard.stop();
            run?.kill();
            return;
        }
        stop();
        failed = true;
    }

    // The selection's text, else all of it, to the clipboard
    function copy() {
        if (!done)
            return false;
        const pick = Rules.range(done.scan, anchor, head);
        // A link, an address or a number goes without the punctuation around it
        // (a date goes as it is written, not as the calendar takes it)
        const text = entity && entity.kind !== "date" ? entity.value : pick ? chosen : Rules.all(done.scan);
        if (text === "")
            return false;
        copied(text);
        return true;
    }

    // What an entity does (the selected one when none is given): a link opens, an e-mail
    // address gets a new mail, a number is copied, a date becomes a calendar event named after
    // its line, a postal address opens on a map
    function act(item) {
        const e = item ?? entity;
        if (!e || !done)
            return;
        if (e.kind === "link")
            opened(e.value);
        else if (e.kind === "email")
            opened("mailto:" + e.value);
        else if (e.kind === "date") {
            const line = done.scan.lines[done.scan.words[e.from].line];
            filed(Rules.ics(e.value, Rules.text(done.scan, line.from, line.to), Date.now()));
        } else if (e.kind === "address")
            opened(Rules.mapUrl(e.value, tools.present?.["geo:handler"] === true));
        else
            copied(e.value);
    }

    // The selection searched on the web, with the engine set; never a secret
    function search() {
        if (chosen !== "" && !guarded)
            searched(Rules.searchUrl(engine, chosen));
    }

    // A QR code's payload: opened when it is a link DMS may open, a mailto: or a tel: address
    // and nothing hidden; copied otherwise, and always by copyCode
    function canOpen(code) {
        return !code.hidden && (code.kind === "link" ? Peek.link(code.data) !== "" : code.kind === "email" || code.kind === "phone");
    }
    function openCode(code) {
        if (canOpen(code))
            opened(code.kind === "link" ? Peek.link(code.data) : code.data);
    }
    function copyCode(code) {
        copied(code.data);
    }

    // The Text button: every block shows, or the clean picture again, nothing selected
    function toggle() {
        shown = !shown;
        if (!shown)
            clear();
    }

    // Whole words from one to another: a click, Shift and a click, a double click's give-back
    function take(from, to) {
        lead = trail = 0;
        back = to < from;
        anchor = from;
        head = to;
    }

    function selectAll() {
        lead = trail = 0;
        back = false;
        anchor = 0;
        head = (done?.scan.words.length ?? 0) - 1;
    }

    function clear() {
        lead = trail = 0;
        back = false;
        anchor = head = -1;
    }

    // The selection between a caret that stays and one that moved ({ word, at } each): a
    // drag, a handle, the keys. False, and nothing changed, when not one letter lies between them
    function stretch(fixed, moved) {
        const s = Rules.span(done.scan, fixed, moved);
        if (Rules.text(done.scan, s.lo, s.hi, s.lead, s.trail) === "")
            return false;
        back = moved.word < fixed.word || (moved.word === fixed.word && moved.at < fixed.at);
        anchor = s.lo;
        head = s.hi;
        lead = s.lead;
        trail = s.trail;
        return true;
    }

    // The selection's moving end goes one word or one line further (Rules.step)
    function extend(way, unit) {
        const pick = picked ? Rules.range(done.scan, anchor, head) : null;
        if (!pick)
            return;
        const ends = Rules.ends(done.scan, pick[0], pick[1], lead, trail);
        stretch(back ? ends[1] : ends[0], Rules.step(done.scan, back ? ends[0] : ends[1], way, unit));
    }

    // The face's keys while Live Text is active (text mode on, or something selected): Ctrl+C
    // copies the selection, Ctrl+A (idle: nothing typed in the search) selects every word,
    // Shift and an arrow stretch the selection by a word or a line, Esc lets the selection go,
    // then leaves text mode. True when the key was taken: with nothing selected and text mode
    // off no key is, so the face's own keys are untouched.
    function key(event, idle) {
        if (!active)
            return false;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0, shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        const arrow = { [Qt.Key_Left]: [-1, "word"], [Qt.Key_Right]: [1, "word"], [Qt.Key_Up]: [-1, "line"], [Qt.Key_Down]: [1, "line"] }[event.key];
        if (ctrl && event.key === Qt.Key_C && picked)
            copy();
        else if (event.key === Qt.Key_Escape && picked)
            clear();
        else if (event.key === Qt.Key_Escape)
            shown = false;
        else if (ctrl && event.key === Qt.Key_A && idle && done.scan.words.length > 0)
            selectAll();
        else if (shift && !ctrl && arrow && picked)
            extend(arrow[0], arrow[1]);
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
