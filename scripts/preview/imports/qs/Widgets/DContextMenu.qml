import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Preview stand-in for DMS's context menu (Widgets/DContextMenu.qml): the same properties and
// calls, drawn as a plain card at the open point in its parent instead of a layer-shell
// window, so face.qml can picture it and tests can drive it. Not loaded by the plugin.
Item {
    id: root

    property var menuItems: []
    property string layerNamespace: ""
    property bool keyboardNavigable: false
    property var transientSurfaceTracker: null
    property var targetScreen: null
    property real anchorX: 0
    property real anchorY: 0
    property bool openState: false
    property bool renderActive: false
    property int selectedMenuIndex: -1
    property bool keyboardNavigation: false
    readonly property var selectable: menuItems.filter(item => item.type === "item")

    signal backdropRightClicked(real x, real y)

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
    function selectNext() {
        keyboardNavigation = true;
        selectedMenuIndex = selectable.length === 0 ? -1 : (selectedMenuIndex + 1) % selectable.length;
    }
    function selectPrevious() {
        keyboardNavigation = true;
        selectedMenuIndex = selectable.length === 0 ? -1 : (selectedMenuIndex - 1 + selectable.length) % selectable.length;
    }
    function activateSelected() {
        if (selectedMenuIndex >= 0 && selectedMenuIndex < selectable.length)
            activate(selectable[selectedMenuIndex]);
    }

    z: 100

    Rectangle {
        visible: root.renderActive
        x: Math.max(Theme.spacingS, Math.min(root.parent.width - width - Theme.spacingS, root.anchorX))
        y: Math.max(Theme.spacingS, Math.min(root.parent.height - height - Theme.spacingS, root.anchorY))
        width: 220
        height: column.implicitHeight + Theme.spacingXS * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainerHigh

        Column {
            id: column

            x: Theme.spacingXS
            y: Theme.spacingXS
            width: parent.width - Theme.spacingXS * 2

            Repeater {
                model: root.menuItems

                Item {
                    required property var modelData
                    required property int index

                    readonly property bool line: modelData.type === "separator"
                    // By position: the Repeater hands out copies, never the array's own objects
                    readonly property bool selected: root.keyboardNavigation && !line && root.menuItems.slice(0, index).filter(item => item.type === "item").length === root.selectedMenuIndex

                    width: column.width
                    height: line ? Theme.spacingXS + 1 : 32

                    Rectangle {
                        visible: parent.line
                        anchors.centerIn: parent
                        width: parent.width - Theme.spacingS * 2
                        height: 1
                        color: Theme.withAlpha(Theme.outline, 0.4)
                    }
                    Rectangle {
                        visible: !parent.line
                        anchors.fill: parent
                        radius: Theme.cornerRadiusM
                        color: parent.selected ? Theme.secondaryContainer : "transparent"

                        DIcon {
                            id: icon

                            anchors.left: parent.left
                            anchors.leftMargin: Theme.spacingM
                            anchors.verticalCenter: parent.verticalCenter
                            name: modelData.icon ?? ""
                            size: 18
                            color: modelData.enabled === false ? Theme.onSurface_38 : modelData.isDestructive ? Theme.error : Theme.surfaceVariantText
                        }
                        StyledText {
                            anchors.left: icon.right
                            anchors.leftMargin: Theme.spacingM
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.text ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeSmall
                            color: modelData.enabled === false ? Theme.onSurface_38 : modelData.isDestructive ? Theme.error : Theme.surfaceText
                        }
                    }
                }
            }
        }
    }
}
