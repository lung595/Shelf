import QtQuick
import "core/Files.js" as Files

// core/Files.js listing() in the real QML engine, not gjs: V4 has no Intl and its localeCompare
// drops { numeric: true }, so gjs alone would not catch "f10" before "f2". Made-up names only.
// Run with tests/qml/run.sh.
Item {
    Tally {
        id: tally
    }

    Component.onCompleted: {
        try {
            const plain = ns => ns.map(n => ({ "name": n, "size": 0, "folder": false }));
            const names = l => l.entries.map(e => e.name);
            tally.check("numbers by value, accents next to their letter, hidden last", names(Files.listing(plain([".h", "f10", "Zeta", "été", "f2", "F1", "eta"]))),
                        ["eta", "été", "F1", "f2", "f10", "Zeta", ".h"]);
            tally.check("an archive keeps its tree", names(Files.listing(plain(["d/f10", "d", "d/f9", "a"]))), ["a", "d", "d/f9", "d/f10"]);
            // A huge folder: `scan` entries are sorted, so the shell must not stall on them
            const many = plain(Array.from({ "length": Files.scan }, (_, i) => "f" + ((i * 7919) % Files.scan) + "été"));
            const start = Date.now();
            const shown = Files.listing(many);
            const took = Date.now() - start;
            print("listing of " + Files.scan + " entries: " + took + " ms");
            tally.check("the biggest folder sorts first entries right", names(shown).slice(0, 3), ["f0été", "f1été", "f2été"]);
            tally.check("... in under 2 s", took < 2000, true);
        } catch (e) {
            tally.check("no exception", String(e), "");
        }
        tally.finish();
    }
}
