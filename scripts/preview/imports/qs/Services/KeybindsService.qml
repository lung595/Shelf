pragma Singleton
import QtQuick

// Preview stand-in for DMS's keybinds: niri's names, DMS's own Mod+V, and a save that lands
// after a moment as `dms keybinds set` does. Tests read the saves in `saved`.
QtObject {
    id: root
    property bool available: true
    property string currentProvider: "niri"
    property string modKey: "Super"
    property string modSymbol: "Mod"
    property bool saving: false
    property var displayList: []
    property var flat: [
        {
            "action": "spawn dms ipc call clipboard toggle",
            "desc": "Clipboard Manager",
            "keys": [{ "key": "Mod+V" }]
        }
    ]
    property var saved: []
    property int refs: 0
    signal bindSaveCompleted(bool success)

    function getFlatBinds() {
        return flat;
    }
    function addRef() {
        refs++;
    }
    function removeRef() {
        refs--;
    }
    function loadBinds(showLoading) {
    }
    // The bind replaces whatever held its key
    function saveBind(originalKey, bindData) {
        saving = true;
        saved = saved.concat([bindData]);
        land.data = bindData;
        land.start();
    }
    property Timer land: Timer {
        property var data
        interval: 30
        onTriggered: {
            root.flat = root.flat.filter(b => !b.keys.some(k => k.key === data.key)).concat([{ "action": data.action, "desc": data.desc, "keys": [{ "key": data.key }] }]);
            root.displayList = [];
            root.saving = false;
            root.bindSaveCompleted(true);
        }
    }
}
