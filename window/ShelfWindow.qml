import QtQuick
import qs.Common
import qs.Modals.Common
import qs.Services
import "../ui"
import "../core/Host.js" as Host

// The shelf's own window, for when no Island can host the face: none passed the probe, DMS
// would not route the request to one, or the Advanced setting asks for the window. The same
// ShelfFace on the same daemon, just under the bar and at the size of DMS's clipboard sheet
// (Modals/PowerMenuModal.qml places itself the same way). It is the face's host: the face
// closes through host.close(), never through an Island controller or PopoutService.
// The face is built at each open and destroyed at close, so a closed window runs nothing.
DModal {
    id: root

    required property var daemon
    // Where the sheet's top goes: under the top bar or the Island's edge, whichever is lower
    readonly property real below: {
        const bar = SettingsData.getPrimaryBarConfig();
        const zone = Theme.barThickness(bar?.innerPadding ?? SettingsData.barInnerPaddingDefault, CompositorService.getScreenScale(effectiveScreen)) + (bar?.spacing ?? 4) + (bar?.bottomGap ?? 0);
        const onTop = bar && (bar.position ?? SettingsData.Position.Top) === SettingsData.Position.Top;
        return Math.max(onTop ? zone : 0, SettingsData.dankIslandEdgeOffset(effectiveScreen, "top")) + Theme.spacingL;
    }
    readonly property var sheet: Host.sheet(SettingsData.clipboardSize)

    // On that screen, or on the focused one for null (DModal's own choice)
    function openOn(screen) {
        targetScreen = screen;
        open();
    }

    // Something dragged onto the strip at the top of that screen: the shelf opens to take it.
    // Not for a shelf row on its way out (the window has just closed for it).
    function dragOpen(screen) {
        if (shouldBeVisible || daemon.grabbed)
            return;
        daemon.tab = "shelf";
        openOn(screen);
    }

    layerNamespace: "dms:shelf"
    showBackground: false
    positioning: "custom"
    useOverlayLayer: SettingsData.clipboardUseOverlayLayer
    modalWidth: Math.min(sheet[0], screenWidth - Theme.spacingXL * 2)
    modalHeight: Math.min(sheet[1], screenHeight - below - Theme.spacingL)
    customPosition: Qt.point((screenWidth - modalWidth) / 2, below)
    // Without a scrim DModal still reports clicks outside the sheet; it leaves closing to us
    onBackgroundClicked: close()

    content: Component {
        ShelfFace {
            id: face

            daemon: root.daemon
            focus: true
            // shortcut: set by hand while ui/ShelfFace.qml has no `host` property (other branch);
            // becomes `host: root` once it does
            Component.onCompleted: {
                if ("host" in face)
                    face.host = root;
                // As the Island's sessionStarted does: the search field takes the keyboard
                Qt.callLater(face.focusFace);
            }

            // The window's drop target, as the daemon's DropArea is the Island's: the same
            // handling without asking an Island to open, and a row dragged out closes the window.
            // shortcut: copied from ShelfDaemon.qml's dropZone; fold the two into one when the
            // daemon can be edited (dropZone would then skip requestActivity without a controller)
            DropArea {
                function track(drag) {
                    const at = mapToItem(face, drag.x, drag.y);
                    face.dragAt(at.x, at.y);
                }

                anchors.fill: parent
                onEntered: drag => {
                    const d = root.daemon;
                    const at = d.grabbed ? d.indexOf(d.grabbed.model, d.grabbed.id) : -1;
                    d.dragKind = at >= 0 ? d.grabbed.model.get(at).kind : d.grabbed ? "" : d.kindOfDrag(drag);
                    if (!d.grabbed)
                        d.tab = "shelf";
                    d.dragging = true;
                    track(drag);
                }
                onPositionChanged: drag => track(drag)
                onExited: {
                    root.daemon.dragging = false;
                    // A row on its way to another app: the window gets out of the way
                    if (root.daemon.grabbed)
                        root.close();
                }
                onDropped: drop => {
                    const d = root.daemon;
                    const target = face.target();
                    if (d.grabbed) {
                        d.dragging = false;
                        const at = d.indexOf(d.grabbed.model, d.grabbed.id);
                        // Back on the shelf: only a tile does something, on a row still there
                        if (!target || at < 0)
                            return;
                        drop.accept(Qt.CopyAction);
                        d.run(d.grabbed.model, at, target.action, target.choice, true);
                        return;
                    }
                    drop.accept(Qt.CopyAction);
                    face.land();
                    d.dragging = false;
                    if (d.accept(drop) && target)
                        d.run(d.dropped, 0, target.action, target.choice, true);
                }
            }
        }
    }
}
