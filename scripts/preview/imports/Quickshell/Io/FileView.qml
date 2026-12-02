import QtQuick
import Quickshell.Io

// Preview and test stand-in for Quickshell's FileView on Disk.js's pretend disk: a path there
// loads (later, as the real one reads on a thread), any other fails to load; setText writes at
// once, as blockWrites does, and a path under /readonly/ fails to save.
QtObject {
    id: view

    property string path: ""
    property bool blockLoading: false
    property bool blockWrites: false
    property bool atomicWrites: true
    property bool printErrors: true
    property bool watchChanges: false
    property bool preload: true

    signal loaded
    signal loadFailed(int error)
    signal saved
    signal saveFailed(int error)
    signal fileChanged

    function text() {
        return Disk.files[path] ?? "";
    }
    function setText(t) {
        if (path.startsWith("/readonly/"))
            return saveFailed(1);
        Disk.files[path] = t;
        Disk.writes++;
        saved();
    }
    function reload() {
        const at = path;
        Qt.callLater(() => {
            if (view.path !== at || at === "")
                return;
            Disk.files[at] !== undefined ? view.loaded() : view.loadFailed(1);
        });
    }
    onPathChanged: reload()
}
