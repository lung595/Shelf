import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modals.FileBrowser
import qs.Modules.Plugins
import "Keys.js" as Keys
import "../core/Drag.js" as Outgoing
import "../core/Menu.js" as Menu

// The favourite folders "Copy to" offers (a shelf file's menu, the drag's tile): up to five,
// picked with DMS's folder picker and saved as their paths only: a card around DMS's ListSetting,
// which loads, lists and saves them; its input is "Add a folder", each folder has its Remove
// button. The reset sets `value` as on DMS's widgets. With picks off it only lists and removes
// (the trusted USB drives: rows maps the entries).
Rectangle {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property alias value: setting.items
    readonly property alias picker: picker
    property bool picks: true
    // Each saved entry as { name, path (the entry Remove takes), detail (the second line, else path) }
    property var rows: v => Menu.folders(v)
    readonly property var shown: rows(value)

    function loadValue() {
        setting.loadValue();
        const clean = Keys.value(settingKey, setting.items);
        if (JSON.stringify(clean) !== JSON.stringify(setting.items))
            setting.items = clean;
    }
    function add(paths) {
        const path = Outgoing.pathOf(String(paths?.[0] ?? ""));
        if (path !== "")
            setting.items = Keys.value(settingKey, setting.items.concat([path]));
    }
    function remove(path) {
        setting.items = setting.items.filter(p => p !== path);
    }

    width: parent ? parent.width : 0
    height: visible ? setting.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    ListSetting {
        id: setting
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        settingKey: list.settingKey
        label: list.label
        description: list.description
        defaultValue: list.defaultValue

        inputs: ActionButton {
            visible: list.picks
            text: I18n.trFor("shelf", "Add a folder")
            enabled: list.value.length < 5
            onClicked: picker.open()
        }

        delegate: Item {
            id: folder
            required property int index
            readonly property var entry: list.shown[index] ?? ({})
            width: setting.width
            height: Math.max(where.implicitHeight, drop.height)

            Column {
                id: where
                anchors.left: parent.left
                anchors.right: drop.left
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                StyledText {
                    width: parent.width
                    text: folder.entry.name ?? ""
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }
                StyledText {
                    width: parent.width
                    text: folder.entry.detail ?? folder.entry.path ?? ""
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
            ActionButton {
                id: drop
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Remove")
                onClicked: list.remove(folder.entry.path)
            }
        }
    }

    FileBrowserModal {
        id: picker
        browserTitle: I18n.trFor("shelf", "Add a favourite folder")
        bucket: "shelf"
        folderMode: true
        onAccepted: paths => list.add(paths)
    }
}
