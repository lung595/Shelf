import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

// The keys that open Shelf, at the top of General: Super+S for the shelf, Super+V for its
// Clipboard tab. Bind writes the key into DMS's own keybinds (dms keybinds set, through
// DMS's KeybindsService, as its Keybinds settings do), so niri, Hyprland and mango get it
// in one click; Bind all does both. A key bound already shows its keycaps and no button.
// Super+V falls back to DMS's clipboard while Shelf is off (README, Bind the keys).
// Other compositors: each row shows the command to bind by hand.
Column {
    id: card

    required property string settingKey
    property string label: ""
    property string description: ""

    width: parent ? parent.width : 0
    spacing: Theme.spacingS

    readonly property bool can: KeybindsService.available
    // The compositor's name for the mod key in a bind ("Mod" in niri), and the key it stands for
    readonly property string mod: KeybindsService.modSymbol || KeybindsService.modKey
    // Every bind DMS read, again after each save: {action, desc, keys: [{key}]}. DMS sets
    // displayList right after that list, so reading it here follows each load
    readonly property var binds: {
        KeybindsService.displayList;
        return KeybindsService.getFlatBinds() || [];
    }

    // `needle` finds a bind of ours even when written by hand, in another form
    readonly property var rows: [
        {
            "what": I18n.trFor("shelf", "Open Shelf"),
            "letter": "S",
            "needle": "ipc call shelf toggle shelf",
            "command": "dms ipc call shelf toggle shelf",
            "shell": false,
            "desc": "Shelf"
        },
        {
            "what": I18n.trFor("shelf", "Open the clipboard"),
            "letter": "V",
            "needle": "ipc call shelf toggle clipboard",
            "command": "dms ipc call shelf toggle clipboard 2>&1 | grep -qi 'target not found' && dms ipc call clipboard toggle",
            "shell": true,
            "desc": "Shelf Clipboard"
        }
    ]

    // The keys bound to a row's command now
    function keysOf(row) {
        const keys = [];
        for (const b of binds)
            if ((b.action || "").includes(row.needle))
                for (const k of b.keys || [])
                    keys.push(k.key);
        return keys;
    }
    function keyOf(row) {
        return mod + "+" + row.letter;
    }
    // What holds the row's key now, if not Shelf ("" when free)
    function takenBy(row) {
        const key = keyOf(row);
        const other = binds.find(b => !(b.action || "").includes(row.needle) && (b.keys || []).some(k => k.key === key));
        return other ? (other.desc || other.action) : "";
    }
    // KeybindActions.js's spawn forms: a plain command, or one through sh (mango has its own)
    function actionOf(row) {
        if (!row.shell)
            return "spawn " + row.command;
        if (KeybindsService.currentProvider === "mangowc")
            return "spawn_shell " + row.command;
        return "spawn sh -c \"" + row.command.replace(/["\\]/g, "\\$&") + "\"";
    }
    // "Mod+V" as the keycaps say it: Super, V
    function capsOf(key) {
        return key.split("+").map(part => part === KeybindsService.modSymbol ? KeybindsService.modKey : part);
    }

    readonly property var unbound: rows.filter(row => keysOf(row).length === 0)

    // DMS saves one bind at a time: Bind all waits for each save before the next. The
    // buttons are greyed while a save runs, so a click never finds the queue busy
    property var queue: []
    function bind(list) {
        queue = list;
        next();
    }
    function next() {
        if (KeybindsService.saving || queue.length === 0)
            return;
        const row = queue[0];
        queue = queue.slice(1);
        KeybindsService.saveBind("", {
            "key": keyOf(row),
            "action": actionOf(row),
            "desc": row.desc
        });
        // Not started (Hyprland without its Lua config, which DMS warns about): drop the rest
        if (!KeybindsService.saving)
            queue = [];
    }
    Connections {
        target: KeybindsService
        function onBindSaveCompleted(ok) {
            if (ok)
                card.next();
            else
                card.queue = [];
        }
    }

    // Read the binds afresh while the page is open
    Component.onCompleted: {
        KeybindsService.addRef();
        KeybindsService.loadBinds(false);
    }
    Component.onDestruction: KeybindsService.removeRef()

    NoteRow {
        settingKey: card.settingKey
        icon: "keyboard"
        label: card.label
        description: card.description

        ActionButton {
            visible: card.can && card.unbound.length > 1
            enabled: !KeybindsService.saving
            text: I18n.trFor("shelf", "Bind all (%1)").arg(card.unbound.length)
            onClicked: card.bind(card.unbound)
        }
    }

    Rectangle {
        width: parent.width
        height: list.implicitHeight + Theme.spacingS * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer

        Column {
            id: list
            x: Theme.spacingM
            y: Theme.spacingS
            width: parent.width - Theme.spacingM * 2

            Repeater {
                model: card.rows
                Item {
                    id: line
                    required property var modelData
                    readonly property var keys: card.keysOf(modelData)
                    readonly property bool bound: keys.length > 0
                    readonly property string taken: card.can && !bound ? card.takenBy(modelData) : ""
                    width: list.width
                    height: Math.max(44, about.implicitHeight + Theme.spacingS)

                    Column {
                        id: about
                        anchors.left: parent.left
                        anchors.right: caps.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            width: parent.width
                            text: line.modelData.what
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceText
                        }
                        StyledText {
                            width: parent.width
                            visible: text !== ""
                            text: !card.can ? line.modelData.command : line.taken ? I18n.trFor("shelf", "Replaces %1").arg(line.taken) : ""
                            wrapMode: Text.Wrap
                            isMonospace: !card.can
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                    // The key bound, or the one Bind would set, greyed
                    Row {
                        id: caps
                        anchors.right: bindButton.visible ? bindButton.left : parent.right
                        anchors.rightMargin: bindButton.visible ? Theme.spacingS : 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.spacingXS
                        opacity: line.bound ? 1 : 0.5
                        Repeater {
                            model: card.capsOf(line.bound ? line.keys[0] : card.keyOf(line.modelData))
                            DKeycap {
                                required property string modelData
                                text: modelData
                            }
                        }
                    }
                    ActionButton {
                        id: bindButton
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: card.can && !line.bound
                        enabled: !KeybindsService.saving
                        text: I18n.trFor("shelf", "Bind")
                        onClicked: card.bind([line.modelData])
                    }
                }
            }
        }
    }
}
