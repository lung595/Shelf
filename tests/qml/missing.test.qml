import QtQuick
import qs.Common
import qs.Services
import "ui"
import "core/Actions.js" as Actions

// A missing tool. On the made-up rows: nothing is greyed before the probe answers; then the
// drop pane's lines, their choices, the pane's buttons and the menu entries of an action whose tool is
// missing are greyed (DMS's disabled ink), the menu offers one Install per package, and a
// greyed action does nothing on a made-up row. On a real daemon with a fake runner: a drop,
// the pane button and the menu entry install the right package with pkexec, one at a time;
// a refusal gives one toast and changes nothing; the probe after a good install un-greys it.
// Never runs pkexec: the runner plays it. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    property var spawned: []
    // The exit of the last process the fake runner started and has not ended yet
    property var pending: null

    function walk(item, keep, out) {
        for (const child of item.children) {
            if (keep(child))
                out.push(child);
            walk(child, keep, out);
        }
        return out;
    }
    // The drop pane's lines (they open), then the open one's choices (they have ink); the
    // pane's buttons need and installing
    function cards() {
        return walk(face.dropPane, c => c.need !== undefined && c.open !== undefined, []);
    }
    function chips() {
        return walk(face.dropPane, c => c.need !== undefined && c.ink !== undefined, []);
    }
    function deeds() {
        return walk(face, c => c.need !== undefined && c.installing !== undefined, []);
    }
    function items() {
        return face.menu.menuItems.filter(i => i.type === "item");
    }
    function same(a, b) {
        return Qt.colorEqual(a, b);
    }

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Component {
        id: served

        ShelfDaemon {
            mock: false
        }
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            daemon.tab = "shelf";
            tally.check("before the probe answers, nothing is greyed", [daemon.tools.present, daemon.lacking(daemon.shelfItems, "image", Actions.tiles("image")[0], "")], [null, null]);
            // Only 7z and rclone found: the picture's ffmpeg, tesseract and exiftool are missing
            daemon.tools.present = {
                "dnf": true,
                "7z": true,
                "python3": true,
                "rclone": true
            };
            daemon.dragKind = "image";
            daemon.dragging = true;
        }, () => {
            const all = cards();
            tally.check("the lines whose first choice needs a missing tool name its package", all.map(t => t.need?.pkg ?? ""), ["ffmpeg-free", "perl-Image-ExifTool", ""]);
            const line = walk(all[0], c => c.text !== undefined && c.font?.pixelSize === Theme.fontSizeSmall && c.text.length > 1, [])[0];
            tally.check("its line says what installs it", line.text, "Install ffmpeg-free");
            // No package manager found: the line says how to get it, nothing installs
            const found = daemon.tools.present;
            daemon.tools.present = Object.assign({}, found, {
                "dnf": false
            });
            tally.check("no package manager: the line says how", [all[0].need.can, line.text], [false, "Install ffmpeg-free with your package manager"]);
            daemon.tools.present = found;
            face.mapOpen = 0;
        }, () => {
            const all = chips();
            tally.check("open, each choice of a missing tool is greyed", all.map(c => c.need?.pkg ?? ""), ["ffmpeg-free", "ffmpeg-free", "ffmpeg-free", "ffmpeg-free", "tesseract", "ffmpeg-free"]);
            tally.check("a greyed choice wears DMS's disabled ink and says Install", [same(all[0].ink, Theme.onSurface_38), same(all[0].color, Theme.onSurface_10), walk(all[0], c => c.text === "Install", []).length], [true, true, 1]);
            face.mapOpen = -1;
            daemon.dragging = false;
        }, () => {
            // The made-up shelf opens on a picture
            const kind = face.kind;
            const greyed = deeds().filter(d => d.need !== null);
            tally.check("on the picture (" + kind + "): the pane greys its buttons whose tool is missing", greyed.length > 0 && greyed.every(d => same(d.iconColor, Theme.onSurface_38) && d.enabled && d.tooltipText.startsWith("Install ")), true);
            const before = daemon.tools.installing;
            daemon.run(daemon.shelfItems, daemon.indexOf(daemon.shelfItems, face.it.id), greyed[0].modelData, "");
            tally.check("a greyed action on a made-up row installs nothing", [daemon.tools.installing, before], ["", ""]);
            face.key({
                "key": Qt.Key_Menu,
                "modifiers": Qt.NoModifier,
                "accepted": false
            });
        }, () => {
            const off = items().filter(i => i.enabled === false).map(i => i.text);
            tally.check("the menu greys those actions and offers Install per package", [off.length > 0, items().filter(i => i.text.startsWith("Install ")).every(i => i.enabled)], [true, true]);
            face.menu.hide();

            // --- a real daemon, a fake runner that holds each process until the step ends it ---
            const d = served.createObject(h);
            d.tools.runner = {
                "spawn": (argv, on) => {
                    h.spawned = h.spawned.concat([argv]);
                    h.pending = on;
                    return {
                        "kill": () => {}
                    };
                }
            };
            d.tools.present = {
                "dnf": true,
                "7z": true
            };
            d.store.items.append(d.item({
                "kind": "image",
                "title": "a.png",
                "url": "file:///d/a.png",
                "path": "/d/a.png"
            }));
            const convert = Actions.tiles("image")[0];
            tally.check("a shelf picture without ffmpeg: Convert needs ffmpeg-free", d.lacking(d.store.items, "image", convert, "WebP"), {
                "tools": ["ffmpeg"],
                "pkg": "ffmpeg-free",
                "can": true
            });
            d.run(d.store.items, 0, convert, "WebP", true);
            tally.check("a drop on the greyed tile installs its package, no job starts", [h.spawned, d.tools.installing, d.store.items.get(0).op], [[["pkexec", "dnf", "install", "-y", "ffmpeg-free"]], "ffmpeg-free", ""]);
            d.run(d.store.items, 0, convert, "PNG", false);
            d.menuDo(d.store.items, d.store.items.get(0).id, {
                "id": "install",
                "pkg": "tesseract"
            });
            tally.check("while it installs, nothing starts a second install", h.spawned.length, 1);
            const inst = IslandActivityService.entries.find(e => e.source === "shelf" && e.id === "install");
            tally.check("the Island shows the install, no share known and no Cancel", [inst?.title, inst?.value, inst?.progress, inst?.actions.length], ["Installing a tool", "", -1, 0]);
            const toasts = ToastService.shown;
            h.pending.exit(126);
            tally.check("a refusal: one plain toast, then the probe again", [ToastService.shown - toasts, ToastService.said[ToastService.said.length - 1].trim(), h.spawned[1][0], d.tools.installing], [1, "The authorisation was refused.", "sh", ""]);
            h.pending.stdout("7z");
            h.pending.stdout("dnf");
            h.pending.exit(0);
            tally.check("…which changes nothing: still greyed", d.lacking(d.store.items, "image", convert, "")?.pkg, "ffmpeg-free");
            // The menu entry, then a good install
            d.menuDo(d.store.items, d.store.items.get(0).id, {
                "id": "install",
                "pkg": "ffmpeg-free"
            });
            tally.check("the menu entry installs its package", h.spawned[2], ["pkexec", "dnf", "install", "-y", "ffmpeg-free"]);
            h.pending.exit(0);
            ["7z", "ffmpeg", "ffprobe", "dnf"].forEach(t => h.pending.stdout(t));
            h.pending.exit(0);
            tally.check("a good install: no toast, the probe un-greys the action", [ToastService.shown - toasts, d.lacking(d.store.items, "image", convert, "")], [1, null]);
            tally.check("the Text tile still needs tesseract", d.lacking(d.store.items, "image", Actions.tiles("image")[1], "")?.pkg, "tesseract");
            d.destroy();
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
