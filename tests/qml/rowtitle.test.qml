import QtQuick
import qs.Common
import "ui"

// ui/Row.qml's title on the made-up rows: a line break or a tab in a file's name shows as ⏎ or a
// space (the row's own title stays as it is), a title cut short gives its whole text in DMS's
// tooltip on hover and a short one none, and copied code wears the code glyph, a monospace title
// and Code in its status line, never a secret nor prose. Run with tests/qml/run.sh.
Item {
    id: h
    width: 500
    height: 480

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function rowOf(title) {
        return walk(face, c => c.hint !== undefined && c.entry?.title === title, [])[0];
    }
    function titleOf(row) {
        return walk(row, c => c.isMonospace !== undefined && c.maximumLineCount === 1, [])[0];
    }
    function glyphOf(row) {
        return walk(row, c => c.filled !== undefined && c.name !== undefined && c.visible, [])[0]?.name;
    }
    function tipOf(row) {
        return walk(row, c => c.idle !== undefined && c.multiline !== undefined, [])[0] ?? null;
    }

    readonly property string longName: "Rapport_annuel_final_VERSION_DEFINITIVE_relu_par_la_direction_2026-12-01_v14_signé.pdf"
    readonly property string py: ["import json", "", "def load(path):", "    with open(path) as f:", "        return json.load(f)"].join("\n")
    readonly property string leaky: h.py + "\ntoken = \"ghp_" + "Zx9".repeat(12) + "\""
    readonly property string prose: "Buy milk\nand bread on the way home"

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            daemon.shelfItems.insert(0, daemon.item({ "kind": "file", "title": "line\nbreak.txt", "sub": "TXT · 3 B" }));
            daemon.shelfItems.insert(1, daemon.item({ "kind": "file", "title": "tab\there\r\nx.txt", "sub": "TXT · 3 B" }));
            daemon.shelfItems.insert(2, daemon.item({ "kind": "pdf", "title": h.longName, "sub": "PDF · 12 MiB" }));
        }, () => {
            const nl = rowOf("line\nbreak.txt");
            tally.check("a line break in a file's name shows as ⏎, the row keeps its name", [titleOf(nl).text, nl.entry.title], ["line⏎break.txt", "line\nbreak.txt"]);
            tally.check("a tab shows as a space, CR LF as one ⏎", titleOf(rowOf("tab\there\r\nx.txt")).text, "tab here⏎x.txt");
            const long = rowOf(h.longName);
            tally.check("a long name is cut short", titleOf(long).truncated, true);
            long.hint(true);
            tally.check("hovered: DMS's tooltip shows the whole name, as plain text", [tipOf(long)?.shown, tipOf(long)?.text, tipOf(long)?.multiline], [true, h.longName, true]);
            long.hint(false);
            tally.check("left: the tooltip goes", tipOf(long)?.shown ?? false, false);
            const short = rowOf("line\nbreak.txt");
            short.hint(true);
            tally.check("a name that fits gives no tooltip", tipOf(short), null);
        }, () => {
            tally.check("the tooltip host is let go once closed", tipOf(rowOf(h.longName)), null);
            // A send that fails later: rclone's words arrive on the row once it is shown, and reach its tooltip
            daemon.shelfItems.insert(0, daemon.item({ "kind": "folder", "title": "GSI", "done": "The upload failed.", "ok": false }));
        }, () => {
            daemon.shelfItems.setProperty(0, "why", "directory not found");
            const gsi = rowOf("GSI");
            gsi.hint(true);
            tally.check("a failed shelf row: its tooltip has the sentence and rclone's words", tipOf(gsi)?.text, "The upload failed.\ndirectory not found");
            gsi.hint(false);
        }, () => {
            daemon.tab = "clipboard";
            daemon.clipItems.insert(0, daemon.item({ "title": h.py, "plain": h.py }));
            daemon.clipItems.insert(1, daemon.item({ "title": h.leaky, "plain": h.leaky }));
            daemon.clipItems.insert(2, daemon.item({ "title": h.prose, "plain": h.prose }));
        }, () => {
            const code = rowOf(h.py);
            tally.check("copied code: code glyph, monospace title, Code in its status", [code.code, glyphOf(code), titleOf(code).isMonospace, code.status().split(" · ")[0]], [true, "code", true, "Code"]);
            const leak = rowOf(h.leaky);
            tally.check("code holding a secret stays a plain text row", [leak.code, glyphOf(leak), titleOf(leak).isMonospace], [false, "notes", false]);
            const prose = rowOf(h.prose);
            tally.check("prose stays a text row", [prose.code, glyphOf(prose), prose.status().split(" · ")[0]], [false, "notes", "Text"]);
            tally.check("a copied text's title is left as it is, no ⏎", titleOf(prose).text, h.prose);
        }]

    Timer {
        property int step: 0
        interval: 500
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
