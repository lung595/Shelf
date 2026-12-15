import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modals.FileBrowser
import "Keys.js" as Keys
import "../core/Drag.js" as Outgoing
import "../core/Menu.js" as Menu

// The favourite folders "Copy to" offers (a shelf file's menu, the drag's tile): up to five,
// picked with DMS's folder picker and saved as their paths only. A card of the page like
// NoteRow: its label and help with "Add a folder", then each folder with its Remove button.
// It loads and saves itself as DMS's setting widgets do; the reset sets `value` like theirs.
// With picks off it only lists and removes (the trusted USB drives: rows maps the entries).
Rectangle {
    id: list

    required property string settingKey
    property string label: ""
    property string description: ""
    property var defaultValue: []
    property var value: []
    readonly property alias picker: picker
    property bool picks: true
    property string icon: "folder_copy"
    // Each saved entry as { name, path (the entry Remove takes), detail (the second line, else path) }
    property var rows: v => Menu.folders(v)
    property bool loading: false

    function findSettings() {
        for (let item = list.parent; item; item = item.parent)
            if (item.saveValue !== undefined && item.loadValue !== undefined)
                return item;
        return null;
    }
    // Each save makes DMS reload the page: only a different list is taken, so no save follows
    function loadValue() {
        const settings = findSettings();
        if (!settings || !settings.pluginService)
            return;
        const saved = Keys.value(settingKey, settings.loadValue(settingKey, defaultValue));
        if (JSON.stringify(saved) === JSON.stringify(value))
            return;
        loading = true;
        value = saved;
        loading = false;
    }
    function add(paths) {
        const path = Outgoing.pathOf(String(paths?.[0] ?? ""));
        if (path !== "")
            value = Keys.value(settingKey, value.concat([path]));
    }
    function remove(path) {
        value = value.filter(p => p !== path);
    }

    Component.onCompleted: Qt.callLater(loadValue)
    onValueChanged: {
        const settings = loading ? null : findSettings();
        if (settings)
            settings.saveValue(settingKey, value);
    }

    width: parent ? parent.width : 0
    height: visible ? column.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    Column {
        id: column
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        spacing: Theme.spacingS

        Item {
            width: parent.width
            height: Math.max(texts.implicitHeight, adder.height)

            DIcon {
                id: glyph
                anchors.verticalCenter: parent.verticalCenter
                name: list.icon
                size: Theme.iconSizeMedium
                color: Theme.primary
            }
            Column {
                id: texts
                anchors.left: glyph.right
                anchors.leftMargin: Theme.spacingM
                anchors.right: list.picks ? adder.left : parent.right
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXXS
                StyledText {
                    width: parent.width
                    text: list.label
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }
                StyledText {
                    width: parent.width
                    text: list.description
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
            ActionButton {
                id: adder
                visible: list.picks
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Add a folder")
                enabled: list.value.length < 5
                onClicked: picker.open()
            }
        }

        Repeater {
            model: list.rows(list.value)

            Item {
                id: folder
                required property var modelData
                width: column.width
                height: Math.max(where.implicitHeight, drop.height)

                Column {
                    id: where
                    anchors.left: parent.left
                    anchors.leftMargin: glyph.size + Theme.spacingM
                    anchors.right: drop.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText {
                        width: parent.width
                        text: folder.modelData.name
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: Theme.surfaceText
                    }
                    StyledText {
                        width: parent.width
                        text: folder.modelData.detail ?? folder.modelData.path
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
                    onClicked: list.remove(folder.modelData.path)
                }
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
