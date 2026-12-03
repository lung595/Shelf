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

    // On that screen, or on the focused one for null (DModal's own choice). Already shown, it
    // stays on its screen: a tab switch must not move it to the focused one
    function openOn(screen) {
        targetScreen = shouldBeVisible ? effectiveScreen : screen;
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
    // The wide preview (Space) asks for room (ShelfFace.want*): as tall as 92 % of the screen, as wide
    // as DMS's largest clipboard sheet; never smaller than the sheet, back to it once closed
    readonly property var face: contentLoader?.item ?? null
    modalWidth: Math.min(Math.max(sheet[0], Math.min(face?.wantWidth ?? 0, Host.sheet("large")[0])), screenWidth - Theme.spacingXL * 2)
    modalHeight: Math.min(Math.max(sheet[1], face?.wantHeight ?? 0), screenHeight - below - Theme.spacingL, Math.round(screenHeight * 0.92))

    Behavior on modalWidth {
        Motion.Resize {}
    }
    Behavior on modalHeight {
        Motion.Resize {}
    }
    customPosition: Qt.point((screenWidth - modalWidth) / 2, below)
    // Without a scrim DModal still reports clicks outside the sheet; it leaves closing to us
    onBackgroundClicked: close()

    content: Component {
        ShelfFace {
            id: face

            daemon: root.daemon
            host: root
            focus: true
            // As the Island's sessionStarted does: the search field takes the keyboard
            Component.onCompleted: Qt.callLater(face.focusFace)

            // The window's drop target, as the daemon's DropArea is the Island's: the daemon's
            // handlers, without asking an Island to open; a row dragged out closes the window
            DropArea {
                function track(drag) {
                    const at = mapToItem(face, drag.x, drag.y);
                    face.dragAt(at.x, at.y);
                }

                anchors.fill: parent
                onEntered: drag => {
                    root.daemon.dragEnter(drag);
                    track(drag);
                }
                onPositionChanged: drag => track(drag)
                onExited: root.daemon.dragLeave(() => root.close())
                onDropped: drop => root.daemon.dragDrop(drop)
            }
        }
    }
}
