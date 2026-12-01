import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Preview stand-in for DMS's context menu (Widgets/DContextMenu.qml): the same properties and
// calls (its row height, padding, gaps and width, a trailing icon, a custom content, selection
// that skips greyed rows), drawn as a plain card at the open point in its parent instead of a
// layer-shell window, so face.qml can picture it and tests can drive it. Not loaded by the plugin.
Item {
    id: root

    property var menuItems: []
    property Component customContent: null
    property real customContentWidth: 0
    property string layerNamespace: ""
    property real menuMargin: Theme.spacingS
    property real minMenuWidth: Theme.fieldDefaultWidth
    property real itemHeight: Theme.menuItemHeight
    property real menuPadding: Theme.spacingXS
    property real itemIconSize: 20
    property real itemFontSize: Theme.fontSizeSmall
    property real itemPadding: Theme.spacingM
    property real itemSpacing: Theme.spacingM
    property real itemRadius: Theme.cornerRadiusM
    property bool keyboardNavigable: false
    property var transientSurfaceTracker: null
    property var targetScreen: null
    property real anchorX: 0
    property real anchorY: 0
    property bool openState: false
    property bool renderActive: false
    property int selectedMenuIndex: -1
    property bool keyboardNavigation: false
    readonly property alias customContentItem: custom.item
    readonly property var selectable: menuItems.filter(item => item.type === "item" && !item.hidden)
    readonly property string longestMenuText: menuItems.reduce((longest, item) => (item.text || "").length > longest.length ? item.text : longest, "")
    readonly property bool hasTrailingIcons: menuItems.some(item => !!item.trailingIcon)
    readonly property real naturalMenuWidth: customContent ? Math.max(minMenuWidth, customContentWidth) : Math.max(minMenuWidth, metrics.width + Theme.iconSize + menuPadding * 2 + itemPadding * 2 + itemSpacing + (hasTrailingIcons ? itemIconSize + itemSpacing : 0))
    readonly property real naturalMenuHeight: (customContent ? custom.implicitHeight : menuItemsHeight()) + menuPadding * 2

    signal backdropRightClicked(real x, real y)

    function menuItemsHeight() {
        const shown = menuItems.filter(item => !item.hidden);
        return shown.reduce((h, item) => h + (item.type === "separator" ? Theme.spacingXS + Theme.dividerWidth : item.type === "component" ? item.height ?? 0 : itemHeight), 0) + Math.max(0, shown.length - 1) * Theme.groupedListGap;
    }
    function open(screen, x, y, fromKeyboard) {
        targetScreen = screen;
        anchorX = x;
        anchorY = y;
        selectedMenuIndex = fromKeyboard ? 0 : -1;
        keyboardNavigation = !!fromKeyboard;
        renderActive = true;
        openState = true;
    }
    function hide() {
        openState = false;
        renderActive = false;
    }
    function activate(item) {
        if (item?.enabled === false)
            return;
        if (typeof item?.action === "function")
            item.action();
        if (!item.keepOpen)
            hide();
    }
    function step(by) {
        if (selectable.length === 0)
            return;
        keyboardNavigation = true;
        for (let n = 0; n < selectable.length; n++) {
            selectedMenuIndex = (selectedMenuIndex + by + selectable.length) % selectable.length;
            if (selectable[selectedMenuIndex].enabled !== false)
                break;
        }
    }
    function selectNext() {
        step(1);
    }
    function selectPrevious() {
        step(-1);
    }
    function activateSelected() {
        if (selectedMenuIndex >= 0 && selectedMenuIndex < selectable.length)
            activate(selectable[selectedMenuIndex]);
    }

    z: 100

    TextMetrics {
        id: metrics
        font.pixelSize: root.itemFontSize
        text: root.longestMenuText
    }

    Rectangle {
        visible: root.renderActive
        width: Math.min(root.parent.width - root.menuMargin * 2, root.naturalMenuWidth)
        height: Math.min(root.parent.height - root.menuMargin * 2, root.naturalMenuHeight)
        x: Math.max(root.menuMargin, Math.min(root.parent.width - width - root.menuMargin, root.anchorX))
        y: Math.max(root.menuMargin, Math.min(root.parent.height - height - root.menuMargin, root.anchorY))
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainerHigh
        clip: true

        Column {
            id: column

            x: root.menuPadding
            y: root.menuPadding
            width: parent.width - root.menuPadding * 2
            spacing: Theme.groupedListGap

            Loader {
                id: custom
                width: column.width
                active: root.customContent !== null
                visible: active
                sourceComponent: root.customContent
            }

            Repeater {
                model: root.customContent ? [] : root.menuItems

                Item {
                    id: entry

                    required property var modelData
                    required property int index

                    readonly property bool line: modelData.type === "separator"
                    // As DMS's menu: a row the caller draws itself, of its own height, never selected
                    readonly property bool part: modelData.type === "component"
                    readonly property int itemIndex: root.menuItems.slice(0, index).filter(item => item.type === "item" && !item.hidden).length
                    readonly property bool selected: root.keyboardNavigation && !line && itemIndex === root.selectedMenuIndex
                    readonly property bool usable: modelData.enabled !== false
                    readonly property color ink: !usable ? Theme.onSurface_38 : modelData.isDestructive ? Theme.error : selected ? Theme.onTertiaryContainer : Theme.surfaceText

                    width: column.width
                    height: line ? Theme.spacingXS + Theme.dividerWidth : part ? modelData.height ?? 0 : root.itemHeight
                    visible: !modelData.hidden

                    Loader {
                        anchors.fill: parent
                        active: entry.part && root.renderActive
                        sourceComponent: entry.modelData.component ?? null
                    }

                    Rectangle {
                        visible: entry.line
                        anchors.centerIn: parent
                        width: parent.width - Theme.spacingS * 2
                        height: Theme.outlineWidth
                        color: Theme.outlineHeavy
                    }
                    Rectangle {
                        visible: !entry.line && !entry.part
                        anchors.fill: parent
                        radius: root.itemRadius
                        color: !entry.usable ? "transparent" : entry.modelData.isDestructive ? (entry.selected ? Theme.errorSelected : area.containsMouse ? Theme.errorHover : "transparent") : entry.selected ? Theme.tertiaryContainer : area.containsMouse ? Theme.withAlpha(Theme.surfaceText, Theme.stateLayerHover) : "transparent"

                        DIcon {
                            id: icon

                            anchors.left: parent.left
                            anchors.leftMargin: root.itemPadding
                            anchors.verticalCenter: parent.verticalCenter
                            name: entry.modelData.icon ?? ""
                            size: root.itemIconSize
                            color: entry.usable && !entry.modelData.isDestructive && !entry.selected ? Theme.surfaceVariantText : entry.ink
                        }
                        StyledText {
                            anchors.left: icon.right
                            anchors.leftMargin: root.itemSpacing
                            anchors.right: trailing.visible ? trailing.left : parent.right
                            anchors.rightMargin: trailing.visible ? root.itemSpacing : root.itemPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.text ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: root.itemFontSize
                            color: entry.ink
                        }
                        DIcon {
                            id: trailing

                            visible: name !== ""
                            anchors.right: parent.right
                            anchors.rightMargin: root.itemPadding
                            anchors.verticalCenter: parent.verticalCenter
                            name: entry.modelData.trailingIcon ?? ""
                            size: root.itemIconSize
                            color: icon.color
                        }
                        MouseArea {
                            id: area

                            anchors.fill: parent
                            enabled: entry.usable
                            hoverEnabled: true
                            onEntered: {
                                root.keyboardNavigation = false;
                                root.selectedMenuIndex = entry.itemIndex;
                            }
                            onClicked: root.activate(entry.modelData)
                        }
                    }
                }
            }
        }
    }
}
