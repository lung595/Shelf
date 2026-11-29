import QtQuick
import qs.Common

// Stands in for DMS's DButtonGroup offscreen: one segment per { text, icon }, the
// current one filled. selectionChanged(index, selected) as the real one raises it.
Row {
    id: group
    property var model: []
    property int currentIndex: -1
    property bool checkEnabled: true
    property bool arrowKeysSelect: true
    signal selectionChanged(int index, bool selected)

    spacing: Theme.spacingXS

    Repeater {
        model: group.model

        Rectangle {
            id: segment
            required property var modelData
            required property int index
            readonly property bool selected: index === group.currentIndex
            readonly property color ink: selected ? Theme.primaryText : Theme.surfaceText

            width: content.width + Theme.spacingL * 2
            height: Theme.buttonHeightS
            radius: height / 2
            color: selected ? Theme.primary : Theme.surfaceContainerHighest

            Row {
                id: content
                anchors.centerIn: parent
                spacing: Theme.spacingS
                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: segment.modelData.icon ?? ""
                    size: 18
                    color: segment.ink
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: segment.modelData.text ?? ""
                    font.pixelSize: Theme.fontSizeMedium
                    color: segment.ink
                }
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    const old = group.currentIndex;
                    group.selectionChanged(segment.index, true);
                    if (old !== segment.index && old >= 0)
                        group.selectionChanged(old, false);
                }
            }
        }
    }
}
