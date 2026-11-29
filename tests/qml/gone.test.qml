import QtQuick
import qs.Common
import qs.Services
import "ui"

// A shelf row whose file went missing (store.refresh sets its "missing" role). On the made-up
// rows: it wears DMS's disabled ink, says "File not found", its picture is not read, it cannot
// be dragged, the pane greys its buttons, Enter, Ctrl+Enter, Ctrl+C and Ctrl+S only say why,
// F2 opens no field, and the menu keeps only Remove, which still removes it. The other rows
// are left as they were.
// Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    function row(at) {
        return walk(face, c => c.gone !== undefined && c.entry !== undefined && c.at === at, [])[0];
    }
    function press(r) {
        return walk(r, c => c.cursorShape !== undefined && c.drag !== undefined && c.dragged !== undefined, [])[0];
    }
    function deeds() {
        return walk(face, c => c.need !== undefined && c.installing !== undefined, []);
    }
    function key(k, modifiers) {
        face.key({
            "key": k,
            "modifiers": modifiers ?? Qt.NoModifier,
            "accepted": false
        });
    }
    function said() {
        return ToastService.said[ToastService.said.length - 1].trim();
    }
    // By their 8-bit form: a text's colour keeps no more
    function same(a, b) {
        return String(a) === String(b);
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

    property var id0: null
    property int count: 0

    readonly property var steps: [() => {
            daemon.tab = "shelf";
        }, () => {
            h.id0 = daemon.shelfItems.get(0).id;
            h.count = daemon.shelfItems.count;
            daemon.shelfItems.setProperty(0, "missing", true);
            // A picture that went with it: neither the row nor the pane may try to read it
            daemon.shelfItems.setProperty(0, "src", "file:///nowhere/gone.png");
        }, () => {
            const gone = h.row(0), kept = h.row(1);
            const title = h.walk(gone, c => c.text === daemon.shelfItems.get(0).title, [])[0];
            tally.check("the row wears DMS's disabled ink and says File not found", [gone.gone, h.same(gone.accent, Theme.onSurface_38), h.same(title.color, Theme.onSurface_38), h.walk(gone, c => c.text === "File not found", []).length], [true, true, true, 1]);
            tally.check("its picture is read neither by the row nor by the pane", h.walk(face, c => c.sourceSize !== undefined && String(c.source).includes("nowhere"), []).length, 0);
            tally.check("it cannot be dragged; the next row still can", [h.press(gone).drag.target, h.press(kept).drag.target !== null, kept.gone, h.same(kept.accent, Theme.onSurface_38)], [null, true, false, false]);
            tally.check("the pane greys every action button and none can be clicked", h.deeds().length > 0 && h.deeds().every(d => !d.enabled && h.same(d.iconColor, Theme.onSurface_38)), true);

            const toasts = ToastService.shown;
            const pinned = daemon.shelfItems.get(0).pinned;
            h.key(Qt.Key_Return);
            h.key(Qt.Key_Return, Qt.ControlModifier);
            h.key(Qt.Key_C, Qt.ControlModifier);
            h.key(Qt.Key_S, Qt.ControlModifier);
            tally.check("Enter, Ctrl+Enter, Ctrl+C and Ctrl+S only say File not found", [ToastService.shown - toasts, h.said(), daemon.shelfItems.get(0).pinned], [4, "File not found", pinned]);
            h.key(Qt.Key_F2);
            tally.check("F2 opens no rename field", face.renaming, null);
            h.key(Qt.Key_Menu);
        }, () => {
            const items = face.menu.menuItems.filter(i => i.type === "item");
            tally.check("the menu keeps only Remove", [items.length > 3, items.filter(i => i.enabled).map(i => i.text)], [true, ["Remove from the shelf"]]);
            face.menu.activate(items.find(i => i.text === "Remove from the shelf"));
            tally.check("and Remove still removes it", [daemon.shelfItems.count, daemon.indexOf(daemon.shelfItems, h.id0)], [h.count - 1, -1]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
