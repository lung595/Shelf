import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions
import "core/Feed.js" as Feed
import "core/Translate.js" as Rules

// The translation card (ui/TranslateCard.qml) and the daemon's translator (run/Translate.qml) on
// real rows, with a fake runner in place of python, unshare, head and pdftotext: nothing starts
// for a French row, a secret, a held row or code; a foreign row is asked 300 ms after it is
// selected, never the rows passed on the way; the worker's argv is fixed and the text is only
// on its stdin; soft bars a line high each, then each paragraph in its own block, those already
// there never moving, then the whole; a second row uses the same worker; a row seen again is
// served from memory; swap puts the translation first and the original in one line at the foot;
// the copy button sends the translation through DMS with a toast that never shows it; Enter
// pastes the original, and the translation after Ctrl+T; Esc leaves a card that came by itself
// and closes Shelf, and gives the row its plain preview back once the translation is chosen or
// was asked for; Ctrl+T brings the card again; an answer that does not come, a worker that ends and a
// text too long each fail with their own words, Try again asks once more where it can help; a
// long translation ends on a whole line under a fade that goes at the end; a row whose model
// is missing keeps its plain preview with one line that offers the translation, which opens the
// card: the model by name and size, its progress with a Cancel, its end asking again by itself;
// without the engine the card offers the install, the button whole in the smallest pane; the
// menu's Translate on a Markdown file and on a PDF opens the same card; the API the Live Text
// bubble uses behaves as its header says; with motion off nothing runs.
// The worker's answers are hand-made: no engine is installed or run. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // tools.spawn's stand-in: each run waits for the test to answer it; what is written to a
    // kept worker's stdin is noted on its run
    property var runs: []
    property var killed: []
    property var small: null
    property var sent: []
    property var pasted: []
    QtObject {
        id: fake
        function spawn(argv, on) {
            const run = {
                "argv": argv,
                "on": on,
                "wrote": []
            };
            h.runs.push(run);
            return {
                "kill": () => h.killed.push(argv.join(" ")),
                "write": text => run.wrote.push(text)
            };
        }
    }
    // The runs of one command of translate.py ("serve", "status", "install", "model"), or of a program
    function take(what) {
        const is = r => r.argv.includes(what) && (r.argv.includes(script) || r.argv[0] === what);
        const out = h.runs.filter(is);
        h.runs = h.runs.filter(r => !is(r));
        return out;
    }
    function say(run, object) {
        run.on.stdout(JSON.stringify(object));
    }
    function asks(run) {
        const out = run.wrote.map(line => JSON.parse(line));
        run.wrote = [];
        return out;
    }

    readonly property string english: "Please restart the service before you apply the update, otherwise the changes will not take effect.\n\nThank you for your patience."
    readonly property string german: "Bitte starten Sie den Dienst neu, bevor Sie das Update anwenden, sonst werden die Änderungen nicht wirksam."
    readonly property string french: "Merci de redémarrer le service avant d'appliquer la mise à jour, sinon rien ne change."
    readonly property string code: "def main():\n    for item in items:\n        print(item)\n    return 0"
    readonly property string long: [1, 2, 3, 4, 5].map(n => "Paragraph " + n + ": this other sentence will never be answered by the worker, however long we wait for it to come back.").join("\n\n")
    readonly property var texts: ({ 1: english, 2: french, 3: code, 4: german, 5: "We could not find the page you were looking for, please try again later.", 6: long })
    readonly property string script: daemon.translator.script
    readonly property string home: daemon.translator.home

    ShelfDaemon {
        id: shelf
        mock: false
        clipboard: QtObject {
            function pasteEntry(entry, done) {
                h.pasted.push("entry " + entry.id);
            }
            function pasteClipboard(done) {
                h.pasted.push("clipboard");
            }
        }
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            function sendRequest(method, params, callback) {
                h.sent.push([method, params]);
                if (method === "clipboard.copy")
                    callback({
                        "result": {}
                    });
                if (method === "clipboard.getEntry")
                    callback({
                        "result": {
                            "id": params.id,
                            "data": h.texts[params.id] ?? ""
                        }
                    });
            }
        }
    }
    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: ShelfFace {
            daemon: shelf
        }
    }
    readonly property var face: holder.item
    readonly property var daemon: shelf
    readonly property var translator: daemon.translator
    Tally {
        id: tally
    }

    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            walk(kid, test, out, seen);
        return out;
    }
    function named(name) {
        return walk(face, o => o.objectName === name, [])[0] ?? null;
    }
    // The translation's paragraphs, each its own block
    function paras() {
        return walk(face, o => o.objectName === "translatePara", []);
    }
    readonly property var card: face?.translation ?? null
    function key(k, modifiers) {
        const event = {
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        };
        face.key(event);
        return event.accepted;
    }
    function copies() {
        const out = h.sent.filter(s => s[0] === "clipboard.copy").map(s => s[1].text);
        h.sent = [];
        return out;
    }
    function clip(id, more) {
        daemon.feed.rows.append(Object.assign(Feed.row({
            "id": id,
            "preview": h.texts[id] ?? "",
            "isImage": false
        }), more));
    }
    function pick(id) {
        face.select(daemon.feed.indexOf(id));
    }
    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 1000, Date.now(), false, ""));
    }
    // The probe answered: the engine and these models are on the disk, or no engine at all
    function probed(pairs) {
        const run = take("status");
        run.forEach(r => {
            if (pairs !== null)
                r.on.stdout(JSON.stringify({
                    "engine": true,
                    "pairs": pairs
                }));
            r.on.exit(pairs === null ? -1 : 0);
        });
        return run.length;
    }

    readonly property var steps: [() => {
            daemon.tab = "clipboard";
            daemon.tools.runner = fake;
            daemon.store.runner = (argv, input, done) => {};
            daemon.tools.present = {
                "python3": true,
                "pdftotext": true
            };
            daemon.settings = Object.assign({}, daemon.settings, {
                "myLanguage": "fr"
            });
            h.runs = [];
        }, () => {
            translator.probe();
            tally.check("the probe's argv is fixed", h.runs.filter(r => r.argv.includes("status")).map(r => r.argv), [Rules.statusArgv(home, script)]);
            probed([["en", "fr"]]);
            tally.check("the engine is there, with its model; my language is the setting's", [translator.available, translator.pairs, translator.my], [true, [["en", "fr"]], "fr"]);
            clip(1);
            clip(2);
            clip(3);
            clip(4);
            clip(5);
            daemon.feed.rows.insert(0, Object.assign(Feed.row({
                "id": -1,
                "preview": "••••••",
                "isImage": false
            }), {
                "kind": "secret",
                "lang": ""
            }));
            tally.check("the rows are tagged as they come: English, French, none for code, German", [1, 2, 3, 4].map(id => daemon.feed.rows.get(daemon.feed.indexOf(id)).lang), ["en", "fr", "", "de"]);
            pick(2);
        }, () => {
            tally.check("a French row: no card, nothing asked, no worker", [card.shows, card.visible, Object.keys(translator.results).length, take("serve").length], [false, false, 0, 0]);
            pick(3);
        }, () => {
            tally.check("code: no card, nothing asked", [card.shows, Object.keys(translator.results).length, take("serve").length], [false, 0, 0]);
            pick(-1);
        }, () => {
            tally.check("a held secret: no card, nothing asked", [card.shows, Object.keys(translator.results).length, take("serve").length], [false, 0, 0]);
            translator.ask("probe|secret", "ghp_abcdefghijklmnopqrstuvwxyzABCDEFGHIJ is the token you asked for yesterday, keep it safe");
            tally.check("a secret asked outright is refused before anything: same, no worker, nothing kept", [translator.results["probe|secret"].state, take("serve").length, Object.keys(translator.waits).length], ["same", 0, 0]);
            translator.forget("probe|secret");
            // Passing over the German row on the way to the English one
            pick(4);
            pick(1);
            tally.check("selecting a foreign row asks nothing at once: the card waits, soft bars in the translation's place", [card.shows, card.status, named("translateShimmer").visible, take("serve").length, named("fromChip").word, named("toChip").word], [true, "waiting", true, 0, "EN", "FR"]);
        }, () => {
            const run = take("serve");
            tally.check("300 ms on the row: one worker, its argv fixed, the text nowhere in it", [run.map(r => r.argv), run[0]?.on.keep, run[0]?.argv.join(" ").includes("restart")], [[Rules.serveArgv(home, script, false)], true, false]);
            h.worker = run[0];
            const sent = asks(run[0]);
            tally.check("the text goes on its stdin, as one line, for the row the selection rests on only", [sent.length, sent[0]?.from, sent[0]?.to, sent[0]?.text], [1, "en", "fr", h.english]);
            h.asked = sent[0].id;
            say(run[0], { "ready": true, "pairs": [["en", "fr"]] });
            tally.check("translating: still the bars; the eyebrow says so", [card.status, named("translateShimmer").visible, named("translateEyebrow").text, paras().length], ["translating", true, "Translating…", 0]);
            const speed = Theme.currentAnimationBaseDuration;
            const light = [face.moving, named("translateShimmerRun").running];
            Theme.currentAnimationBaseDuration = 0;
            tally.check("the light travels over the bars while the face moves; with motion off they stand still", [light, face.moving, named("translateShimmerRun").running, named("translateShimmer").visible], [[true, true], false, false, true]);
            Theme.currentAnimationBaseDuration = speed;
            h.barsAt = named("translateShimmer").mapToItem(card, 0, 0).y;
            tally.check("four bars, each in a line of the text's own height", named("translateShimmer").height, 4 * card.pitch);
            say(h.worker, { "id": h.asked, "part": "Veuillez redémarrer le service." });
            tally.check("the first paragraph shows as it comes, bars still under it", [card.status, paras().map(p => p.text), named("translateShimmer").visible, card.translated], ["translating", ["Veuillez redémarrer le service."], true, ""]);
            h.first = paras()[0];
        }, () => {
            tally.check("it stands where the first bar was, one bar under it for the one paragraph left", [h.first.mapToItem(card, 0, 0).y, h.first.height, named("translateShimmer").height], [h.barsAt, card.pitch, card.pitch]);
            say(h.worker, { "id": h.asked, "part": "" });
            say(h.worker, { "id": h.asked, "part": "Merci de votre patience." });
            tally.check("the next one is a block of its own: the first is the same block", [paras().map(p => p.text), paras()[0] === h.first], [["Veuillez redémarrer le service.", "Merci de votre patience."], true]);
            tally.check("it was the last: the bars leave with it, before the worker says done, and nothing scrolls", [card.status, named("translateShimmer").visible, named("translateScroll").over, named("translateFade").visible], ["translating", false, false, false]);
        }, () => {
            tally.check("half a line under the first, which did not move", [h.first.mapToItem(card, 0, 0).y, paras()[1].y - h.first.y - h.first.height], [h.barsAt, Theme.spacingS]);
            say(h.worker, { "id": h.asked, "ok": true, "text": "Veuillez redémarrer le service.\n\nMerci de votre patience." });
            tally.check("done: the translation whole, the bars gone, the eyebrow names the language", [card.status, card.translated, named("translateShimmer").visible, named("translateEyebrow").text], ["done", "Veuillez redémarrer le service.\n\nMerci de votre patience.", false, "French"]);
            tally.check("the paragraphs already read are the same blocks: none lands again", [paras()[0] === h.first, paras().length], [true, 2]);
            tally.check("the original is on top, dimmer and smaller than the translation, an excerpt that keeps its line breaks", [named("translateOriginal").y < named("translateAnswer").y, named("translateSource").font.pixelSize < paras()[0].font.pixelSize, named("translateSource").text, named("translateSource").maximumLineCount], [true, true, h.english.replace(/\n\n/g, "\n"), 2]);
        }, () => {
            tally.check("it all fits: no fade, the FR chip is full", [named("translateFade").visible, named("translateFadeTop").visible, named("toChip").hollow], [false, false, false]);
            named("translateSwap").clicked();
        }, () => {
            tally.check("swap: the translation is first, the original one line at the foot, the header still reads EN → FR", [card.swapped, named("translateAnswer").y, named("translateOriginal").visible, named("translateFoot").visible, named("translateFootText").text, named("translateScroll").contentY, named("fromChip").word, named("toChip").word], [true, 0, false, true, h.english.replace(/\s+/g, " "), 0, "EN", "FR"]);
            named("translateSwap").clicked();
            const toasts = ToastService.said.length;
            named("translateCopy").clicked();
            tally.check("the copy button sends the translation through DMS; the row is not pasted", [copies(), h.pasted], [["Veuillez redémarrer le service.\n\nMerci de votre patience."], []]);
            tally.check("the toast never shows it", ToastService.said.slice(toasts).map(s => s.trim()), ["Translation copied"]);
            key(Qt.Key_Return);
            tally.check("Enter pastes the original entry", [h.pasted, copies()], [["entry 1"], []]);
            h.pasted = [];
            // The card came by itself: Esc is not its key, Shelf closes at the first press
            let closes = 0;
            face.host = {
                "close": () => closes++
            };
            key(Qt.Key_Escape);
            tally.check("Esc on a card nobody asked for closes Shelf at once: the card stays for the next time", [closes, card.shows, face.untranslated[1]], [1, true, undefined]);
            face.host = null;
            const rest = [paras()[0].mapToItem(card, 0, 0).y, named("translateEyebrow").parent.height, named("translateScroll").contentHeight];
            tally.check("the hint to come is no higher than the language's own row", named("translateChosen").height <= named("translateEyebrow").parent.height, true);
            tally.check("Ctrl+T chooses the translation", [key(Qt.Key_T, Qt.ControlModifier), face.useTranslation, card.chosen], [true, true, true]);
            tally.check("the hint beside the language moves no line: the same places, the same height", [paras()[0].mapToItem(card, 0, 0).y, named("translateEyebrow").parent.height, named("translateScroll").contentHeight], rest);
            key(Qt.Key_Return);
            tally.check("then Enter pastes the translation, as a new text; the entry is not rewritten", [copies(), h.pasted, h.sent.filter(s => s[0] === "clipboard.editEntry").length], [["Veuillez redémarrer le service.\n\nMerci de votre patience."], ["clipboard"], 0]);
            h.pasted = [];
            tally.check("Esc sends the card away: the row has its plain preview back", [key(Qt.Key_Escape), card.shows, card.visible, face.untranslated[1], face.translating], [true, false, false, true, null]);
            tally.check("Ctrl+T brings it again, with the translation kept", [key(Qt.Key_T, Qt.ControlModifier), card.shows, card.status, card.translated.startsWith("Veuillez"), face.untranslated[1]], [true, true, "done", true, undefined]);
            named("translateClose").clicked();
            tally.check("its close button does as Esc", [card.shows, face.untranslated[1]], [false, true]);
            key(Qt.Key_T, Qt.ControlModifier);
            pick(5);
        }, () => {
            tally.check("another row: the choice is let go, the same worker is asked, no new one", [face.useTranslation, take("serve").length, asks(h.worker).map(a => a.text)], [false, 0, [h.texts[5]]]);
            say(h.worker, { "id": h.asked + 1, "ok": true, "text": "Page introuvable." });
            pick(1);
        }, () => {
            tally.check("a row seen again is served from memory: nothing written, done at once", [asks(h.worker).length, card.status, card.translated.startsWith("Veuillez")], [0, "done", true]);
            // The public API, as the Live Text bubble uses it
            const before = translator.revision;
            translator.ask("ocr|7", "This sentence was read in a picture and\nit is long enough to be sure about.");
            const r = translator.results["ocr|7"];
            tally.check("ask(key, text): results[key] holds state, from, to, text; revision moved", [r.state, r.from, r.to, r.text, translator.revision > before, translator.available], ["translating", "en", "fr", "", true, true]);
            const sent = asks(h.worker);
            tally.check("a sentence the picture wrapped is sent as one line", sent.map(a => a.text), ["This sentence was read in a picture and it is long enough to be sure about."]);
            say(h.worker, { "id": sent[0].id, "part": "Cette phrase a été lue." });
            tally.check("its text grows while translating", [translator.results["ocr|7"].state, translator.results["ocr|7"].text], ["translating", "Cette phrase a été lue."]);
            say(h.worker, { "id": sent[0].id, "ok": true, "text": "Cette phrase a été lue dans une image." });
            tally.check("then done, whole", [translator.results["ocr|7"].state, translator.results["ocr|7"].text], ["done", "Cette phrase a été lue dans une image."]);
            translator.ask("ocr|8", "Cette phrase est déjà en français, il n'y a rien à faire pour elle.");
            translator.ask("ocr|9", "ok");
            tally.check("my language, or a text too short to be sure: same", [translator.results["ocr|8"].state, translator.results["ocr|8"].from, translator.results["ocr|9"].state, asks(h.worker).length], ["same", "fr", "same", 0]);
            // A line with no small word is unsure: no chip, but a translation asked by hand takes the best guess
            translator.ask("ocr|11", "Comprar pan, leche y huevos");
            translator.ask("ask|11", "Comprar pan, leche y huevos", true);
            tally.check("an unsure language: same unasked; asked by hand, its best guess is taken (here its model is missing)", [translator.results["ocr|11"].state, translator.results["ask|11"].state, translator.results["ask|11"].from, translator.results["ask|11"].need], ["same", "missing", "es", "model"]);
            translator.forget("ocr|11");
            translator.forget("ask|11");
            tally.check("forgotten: nothing waits, no hand is kept", [Object.keys(translator.waits).length, Object.keys(translator.hands).length], [0, 0]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "neverTranslate": ["en"]
            });
            translator.ask("ocr|10", "This sentence was read in a picture and it is long enough to be sure about.");
            tally.check("a language never to translate: same", [translator.results["ocr|10"].state, card.shows], ["same", false]);
            daemon.settings = Object.assign({}, daemon.settings, {
                "neverTranslate": []
            });
            // A hung worker, on a row the card shows
            translator.guard.interval = 200;
            clip(6);
            pick(6);
        }, () => {
            tally.check("no answer in time: the worker is killed, the card says so and offers another try", [h.killed.filter(k => k.includes("serve")).length, translator.worker, card.status, named("translateFault").visible, named("translateWhy").text, named("translateRetry").visible, named("translateShimmer").visible], [1, null, "failed", true, "The translation took too long.", true, false]);
            // One layout for what is said in place of a translation: the tile, then the words
            const tile = walk(named("translateFault"), o => o.objectName === "translateTile", [])[0];
            tally.check("the failure wears its tile at the left of its words, under the eyebrow", [tile.visible, tile.width, tile.mapToItem(card, 0, 0).x < named("translateWhy").mapToItem(card, 0, 0).x, tile.mapToItem(card, 0, 0).y > named("translateEyebrow").mapToItem(card, 0, 0).y], [true, Theme.buttonHeightS, true, true]);
            translator.guard.interval = Rules.most.ms;
            asks(h.worker);
            named("translateRetry").clicked();
            const run = take("serve");
            tally.check("Try again: a new worker gets the text once more, the card waits again", [run.length, asks(run[0]).map(a => a.text), card.status, named("translateFault").visible], [1, [h.long], "translating", false]);
            run[0].on.exit(1);
            tally.check("a worker that ends by itself: other words, and another try", [card.status, named("translateWhy").text, named("translateRetry").visible], ["failed", "The translator stopped.", true]);
            named("translateRetry").clicked();
            const next = take("serve");
            const again = asks(next[0]);
            tally.check("asked again: one line to one new worker", [next.length, again.length], [1, 1]);
            say(next[0], { "id": again[0].id, "ok": false, "error": "huge" });
            tally.check("a text too long: no try can help", [card.status, named("translateWhy").text, named("translateRetry").visible], ["failed", "This text is too long to translate.", false]);
            // A long translation, in the same card
            card.retry();
            const id = asks(next[0])[0].id;
            const long = [1, 2, 3, 4].map(n => ("Paragraphe " + n + " : une phrase assez longue pour remplir plusieurs lignes de la carte. ").repeat(3).trim());
            say(next[0], { "id": id, "ok": true, "text": long.join("\n\n") });
            h.worker = next[0];
        }, () => {
            const scroll = named("translateScroll");
            const top = named("translateAnswer").y + named("translateText").y;
            const last = paras().filter(p => top + p.y < scroll.height).pop();
            tally.check("a translation longer than the card: it ends on a whole line of a paragraph, under a fade", [card.status, scroll.contentHeight > scroll.height, (scroll.height - top - last.y) % card.pitch, named("translateFade").visible, named("translateFadeTop").visible], ["done", true, 0, true, false]);
            scroll.contentY = scroll.contentHeight - scroll.height;
            tally.check("scrolled to its end: no fade under it, one over it", [named("translateFade").visible, named("translateFadeTop").visible], [false, true]);
            tally.check("in the pane no lone glyph stands beside the chips, and the excerpt has no button", [named("translateTrust").visible, named("translateWhole").visible], [false, false]);
            // Seen wide (Space), the original first
            card.swapped = false;
            face.previewing = true;
        }, () => {
            const scroll = named("translateScroll");
            const source = named("translateSource");
            tally.check("wide: the original is still an excerpt, two lines, so the translation starts in the sheet's top two fifths, its header counted; the trust is said in words", [card.wide, source.visible, source.lineCount, source.truncated, named("translateWhole").visible, named("translateWhole").text, (scroll.y + named("translateAnswer").y) * 2.5 < card.height, named("translateTrust").visible, scroll.contentY], [true, true, 2, true, true, "Show all", true, true, 0]);
            h.answerAt = named("translateAnswer").y;
            named("translateWhole").clicked();
        }, () => {
            tally.check("Show all: the original whole, a block a paragraph, the translation under it", [card.whole, named("translateSource").visible, named("translateWhole").text, named("translateAnswer").y > h.answerAt + card.fine], [true, false, "Show less", true]);
            named("translateWhole").clicked();
        }, () => {
            tally.check("Show less: the excerpt again, the translation back where it was", [card.whole, named("translateSource").visible, named("translateAnswer").y], [false, true, h.answerAt]);
            face.previewing = false;
        }, () => {
            // The German row: its model is not there
            pick(4);
        }, () => {
            tally.check("a missing model: the plain preview stays, one line under it offers the translation; nothing is asked", [card.shows, card.visible, card.banner, named("translateBanner").visible, named("translateBanner").text, Object.keys(translator.results).filter(k => !k.startsWith("ocr")).length, asks(h.worker).length], [false, false, true, true, "Translate into French", 0, 0]);
            named("translateBanner").clicked();
        }, () => {
            const offer = named("translateOffer");
            tally.check("it opens the card: the model by its language, the size in the line under a button too narrow for it; the FR chip an outline; no worker asked", [card.shows, card.status, card.result.need, card.result.pairs, card.result.mb, offer.visible, named("translateHeadline").text, offer.full, named("translateInstall").text === offer.label, named("translateStep").text, named("toChip").hollow, asks(h.worker).length], [true, "missing", "model", [["de", "en"]], 151, true, "The German model is missing.", "Download the German model (151 MB)", true, offer.label === offer.full ? "Downloaded once, then it works offline." : "151 MB, downloaded once, then it works offline.", true, 0]);
            let at = offer;
            while (at && at.objectName !== "translateScroll")
                at = at.parent;
            tally.check("the offer is on the card itself, not in what scrolls", at, null);
            named("translateInstall").clicked();
            const run = take("model");
            tally.check("the button runs the model command, its argv fixed", run.map(r => r.argv), [Rules.modelArgv(home, script, "de", "fr")]);
            run[0].on.stdout("P model 50000000 151000000");
            tally.check("its progress: the step by name, the share, the megabytes, a Cancel; the button gone", [named("translateProgress").visible, Math.round(named("translateBar").progress * 100), named("translateStepTitle").text, named("translatePercent").text, named("translateStepDetail").text, named("translateCancel").visible, named("translateInstall").visible], [true, 33, "Downloading the German model", "33 %", "50 / 151 MB", true, false]);
            named("translateCancel").clicked();
            run[0].on.exit(1);
            tally.check("Cancel stops the download: no error is said, the offer is back", [h.killed.filter(k => k.includes(" model ")).length, translator.working, translator.installError, named("translateInstall").visible, named("translateInstall").text === offer.label], [1, null, "", true, true]);
            probed([["en", "fr"]]);
            named("translateInstall").clicked();
            take("model")[0].on.exit(0);
            tally.check("ended: the probe runs again", [translator.working, h.runs.filter(r => r.argv.includes("status")).length], [null, 1]);
            probed([["en", "fr"], ["de", "en"]]);
            const fresh = take("serve");
            tally.check("then the card asks again by itself: a new worker, which sees the new model, gets the German text; the old one is let go", [card.status, fresh.length, asks(fresh[0]).map(a => [a.from, a.to, a.text]), asks(h.worker).length, h.killed.filter(k => k.includes(" serve")).length > 0], ["translating", 1, [["de", "fr", h.german]], 0, true]);
            h.worker = fresh[0];
            // The engine leaves
            translator.remove();
            tally.check("Remove deletes Shelf's own folder only, the worker let go first", [take("rm").map(r => r.argv), translator.worker], [[["rm", "-rf", "--", home]], null]);
        }, () => {
            h.runs = [];
            translator.probe();
            probed(null);
            tally.check("the original is dimmed under the full ink of the translation", [named("translateSource").color.a < 0.7, card.dim.a >= 0.65], [true, true]);
            tally.check("no engine: not available; the card offers the install, with its size", [translator.available, card.status, card.result.need, named("translateInstall").text, named("translateStep").text.includes("1.4")], [false, "missing", "engine", "Install translation", true]);
            h.width = 500;
            h.height = 480;
        }, () => {
            const button = named("translateInstall");
            const foot = button.mapToItem(card, 0, button.height).y;
            tally.check("in the smallest pane the button is whole inside the card, the original's excerpt gone, the headline short", [button.visible, button.mapToItem(card, 0, 0).y >= 0, foot <= card.height, named("translateOriginal").visible, named("translateHeadline").text, named("translateHeadline").lineCount], [true, true, true, false, "Offline translation", 1]);
            tally.check("there the header keeps its swap and lets its close button go; the offer has no tile", [named("translateSwap").visible, named("translateClose").visible, walk(named("translatePitch"), o => o.objectName === "translateTile", [])[0].visible], [true, false, false]);
            // The download's detail line there: one line, the megabytes whole, the step let go
            named("translateInstall").clicked();
            h.small = take("install")[0];
            h.small.on.stdout("P model 27000000 65000000");
        }, () => {
            const detail = named("translateStepDetail");
            tally.check("in the smallest pane the detail is one whole line beside Cancel", [detail.lineCount, detail.truncated, detail.text.endsWith("27 / 65 MB"), detail.text === detail.both || detail.text === detail.size], [1, false, true, true]);
            named("translateCancel").clicked();
            h.small.on.exit(1);
            h.width = 650;
            h.height = 550;
        }, () => {
            named("translateInstall").clicked();
            const run = take("install");
            tally.check("one click: the install command, from the text's language to mine", run.map(r => r.argv), [Rules.installArgv(script, home, "de", "fr")]);
            run[0].on.stdout("P engine 30 60");
            tally.check("its steps in words, the second of three", [Math.round(named("translateBar").progress * 100), named("translateStepTitle").text, named("translatePercent").text, named("translateStepDetail").text], [50, "Fetching Argos Translate", "50 %", "Step 2 of 3"]);
            tally.check("one install at a time", [translator.install("de"), take("install").length], [false, 0]);
            run[0].on.exit(3);
            tally.check("it failed: the reason in words, and another try", [named("translateStep").text, named("translateInstall").visible, named("translateInstall").text], ["The download failed. Check the connection.", true, "Try again"]);
            probed(null);
            named("translateInstall").clicked();
            take("install")[0].on.exit(0);
            probed([["en", "fr"], ["de", "en"]]);
            tally.check("it ended well: asked again with no second click", [card.status, take("serve").length], ["translating", 1]);
            // A Markdown file of the shelf, through the menu's Translate
            daemon.tab = "shelf";
            add("notes.md");
            add("scan.pdf");
            add("letter.pdf");
            face.select(daemon.store.indexOf(h.ids["notes.md"]));
        }, () => {
            const entries = face.commands().filter(c => c.id === "menu" && c.entry.id === "translate");
            tally.check("Ctrl+K lists Translate for a Markdown file; no card before it is asked", [entries.length, card.shows], [1, false]);
            face.command(entries[0]);
            const read = take("head");
            tally.check("the file's start is read with head, nothing else", read.map(r => r.argv[0]), ["head"]);
            read[0].on.stdout("We could not find the page you were looking for, please try again later.");
            read[0].on.exit(0);
            tally.check("the same card opens on the file, asked at once, with a close button", [card.shows, card.status, named("translateClose").visible, named("translateSource").text.startsWith("We could")], [true, "translating", true, true]);
            tally.check("Esc closes it", [key(Qt.Key_Escape), face.translating, card.shows], [true, null, false]);
            face.select(daemon.store.indexOf(h.ids["scan.pdf"]));
        }, () => {
            face.picked(face.items, h.ids["scan.pdf"], { "id": "translate" });
            const read = take("pdftotext");
            tally.check("a PDF's first pages are read with pdftotext", read.map(r => r.argv), [Rules.pdfArgv("/made/up/scan.pdf")]);
            read[0].on.stdout("  \n\f");
            read[0].on.exit(0);
            tally.check("a PDF with no text: the card says so, nothing is asked", [card.shows, card.status, named("translateWhy").text, named("translateRetry").visible], [true, "failed", "There is no text to translate in this file.", false]);
            face.picked(daemon.shelfItems, face.it.id, {
                "id": "untranslate"
            });
            tally.check("the row menu's Close the translation sends the card away", [card.shows, face.translating], [false, null]);
            h.runs = h.runs.filter(r => r.argv.includes("serve"));
            holder.active = false;
            tally.check("closing the face leaves the worker to its idle timer", [translator.idle.interval, translator.worker !== null], [Rules.most.idle, true]);
        }, () => {
            tally.check("at rest nothing new runs", h.runs.filter(r => !r.argv.includes("serve")).length, 0);
        }]
    property var worker: null
    property int asked: 0
    property real answerAt: 0
    property real barsAt: 0
    property var first: null

    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
