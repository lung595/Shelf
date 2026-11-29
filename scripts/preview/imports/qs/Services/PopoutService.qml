pragma Singleton
import QtQuick

// Preview stand-in: counts the calls the daemon makes to open or close the clipboard sheet
QtObject {
    property int opened: 0
    property int closed: 0
    property int routed: 0
    // DMS's stock clipboard modal, as far as the daemon reads it
    property QtObject clipboardHistoryModal: QtObject {
        property bool shouldBeVisible: false
    }
    function openClipboardHistory() {
        opened++;
        clipboardHistoryModal.shouldBeVisible = true;
    }
    function closeClipboardHistory() {
        closed++;
        clipboardHistoryModal.shouldBeVisible = false;
    }
    function toggleClipboardHistory() {
        clipboardHistoryModal.shouldBeVisible ? closeClipboardHistory() : openClipboardHistory();
    }
    // No Island to route to: the caller must take its fallback
    function routeToIsland(activity, screen, toggle) {
        routed++;
        return false;
    }
}
