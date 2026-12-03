import QtQuick
import "window"

// The shelf's own window loads with the daemon's made-up rows and no QML warning: closed it
// holds no face; opened it builds one on the daemon, is the face's host, and sits just under
// the stub's top bar at the size of DMS's default clipboard sheet; a drag onto the strip
// opens it on the shelf tab, not for a shelf row on its way out; a click outside closes it
// and the face goes, as Escape does once the face has `host`. Run with tests/qml/run.sh.
Item {
    id: h

    // The stand-in DModal fills its parent, which stands for the screen
    width: 1920
    height: 1080

    ShelfDaemon {
        id: daemon
    }
    ShelfWindow {
        id: win

        daemon: daemon
    }
    DropStrip {
        id: strip

        window: win
        active: true
    }
    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            tally.check("closed: no face built", [win.contentLoader.item, daemon.face], [null, null]);
            // The stub's bar: 32 + 4 of padding, 4 of spacing, then Theme.spacingL (16)
            tally.check("the default sheet's size, under the bar", [win.modalWidth, win.modalHeight, win.customPosition.x, win.customPosition.y], [650, 550, 635, 56]);
            tally.check("no scrim, placed by hand", [win.showBackground, win.positioning], [false, "custom"]);
            tally.check("one strip per screen, as wide as the sheet, never the keyboard", [strip.count, strip.objectAt(0).implicitWidth, strip.objectAt(0).focusable], [Qt.application.screens.length, 650, false]);
            daemon.grabbed = {
                "model": daemon.shelfItems,
                "id": daemon.shelfItems.get(0).id
            };
            win.dragOpen(null);
            tally.check("a shelf row dragged over the strip does not open it", win.shouldBeVisible, false);
            daemon.grabbed = null;
            daemon.tab = "clipboard";
            win.dragOpen(Qt.application.screens[0]);
        }, () => {
            const face = win.contentLoader.item;
            tally.check("a drag onto the strip opens it on the shelf tab", [win.shouldBeVisible, daemon.tab], [true, "shelf"]);
            tally.check("on the strip's screen", win.targetScreen === Qt.application.screens[0], true);
            win.openOn(null);
            tally.check("a tab switch keeps it on its screen", [win.shouldBeVisible, win.targetScreen === Qt.application.screens[0]], [true, true]);
            tally.check("its face is the daemon's", face !== null && daemon.face === face, true);
            // ui/ShelfFace.qml gains `host` in another branch; until then there is nothing to check
            if ("host" in face)
                tally.check("the window is the face's host", face.host === win, true);
            win.backgroundClicked();
        }, () => {
            tally.check("a click outside closes it and the face goes", [win.shouldBeVisible, win.contentLoader.item, daemon.face], [false, null, null]);
            strip.active = false;
            tally.check("no strip while an Island hosts the face", strip.count, 0);
            win.openOn(null);
        }, () => {
            tally.check("opened again, on the focused screen", [win.shouldBeVisible, win.targetScreen, daemon.face !== null], [true, null, true]);
            // The wide preview asks for room (ShelfFace.regrow): as tall as 92 % of the screen,
            // as wide as DMS's largest sheet, at most
            win.contentLoader.item.wantWidth = 2000;
            win.contentLoader.item.wantHeight = 2000;
        }, () => {
            tally.check("it grows to what the face asks, within the screen", [win.modalWidth, win.modalHeight], [860, Math.round(1080 * 0.92)]);
            win.contentLoader.item.wantWidth = win.contentLoader.item.wantHeight = 0;
        }, () => {
            tally.check("and back to the sheet once it asks for nothing", [win.modalWidth, win.modalHeight], [650, 550]);
            const face = win.contentLoader.item;
            if (!("host" in face))
                return win.close();
            face.key({
                "key": Qt.Key_Escape,
                "modifiers": Qt.NoModifier
            });
            tally.check("Escape closes it through its host", win.shouldBeVisible, false);
        }]

    Timer {
        property int step: 0

        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
