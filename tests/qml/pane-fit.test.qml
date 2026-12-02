import QtQuick
import qs.Common
import qs.Services
import "ui"

// What the pane draws keeps its tone and its room: a command's danger pill in the error colour
// (its `said` is not the cloud chip's row of the same name), a colour's figures inside the
// narrowest pane, and a folder's "N more" under the rows that fit, never past the clip.
// Made-up rows only. Run with tests/qml/run.sh.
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
    // The current row becomes a made-up row of `kind` on the clipboard tab
    function showKind(kind) {
        daemon.tab = "clipboard";
        const at = Array.from({
            "length": daemon.clipItems.count
        }, (_, i) => i).find(i => daemon.clipItems.get(i).kind === kind);
        if (at === undefined)
            daemon.clipItems.insert(0, Object.assign({}, daemon.clipItems.get(0), {
                "id": 9000 + kind.length,
                "kind": kind,
                "title": kind === "color" ? "#FDB975" : "git push --force"
            }));
        face.show(at ?? 0);
    }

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
    Component {
        id: listingC
        Preview {
            width: 300
            height: 210
            moving: false
            spatial: null
            accent: "#808080"
        }
    }

    readonly property var steps: [() => {
            h.showKind("command");
        }, () => {
            const mark = walk(face, c => c.tone !== undefined && c.said !== undefined, [])[0];
            tally.check("a command's danger pill takes the error colour", [face.it.kind, Qt.colorEqual(mark.tone, Theme.error), mark.visible], ["command", true, true]);
            h.showKind("color");
        }, () => {
            const row = walk(face, c => c.objectName === "figures" && c.visible, [])[0];
            const shown = row.shown;
            const last = shown[shown.length - 1];
            tally.check("a colour's two figures stay inside the narrow pane", [face.it.kind, shown.length, Math.round(last.x + last.width) <= Math.round(row.width)], ["color", 2, true]);
            const hsl = walk(row, c => c.text === "30°, 97 %, 73 %", [])[0];
            tally.check("the HSL figure elides rather than runs off", hsl?.elide, Text.ElideRight);
            // A folder of 24 with its first 6 read, in a box room for 5 rows (40 px each)
            const p = listingC.createObject(h, {
                "it": {
                    "kind": "folder",
                    "title": "Projets"
                },
                "listing": {
                    "total": 24,
                    "entries": ["a", "b", "c", "d", "e", ".git"].map(n => ({
                                "name": n,
                                "folder": true,
                                "size": 0
                            }))
                }
            });
            const more = walk(p, c => c.objectName === "more", [])[0];
            const box = more.parent;
            tally.check("the narrow listing says how many are not on view, inside its box", [box.shows, more.visible, more.text, more.y + more.height <= box.height], [box.shows, true, (24 - box.shows) + " more", true]);
            tally.check("one row's place is kept for it", box.shows, Math.floor(box.height / Theme.buttonHeightS) - 1);
            p.wide = true;
            tally.check("wide, every entry read is in the list; the rest are counted", [box.shows, more.text, more.y + more.height <= box.height], [6, "18 more", true]);
            p.listing = {
                "total": 2,
                "entries": [{
                        "name": "a",
                        "folder": false,
                        "size": 1
                    }, {
                        "name": "b",
                        "folder": false,
                        "size": 1
                    }]
            };
            p.wide = false;
            tally.check("all on view: no \"more\"", more.visible, false);
            p.destroy();
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
