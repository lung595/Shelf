pragma Singleton
import QtQuick

// Preview stand-in: counts the calls the daemon makes to open or close the clipboard sheet
QtObject {
    property int opened: 0
    property int closed: 0
    function openClipboardHistory() {
        opened++;
    }
    function closeClipboardHistory() {
        closed++;
    }
    // No Island to route to: the caller must take its fallback
    function routeToIsland(activity, screen, toggle) {
        return false;
    }
}
