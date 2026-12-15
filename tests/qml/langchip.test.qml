import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Feed.js" as Feed

// The language chip of a clipboard row (ui/Row.qml), on real rows tagged as they come
// (core/Feed.js fields): "EN" on an English text, none on a French one, a held secret, code or
// a link; changing "My language" or the list never to translate shows or hides chips with no
// new fetch; the feature off hides them all; the made-up rows of the preview wear theirs.
// Nothing runs: the translator's probe is never answered. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var sent: []
    readonly property var texts: ({
            1: "Please restart the service before you apply the update, otherwise the changes will not take effect.",
            2: "Merci de redémarrer le service avant d'appliquer la mise à jour, sinon rien ne change.",
            3: "def main():\n    for item in items:\n        print(item)\n    return 0",
            4: "https://example.org/the-page-you-were-looking-for",
            5: "Bitte starten Sie den Dienst neu, bevor Sie das Update anwenden, sonst ändert sich nichts."
        })

    ShelfDaemon {
        id: shelf
        mock: false
        dms: QtObject {
            signal clipboardStateUpdate(var data)
            function sendRequest(method, params, callback) {
                h.sent.push(method);
            }
        }
    }
    ShelfDaemon {
        id: madeUp
        mock: true
    }
    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: ShelfFace {
            daemon: shelf
        }
    }
    Loader {
        id: second
        anchors.fill: parent
        active: false
        sourceComponent: ShelfFace {
            daemon: madeUp
        }
    }
    readonly property var face: holder.item
    readonly property var daemon: shelf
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
    // The chips that show, as [row id, word], in the list's order
    function chips(from) {
        return walk(from ?? face, o => o.objectName === "lang" && o.visible, []).map(c => [c.parent.entry.id, c.word]).sort((a, b) => a[0] - b[0]);
    }
    function set(more) {
        daemon.settings = Object.assign({}, daemon.settings, more);
    }

    readonly property var steps: [() => {
            daemon.tab = "clipboard";
            set({
                "myLanguage": "fr"
            });
            for (const id in h.texts)
                daemon.feed.rows.append(Feed.row({
                    "id": Number(id),
                    "preview": h.texts[id],
                    "isImage": false
                }));
            daemon.feed.rows.insert(0, Object.assign(Feed.row({
                "id": -1,
                "preview": "Please keep this token for the service safe and never share it.",
                "isImage": false
            }), {
                "kind": "secret"
            }));
        }, () => {
            // The English row becomes the current one
            const en = walk(face, o => o.objectName === "lang" && o.visible, []).find(c => c.parent.entry.id === 1);
            en.parent.ListView.view.currentIndex = 1;
        }, () => {
            const tones = walk(face, o => o.objectName === "lang" && o.visible, []).map(c => [c.parent.entry.id, String(c.tone) === String(c.parent.entry.id === 1 ? c.parent.accent : Theme.surfaceVariantText)]).sort((a, b) => a[0] - b[0]);
            tally.check("the current row's chip wears its accent, the others stay grey", tones, [[1, true], [5, true]]);
            tally.check("EN on the English row, DE on the German one; none on French, code, a link or a held secret", chips(), [[1, "EN"], [5, "DE"]]);
            const before = h.sent.length;
            set({
                "myLanguage": "en"
            });
            tally.check("my language becomes English: its chip goes, the French row gets one, with no new fetch", [chips(), h.sent.length - before], [[[2, "FR"], [5, "DE"]], 0]);
            set({
                "neverTranslate": ["de", "fr"]
            });
            tally.check("languages never to translate wear no chip", chips(), []);
            set({
                "myLanguage": "fr",
                "neverTranslate": []
            });
            tally.check("back as it was", chips(), [[1, "EN"], [5, "DE"]]);
            set({
                "translate": false
            });
            tally.check("the feature off: no chip at all", chips(), []);
            set({
                "translate": true
            });
            const chip = walk(face, o => o.objectName === "lang" && o.visible, [])[0];
            tally.check("the chip sits right of the title, which ends before it", [chip.width > 0, chip.x > chip.parent.width / 2], [true, true]);
            holder.visible = false;
            madeUp.tab = "clipboard";
            madeUp.settings = Object.assign({}, madeUp.settings, {
                "myLanguage": "fr"
            });
            second.active = true;
        }, () => {
            tally.check("the made-up rows of the preview wear theirs, the made-up secrets none", chips(second.item).map(c => c[1]).sort(), ["DE", "EN"]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        onTriggered: step < h.steps.length ? (h.steps[step++](), restart()) : tally.finish()
    }
}
