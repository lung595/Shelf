import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Stands in for DMS's ListSetting (Modules/Plugins/ListSetting.qml) offscreen: its label and help,
// the inputs slot, then one delegate per item; it loads at once and saves each change through the
// PluginSettings above it, found as DMS's QmlUtils.findSettings finds it
Column {
    id: root

    required property string settingKey
    required property string label
    property string description: ""
    property var defaultValue: []
    property var items: defaultValue
    property Component delegate: null
    property alias inputs: inputSlot.data
    property bool isLoading: false
    property bool _loaded: false

    function findSettings(item) {
        for (let at = item; at; at = at.parent)
            if (at.saveValue !== undefined && at.loadValue !== undefined)
                return at;
        return null;
    }
    function loadValue() {
        const settings = findSettings(root.parent);
        if (settings) {
            isLoading = true;
            items = settings.loadValue(settingKey, defaultValue);
            isLoading = false;
        }
        _loaded = true;
    }
    function addItem(item) {
        items = items.concat([item]);
    }
    function removeItem(index) {
        const next = items.slice();
        next.splice(index, 1);
        items = next;
    }

    width: parent ? parent.width : 0
    spacing: Theme.spacingM
    Component.onCompleted: loadValue()
    onItemsChanged: {
        if (isLoading || !_loaded)
            return;
        const settings = findSettings(root.parent);
        if (settings)
            settings.saveValue(settingKey, items);
    }

    StyledText {
        width: parent.width
        text: root.label
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Theme.fontWeightMedium
        color: Theme.surfaceText
    }
    StyledText {
        width: parent.width
        visible: root.description !== ""
        text: root.description
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }
    Column {
        id: inputSlot
        width: parent.width
        spacing: Theme.spacingM
        visible: children.length > 0
    }
    Column {
        width: parent.width
        spacing: Theme.spacingS

        Repeater {
            model: root.items
            delegate: root.delegate
        }
        StyledText {
            visible: root.items.length === 0
            text: I18n.tr("No items added yet")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
