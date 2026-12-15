import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "Keys.js" as Keys

// The tiles above the shelf, one row each in their order: its icon and name, arrows that move
// it up or down the list (the first tile sits on the left of the row), and a switch that shows or hides it. A hidden tile stays listed,
// greyed. A card of the page like FolderList; its two lists save themselves (ListValue).
Rectangle {
    id: card

    property alias order: order
    property alias hidden: hidden
    readonly property var icons: ({
            "recents": "history",
            "downloads": "download",
            "screenshots": "screenshot_monitor",
            "proton": "cloud",
            "usb": "usb",
            "phone": "smartphone"
        })
    readonly property var names: ({
            "recents": I18n.trFor("shelf", "Recents"),
            "downloads": I18n.trFor("shelf", "Downloads"),
            "screenshots": I18n.trFor("shelf", "Screenshots"),
            "proton": I18n.trFor("shelf", "Proton"),
            "usb": I18n.trFor("shelf", "USB drive"),
            "phone": I18n.trFor("shelf", "Phone")
        })

    // The tile `id` one step towards the start (-1) or the end (+1)
    function move(id, step) {
        const list = order.value.slice();
        const i = list.indexOf(id);
        const j = i + step;
        if (i < 0 || j < 0 || j >= list.length)
            return;
        list.splice(i, 1);
        list.splice(j, 0, id);
        order.value = list;
    }
    function show(id, on) {
        hidden.value = on ? hidden.value.filter(p => p !== id) : Keys.value("placesHidden", hidden.value.concat([id]));
    }

    width: parent ? parent.width : 0
    height: visible ? column.implicitHeight + Theme.spacingM * 2 : 0
    radius: Theme.cornerRadiusL
    color: Theme.surfaceContainer

    ListValue {
        id: order
        settingKey: "placeOrder"
        defaultValue: Keys.DEFAULTS.placeOrder
    }
    ListValue {
        id: hidden
        settingKey: "placesHidden"
        defaultValue: Keys.DEFAULTS.placesHidden
    }

    Column {
        id: column
        x: Theme.spacingM
        y: Theme.spacingM
        width: parent.width - Theme.spacingM * 2
        spacing: Theme.spacingS

        Column {
            width: parent.width
            spacing: Theme.spacingXXS
            StyledText {
                width: parent.width
                text: order.label
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: Theme.surfaceText
            }
            StyledText {
                width: parent.width
                text: order.description
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }

        Repeater {
            model: order.value

            Item {
                id: row
                required property string modelData
                required property int index
                readonly property bool on: !hidden.value.includes(modelData)
                width: column.width
                height: Math.max(36, toggle.height)

                DIcon {
                    id: glyph
                    anchors.verticalCenter: parent.verticalCenter
                    name: card.icons[row.modelData]
                    size: Theme.iconSizeMedium
                    color: row.on ? Theme.primary : Theme.onSurface_38
                }
                StyledText {
                    anchors.left: glyph.right
                    anchors.leftMargin: Theme.spacingM
                    anchors.right: up.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.names[row.modelData]
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: row.on ? Theme.surfaceText : Theme.onSurface_38
                }
                DIconButton {
                    id: up
                    anchors.right: down.left
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "arrow_upward"
                    tooltipText: I18n.trFor("shelf", "Move up")
                    enabled: row.index > 0
                    onClicked: card.move(row.modelData, -1)
                }
                DIconButton {
                    id: down
                    anchors.right: toggle.left
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "arrow_downward"
                    tooltipText: I18n.trFor("shelf", "Move down")
                    enabled: row.index < order.value.length - 1
                    onClicked: card.move(row.modelData, 1)
                }
                DToggle {
                    id: toggle
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: row.on
                    onToggled: on => card.show(row.modelData, on)
                }
            }
        }
    }
}
