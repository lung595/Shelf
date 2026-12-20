import QtQuick
import qs.Common

// Stands in for DMS's DFilterChips offscreen: a Flow of chips from a model (strings, or
// { label, value, icon, enabled }); multiSelect toggles a chip's value through selectionToggled,
// else currentIndex moves. Each chip has activate(), as DMS's own
Flow {
    id: root

    property var model: []
    property int currentIndex: 0
    property bool multiSelect: false
    property var selectedValues: []
    property int chipHeight: Theme.buttonHeightXS
    property int chipPadding: Theme.spacingL
    property real chipRadius: Theme.cornerRadiusS
    property bool showCheck: true
    property bool showCounts: true

    signal selectionChanged(int index)
    signal selectionToggled(int index, bool selected)

    spacing: Theme.spacingS
    width: parent ? parent.width : 0

    Repeater {
        model: root.model

        Rectangle {
            id: chip

            required property var modelData
            required property int index
            readonly property var value: typeof modelData === "string" ? modelData : (modelData.value !== undefined ? modelData.value : (modelData.label || ""))
            readonly property string label: typeof modelData === "string" ? modelData : (modelData.label || "")
            readonly property string leadingIcon: typeof modelData === "object" ? (modelData.icon || "") : ""
            readonly property bool selected: root.multiSelect ? root.selectedValues.includes(value) : index === root.currentIndex
            readonly property bool hasLeadingIcon: (root.showCheck && selected) || leadingIcon !== ""

            function activate() {
                if (!enabled)
                    return;
                if (root.multiSelect)
                    return root.selectionToggled(index, !selected);
                root.currentIndex = index;
                root.selectionChanged(index);
            }

            enabled: typeof modelData !== "object" || modelData.enabled !== false
            width: row.implicitWidth + (hasLeadingIcon ? root.chipPadding * 0.5 : root.chipPadding) + root.chipPadding
            height: root.chipHeight
            radius: root.chipRadius
            color: selected ? Theme.secondaryContainer : "transparent"
            border.width: selected ? 0 : Theme.outlineWidth
            border.color: Theme.outline

            Row {
                id: row
                x: chip.hasLeadingIcon ? root.chipPadding * 0.5 : root.chipPadding
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS
                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chip.hasLeadingIcon
                    name: root.showCheck && chip.selected ? "check" : chip.leadingIcon
                    size: 18
                    color: chip.selected ? Theme.onSecondaryContainer : Theme.primary
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.label
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Theme.fontWeightMedium
                    color: chip.selected ? Theme.onSecondaryContainer : Theme.surfaceVariantText
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: chip.activate()
            }
        }
    }
}
